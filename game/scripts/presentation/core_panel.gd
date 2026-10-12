class_name CorePanel
extends ArtefactPanel
## Rift-core panel (A4, alpha-plan §7.1): the slate stele unfolds beside the
## core. Its socket crystal pulses, one groove ring glows per plot stage,
## below them the plot size and the number of homes on the plot. The recess
## lists the other players with their trust (the owner clicks to switch it).
## Two sockets: upgrade (hover shows the level and material the next stage
## needs) and dissolve the core (a second click confirms; everything paid
## returns). Non-owners only see it.

const TABLET := "core_tablet"
const SOCKET := Vector2(48,30)
const RINGS := Vector2(49,70)
const RING_RADII := [10.5,19.5,29.0]
const LIST := Rect2(18,105,62,40)
const ROW := 13.0
## The needs of the next stage: a row per material with its 48 px disc.
const NEED_ROW := 26.0
const NEED_WIDTH := 70.0
const NEED_DISC_X := 18.0
const NEED_TEXT_X := 34.0
const UPGRADE := Vector2(28,164)
const DISSOLVE := Vector2(68,163)
const BUTTON := 8.0
const CONFIRM_SECONDS := 2.5

var core_id := ""
var _confirm := 0.0
var _rooms := 0
## Best comfort step of the plot's rooms (A4.5; an icon, not a number list).
var _comfort := -1

func open(id: String) -> void:
	core_id = id
	var core := _core()
	if core.is_empty(): return
	var column: Vector2i = core.column
	open_at(Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,int(core.level)*TerrainEdits.STEP_METRES+1.2,(column.y+0.5)*TerrainEdits.COLUMN_METRES))

func _opened() -> void:
	_confirm = 0.0
	var core := _core()
	var rooms := HousingRooms.rooms_in(app.world_root.builds,core) if not core.is_empty() else []
	_rooms = rooms.size()
	_comfort = -1
	for room: Dictionary in rooms: _comfort = maxi(_comfort,BaseController.comfort_of(app.world_root.builds,room))

func _core() -> Dictionary:
	if app==null or app.world_root==null or not app.world_root is GeneratedWorld: return {}
	var value: Dictionary = app.world_root.structures.piece(core_id)
	return value if not value.is_empty() and value.kind=="core" else {}

func _still_valid() -> bool:
	return not _core().is_empty()

func _panel_size() -> Vector2:
	return art_size(TABLET)

func _process(delta: float) -> void:
	_confirm = maxf(0.0,_confirm-delta)
	super._process(delta)

