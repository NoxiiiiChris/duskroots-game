extends RefCounted
## The world start of the water review captures (A4.8, 2026-10-03): a
## machine loaded by other sessions' renders misses the world's 10 s start
## deadline (GeneratedWorld.START_DEADLINE_USEC) and falls back to the flat
## bootstrap surface, so a capture holds the deadline off while it waits, at
## most WAIT_MSEC (as capture_promo_clip.gd does). The game keeps its
## deadline.

const WAIT_MSEC := 180000

## Waits until `app`'s opened world is ready; false when it fell back or did
## not get ready in time.
static func wait_ready(tree: SceneTree, app: Node) -> bool:
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC:
		app.world_root.started_usec = Time.get_ticks_usec()
		await tree.process_frame
	return app.world_ready and app.world_root.status!="FAILED_FALLBACK"
