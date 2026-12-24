"""Small glTF binary reader/writer: just enough to reuse a rig and its animations with a new mesh."""
import json
import struct

import numpy as np

COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
TYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}


class Glb:
    def __init__(self, path=None):
        self.json = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": []}
        self.source = b""
        if path:
            data = open(path, "rb").read()
            length = struct.unpack("<I", data[12:16])[0]
            self.json = json.loads(data[20:20 + length])
            self.source = data[28 + length:]
        self.chunks, self.views, self.accessors = [], [], []
        self.size = 0

    def read(self, index):
        a = self.json["accessors"][index]
        v = self.json["bufferViews"][a["bufferView"]]
        n = COMPONENTS[a["type"]]
        return np.frombuffer(self.source, TYPES[a["componentType"]], a["count"] * n,
                             v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    def add_blob(self, blob, target=None):
        view = {"buffer": 0, "byteOffset": self.size, "byteLength": len(blob)}
        if target:
            view["target"] = target
        self.views.append(view)
        blob += b"\0" * (-len(blob) % 4)
        self.chunks.append(blob)
        self.size += len(blob)
        return len(self.views) - 1

    def add(self, array, kind, component=5126, target=None, normalized=False):
        array = np.ascontiguousarray(array, TYPES[component]).reshape(-1, COMPONENTS[kind])
        a = {"bufferView": self.add_blob(array.tobytes(), target), "componentType": component,
             "count": len(array), "type": kind, "min": array.min(0).tolist(), "max": array.max(0).tolist()}
        if normalized:
            a["normalized"] = True
        self.accessors.append(a)
        return len(self.accessors) - 1

    def save(self, path):
        self.json["accessors"], self.json["bufferViews"] = self.accessors, self.views
        self.json["buffers"] = [{"byteLength": self.size}]
        text = json.dumps(self.json, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        body = b"".join(self.chunks)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(body)))
            f.write(struct.pack("<I4s", len(text), b"JSON") + text)
            f.write(struct.pack("<I4s", len(body), b"BIN\0") + body)


def matrix(node):
    """Local transform of a node as a 4x4 matrix."""
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    s = node.get("scale", [1, 1, 1])
    m = np.eye(4)
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * s
    m[:3, 3] = node.get("translation", [0, 0, 0])
    return m


def global_matrices(nodes):
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    def world(i):
        m = matrix(nodes[i])
        return world(parent[i]) @ m if i in parent else m
    return [world(i) for i in range(len(nodes))]
