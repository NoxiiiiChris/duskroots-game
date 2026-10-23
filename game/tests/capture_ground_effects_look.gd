extends "res://tests/capture_beast_look.gd"
## The old ground effects against GroundEffect (creature-architecture.md
## section 11, package 6b; the window A/B of the move, a gate). The five
## classes before the move are frozen in tests/look_ab/ground_effects_old
## (5b2251f, bound to each other by path). Each group is built afresh for each
## pass, so the creatures' light budget (EffectLights) sees one order on every
## side: first the old classes, then GroundEffect, then the old classes again,
## the clocks stopped, each effect set to a pose or an age of its own: embers
## marked, falling, bursting and after; columns cracking, rising, standing,
## crumbling; puddles at a beat, the next one and cooling, two overlapping
## (their layers); a ring of fire (its joins, its lit share, stretches burning
## down) behind a pillar; the Glutkaefer's slag and a large flame Slime's
## embers (their pictures, a pulse step, the fade); more lit effects than the
## budget's six. On the prop stage (the game's camera, sun and atmosphere),
## by day and by night, at the fitting scale, the game's zoom and one screen
## pixel a sprite texel. The camera of the game does not turn. Then, at the
## fitting scale, the views (step 1 after 6b, user 2026-10-23): the Riss-Sog
## across each group (the same on every side: the effects' own raster, the
## slag whole beyond its middle), and the cave's cut over every other effect
## raised a level (the slag goes with it on every side; the Elementals'
## effects now go with it too, so GroundEffect differs from the old classes
## there by design, kept for review with a difference picture). The slag's
## light (step 2) changes the slag's shots with lit lights the same way; with
## `--no-effect-lights` they stay the old ones.
## Usage: Godot --path game --script res://tests/capture_ground_effects_look.gd [-- --no-effect-lights]
## `--no-effect-lights` keeps the effects' lights dark on every side (their
## values are the golden trace's): the strict gate, since lit lights may round
## single pixels a step by their order, the old classes against themselves too
## (package 6; the embers' in step 2).
## Writes artifacts/ground-effects-look/<group>_<framing>_<light>_<pass>.png
## and a difference picture where two passes differ. Exits 1 when the old
## effects and GroundEffect differ in any shot but the cave cut's of an
## Elemental's group and the lit slag's, are the same in one of those, the old ones differ from
## themselves, a shot does not show its whole group, or a group could not be made.
## Windowed, on the user's word, with the coord lock `measuring`.

const OldEmber := preload("res://tests/look_ab/ground_effects_old/elemental_ember.gd")
const OldColumn := preload("res://tests/look_ab/ground_effects_old/elemental_column.gd")
const OldPuddle := preload("res://tests/look_ab/ground_effects_old/elemental_puddle.gd")
const OldGroundFire := preload("res://tests/look_ab/ground_effects_old/elemental_ground_fire.gd")
const OldSlag := preload("res://tests/look_ab/ground_effects_old/slag_puddle.gd")

