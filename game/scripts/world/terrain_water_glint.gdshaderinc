// Water glints shared by the lakes (terrain_water.gdshader) and the streams
// (terrain_stream.gdshader) (user 2026-09-30: lakes in the streams' style):
// screen-horizontal dashes (isometric screen rows run along world pixel
// diagonals) on every GLINT_ROWS-th diagonal row, GLINT_LENGTH texels of
// every GLINT_PERIOD, on GLINT_SHARE of the periods. `px` is the world texel,
// `shift` how far (texels) the pattern has moved: downstream in a stream,
// with a slow drift on a lake. Include after terrain_texel.gdshaderinc.

const float GLINT_ROWS = 4.0;
const float GLINT_PERIOD = 12.0;
const float GLINT_LENGTH = 4.0;
const float GLINT_SHARE = 0.14;

bool water_glint(vec2 px, vec2 shift) {
	vec2 moved = px - floor(shift + 0.5);
	float row = moved.x + moved.y - mod(moved.x + moved.y, 2.0);
	if (mod(row, GLINT_ROWS) != 0.0) return false;
	float x = moved.x - moved.y + mod(moved.x + moved.y, 2.0);
	return terrain_hash(vec2(floor(x / GLINT_PERIOD), row)) < GLINT_SHARE && mod(x, GLINT_PERIOD) < GLINT_LENGTH;
}
