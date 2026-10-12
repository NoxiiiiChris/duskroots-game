extends RefCounted
## The world start of the review captures: waits until the opened world is
## ready, at most WAIT_MSEC (a machine loaded by other sessions' renders
## starts slowly; the start itself has no deadline). It also takes the real
## mouse pointer out of the picture: wherever it happens to lie on the desk,
## the rift tool does not aim with it, so neither its reach ring nor its cell
## outline lands in a capture by chance. A capture that steers the pointer
## itself sets the aim to `RiftToolAim.Pointer.HELD` when it does.

const WAIT_MSEC := 180000

## Waits until `app`'s opened world is ready; false when it fell back or did
## not get ready in time.
static func wait_ready(tree: SceneTree, app: Node) -> bool:
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC:
		await tree.process_frame
	park_pointer(app)
	return app.world_ready and app.world_root.status!="FAILED_FALLBACK"

## The rift tool ignores the mouse pointer (the app's tool exists from its
## start; a bare stage without one has nothing to park).
static func park_pointer(app: Node) -> void:
	var tool: RiftTool = app.get("tool")
	if tool!=null: tool.aimer.pointer = RiftToolAim.Pointer.PARKED
