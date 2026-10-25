extends SceneTree
## The boss rooms' plans (A4.8 boss rooms, user 2026-10-24), headless on the
## data:
##   * the kit: every built warden has a template of its own (the six other
##     elements take the empty socket), every template's props are in the kit;
##   * the plan of every version 2 chamber of a sample (earth, flame and
##     empty rooms, both tiers): its warden's template; what rests at the
##     hall's centre; one seal on the seal; the shrine in the anteroom; the
##     cover pillars (at least CaveChamber.PILLARS.x, of the template's
##     variants) round the fighting floor; every other piece on the hall's
##     own floor (dry, off the lava), off the way in and clear of every other
##     piece; most of a template's light islands and hero pieces found; the
##     tall pieces on the far side; a flame room's lava channel only near the
##     rim in the far arc and off the way in; unique keys; the same plan
##     again; the chamber's pillars are its cover pieces;
##   * rooms of one template lay their pieces out in their own ways (user
##     2026-10-25: more variety).
##
## Run: Godot --path game --headless --script res://tests/test_boss_room.gd

const SEEDS := ["1","7","42"]
const ELEMENTS := ["earth","flame","frost","water",""]
const RIFTS := 8
## Share of a template's places a room finds at least, and how far (degrees)
## a tall piece may lie from the far side (it turns out of the way in).
const PLACED_SHARE := 0.8
const TALL_METRES := 2.0
const TALL_ARC := 100.0
## A flame room's lava channel holds at least this many cells.
const LAVA_CELLS := 6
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
		check(_on_floor(layout,hall,lava,at,radius),what+" stands on the hall's own dry floor")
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
			var ok := layout.in_boss(middle) and CaveLayout.rim_of(hall,offset)-offset.length()<=BossRoom.LAVA_BAND+SLACK
			ok = ok and absf(angle_difference(offset.angle(),BossRoom.FAR.angle()))<=deg_to_rad(float(spec.lava))+SLACK
			ok = ok and absf(angle_difference(offset.angle(),seal_angle))>deg_to_rad(BossRoom.SEAL_SECTOR+BossRoom.LAVA_SEAL_MARGIN)-SLACK
			if not ok:
				check(false,label+": lava cell %s lies near the rim in the far arc, off the way in" % cell)
				break
	else: check(lava.is_empty(),label+": no lava")
	var keys := {}
	for prop: Dictionary in props: keys[prop.key] = true
	check(keys.size()==props.size(),label+": unique keys")
	check(BossRoom.plan(seed,layout)==room,label+": the same plan again")
	var pillars: Array = plan.chamber.get("pillars",[])
	check(pillars.size()==cover.size() and plan.chamber.get("props")==props and str(plan.chamber.get("template",""))==template,label+": the chamber's pillars are its cover pieces")

## Whether a footprint stands on the hall's own floor: carved, its level,
## inside its rim, dry, off the lava.
static func _on_floor(layout: CaveLayout, hall: Dictionary, lava: Dictionary, at: Vector2, radius: float) -> bool:
	for index in range(BossRoom.FOOT_SAMPLES+1):
		var sample := at if index==0 else at+Vector2.from_angle(TAU*index/BossRoom.FOOT_SAMPLES)*radius
		var cell := CaveLayout.cell_at(sample)
		if not layout.in_boss(sample) or not layout.carved(cell.x,cell.y) or layout.level(cell.x,cell.y)!=int(hall.level): return false
		if lava.has(cell) or (layout.waters!=null and layout.waters.wet(cell)): return false
	return true
