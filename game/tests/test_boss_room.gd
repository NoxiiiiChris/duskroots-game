extends SceneTree
## The boss rooms' plans (A4.8 boss rooms, user 2026-10-24), headless on the
## data:
##   * the kit: every built warden has a template of its own (the six other
##     elements take the empty socket), every template's props are in the kit;
##   * the art (BR7/BR8, user 2026-10-26): every kit prop has its approved
##     sprite in the game's catalogue, a piece built with it shows sprites,
##     keeps its collision and lights, the seal its posts and a band lit in
##     a fight only, the runes' glow follows the room's state;
##   * the plan of every version 2 chamber of a sample (earth, flame and
##     empty rooms, both tiers): its warden's template; what rests at the
##     hall's centre; one seal on the seal; the shrine in the anteroom; the
##     cover pillars (at least CaveChamber.PILLARS.x, of the template's
##     variants) round the fighting floor; every other piece on the hall's
##     own floor (off every liquid), off the way in and clear of every other
##     piece; most of a template's light islands and hero pieces found; the
##     tall pieces on the far side; a flame room's lava channel only near the
##     rim in the far arc and off the way in; unique keys; the same plan
##     again; the chamber's pillars are its cover pieces;
##   * rooms of one template lay their pieces out in their own ways (user
##     2026-10-25: more variety);
##   * the hall is a shelter (CaveSpawns.in_shelter, through_shelter) and lies
##     within a chunk of its centre, so its warden stays resident while
##     anybody fights in it.
##
## Run: Godot --path game --headless --script res://tests/test_boss_room.gd

const SEEDS := ["1","7","42"]
const ELEMENTS := ["earth","flame","frost","water",""]
const RIFTS := 8
## Share of a template's places a room finds at least, and how far (degrees)
## a tall piece may lie from the far side (it turns out of the way in).
const PLACED_SHARE := 0.8
const TALL_METRES := 2.0
## The kit's light pieces, which rock when a body touches them (user 2026-10-26).
const LIGHT_PIECES := ["rubble_a","rubble_b","pale_crystal","amber_cluster","obsidian_shard_a","obsidian_shard_b",
	"brazier_cold","stalactite_stub_a","stalactite_stub_b"]
const TALL_ARC := 100.0
## A flame room's lava channel holds at least this many cells; its cells
## follow a way along the band, so they may lie a cell further in and their
## middles CELL_ARC_DEG off its arc (CaveBossChannel).
const LAVA_CELLS := 6
const CELL_ARC_DEG := 10.0
const SLACK := 0.01
## Rooms of a template differ (user 2026-10-25): at least this share of them
## lays its pieces out in its own way (props by angle in SIGNATURE_DEGREES
## steps round the far side).
const DISTINCT_SHARE := 0.75
const SIGNATURE_DEGREES := 15.0

