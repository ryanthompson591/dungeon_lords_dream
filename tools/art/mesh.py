"""Turns sculpted parts into a light mesh with painted textures."""
import io
import os
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage import measure

import sdf
from glb import Glb

_parts = None
WORKERS = 4


def _run(job):
    kind, p, n = job
    if kind == "field":
        return sdf.field(_parts, p)
    if kind == "normal":
        return (sdf.normals(_parts, p),)
    n = sdf.normals(_parts, p)
    _, which = sdf.field(_parts, p)
    ao, edge = sdf.occlusion(_parts, p, n), sdf.edges(_parts, p, n)
    color, orm = np.zeros((len(p), 3), np.float32), np.ones((len(p), 3), np.float32)
    for i in np.unique(which):
        m = which == i
        part = _parts[i]
        color[m] = part.paint(p[m], n[m], ao[m], edge[m])
        orm[m, 1], orm[m, 2] = part.rough, part.metal
    orm[:, 0] = ao
    return n, color, orm


class Sculpture:
    def __init__(self, parts, lo, hi):
        global _parts
        self.parts, self.lo, self.hi = parts, np.array(lo, np.float32), np.array(hi, np.float32)
        for part in parts:
            part.find_bounds(lo, hi)
        _parts = parts
        self.pool = ProcessPoolExecutor(WORKERS, mp.get_context("fork"))

    def _map(self, kind, p, chunk=60000):
        jobs = [(kind, p[i:i + chunk], None) for i in range(0, len(p), chunk)]
        return [np.concatenate(r) for r in zip(*self.pool.map(_run, jobs))]

    def surface(self, step):
        """Dense mesh of the whole sculpture."""
        axes = [np.arange(a, b, step, np.float32) for a, b in zip(self.lo, self.hi)]
        shape = [len(a) for a in axes]
        # Find the blocks near the surface first, then fill in only those.
        k = 6
        coarse = [a[::k] for a in axes]
        g = np.stack(np.meshgrid(*coarse, indexing="ij"), -1).reshape(-1, 3)
        d = self._map("field", g)[0].reshape([len(a) for a in coarse])
        full = np.repeat(np.repeat(np.repeat(d, k, 0), k, 1), k, 2)[:shape[0], :shape[1], :shape[2]].copy()
        near = ndimage.minimum_filter(np.abs(full), size=k + 1) < step * k * 2.2
        ix = np.nonzero(near)
        p = np.stack([axes[i][ix[i]] for i in range(3)], 1)
        full[near] = self._map("field", p)[0]
        v, f, _, _ = measure.marching_cubes(full, 0.0, spacing=(step,) * 3)
        return (v + self.lo).astype(np.float32), f

    def glowing(self, which):
        return np.isin(which, [i for i, p in enumerate(self.parts) if p.glow]).all(1)

    def outward_normals(self, verts, faces):
        """The sculpture's normals at the mesh's corners. In thin cloth a corner can sit nearer the far side,
        so any that disagree with the mesh itself are read a little further out."""
        flat = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
        rough = np.zeros_like(verts)
        for i in range(3):
            np.add.at(rough, faces[:, i], flat)
        rough /= np.maximum(sdf.length(rough), 1e-12)[:, None]
        n = self._map("normal", verts)[0]
        for out in (0.004, 0.008, 0.012, 0.018):
            lost = np.nonzero((n * rough).sum(1) < 0.2)[0]
            if len(lost):
                n[lost] = self._map("normal", (verts[lost] + rough[lost] * out).astype(np.float32))[0]
        lost = (n * rough).sum(1) < 0
        n[lost] = rough[lost]
        return n

    def bake(self, verts, faces, uv, size):
        """Textures for a mesh. uv is per face corner. Returns normals, tangents and three images."""
        n = self.outward_normals(verts, faces)
        t = tangents(verts, faces, uv, n)
        tri, bary, rows, cols = rasterize(uv, size)
        corner = faces[tri]
        blend = lambda a: np.einsum("ni,nij->nj", bary, a[corner])
        p = blend(verts).astype(np.float32)
        base = blend(n)
        base /= sdf.length(base)[:, None]
        # Slide each texel onto the true surface, which the light mesh only approximates.
        for _ in range(2):
            d = self._map("field", p)[0]
            p = (p - base * np.clip(d, -0.008, 0.008)[:, None]).astype(np.float32)
        # In thin cloth some land on the inside; walk those out to the side they belong to.
        lost = np.arange(len(p))
        for _ in range(6):
            facing = (self._map("normal", p[lost])[0] * base[lost]).sum(1)
            lost = lost[facing < 0]
            if not len(lost):
                break
            p[lost] += (base[lost] * 0.005).astype(np.float32)
        d = self._map("field", p)[0]
        p = (p - base * np.clip(d, -0.004, 0.008)[:, None]).astype(np.float32)
        fine, color, orm = self._map("bake", p)
        tan = np.einsum("ni,nij->nj", bary, t[tri][..., :3])
        tan -= base * np.einsum("ni,ni->n", tan, base)[:, None]
        tan /= np.maximum(sdf.length(tan), 1e-6)[:, None]
        bit = np.cross(base, tan) * t[tri, 0, 3][:, None]
        local = np.stack([(fine * a).sum(1) for a in (tan, bit, base)], 1)
        local[:, 2] = np.maximum(local[:, 2], 0.15)
        local /= sdf.length(local)[:, None]
        return n, t, [fill(a, rows, cols, size) for a in (color, local * 0.5 + 0.5, orm)]


