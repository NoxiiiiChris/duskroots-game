shader_type canvas_item;
render_mode unshaded;

// The screen texture is sampled at native viewport pixels so authored 2D
// sprites remain crisp while the grade adds the analogue/cinematic character.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float sharpness : hint_range(0.0, 1.0, 0.01) = 0.20;
uniform float grain_amount : hint_range(0.0, 0.20, 0.001) = 0.035;
uniform float contrast : hint_range(0.80, 1.30, 0.01) = 1.04;
uniform float saturation : hint_range(0.80, 1.30, 0.01) = 1.05;
uniform float warmth : hint_range(0.0, 1.0, 0.01) = 0.06;
uniform float vignette_strength : hint_range(0.0, 0.30, 0.01) = 0.08;
uniform float ambience_darkness : hint_range(0.0, 0.60, 0.01) = 0.30;
uniform float light_anchor_lift : hint_range(0.0, 0.40, 0.01) = 0.12;

float hash12(vec2 value) {
	value = fract(value * vec2(123.34, 456.21));
	value += dot(value, value + 45.32);
	return fract(value.x * value.y);
}

vec3 colour_grade(vec3 colour) {
	colour = clamp((colour - 0.5) * contrast + 0.5, 0.0, 1.0);
	float luminance = dot(colour, vec3(0.2126, 0.7152, 0.0722));
	colour = mix(vec3(luminance), colour, saturation);

	// Warm highlights and slightly cooler shadows keep the old-film reference
	// while retaining the clean colour separation of the modern presentation.
	float highlight = smoothstep(0.28, 0.90, luminance);
	vec3 warm_shift = vec3(0.035, 0.012, -0.025) * highlight;
	vec3 cool_shift = vec3(-0.010, 0.005, 0.018) * (1.0 - highlight);
	return clamp(colour + (warm_shift + cool_shift) * warmth, 0.0, 1.0);
}

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE;
	vec3 centre = texture(screen_texture, SCREEN_UV).rgb;
	vec3 north = texture(screen_texture, SCREEN_UV + vec2(0.0, -texel.y)).rgb;
	vec3 south = texture(screen_texture, SCREEN_UV + vec2(0.0, texel.y)).rgb;
	vec3 east = texture(screen_texture, SCREEN_UV + vec2(texel.x, 0.0)).rgb;
	vec3 west = texture(screen_texture, SCREEN_UV + vec2(-texel.x, 0.0)).rgb;
	vec3 neighbourhood = (north + south + east + west) * 0.25;
	vec3 colour = centre + (centre - neighbourhood) * sharpness;
	colour = colour_grade(colour);
	float luminance = dot(colour, vec3(0.2126, 0.7152, 0.0722));
	float light_anchor = smoothstep(0.55, 0.90, luminance);
	colour *= 1.0 - ambience_darkness * (1.0 - light_anchor);
	colour += vec3(1.0, 0.56, 0.20) * light_anchor * light_anchor_lift;

	// Stable spatial noise with a restrained 24 fps phase avoids a distracting
	// static overlay while preserving the fine-grain analogue impression.
	vec2 grain_cell = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	float grain_phase = floor(TIME * 24.0);
	float grain = hash12(grain_cell + vec2(grain_phase, grain_phase * 1.37)) - 0.5;
	colour = clamp(colour + grain * grain_amount, 0.0, 1.0);

	vec2 centred_uv = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.34, 0.82, length(centred_uv));
	colour *= 1.0 - edge * vignette_strength;
	COLOR = vec4(colour, 1.0);
}