const GROUPS: Array[String] = ["embers","columns","puddles","ring","slag","lights"]
## How far apart a group's effects stand along the screen's right (m), at
## most ROW_SPOTS a row (so a row fits one screen pixel a texel), each further
## row ROW_M behind the one before; an effect's widest card (m), how high a
## row reaches on screen (camera-plane m), where the owners stand (hidden, far
## behind) and the player behind the group's middle.
const SPACING_M := 1.9
const ROW_SPOTS := 4
const ROW_M := 1.6
const EFFECT_WIDTH_M := 3.2
const GROUP_SCREEN_M := 3.4
const OWNERS_AT := Vector3(0.0,0.0,-40.0)
const PLAYER_BEHIND_M := 3.0
## Embers by their pose relative to the burst; columns by their pose relative
## to a phase's edge ([phase, edge, offset]).
const EMBER_POSES := [-7,-2,0,1,3]
const COLUMN_POSES := [["rise",0,-1],["rise",0,1],["rise",0,2],["stand",0,1],["stand",1,2]]
## Puddles by age (s; the last ones cooling), two of them overlapping.
const PUDDLE_AGES := [1.2,1.3,5.55,5.85]
const OVERLAP_M := 0.4
## A ring: its stretches, its radius (m), their ages (s; the last burning down).
const RING_STRETCHES := 8
const RING_RADIUS_M := 1.5
const RING_AGES := [2.0,2.0,2.0,2.0,2.0,2.0,5.15,5.35]
const PILLAR_FORWARD_M := 0.9
## Slag: the Glutkaefer's by age (s), a large Slime's embers (its size, age).
const SLAG_AGES := [1.0,1.2,3.7]
const SLIME_SCALE := 1.45
const SLIME_AGE := 0.5
## The lights: lit embers, then lit puddles, then a column.
const LIGHT_EMBERS := 4
const LIGHT_PUDDLES := 3
## Frames a built side settles before its shots.
const BUILD_FRAMES := 4
## The views' shots (fitting scale): the Riss-Sog from the screen's left
## (its middle, reach and band, m), the cave's cut between the ground and
## every other effect raised RAISE_M; the groups whose cut shots change (the
## Elementals' effects newly go with the cut; the slag went before).
const SOG := "sog"
const CUT := "cut"
const SOG_FROM_M := 8.0
const SOG_REACH_M := 5.5
const SOG_BAND_M := 4.0
const RAISE_M := 1.5
const CUT_AT_M := 0.75
const CUT_CHANGES: Array[String] = ["embers","columns","puddles","ring","lights"]
## The groups whose GroundEffect shots change with lit lights (step 2 after
## 6b, user 2026-10-23: the slag lights the ground; the old classes had no
## light): kept for review; with `--no-effect-lights` the same as the old.
const LIGHT_CHANGES: Array[String] = ["slag"]

## A creature of a kind and nothing else (the slag's owners).
class StubCreature extends Creature:
	func _init(kind: String) -> void:
		take_spec(kind)

## The effects' lights stay dark (`--no-effect-lights`).
var _dark := false
var _shots := {}
## Every other effect is built a level up (the cave cut's shots).
var _raised := false