def tangents(verts, faces, uv, n):
    """Per-corner tangents, averaged between faces that share a vertex and a mirror direction."""
    e1, e2 = verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]]
    d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
    # Texture v runs down in glTF, so the bitangent points along decreasing v.
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det[:, None]
    b = -(e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / det[:, None]
    sign = np.where((np.cross(np.cross(e1, e2), t) * b).sum(1) < 0, -1.0, 1.0)
    keys = np.round(np.concatenate([faces.reshape(-1, 1) * 1.0, uv.reshape(-1, 2) * 4096, np.repeat(sign, 3)[:, None]], 1))
    _, group = np.unique(keys, axis=0, return_inverse=True)
    group = group.ravel()
    total = np.zeros((group.max() + 1, 3))
    np.add.at(total, group, np.repeat(t / np.maximum(sdf.length(t), 1e-9)[:, None], 3, 0))
    out = total[group]
    nn = n[faces.reshape(-1)]
    out -= nn * (out * nn).sum(1)[:, None]
    out /= np.maximum(sdf.length(out), 1e-9)[:, None]
    return np.concatenate([out, np.repeat(sign, 3)[:, None]], 1).reshape(-1, 3, 4)


def rasterize(uv, size):
    """Which triangle covers each texel, and where in it."""
    tri_map = np.full((size, size), -1)
    bary_map = np.zeros((size, size, 3))
    px = uv * size - 0.5
    for i, t in enumerate(px):
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 1, size)
        if x1 <= x0 or y1 <= y0:
            continue
        a, b, c = t
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        x, y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / det
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / det
        inside = (v >= -1e-4) & (w >= -1e-4) & (v + w <= 1 + 1e-4)
        tri_map[y[inside], x[inside]] = i
        bary_map[y[inside], x[inside]] = np.stack([1 - v - w, v, w], -1)[inside]
    rows, cols = np.nonzero(tri_map >= 0)
    return tri_map[rows, cols], bary_map[rows, cols].astype(np.float32), rows, cols


def fill(values, rows, cols, size):
    """Writes texels into an image and spreads them outwards so seams don't show."""
    img = np.zeros((size, size, 3), np.float32)
    img[rows, cols] = values
    empty = np.ones((size, size), bool)
    empty[rows, cols] = False
    near = ndimage.distance_transform_edt(empty, return_distances=False, return_indices=True)
    return Image.fromarray((np.clip(img[near[0], near[1]], 0, 1) * 255 + 0.5).astype(np.uint8))


def pack(kind, img):
    """Pictures as JPEG. Only color needs full size; relief and shine look the same at half."""
    if kind != "color":
        img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    f = io.BytesIO()
    img.save(f, "JPEG", quality=90, subsampling=0)
    return f.getvalue()


def enlarge(verts, above, by, back=False):
    """Swells everything above a height, or undoes it."""
    v = verts.copy()
    y = verts[:, 1] - above
    grown = np.where(y > 0, y / by, y) if back else y
    k = 1 + (by - 1) * np.clip(grown / .06, 0, 1)
    v[:, 1] = above + (grown if back else np.where(y > 0, y * by, y))
    v[:, [0, 2]] = verts[:, [0, 2]] / k[:, None] if back else verts[:, [0, 2]] * k[:, None]
    return v


