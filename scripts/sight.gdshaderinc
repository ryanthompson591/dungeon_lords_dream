// Whether to leave out a pixel because it is between the camera and the hero. A dotted pattern stays.
bool hides_hero(vec3 at, vec3 hero, vec3 camera, vec2 pixel) {
	vec3 sight = hero - camera;
	float along = dot(at - camera, sight) / dot(sight, sight);
	float off = distance(at, camera + sight * along);
	float seen = max(smoothstep(1.2, 3.2, off), smoothstep(0.94, 1.0, along));
	float dots = fract(52.98 * fract(dot(floor(pixel), vec2(0.0671, 0.00584))));
	return seen < 0.25 + 0.75 * dots && seen < 1.0 && dots > 0.18;
}