func run() -> void:
	_dark = "--no-effect-lights" in OS.get_cmdline_user_args()
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	stage = Node3D.new()
	stage.name = "PropStage"
	app.add_child(stage)
	_add_player(0)
	(players[0].node as Node3D).position = -toward*PLAYER_BEHIND_M
	directory = ProjectSettings.globalize_path("res://../artifacts/ground-effects-look")
	DirAccess.make_dir_recursive_absolute(directory)
	var texel: float = JSON.parse_string(FileAccess.get_file_as_string(ElementalActor.data_root("flame")+"library.json")).pixel_size
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*texel}
	for i in range(SETTLE_FRAMES): await process_frame
	Engine.time_scale = 0.0
	for group: String in GROUPS:
		# A marker per row, as wide as the row reaches.
		var markers: Array[Node3D] = []
		items.clear()
		var spots := _spots(group)
		for row in range(ceili(float(spots)/float(ROW_SPOTS))):
			var marker := Node3D.new()
			marker.name = "Group_%s_%d" % [group,row]
			stage.add_child(marker)
			marker.position = -toward*ROW_M*float(row)
			markers.append(marker)
			var reach := RING_RADIUS_M*2.0 if group=="ring" else SPACING_M*float(mini(ROW_SPOTS,spots-row*ROW_SPOTS)-1)
			items.append({"name":group,"kind":"creature","node":marker,"shadow":null,"model_m":-1.0,"width_m":reach+EFFECT_WIDTH_M,
				"screen_m":GROUP_SCREEN_M,"below_m":0.5,"true_m":1.0,"elevation":0.0})
		if floor_node==null: _add_floor()
		for index in range(PASSES.size()):
			var old := bool(PASSES[index][1])
			var made := _build(group,old)
			if made.is_empty():
				differing.append(group+" (not made)")
				break
			for i in range(BUILD_FRAMES): await process_frame
			for framing: String in framings: await _shoot(group,framing,float(framings[framing]),index)
			_views(CutawayGlobals.RIFT_SOG,_sog())
			await _shoot(group,SOG,0.0,index)
			_views_off()
			await _free(made)
			# The cave's cut over every other effect, a level up.
			_raised = true
			made = _build(group,old)
			_raised = false
			if made.is_empty():
				differing.append(group+" (not made raised)")
				break
			for i in range(BUILD_FRAMES): await process_frame
			_views(CutawayGlobals.CAVE_CUT,CUT_AT_M)
			await _shoot(group,CUT,0.0,index)
			_views_off()
			await _free(made)
		for marker: Node3D in markers: marker.queue_free()
	for key: String in _shots:
		var group := key.get_slice("_",0)
		var changes := (key.get_slice("_",1)==CUT and group in CUT_CHANGES) or (not _dark and group in LIGHT_CHANGES)
		if changes or key.get_slice("_",1)==CUT: _compare_expected(key,_shots[key],changes)
		else: _compare(key,_shots[key])
	for group: String in GROUPS:
		if int(_compared.get(group,0))==0: differing.append(group+" (no shot)")
	Engine.time_scale = 1.0
	print("GROUND_EFFECTS_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## The shots of `group` in `framing` (`size`: the forced camera size, 0 the
## fitting scale) by day and by night, kept by pass `index`.
func _shoot(group: String, framing: String, size: float, index: int) -> void:
	var pass_name: String = PASSES[index][0]
	forced_size = size
	clipped = false
	_frame_camera()
	for night: float in [DAY,NIGHT]:
		_atmosphere(night)
		var key := "%s_%s_%s" % [group,framing,"night" if night>0.5 else "day"]
		if clipped and index==0: differing.append(key+" (clipped)")
		var image := await _frame_image()
		image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
		if not _shots.has(key): _shots[key] = {}
		if index==0: _compared[group] = int(_compared.get(group,0))+1
		_shots[key][pass_name] = image

## A view on, as the game sets it (CutawayGlobals), every followed piece in step.
func _views(name: StringName, value: Variant) -> void:
	CutawayGlobals.put(name,value)
	CutawayPieces.tick()

func _views_off() -> void:
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	CutawayPieces.tick()

## The Riss-Sog from the screen's left: the group's left inside its reach,
## its middle in the band, its right beyond it.
func _sog() -> Vector4:
	var middle := -right*SOG_FROM_M
	return Vector4(middle.x,middle.z,SOG_REACH_M,SOG_BAND_M)

## Frees a side; its lights leave the budget before the next one is built.
func _free(made: Array[Node]) -> void:
	for node: Node in made:
		if is_instance_valid(node): node.queue_free()
	for i in range(BUILD_FRAMES): await process_frame

## A shot the steps after 6b may change: the old classes the same as
## themselves; GroundEffect other than them where a step changed it (`changes`:
## the cut newly takes an Elemental's effects, the slag's light), the same
## elsewhere (the slag went with the cut before). Its difference picture kept.
func _compare_expected(key: String, passes: Dictionary, changes: bool) -> void:
	var old: Image = passes["old"]
	var before := differing.size()
	_compare(key,passes)
	differing.resize(before)
	if old.get_data()!=(passes["old_again"] as Image).get_data(): differing.append(key+" (old against itself)")
	elif (old.get_data()!=(passes["look"] as Image).get_data())!=changes:
		differing.append(key+(" (unchanged where a step changes it)" if changes else " (changed)"))

## The effects of `group` on one side (`old`: the frozen classes), their
## clocks set and shown, their owners hidden; every node made (empty: failed).
func _build(group: String, old: bool) -> Array[Node]:
	var made: Array[Node] = []
	# The puddles' layers count from one value on every side.
	OldPuddle._left = 0
	GroundFireLook.puddles_left = 0
	var earth := _owner("earth",group)
	var flame := _owner("flame",group)
	if earth==null or flame==null: return made
	made.append_array([earth,flame])
	var effects: Array[Node3D] = []
	match group:
		"embers":
			for index in range(EMBER_POSES.size()): effects.append(_ember(flame,_at(index,EMBER_POSES.size()),int(EMBER_POSES[index]),old))
		"columns":
			for index in range(COLUMN_POSES.size()): effects.append(_column(earth,_at(index,COLUMN_POSES.size()),COLUMN_POSES[index],old))
		"puddles":
			for index in range(PUDDLE_AGES.size()): effects.append(_puddle(flame,_at(index,PUDDLE_AGES.size()),float(PUDDLE_AGES[index]),old))
			effects.append(_puddle(flame,_at(0,PUDDLE_AGES.size())+toward*OVERLAP_M,float(PUDDLE_AGES[0]),old))
		"ring":
			var ring: Variant = {} if old else GroundEffectGroup.new()
			for index in range(RING_STRETCHES):
				var angle := TAU*float(index)/float(RING_STRETCHES)
				# Raised, the whole ring lies a level up.
				var at := Vector3(cos(angle),0.0,sin(angle))*RING_RADIUS_M+(Vector3.UP*RAISE_M if _raised else Vector3.ZERO)
				effects.append(_stretch(flame,at,Vector3.UP.cross(Vector3(cos(angle),0.0,sin(angle))),ring,float(RING_AGES[index]),old))
			var pillar := ElementalStage._pillar(Vector3(RING_RADIUS_M,0.0,0.0)+toward*PILLAR_FORWARD_M)
			stage.add_child(pillar)
			made.append(pillar)
		"slag":
			var beetle := _stub("glutkaefer")
			var slime := _stub("slime")
			made.append_array([beetle,slime])
			for index in range(SLAG_AGES.size()): effects.append(_slag(beetle,_at(index,SLAG_AGES.size()+1),"slag_puddle",1.0,float(SLAG_AGES[index]),old))
			effects.append(_slag(slime,_at(SLAG_AGES.size(),SLAG_AGES.size()+1),"slime_embers",SLIME_SCALE,SLIME_AGE,old))
		"lights":
			# More lit effects than the budget shows at once.
			var spots := _spots(group)
			for index in range(LIGHT_EMBERS): effects.append(_ember(flame,_at(index,spots),index%2,old))
			for index in range(LIGHT_PUDDLES): effects.append(_puddle(flame,_at(LIGHT_EMBERS+index,spots),float(PUDDLE_AGES[index]),old))
			effects.append(_column(earth,_at(spots-1,spots),["stand",0,1],old))
	for effect: Node3D in effects:
		if effect==null: return [] as Array[Node]
		effect.set_physics_process(false)
		if _dark: _darken(effect,old)
	made.append_array(effects)
	return made

## Spot `index` of `count`: in rows of ROW_SPOTS along the screen's right,
## each round the stage's middle, each further row behind; raised, every
## other spot a level up.
func _at(index: int, count: int) -> Vector3:
	@warning_ignore("integer_division")
	var row := index/ROW_SPOTS
	var in_row := mini(ROW_SPOTS,count-row*ROW_SPOTS)
	var lift := Vector3.UP*RAISE_M if _raised and index%2==1 else Vector3.ZERO
	return right*(float(index%ROW_SPOTS)-float(in_row-1)*0.5)*SPACING_M-toward*ROW_M*float(row)+lift

## The spots a group lays out (the ring stands round the middle, one spot).
func _spots(group: String) -> int:
	match group:
		"embers": return EMBER_POSES.size()
		"columns": return COLUMN_POSES.size()
		"puddles": return PUDDLE_AGES.size()
		"slag": return SLAG_AGES.size()+1
		"lights": return LIGHT_EMBERS+LIGHT_PUDDLES+1
	return 1

## A still Elemental owner, hidden far behind the effects.
func _owner(element: String, group: String) -> ElementalActor:
	var actor := ElementalActor.new()
	actor.element = element
	actor.player = players[0].node as CharacterBody3D
	actor.name = "Owner_%s_%s" % [element,group]
	ActorContact.enter(stage,actor,OWNERS_AT+right*(2.0 if element=="flame" else -2.0))
	if actor.data.is_empty():
		actor.queue_free()
		return null
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.visible = false
	return actor

func _stub(kind: String) -> StubCreature:
	var creature := StubCreature.new(kind)
	creature.name = "Owner_"+kind
	ActorContact.enter(stage,creature,OWNERS_AT)
	creature.visible = false
	return creature

func _ember(owner: ElementalActor, at: Vector3, since_burst: int, old: bool) -> Node3D:
	var pose := int(owner.data.phases.ember.burst[0])+since_burst
	if old:
		var ember := OldEmber.new().mark(owner,at)
		ember.set("pose",pose)
		ember.call("_show")
		return ember
	var effect := GroundEffect.leave(owner,ElementalArtsFlame.EMBER_EFFECT,at)
	if effect==null: return null
	effect.pose = pose
	effect.look.present(effect)
	return effect

func _column(owner: ElementalActor, at: Vector3, edge: Array, old: bool) -> Node3D:
	var pose := int(owner.data.phases.column[edge[0]][edge[1]])+int(edge[2])
	if old:
		var column := OldColumn.new().raise(owner,at,[])
		column.set("pose",pose)
		column.call("_show")
		return column
	var effect := GroundEffect.leave(owner,ElementalArtsEarth.COLUMN_EFFECT,at,{GroundEffect.GROUP:GroundEffectGroup.new()})
	if effect==null: return null
	effect.pose = pose
	effect.look.present(effect)
	return effect

## A puddle as an ember leaves it (its spec through the one path's placing:
## the kind names the ember, the ember its puddle).
func _puddle(owner: ElementalActor, at: Vector3, age: float, old: bool) -> Node3D:
	var spec := GroundEffectSpec.of("elemental_puddle")
	if old:
		var puddle := OldPuddle.new().leave(owner,at,float(spec.hazard.radius),spec.seconds)
		puddle.set("age",age)
		return puddle
	var effect := GroundEffect._place(owner,spec,at,{})
	if effect==null: return null
	effect.age = age
	return effect

func _stretch(owner: ElementalActor, at: Vector3, along: Vector3, ring: Variant, age: float, old: bool) -> Node3D:
	if old:
		var fire := OldGroundFire.new().light(owner,at,along,ring)
		fire.set("age",age)
		fire.call("_show")
		return fire
	var effect := GroundEffect.leave(owner,ElementalArtsFlame.GROUND_FIRE_EFFECT,at,{GroundEffect.GROUP:ring,GroundEffect.FROM:at-along.normalized()*ElementalArtsFlame.TRAIL_GAP_M})
	if effect==null: return null
	effect.age = age
	effect.look.present(effect)
	return effect

## A slag puddle as its spawner made it before (added, then set on the
## ground, followed by the views, then configured), or through the one path;
## no world's impacts while it is made (its splat is not the picture's).
func _slag(owner: StubCreature, at: Vector3, spec_id: String, size_scale: float, age: float, old: bool) -> Node3D:
	var spec := GroundEffectSpec.of(spec_id)
	var impacts := WorldImpacts.of(stage)
	if impacts!=null: impacts.remove_from_group(WorldImpacts.GROUP)
	var made: Node3D
	if old:
		var puddle: Node3D = OldSlag.new()
		puddle.call("configure",players[0].node,null,float(spec.hazard.radius)*size_scale,spec.seconds,float(spec.hazard.share))
		stage.add_child(puddle)
		puddle.global_position = at
		CutawayPieces.follow(puddle)
		puddle.set("age",age)
		made = puddle
	else:
		var effect := GroundEffect.leave(owner,spec_id,at,{GroundEffect.SCALE:size_scale})
		if effect!=null: effect.age = age
		made = effect
	if impacts!=null: impacts.add_to_group(WorldImpacts.GROUP)
	return made

## Its light dark on either side: shown once more, then held still.
func _darken(effect: Node3D, old: bool) -> void:
	effect.set_process(false)
	var look: Variant = effect.get("look")
	if old:
		if effect.has_method("_show"): effect.call("_show")
		else: effect.call("_process",0.0)
	elif look is GroundEffectLook: (look as GroundEffectLook).present(effect as GroundEffect)
	for part: String in ["card","piece"]:
		var holder: Variant = effect.get(part) if old else ((look as Object).get(part) if look is Object else null)
		if holder is Node and (holder as Node).get("light") is OmniLight3D: EffectLights.want((holder as Node).get("light"),0.0)
	# A slag picture's own light (step 2 after 6b).
	if look is GroundSlagLook and (look as GroundSlagLook).light!=null: EffectLights.want((look as GroundSlagLook).light,0.0)
