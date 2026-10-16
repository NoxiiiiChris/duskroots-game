// Duskroot creature frame reader (performance package 6s, 2026-10-16): the one way every shader of a
// creature (body, halo, shadow twin) reads the frame it shows. The frame is drawn on its whole canvas
// (UV 0..1 over frame_canvas texels) whether it is a texture of its own or a cell of a sheet page
// (SheetFrame); the texel is found by integer arithmetic on the canvas and fetched from the page at
// frame_page_origin, inside the cell only. With that, a sheet's picture is its single frames' pixel for
// pixel (measured in a window, tests/capture_sheet_compare.gd), and a frame of its own reads as through
// the nearest sampler. SpriteAnimationSystem.read_frame sets these uniforms.
//
// Usage: #include it, then read with dr_frame_read(frame_texture, uv). Off (frame_reader false, a kind not
// moved to the reader) it is the sampler as before.

uniform bool frame_reader = false;
uniform vec2 frame_canvas = vec2(96.0);
// The page texel of the canvas's texel (0, 0); zero for a frame of its own.
uniform ivec2 frame_page_origin = ivec2(0);
// The cell on the canvas (x, y, w, h); outside it a frame is transparent.
uniform ivec4 frame_cell = ivec4(0, 0, 96, 96);

vec4 dr_frame_texel(sampler2D tex, vec2 uv) {
	ivec2 at = ivec2(floor(uv * frame_canvas));
	if (any(lessThan(at, frame_cell.xy)) || any(greaterThanEqual(at, frame_cell.xy + frame_cell.zw))) {
		return vec4(0.0);
	}
	return texelFetch(tex, at + frame_page_origin, 0);
}

vec4 dr_frame_read(sampler2D tex, vec2 uv) {
	return frame_reader ? dr_frame_texel(tex, uv) : texture(tex, uv);
}
