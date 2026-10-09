extends RefCounted
## The world start of the review captures: waits until the opened world is
## ready, at most WAIT_MSEC (a machine loaded by other sessions' renders
## starts slowly; the start itself has no deadline).

const WAIT_MSEC := 180000

## Waits until `app`'s opened world is ready; false when it fell back or did
## not get ready in time.
static func wait_ready(tree: SceneTree, app: Node) -> bool:
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC:
		await tree.process_frame
	return app.world_ready and app.world_root.status!="FAILED_FALLBACK"
