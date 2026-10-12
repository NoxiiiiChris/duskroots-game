shader_type canvas_item;
render_mode unshaded;
// The player's portrait in the HUD medallion (user 2026-10-11): the face of
// the figure's current frame (head and shoulders, `grid` texels across), cut to a disc on a dark
// ground. The rift lines take the player's glow as in the world.

uniform vec4 glow_colour : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform vec4 body_colour : source_color = vec4(0.06, 0.06, 0.08, 1.0);
uniform vec4 ground_colour : source_color = vec4(0.059, 0.078, 0.129, 1.0);
uniform float night_factor : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float glow_pulse : hint_range(0.0, 2.0, 0.001) = 1.0;
uniform float core_tint : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float body_tint : hint_range(0.0, 1.0, 0.01) = 0.0;
// The shown part of the frame, in its UV: corner and size.
uniform vec4 portrait_crop = vec4(0.0, 0.0, 1.0, 1.0);

// Texels of the frame shown across the disc.
uniform float grid = 72.0;

void fragment() {
	vec2 cell = (floor(UV * grid) + 0.5) / grid;
	vec2 from_centre = cell - 0.5;
	if (dot(from_centre, from_centre) > 0.25) {
		discard;
	}
	vec4 base = texture(TEXTURE, portrait_crop.xy + cell * portrait_crop.zw);
	float darkest = min(base.r, min(base.g, base.b));
	float brightest = max(base.r, max(base.g, base.b));
	float rift = smoothstep(0.70, 0.96, darkest) * (1.0 - smoothstep(0.10, 0.24, brightest - darkest));
	vec3 body = mix(base.rgb, body_colour.rgb, body_tint * night_factor);
	vec3 accent = glow_colour.rgb * (0.78 + 0.22 * glow_pulse);
	vec3 figure = mix(body, accent, rift * core_tint * max(night_factor, 0.18));
	COLOR = vec4(mix(ground_colour.rgb, figure, base.a), 1.0);
}
