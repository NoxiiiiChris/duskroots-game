shader_type canvas_item;
render_mode unshaded;

uniform vec4 glow_colour : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform vec4 body_colour : source_color = vec4(0.06, 0.06, 0.08, 1.0);
uniform float night_factor : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float glow_pulse : hint_range(0.0, 2.0, 0.001) = 1.0;
uniform float core_tint : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float body_tint : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float crop_top : hint_range(0.0, 1.0, 0.01) = 0.06;
uniform float crop_bottom : hint_range(0.0, 1.0, 0.01) = 0.63;
uniform vec2 cutout_center = vec2(0.5, 0.39);
uniform vec2 cutout_radius = vec2(0.43, 0.32);
// Source crop in normalized sprite coordinates; display Control remains an
// integer 52x52 rectangle. No fractional node scale or rotating portrait.
uniform vec4 portrait_crop = vec4(0.0,0.0,1.0,1.0);

void fragment() {
	vec2 pixel_uv = (floor(UV*64.0)+0.5)/64.0;
	vec2 source_uv = portrait_crop.xy + pixel_uv * portrait_crop.zw;
	vec4 base = texture(TEXTURE, source_uv);
	// CanvasItem has no hardware stencil read/write path in Godot 4.5.
	// This alpha-cutout is the HUD equivalent: it is evaluated before color
	// grading and keeps the upper-body portrait behind the ring window.
	if (source_uv.y < crop_top || source_uv.y > crop_bottom) {
		discard;
	}
	vec2 cutout = (source_uv-cutout_center)/cutout_radius;
	if (dot(cutout,cutout)>1.0) {
		discard;
	}
	float darkest = min(base.r, min(base.g, base.b));
	float brightest = max(base.r, max(base.g, base.b));
	float chroma = brightest - darkest;
	float rift = smoothstep(0.70, 0.96, darkest) * (1.0 - smoothstep(0.10, 0.24, chroma));
	float tint_gate = max(night_factor, 0.18);
	vec3 body = mix(base.rgb, body_colour.rgb, body_tint * night_factor);
	vec3 accent = glow_colour.rgb * (0.78 + 0.22 * glow_pulse);
	vec3 result = mix(body, accent, rift * core_tint * tint_gate);
	float shimmer = 0.5 + 0.5 * sin((pixel_uv.x * 14.0) + (pixel_uv.y * 8.0) - floor(TIME*12.0)/12.0 * 1.5);
	result += glow_colour.rgb * shimmer * rift * 0.045 * (0.4 + glow_pulse * 0.6);
	// Inner shadow affects occupied pixels only; the portrait window stays clear.
	result *= 1.0 - smoothstep(0.55,1.0,length(pixel_uv*2.0-1.0))*0.15;
	COLOR = vec4(result, base.a);
}
