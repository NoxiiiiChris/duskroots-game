shader_type spatial;
render_mode unshaded, cull_disabled, specular_disabled, blend_mix, depth_draw_never;
// A bolt's aura just behind its core (dr_fx_spell_sprite.gdshaderinc, SPELL_AURA): half transparent at
// its sprite's modulate alpha (the library's aura_alpha), blended and never cut; it tests the depth
// and writes none.
#define SPELL_AURA
#include "res://art/shaders/fx/dr_fx_spell_sprite.gdshaderinc"