def simplify(verts, faces, target, face_from=None):
    """Reduces a dense mesh and unwraps it, using Blender. Returns verts, faces and per-corner uv.
    Above the height face_from the model is swollen meanwhile, so the head gets more of the faces and texture."""
    if face_from:
        v, f, uv = simplify(enlarge(verts, face_from, 2.0), faces, target)
        return enlarge(v, face_from, 2.0, True).astype(np.float32), f, uv
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new("m")
    me.from_pydata(verts.tolist(), [], faces.tolist())
    ob = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.ratio = target / len(faces)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    v = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", v)
    f = np.array([p.vertices[:] for p in me.polygons], np.int64)
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 3, 2)
    uv[..., 1] = 1 - uv[..., 1]
    return v.reshape(-1, 3), f, uv


def write(out, name, geometry, images, lit, skin=None, shine=0.0):
    """Adds a baked mesh with its materials to a Glb. Faces marked lit get a glowing material.
    shine is a little light of its own, so that it can be made out in the dark."""
    v, f, uv, n, t = geometry
    corner = f.reshape(-1)
    # One vertex per distinct corner.
    key = np.concatenate([corner[:, None], np.round(uv.reshape(-1, 2) * 1e5), t.reshape(-1, 4)[:, 3:]], 1)
    _, first, inverse = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inverse, c, A = inverse.reshape(-1, 3), corner[first], 34962
    attributes = {
        "POSITION": out.add(v[c], "VEC3", target=A), "NORMAL": out.add(n[c], "VEC3", target=A),
        "TANGENT": out.add(t.reshape(-1, 4)[first], "VEC4", target=A), "TEXCOORD_0": out.add(uv.reshape(-1, 2)[first], "VEC2", target=A)}
    if skin:
        attributes["JOINTS_0"] = out.add(skin[0][c], "VEC4", 5123, A)
        attributes["WEIGHTS_0"] = out.add(skin[1][c], "VEC4", target=A)
    j = out.json
    images_, textures, materials = (j.setdefault(k, []) for k in ("images", "textures", "materials"))
    t0, m0 = len(textures), len(materials)
    images_ += [{"name": name.lower() + "_" + k, "mimeType": "image/jpeg", "bufferView": out.add_blob(pack(k, img))} for k, img in zip(("color", "normal", "surface"), images)]
    textures += [{"source": t0 + i} for i in range(3)]
    materials += [
        {"name": name.lower(), "pbrMetallicRoughness": {"baseColorTexture": {"index": t0}, "metallicRoughnessTexture": {"index": t0 + 2}},
         "normalTexture": {"index": t0 + 1}, "occlusionTexture": {"index": t0 + 2}, "doubleSided": skin is not None},
        {"name": name.lower() + "_glow", "pbrMetallicRoughness": {"baseColorTexture": {"index": t0}, "baseColorFactor": [.3, .3, .3, 1], "metallicFactor": 0}, "emissiveTexture": {"index": t0}, "emissiveFactor": [1, 1, 1]}]
    if shine:
        materials[m0].update({"emissiveTexture": {"index": t0}, "emissiveFactor": [shine] * 3})
    return {"name": name, "primitives": [
        {"attributes": attributes, "material": m0 + m, "indices": out.add(inverse[sel].ravel(), "SCALAR", 5125, 34963)} for m, sel in ((0, ~lit), (1, lit)) if sel.any()]}


def save_static(path, pieces, size=1.0):
    """Sculpts, bakes and saves something that doesn't bend, as one or more pieces that can move separately.
    pieces: (name, parts, low corner, high corner, step, faces, texture size, pivot)
    size: how much larger it is saved than it was sculpted."""
    out = Glb()
    out.json["meshes"] = []
    for name, parts, lo, hi, step, faces, texture, pivot in pieces:
        s = Sculpture(parts, lo, hi)
        v, f, uv = simplify(*s.surface(step), faces)
        n, t, images = s.bake(v, f, uv, texture)
        lit = s.glowing(s._map("field", v[f].mean(1))[1][:, None])
        s.pool.shutdown()
        v = (v - np.array(pivot, np.float32)) * np.float32(size)
        out.json["nodes"].append({"name": name, "mesh": len(out.json["meshes"]), "translation": [float(x) * size for x in pivot]})
        out.json["meshes"].append(write(out, name, (v, f, uv, n, t), images, lit))
        print(name, len(f), "faces")
    # Godot saves each picture as <file>_<picture>.jpg, so don't repeat the file's name.
    for image in out.json["images"]:
        image["name"] = image["name"].removeprefix(os.path.basename(path)[:-4] + "_")
    out.json["scenes"] = [{"nodes": list(range(len(pieces)))}]
    out.save(path)
