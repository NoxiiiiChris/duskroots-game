shader_type canvas_item;
render_mode unshaded;
// The Rissgeflecht's root layer (plan progression.md §6.2; the approved
// animation sample tools/ui_concepts/riftweave/bed_sample.py). The texture is
// the drawn roots; `mask` marks per texel its segment (R), the progress along
// it (G) and its kind (B: VEIN, the wood beside it that glows, a side
// rootlet's part that sways). A texel of a grown vein is lit as far as its
// segment's fill; a pulse runs along grown veins; the side rootlets sway by a
// texel. Everything moves only with `beat`, the world's 100 ms step, set by
// the screen: nothing here reads TIME. A segment may have its own pulse gap
// (`gaps`, the detail panel's short rootlets); 0 takes `pulse_gap`. The
// mask is read only where its alpha is set: the import fills transparent
// texels with their neighbours' colour. The detail panel draws its veins with
// this shader too, the mask its own texture (nothing outside the mask).

const int SEGMENTS = 96;
const int LOOP = 40;
const int SWAY_GROUP = 48;      // texels of columns that sway together
const int SWAY_DELAY = 7;       // beats between two neighbouring groups
// The sway's loop: still, a texel right, still, a texel left (beats it ends at).
const int SWAY_STILL = 12;
const int SWAY_RIGHT = 20;
const int SWAY_BACK = 32;
const int VEIN = 255;
const int WOOD = 128;
const int ROOTLET = 64;
// A texel is lit while its progress is not beyond the fill (the sample's rule).
const float EDGE = 0.0001;

uniform sampler2D mask : filter_nearest;
uniform float fill[SEGMENTS];
uniform float start[SEGMENTS];
uniform float span[SEGMENTS];
uniform float gaps[SEGMENTS];
uniform vec4 vein_colour : source_color = vec4(0.91, 1.0, 0.82, 1.0);
uniform vec4 glow_colour : source_color = vec4(0.47, 0.77, 0.38, 1.0);
uniform vec4 pulse_colour : source_color = vec4(0.96, 0.98, 0.89, 1.0);
uniform float glow_share = 0.6;
uniform int beat = 0;
uniform float pulse_gap = 46.0;
uniform float pulse_length = 3.0;
uniform float pulse_speed = 2.0;
// Texels behind a growing root's tip that show the tip's light.
uniform float tip_length = 3.0;

int kind_of(vec4 marks) {
	return marks.a > 0.5 ? int(marks.b * 255.0 + 0.5) : 0;
}

bool swaying(ivec2 at, ivec2 size) {
	return kind_of(texelFetch(mask, clamp(at, ivec2(0), size - 1), 0)) == ROOTLET;
}

int sway_shift(int column) {
	int phase = (column / SWAY_GROUP * SWAY_DELAY + beat) % LOOP;
	if (phase < SWAY_STILL) return 0;
	if (phase < SWAY_RIGHT) return 1;
	if (phase < SWAY_BACK) return 0;
	return -1;
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	ivec2 at = ivec2(floor(UV * vec2(size)));
	int shift = sway_shift(at.x);
	if (shift != 0 && (swaying(at, size) || swaying(at + ivec2(1, 0), size) || swaying(at - ivec2(1, 0), size))) {
		at.x = clamp(at.x - shift, 0, size.x - 1);
	}
	vec4 art = texelFetch(TEXTURE, at, 0);
	vec4 marks = texelFetch(mask, at, 0);
	int segment = int(marks.r * 255.0 + 0.5);
	int kind = kind_of(marks);
	if (kind != 0 && segment > 0 && segment < SEGMENTS) {
		float grown = fill[segment];
		float progress = marks.g;
		if (grown > 0.0 && progress <= grown + EDGE) {
			if (kind == VEIN) {
				art.rgb = vein_colour.rgb;
				float along = start[segment] + progress * span[segment];
				bool tip = grown < 1.0 && (grown - progress) * span[segment] < tip_length;
				float gap = gaps[segment] > 0.0 ? gaps[segment] : pulse_gap;
				if (tip || mod(along - float(beat) * pulse_speed, gap) < pulse_length) {
					art.rgb = pulse_colour.rgb;
				}
			} else if (kind == WOOD) {
				art.rgb = mix(art.rgb, glow_colour.rgb, glow_share);
			}
		}
	}
	COLOR = art;
}
