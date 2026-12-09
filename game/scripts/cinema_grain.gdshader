shader_type canvas_item;
render_mode blend_add;

// Subtle animated film grain (v1.2.0 cinema presentation).
// blend_add: the output is ADDED to the frame below, so the grain
// brightens and darkens a few percent either way — no screen read,
// no extra pass, one hash per pixel. Cheap enough for a Galaxy A17.
// No depth of field here: it is not available in the GL Compatibility
// renderer, and faking it would cost the frame rate it is meant to save.

uniform float strength : hint_range(0.0, 0.2) = 0.05;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// TIME is engine time, so the grain shimmers even while paused.
	float n = hash12(UV * vec2(1280.0, 720.0) + vec2(fract(TIME * 7.0) * 91.7, fract(TIME * 13.0) * 57.3));
	COLOR = vec4(vec3((n - 0.5) * strength), 1.0);
}
