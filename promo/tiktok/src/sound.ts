/** One sound of a clip's mix: a file under public/, when it starts (s) and how loud. */
export type Cue = { src: string; at: number; volume: number };

/** A take of a game sound (game/assets/runtime/audio, linked as public/game_audio). */
export const game = (id: string, take = 1) => `game_audio/sfx/${id}/${id}_${String(take).padStart(2, "0")}.ogg`;
/** A take of the trailer effects generated for the promo clips (public/sfx/clip05). */
export const trailer = (id: string, take = 1) => `sfx/clip05/${id}/${id}_${String(take).padStart(2, "0")}.mp3`;