func _draw_panel(_at: Vector2) -> void:
	var core := _core()
	if core.is_empty(): return
	var owner: bool = core.owner==app.session.actor_id
	var stage := int(core.data.stage)
	draw_art(TABLET,Vector2.ZERO)
	# Socket crystal: a stepped pulse of light over the gem.
	draw_circle(SOCKET,6.0,Color(TEAL,0.12+0.28*pulse()))
	for index in range(stage):
		draw_arc(RINGS,float(RING_RADII[index]),0.0,TAU,48,Color(TEAL,0.65+0.35*pulse()),2.0)
	# Plot size and homes, icons first.
	var half := int(StructureAuthority.STAGE_HALF[stage-1])
	icon("plot",Vector2(24,104-8),12.0)
	text(Vector2(31,100),"%d m" % (half),HORIZONTAL_ALIGNMENT_LEFT,0,7.5,ACCENT,true)
	icon("home",Vector2(62,104-8),12.0)
	text(Vector2(69,100),str(counted("rooms",_rooms)),HORIZONTAL_ALIGNMENT_LEFT,0,7.5,ACCENT,true)
	if _comfort>=0: icon("comfort_%d" % _comfort,Vector2(88,104-8),12.0)
	# Trust of the other players (recess).
	var others: Array[String] = []
	for actor: String in app.session.world.state.players:
		if actor!=str(core.owner): others.append(actor)
	if others.is_empty():
		draw_line(LIST.get_center()-Vector2(6,0),LIST.get_center()+Vector2(6,0),DIM,1.0)
	for index in range(mini(others.size(),3)):
		var actor := others[index]
		var trusted: bool = app.world_root.builds.trusted(actor,core)
		var row := Rect2(LIST.position+Vector2(0,index*ROW),Vector2(LIST.size.x,ROW))
		var slot := target("trust",row,{"actor":actor,"trusted":trusted}) if owner else -1
		icon("trust_on" if trusted else "trust_off",row.position+Vector2(8,ROW*0.5),12.0,hovered(slot))
		text(row.position+Vector2(17,ROW*0.5+3),actor.left(10),HORIZONTAL_ALIGNMENT_LEFT,0,7,IDLE if trusted else DIM)
	if not owner: return
	# Upgrade and dissolve sockets.
	var can_upgrade := stage<StructureAuthority.STAGE_HALF.size()
	var up := target("upgrade",Rect2(UPGRADE-Vector2(BUTTON,BUTTON),Vector2(BUTTON,BUTTON)*2.0))
	icon("act_upgrade",UPGRADE,12.0,hovered(up),Color.WHITE if can_upgrade else Color(1,1,1,0.35))
	var down := target("dissolve",Rect2(DISSOLVE-Vector2(BUTTON,BUTTON),Vector2(BUTTON,BUTTON)*2.0))
	icon("act_dissolve_core",DISSOLVE,12.0,hovered(down) or _confirm>0.0,Color(1,0.55,0.5) if _confirm>0.0 else Color.WHITE)
	if hovered(up) and can_upgrade: _draw_needs(stage)

## What the next stage needs, to the right of the stele: level and material.
func _draw_needs(stage: int) -> void:
	var at := Vector2(art_size(TABLET).x+6,UPGRADE.y-26)
	var level: int = StructureAuthority.STAGE_LEVEL[stage]
	var record: Entity = app.session.world.player_entity(app.session.actor_id)
	var builds: StructureAuthority = app.world_root.builds
	var costs: Dictionary = StructureAuthority.STAGE_COSTS[stage]
	var height := 16+costs.size()*NEED_ROW+(12 if StructureAuthority.STAGE_TREE[stage] else 0)
	RiftUiArt.frame(self,"panel",Rect2(at,Vector2(NEED_WIDTH,height)))
	text(at+Vector2(8,12),"Lv %d" % level,HORIZONTAL_ALIGNMENT_LEFT,0,8,ACCENT if record!=null and record.level>=level else WARN,true)
	var y := at.y+20
	for id: String in costs:
		icon("mat_"+id,Vector2(at.x+NEED_DISC_X,y+NEED_ROW*0.5-2.0),12.0)
		var short := builds.supply.available(app.session.actor_id,id)<int(costs[id])
		text(Vector2(at.x+NEED_TEXT_X,y+NEED_ROW*0.5+1.0),str(costs[id]),HORIZONTAL_ALIGNMENT_LEFT,0,7.5,WARN if short else IDLE,true)
		y += NEED_ROW
	if StructureAuthority.STAGE_TREE[stage]:
		star(Vector2(at.x+12,y+5),TEAL)
		text(Vector2(at.x+20,y+8),"A6",HORIZONTAL_ALIGNMENT_LEFT,0,7,DIM)

func _sound_prefix() -> String: return "sfx_ui_core"

func _activate(entry: Dictionary) -> void:
	var core := _core()
	if core.is_empty() or app.base==null: return
	match str(entry.kind):
		"trust":
			app.base.submit("trust",{"id":core_id,"target":entry.actor,"trusted":not entry.trusted})
		"upgrade":
			var result: Dictionary = app.base.submit("upgrade",{"id":core_id})
			if result.ok: burst(RINGS,16)
			sfx(&"sfx_ui_core_upgrade" if result.ok else &"sfx_ui_error")
		"dissolve":
			if _confirm<=0.0:
				_confirm = CONFIRM_SECONDS
				return
			var result: Dictionary = app.base.submit("remove",{"ids":[core_id]})
			if result.ok: close()
