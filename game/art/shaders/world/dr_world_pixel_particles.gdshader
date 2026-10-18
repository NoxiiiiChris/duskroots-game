shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
// The PixelParticles pool (one MultiMesh of camera-facing texel quads, the
// look of an unshaded vertex-colour StandardMaterial3D) with the views
// (A4.8, user 2026-10-16): each particle goes with the ground it rose from,
// as one piece (piece_discards of cutaway.gdshaderinc): its foot lies under
// it at the height it was emitted from, INSTANCE_CUSTOM.r, so a mote that
// flies above the cave's cut height stays while its ground stays.
#include "res://art/shaders/world/cutaway.gdshaderinc"

varying vec3 foot;

void vertex() {
	// The instance's transform is in MODEL_MATRIX here (a MultiMesh).
	foot = vec3(MODEL_MATRIX[3].x, INSTANCE_CUSTOM.r, MODEL_MATRIX[3].z);
}

void fragment() {
	if (piece_discards(foot, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
	ALBEDO = COLOR.rgb;
}
