shader_type canvas_item;
render_mode unshaded;

// Regrade the sliced frame, retaining its alpha and authored pixel silhouette.
uniform vec4 dark_metal : source_color = vec4(0.494,0.357,0.220,1.0);
uniform vec4 light_metal : source_color = vec4(0.722,0.541,0.329,1.0);
uniform vec4 rift_color : source_color = vec4(0.345,0.498,1.0,1.0);
uniform float night_factor : hint_range(0.0,1.0) = 0.0;
uniform float glow_pulse : hint_range(0.0,2.0) = 1.0;
uniform float shine_interval : hint_range(2.0,20.0) = 10.0;

void fragment() {
	vec4 source = texture(TEXTURE,UV);
	float luminance = dot(source.rgb,vec3(0.299,0.587,0.114));
	vec3 metal = mix(dark_metal.rgb*0.40,light_metal.rgb,step(0.28,luminance)*0.45+step(0.55,luminance)*0.55);
	// Preserve authored clusters and blue gems in the higher-detail atlas.
	metal = mix(source.rgb,metal,0.16);
	float clock = floor(TIME*12.0)/12.0;
	vec2 pixel_uv = floor(UV/TEXTURE_PIXEL_SIZE)*TEXTURE_PIXEL_SIZE;
	float sweep = 1.0-step(0.06,abs(pixel_uv.x+pixel_uv.y-mod(clock,shine_interval)*2.5));
	metal += rift_color.rgb * (sweep*0.12 + night_factor*glow_pulse*0.06)*step(0.45,luminance);
	COLOR = vec4(metal,source.a);
}
