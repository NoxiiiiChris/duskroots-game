class_name RiftToolSeen
extends RefCounted
## What the rift tool's ghost or verdict reads of the tool, as last seen
## (RiftToolPreview; package 8 H6, compared field by field each frame so
## nothing is built to find nothing changed): the aimed face (the held right
## click's, else the aim's), whether it breaks and builds, the target cell,
## the band's entry, material and turn, the drawn row, the side the figure
## stands on (a shape rises away from it) and the worlds' revisions
## (structures, terrain).

const UNSEEN_REVISIONS := Vector2i(-1,-1)

var face: FaceAnchor = null
var breaking := false
var building := false
var aimed := false
var column := Vector2i.ZERO
var level := 0
var entry := ""
var material := ""
var build := ""
var rot := 0
var using := false
var path := 0
var away := -1
var revisions := UNSEEN_REVISIONS

## True when the tool differs from what was seen last (or nothing was);
## what it shows now is seen.
func changed(tool: RiftTool) -> bool:
	var now_face := tool.breaking if tool.breaking!=null else tool.anchor
	var now_aimed := tool.target_column is Vector2i
	var now_column: Vector2i = tool.target_column if now_aimed else Vector2i.ZERO
	var now_away := FaceAnchor.away(tool.app.player.global_position,now_column) if now_aimed and tool.app!=null and tool.app.player!=null else -1
	var now_revisions := Vector2i(tool.world.builds.revision() if tool.world!=null and tool.world.builds!=null else 0,
		tool.world.authority.revision() if tool.world!=null and tool.world.authority!=null else 0)
	if revisions==now_revisions and FaceAnchor.alike(face,now_face) and breaking==(tool.breaking!=null) and building==tool.building() and aimed==now_aimed \
		and column==now_column and level==tool.target_level and entry==tool.entry and material==tool.material and build==tool.build and rot==tool.build_rot \
		and using==tool.using and path==tool.path.size() and away==now_away: return false
	face = now_face
	breaking = tool.breaking!=null
	building = tool.building()
	aimed = now_aimed
	column = now_column
	level = tool.target_level
	entry = tool.entry
	material = tool.material
	build = tool.build
	rot = tool.build_rot
	using = tool.using
	path = tool.path.size()
	away = now_away
	revisions = now_revisions
	return true

## The next `changed` says true.
func forget() -> void:
	revisions = UNSEEN_REVISIONS
