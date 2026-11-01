// Duskroot creature frame reader (performance package 6s, 2026-10-16): the one way every shader of a
// creature (body, halo, shadow twin) reads the frame it shows. The frame is drawn on its whole canvas
// (UV 0..1 over frame_canvas texels) whether it is a texture of its own or a cell of a sheet page
// (SheetFrame); the texel is found by integer arithmetic on the canvas and fetched from the page at
// frame_page_origin, inside the cell only. With that, a sheet's picture is its single frames' pixel for
// pixel (measured in a window, tests/capture_sheet_compare.gd), and a frame of its own reads as through
// the nearest sampler. SpriteAnimationSystem.read_frame sets these uniforms.
//
// A coded page (tools/blender_pixel/coded_sheets.py, the Firnhauer, user 2026-10-31) holds one byte a texel: the
// frame's colour is the code's entry in the page's palette, and a code from CODED_LIT_FIRST up is a pixel lit from
// inside on a lit page, which also names its flicker group (dr_frame_lit_gain). Every other frame reads as it always did.
//
// Usage: #include it, then read with dr_frame_read(frame_texture, uv). There is no other way to read a
// frame (the sampler branch went once the spells read through it, creature-architecture.md 13.10):
// with frame_reader off, a material no frame was handed yet (a resting pooled sprite, a warm-up draw),
// the frame is empty, so nothing is drawn (fails closed).

#ifdef DR_FLOCK
// A fish flock's instance (FishFlock, dr_fish_flock.gdshaderinc): always read, its page origin and its
// cell set per instance in vertex() from the flock's data texture.
const bool frame_reader = true;
uniform vec2 frame_canvas = vec2(96.0);
varying flat ivec2 frame_page_origin;
varying flat ivec4 frame_cell;
const bool frame_coded = false;
const bool frame_lit = false;
#else
// On once read_frame handed a frame; FrameReader.reads tells a reader shader by it.
uniform bool frame_reader = false;
uniform vec2 frame_canvas = vec2(96.0);
// The page texel of the canvas's texel (0, 0); zero for a frame of its own.
uniform ivec2 frame_page_origin = ivec2(0);
// The cell on the canvas (x, y, w, h); outside it a frame is transparent.
uniform ivec4 frame_cell = ivec4(0, 0, 96, 96);
// A coded page: its palette (256 x 1), whether its upper codes are lit pixels (an effects page uses them as colours)
// and each flicker group's gain this moment (FirnhauerFigure).
uniform bool frame_coded = false;
uniform bool frame_lit = false;
uniform sampler2D frame_palette : filter_nearest, hint_default_transparent;
uniform float frame_group_gain[16];
const int CODED_LIT_FIRST = 128;
const int CODED_GROUP_STEP = 8;
#endif

vec4 dr_frame_texel(sampler2D tex, vec2 uv) {
	ivec2 at = ivec2(floor(uv * frame_canvas));
	if (any(lessThan(at, frame_cell.xy)) || any(greaterThanEqual(at, frame_cell.xy + frame_cell.zw))) {
		return vec4(0.0);
	}
	vec4 texel = texelFetch(tex, at + frame_page_origin, 0);
#ifndef DR_FLOCK
	if (frame_coded) return texelFetch(frame_palette, ivec2(int(texel.r * 255.0 + 0.5), 0), 0);
#endif
	return texel;
}

vec4 dr_frame_read(sampler2D tex, vec2 uv) {
	return frame_reader ? dr_frame_texel(tex, uv) : vec4(0.0);
}

// The gain of a pixel lit from inside at `uv`: its flicker group's this moment; 0 on any other pixel and on every
// frame that is no coded page.
float dr_frame_lit_gain(sampler2D tex, vec2 uv) {
#ifndef DR_FLOCK
	if (!frame_reader || !frame_lit) return 0.0;
	ivec2 at = ivec2(floor(uv * frame_canvas));
	if (any(lessThan(at, frame_cell.xy)) || any(greaterThanEqual(at, frame_cell.xy + frame_cell.zw))) return 0.0;
	int code = int(texelFetch(tex, at + frame_page_origin, 0).r * 255.0 + 0.5);
	if (code >= CODED_LIT_FIRST) return frame_group_gain[(code - CODED_LIT_FIRST) / CODED_GROUP_STEP];
#endif
	return 0.0;
}

// Opaque texels below `uv` in the same canvas column, up to `max_rows` (the foot of an effect part,
// dr_sprite_depth_grounded), read through the reader row by row down the canvas, a texel outside the
// cell transparent as the gap below a strip's cell was (creature-architecture.md 13.2, package 7b;
// the sampler's scan it replaced went with 13.10). None without a frame handed.
float dr_frame_column_rows(sampler2D tex, vec2 uv, int max_rows) {
	if (!frame_reader) return 0.0;
	ivec2 at = ivec2(floor(uv * frame_canvas));
	float rows = 0.0;
	for (int i = 1; i <= max_rows; i++) {
		ivec2 below = at + ivec2(0, i);
		if (any(lessThan(below, frame_cell.xy)) || any(greaterThanEqual(below, frame_cell.xy + frame_cell.zw))) break;
#ifndef DR_FLOCK
		if (frame_coded) {
			if (texelFetch(tex, below + frame_page_origin, 0).r < 0.5 / 255.0) break;
			rows += 1.0;
			continue;
		}
#endif
		if (texelFetch(tex, below + frame_page_origin, 0).a < 0.5) break;
		rows += 1.0;
	}
	return rows;
}
