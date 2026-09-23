shader_type spatial;
render_mode cull_disabled;
void fragment() {
 float ripple = sin(UV.y * 160.0 + TIME * 1.5 + sin(UV.x * 22.0 + TIME));
 float glint = smoothstep(0.94, 1.0, ripple) * 0.16;
 ALBEDO = vec3(0.23, 0.52, 0.53) + glint;
 ROUGHNESS = 0.42;
}