var checks := 0
var failures := 0
## Template -> {layout signature: true}, and how many rooms each had.
var _signatures := {}
var _rooms := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_kit()
	_art()
	_hall_steps()
	_plans()
	for template: String in _rooms:
		var distinct := (_signatures[template] as Dictionary).size()
		check(float(distinct)>=float(_rooms[template])*DISTINCT_SHARE,"%s: %d of %d rooms lay their pieces out in their own way" % [template,distinct,_rooms[template]])
	print("BOSS ROOM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _kit() -> void:
	for element: String in ElementalActor.VERSIONS:
		check(BossRoomKit.template_of(element)==element and BossRoomKit.ROOMS.has(element),"kit: the built warden of %s has a template of its own" % element)
	for element: String in TerrainRifts.ELEMENTS:
		if not ElementalActor.VERSIONS.has(element): check(BossRoomKit.template_of(element)==BossRoomKit.EMPTY,"kit: %s without a warden takes the empty socket" % element)
	for template: String in BossRoomKit.ROOMS:
		var spec: Dictionary = BossRoomKit.ROOMS[template]
		var used: Array = [spec.seal,spec.shrine]+spec.centre+spec.cover.props
		for place: Dictionary in spec.places: used.append_array(place.props)
		for extra: Dictionary in spec.extras: used.append_array(extra.props)
		check(used.all(func(prop: Variant) -> bool: return BossRoomKit.PROPS.has(str(prop))),"kit: every prop of %s is in the kit" % template)
		# What never breaks (user 2026-10-25): the cover, the hero, the centre, the seal, the shrine.
		var kept: Array = [spec.seal,spec.shrine]+spec.centre+spec.cover.props
		for place: Dictionary in spec.places:
			if str(place.role)==BossRoomKit.HERO: kept.append_array(place.props)
		check(not kept.any(func(prop: Variant) -> bool: return BossRoomKit.BREAKS.has(str(prop))),"kit: nothing of %s's cover, hero, centre, seal or shrine breaks" % template)
		# Its lights: the light islands and the two state lights, within MAX_LIGHTS; only a light island gives light.
		var lights := 2
		for place: Dictionary in spec.places:
			if str(place.role)==BossRoomKit.LIGHT: lights += 1
			else: check((place.props as Array).all(func(prop: Variant) -> bool: return (BossRoomKit.PROPS[str(prop)].light as Vector2).x<=0.0),"kit: a %s place of %s gives no light" % [place.role,template])
		for extra: Dictionary in spec.extras:
			check((extra.props as Array).all(func(prop: Variant) -> bool: return (BossRoomKit.PROPS[str(prop)].light as Vector2).x<=0.0),"kit: the extras of %s give no light" % template)
		check(lights<=BossRoomKit.MAX_LIGHTS,"kit: %s holds %d lights, at most %d" % [template,lights,BossRoomKit.MAX_LIGHTS])
	check(BossRoomKit.BREAKS.all(func(prop: String) -> bool: return BossRoomKit.PROPS.has(prop)),"kit: what breaks is in the kit")

func _art() -> void:
	var catalog := WorldPropCatalog.shared()
	for id: String in BossRoomKit.PROPS:
		check(not BossRoomLook.art_of(catalog,id,0.0,0,false).is_empty(),"art: %s has its sprite" % id)
	for id: String in BossRoomKit.PROPS:
		var kit: Dictionary = BossRoomKit.PROPS[id]
		var role := BossRoomKit.SEAL if str(kit.shape)==BossRoomKit.GATE else BossRoomKit.DECORATION
		var node := BossRoomLook.build({"prop":id,"role":role,"turn":0.7,"key":id},Vector3.ZERO,Vector2.RIGHT,1,catalog)
		var shapes := node.find_children("*","CollisionShape3D",false,false).size()
		check(shapes==(2 if str(kit.shape)==BossRoomKit.GATE else 1) or not bool(kit.solid),"art: %s keeps its collision" % id)
		check(not bool(kit.solid) or shapes>0,"art: solid %s collides" % id)
		check(node.find_children("*","MeshInstance3D",false,false).all(func(part: Node) -> bool: return not (part as MeshInstance3D).mesh is PrimitiveMesh or (part as MeshInstance3D).mesh is QuadMesh),"art: %s shows no placeholder" % id)
		check(((kit.light as Vector2).x>0.0)==(node.get_node_or_null("Glow")!=null),"art: %s keeps its light island" % id)
		var art := BossRoomLook.art_of(catalog,id,0.0,0,false)
		if art.get("flat",false) and art.get("glow_mask")!=null:
			check(node.get_node_or_null(BossRoomLook.GROUND_GLOW_NAME)!=null,"art: flat %s keeps its glow" % id)
		var light_piece := str(art.get("category",""))=="prop"
		check(light_piece==(id in LIGHT_PIECES),"art: %s %s on a touch (user 2026-10-26: light pieces rock, heavy stone stays still)" % [id,"rocks" if id in LIGHT_PIECES else "stays still"])
		if light_piece: check(not WorldPropScatter.touch_of(art).is_empty(),"art: %s is touched by a passing body" % id)
		if role==BossRoomKit.SEAL:
			var band := node.get_node_or_null(BossRoomLook.BAND_NAME) as MeshInstance3D
			check(band!=null and not band.visible,"art: %s has its band, dark at first" % id)
			BossRoomLook.show_state(node,BossRoomLook.FIGHT)
			check(band!=null and band.visible,"art: %s's band shows in a fight" % id)
			BossRoomLook.show_state(node,BossRoomLook.CALM)
			check(band!=null and not band.visible,"art: %s's band is dark when calm" % id)
		node.free()

## A warden inside its hall's rim never steps past it, even on a step nearer
## its home (the rim's lobes; Codex's counterexample of 2026-10-25: radius
## 12 m, wobble 4 %, five lobes, phase 0, body 0.5 m, from (11.49 m, 0) to
## (11.48 m, -0.04)); one outside comes back on any step nearer home.
func _hall_steps() -> void:
	var room := {"kind":CaveLayout.BOSS,"centre":Vector2.ZERO,"radius":12.0,"lobes":5,"phase":0.0}
	var in_hall := func(point: Vector2, inset: float) -> bool: return point.length()<CaveLayout.rim_of(room,point)-inset
	var before := Vector2.from_angle(0.0)*11.49
	var next := Vector2.from_angle(-0.04)*11.48
	check(bool(in_hall.call(before,0.5)) and not bool(in_hall.call(next,0.5)),"hall step: the counterexample leaves the inset rim on a step nearer home")
	check(not ElementalWay.hall_step(in_hall,before,next,Vector2.ZERO,0.5),"hall step: a warden inside never steps past the rim")
	check(ElementalWay.hall_step(in_hall,before,before*0.9,Vector2.ZERO,0.5),"hall step: a step inward inside the rim stands")
	var outside := Vector2(14.0,0.0)
	check(ElementalWay.hall_step(in_hall,outside,outside*0.95,Vector2.ZERO,0.5) and not ElementalWay.hall_step(in_hall,outside,outside*1.05,Vector2.ZERO,0.5),"hall step: one outside comes back on a step nearer home, never further out")

func _plans() -> void:
	for seed_index in range(SEEDS.size()):
		var seed := WorldSeed.create(SEEDS[seed_index])
		for tier in range(CaveChamber.FROM_TIER,CaveLayout.TIER_COUNT):
			for index in range(RIFTS):
				var element: String = ELEMENTS[index%ELEMENTS.size()]
				var id := "r.%d.%d" % [index*5-9+seed_index,(index*3)%11-4]
				var label := "seed %s rift %s tier %d '%s'" % [SEEDS[seed_index],id,tier,element]
				var plan := CavePlan.make(seed,id,tier,element,Vector2.ZERO)
				if plan==null or plan.layout.boss<0:
					check(false,label+": a version 2 cave with its boss hall")
					continue
				_room(seed,plan,label)

func _room(seed: WorldSeed, plan: CavePlan, label: String) -> void:
	var layout := plan.layout
	var hall: Dictionary = layout.rooms[layout.boss]
	var ante: Dictionary = layout.rooms[layout.ante]
	var centre: Vector2 = hall.centre
	var room := BossRoom.plan(seed,layout)
	var template := BossRoomKit.template_of(layout.element)
	var spec: Dictionary = BossRoomKit.ROOMS[template]
	check(str(room.get("template",""))==template,label+": its warden's template (%s)" % template)
	var props: Array = room.get("props",[])
	var by_role := {}
	for prop: Dictionary in props:
		if not by_role.has(prop.role): by_role[prop.role] = []
		(by_role[prop.role] as Array).append(prop)
	var centres: Array = by_role.get(BossRoomKit.CENTRE,[])
	check(centres.size()==spec.centre.size() and centres.all(func(prop: Dictionary) -> bool: return Vector2(prop.x,prop.z).is_equal_approx(centre)),label+": what rests at the hall's centre")
	var seals: Array = by_role.get(BossRoomKit.SEAL,[])
	check(seals.size()==1 and Vector2(seals[0].x,seals[0].z).is_equal_approx(layout.seal_centre) and str(seals[0].prop)==str(spec.seal),label+": one seal, on the seal")
	var shrines: Array = by_role.get(BossRoomKit.SHRINE,[])
	check(shrines.size()==1 and Vector2(shrines[0].x,shrines[0].z).distance_to(ante.centre)<float(ante.radius),label+": the shrine in the anteroom")
	var cover: Array = by_role.get(BossRoomKit.COVER,[])
	check(cover.size()>=CaveChamber.PILLARS.x and cover.size()<=int(spec.cover.count.y) and cover.all(func(prop: Dictionary) -> bool: return str(prop.prop) in spec.cover.props),label+": %d cover pillars of its kinds" % cover.size())
	var lava := {}
	for cell: Vector2i in room.get("lava",[]): lava[cell] = true
	var free := props.filter(func(prop: Dictionary) -> bool: return not str(prop.role) in [BossRoomKit.CENTRE,BossRoomKit.SEAL,BossRoomKit.SHRINE])
	var seal_angle := (-layout.seal_inward).angle()
	for prop: Dictionary in free:
		var at := Vector2(prop.x,prop.z)
		var radius := BossRoomKit.reach(str(prop.prop))
		var what := label+": %s at %s" % [prop.prop,at]
		check(_on_floor(layout,hall,lava,at,radius),what+" stands on the hall's own floor, off every liquid")
		check(absf(angle_difference((at-centre).angle(),seal_angle))>deg_to_rad(BossRoom.SEAL_SECTOR)-SLACK and at.distance_to(layout.seal_centre)>=BossRoom.SEAL_CLEAR+radius-SLACK,what+" keeps out of the way in")
		for other: Dictionary in free:
			if other==prop: continue
			var reach := radius+BossRoomKit.reach(str(other.prop))+BossRoom.GAP
			if at.distance_to(Vector2(other.x,other.z))<reach-SLACK:
				check(false,what+" overlaps %s" % other.prop)
				break
		if float(BossRoomKit.PROPS[str(prop.prop)].height)>=TALL_METRES and str(prop.role)!=BossRoomKit.COVER:
			check(absf(angle_difference((at-centre).angle(),BossRoom.FAR.angle()))<=deg_to_rad(TALL_ARC),what+" (tall) stands on the far side")
	var musts: Array = spec.places.filter(func(place: Dictionary) -> bool: return str(place.role)!=BossRoomKit.DECORATION)
	var placed := free.filter(func(prop: Dictionary) -> bool: return str(prop.role) in [BossRoomKit.LIGHT,BossRoomKit.HERO]).size()
	check(float(placed)>=float(musts.size())*PLACED_SHARE,label+": %d of %d light islands and hero pieces found" % [placed,musts.size()])
	var signature := PackedStringArray()
	for prop: Dictionary in free: signature.append("%s@%d" % [prop.prop,roundi(rad_to_deg(angle_difference(BossRoom.FAR.angle(),(Vector2(prop.x,prop.z)-centre).angle()))/SIGNATURE_DEGREES)])
	signature.sort()
	if not _signatures.has(template): _signatures[template] = {}
	(_signatures[template] as Dictionary)[",".join(signature)] = true
	_rooms[template] = int(_rooms.get(template,0))+1
	if spec.has("lava"):
		check(lava.size()>=LAVA_CELLS,label+": a lava channel (%d cells)" % lava.size())
		for cell: Vector2i in lava:
			var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
			var offset := middle-centre
			var ok := layout.in_boss(middle) and CaveLayout.rim_of(hall,offset)-offset.length()<=BossRoom.LAVA_BAND+CaveLayout.CELL
			ok = ok and absf(angle_difference(offset.angle(),BossRoom.FAR.angle()))<=deg_to_rad(float(spec.lava)+CELL_ARC_DEG)
			ok = ok and absf(angle_difference(offset.angle(),seal_angle))>deg_to_rad(BossRoom.SEAL_SECTOR+BossRoom.LAVA_SEAL_MARGIN-CELL_ARC_DEG)
			if not ok:
				check(false,label+": lava cell %s lies near the rim in the far arc, off the way in" % cell)
				break
	else: check(lava.is_empty(),label+": no lava")
	# The hall is a shelter, and its warden's chunk stays resident while
	# anybody stands in it (within a chunk of the hall's centre).
	var floor_y := float(hall.level)*CaveLayout.STEP
	check(CaveSpawns.in_shelter(layout,Vector3(centre.x,floor_y,centre.y)) and not CaveSpawns.in_shelter(layout,Vector3(centre.x,floor_y+CaveSpawns.SHELTER_RISE+1.0,centre.y)),label+": the hall's floor is a shelter, the storeys above are not")
	check(not CaveSpawns.in_shelter(layout,Vector3(ante.centre.x,floor_y,ante.centre.y)),label+": the anteroom is not")
	var across := Vector2(float(hall.radius)*2.0,0.0)
	check(CaveSpawns.shelter_storey(layout,int(hall.storey)) and CaveSpawns.through_shelter(layout,centre-across,centre+across),label+": its storey keeps its swarms' ways out of it")
	var farthest := 0.0
	for cell: Vector2i in layout.cells():
		var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
		if layout.in_boss(middle): farthest = maxf(farthest,middle.distance_to(centre)+CaveLayout.CELL*0.5)
	check(farthest<ChunkRuntimeCoordinator.CHUNK_METRES,label+": the hall lies within a chunk of its centre (%.1f m)" % farthest)
	var keys := {}
	for prop: Dictionary in props: keys[prop.key] = true
	check(keys.size()==props.size(),label+": unique keys")
	check(BossRoom.plan(seed,layout)==room,label+": the same plan again")
	var pillars: Array = plan.chamber.get("pillars",[])
	check(pillars.size()==cover.size() and plan.chamber.get("props")==props and str(plan.chamber.get("template",""))==template,label+": the chamber's pillars are its cover pieces")

## Whether a footprint stands on the hall's own floor: carved, its level,
## inside its rim, off every liquid (the ash ring beside the lava carries it).
static func _on_floor(layout: CaveLayout, hall: Dictionary, lava: Dictionary, at: Vector2, radius: float) -> bool:
	for index in range(BossRoom.FOOT_SAMPLES+1):
		var sample := at if index==0 else at+Vector2.from_angle(TAU*index/BossRoom.FOOT_SAMPLES)*radius
		var cell := CaveLayout.cell_at(sample)
		if not layout.in_boss(sample) or not layout.carved(cell.x,cell.y) or layout.level(cell.x,cell.y)!=int(hall.level): return false
		if lava.has(cell) or (layout.waters!=null and layout.waters.liquid(cell)): return false
	return true
