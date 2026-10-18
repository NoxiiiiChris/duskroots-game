class_name RingSpell
extends SlamSpell
## A slam round a target (Bruchwelle, spells.md §2; user 2026-10-17): the
## target is clamped to its range (target_range_m, so the whole ring lies in
## the tool's reach); every creature inside its circle is struck and staggers;
## the ground of its rim dissolves one step through a normal cut intent whose
## energy the spell pays (one grant bound to that intent id, retired after
## its submission either way), its matter credited; the cut waits until the
## ring gets to the rim (CUT_DELAY_S), out of the release frame (count run
## 2026-10-18: the terrain submit was most of it). Rim columns dissolve only
## at the target's level (never a roof over a tunnel) and within the tool's
## reach; plots stay protected (TerrainEditAuthority skips them). It shows as
## a mix (user 2026-10-18): a bolt from above with its ring running out to the
## rim, a pressure wave opening over the circle and a hail of bolts striking
## the ground inside it (SpellFx.break_wave), and dust bursting round the rim
## as the ring gets there (feel pass 2's flipbook).

## The width of the rim's furrow round the radius (m), and how close to the
## target's level a rim column's ground must lie to dissolve (m).
const BAND_M := TerrainEdits.COLUMN_METRES
const LEVEL_SLACK_M := 1.0
## When after the release the rim is cut (s): as the ring gets there.
const CUT_DELAY_S := SpellLightning.RING_RUN_S
## How far above and below the target's level its hail of bolts looks for
## the ground (m).
const GROUND_ABOVE_M := 2.0
const GROUND_BELOW_M := 3.0
## The dust bursting round the rim: its library, who owns it, its clips (in
## turn), how many round the rim and within how long after the ring gets
## there they start (s; a fixed spread, no random draw).
const DUST_ROOT := "res://assets/runtime/spells/break_dust/v1/"
const DUST_ROLE := "spell_dust"
const DUST_CLIPS: Array[String] = ["burst_a","burst_b"]
const DUST_BURSTS := 20
const DUST_SPREAD_S := 0.1
const DUST_STAGGER := 0.37

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(DUST_ROLE,DUST_ROOT)

func settle_release(spells: SpellAuthority, _world: DuskrootWorld, actor: String, cast: Dictionary, release: Dictionary) -> String:
	var from: Vector3 = release.from
	var aimed: Vector3 = cast.target
	var offset := Vector3(aimed.x-from.x,0.0,aimed.z-from.z).limit_length(spec.value("target_range_m"))
	release["target"] = Vector3(from.x+offset.x,aimed.y,from.z+offset.z)
	spells.note_ring(actor,int(cast.id))
	return ""

func release(magic: RiftToolMagic, cast: Dictionary, release: Dictionary) -> void:
	var tool := magic.tool
	var element := str(release.element)
	var target: Vector3 = release.target
	var radius := spec.value("radius_m")
	var spells := magic.authority()
	# A target pulled in to the range lies on the ground there, not at the
	# height of the far spot aimed at.
	var aimed: Vector3 = cast.target
	if tool.world!=null and tool.world.authority!=null and Vector2(aimed.x-target.x,aimed.z-target.z).length()>TerrainEdits.COLUMN_METRES:
		target.y = float(tool.world.authority.height(_column(target)))*TerrainEdits.STEP_METRES
	var sprites := magic.sprites()
	var ground_at := func(at: Vector3) -> float:
		return sprites.ground_at(at,GROUND_ABOVE_M,GROUND_BELOW_M) if sprites!=null else target.y
	magic.fx.break_wave(target,radius,element,ground_at)
	if sprites!=null: _dust(sprites,target,radius,ground_at)
	slam(magic,element,target,radius)
	if spells==null: return
	if tool.world==null or tool.world.authority==null:
		spells.retire_dissolve(tool.actor())
		return
	# The rim dissolves as the ring gets there: its cut leaves the release
	# frame (count run 2026-10-18, user: "Schnitt mit dem Ring").
	var world: Node3D = tool.world
	var actor := tool.actor()
	later(world,CUT_DELAY_S,func() -> void:
		if magic.tool!=null and magic.tool.world==world: _cut(magic,int(cast.id),target,radius)
		else: spells.retire_dissolve(actor))

## The rim's cut round `target`, once the ring got there: the columns of the
## rim at the target's level within the tool's reach from where the caster
## stands now, one step down through one intent the wave's grant pays.
func _cut(magic: RiftToolMagic, cast_id: int, target: Vector3, radius: float) -> void:
	var tool := magic.tool
	var spells := magic.authority()
	if spells==null: return
	if tool.world==null or tool.world.authority==null or tool.app==null or tool.app.player==null:
		spells.retire_dissolve(tool.actor())
		return
	var player: Node3D = tool.app.player
	var feet := Vector2(player.global_position.x,player.global_position.z)
	var level := target.y
	var targets := ring_targets(target,radius,BAND_M,tool.world.authority.height).filter(func(column: Array) -> bool:
		var place := (Vector2(float(column[0]),float(column[1]))+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		return feet.distance_to(place)<=TerrainEditAuthority.REACH_METRES and absf((float(column[2])+1.0)*TerrainEdits.STEP_METRES-level)<=LEVEL_SLACK_M)
	var intent_id := tool.intent_id("spell")
	if targets.is_empty() or not spells.grant_dissolve(tool.actor(),cast_id,intent_id):
		spells.retire_dissolve(tool.actor())
		return
	var centre := _column(target)
	var result: Dictionary = tool.world.submit_edit({"intent_id":intent_id,"actor":tool.actor(),"op":"set","center":[centre.x,centre.y],
		"size":1,"style":tool.style,"base_revision":tool.world.authority.revision(),"targets":targets.slice(0,RiftTool.MAX_CELLS),"fit":"cut"})
	# Accepted or not, the grant is spent with this one intent.
	spells.retire_dissolve(tool.actor())
	if result.ok: tool.ledger.effects(result,"cut")

## Dust bursts round the rim of `radius` m round `target` as the ring gets
## there, each on the ground under it, facing out of the circle.
func _dust(sprites: SpellSprites, target: Vector3, radius: float, ground_at: Callable) -> void:
	for burst in range(DUST_BURSTS):
		var out := Vector3.RIGHT.rotated(Vector3.UP,TAU*burst/DUST_BURSTS)
		var spot := target+out*radius
		var ground: float = ground_at.call(spot)
		if is_nan(ground): continue
		sprites.play(DUST_ROOT,DUST_CLIPS[burst%DUST_CLIPS.size()],Vector3(spot.x,ground,spot.z),out,SpellSprites.Depth.GROUNDED,false,
			SpellLightning.RING_RUN_S+fmod(burst*DUST_STAGGER,1.0)*DUST_SPREAD_S)

## The columns of a ring of `radius` (m) round `centre`, `band` wide, each one
## step below its height now (`height`: column -> steps): the rim's furrow.
static func ring_targets(centre: Vector3, radius: float, band: float, height: Callable) -> Array:
	var targets := []
	var size := TerrainEdits.COLUMN_METRES
	var reach := ceili((radius+band)/size)
	var middle := _column(centre)
	for dz in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := middle+Vector2i(dx,dz)
			var away := Vector2((column.x+0.5)*size-centre.x,(column.y+0.5)*size-centre.z).length()
			if absf(away-radius)<=band*0.5: targets.append([column.x,column.y,int(height.call(column))-1])
	return targets

static func _column(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x/TerrainEdits.COLUMN_METRES),floori(at.z/TerrainEdits.COLUMN_METRES))
