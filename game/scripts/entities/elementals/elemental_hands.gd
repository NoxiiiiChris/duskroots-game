class_name ElementalHands
extends RefCounted
## The hands of an elemental as its actor leads and shows them: each an
## ElementalHand (its simulation), an ElementalPiece (its picture: over the
## body the body clip's layer, free its own clips; none while its actor is not
## drawn, ElementalActor.drawn) and an ElementalFist (its body in the world
## while it sticks in the ground). Where a hand is comes from the export
## (library.json hands_m), so a hand is let go and caught on the spot its
## body's picture shows it.

var actor: ElementalActor
var list: Array[ElementalHand] = []
var fists: Array[ElementalFist] = []
var _pieces: Array[ElementalPiece] = []
var _depth_share := 1.0

func _init(owner_actor: ElementalActor) -> void:
	actor = owner_actor
	_depth_share = GaitMotion.depth_share(float(actor.data.camera_elevation_deg))
	for layer: String in actor.data.layers.names:
		var hand := ElementalHand.new(layer)
		list.append(hand)
		if actor.drawn:
			var piece := ElementalPiece.create(actor.library,layer)
			actor.add_child(piece)
			_pieces.append(piece)
		var fist := ElementalFist.create(actor,hand)
		actor.add_child(fist)
		fists.append(fist)

## Both hands are at the body.
func home() -> bool:
	return list.all(func(hand: ElementalHand) -> bool: return not hand.away())

## The hand that is back and waits to be caught (null: none).
func waiting() -> ElementalHand:
	for hand: ElementalHand in list:
		if hand.mode==ElementalHand.Mode.WAIT: return hand
	return null

## A hand is working itself loose or on its way back.
func returning() -> bool:
	return list.any(func(hand: ElementalHand) -> bool: return hand.mode in [ElementalHand.Mode.PULL,ElementalHand.Mode.RETURN])

## Where a hand's palm is in a pose of a body clip: the world ground point
## under it (x, z) and its height above the ground (y), as the sprite shows it.
func point(layer: String, clip_name: String, pose_index: int) -> Vector3:
	var spot: Array = actor.data.hands_m[clip_name][layer][pose_index]
	var offset := GaitMotion.ground_offset(actor.facing,float(spot[0]),float(spot[1]),_depth_share)
	return Vector3(actor.global_position.x+offset.x,float(spot[2]),actor.global_position.z+offset.z)

## Where the catch clip takes a returning hand (its first pose).
func catch_point(hand: ElementalHand) -> Vector3:
	return point(hand.layer,actor.phased("blow_catch_"+hand.side),0)

## The height a free hand's own picture shows it at (m).
func picture_height(hand: ElementalHand) -> float:
	return float(actor.data.hands_m[hand.clip][hand.layer][hand.pose][2])

## The blow lets go of a hand at the pose the body just reached.
func launch(layer: String, pose_index: int) -> void:
	for hand: ElementalHand in list:
		if hand.layer!=layer: continue
		var from := point(layer,actor.clip,pose_index)
		var aim := actor.target_point()-from
		aim.y = 0.0
		hand.launch(from,actor.contact.ground_y(from.x,from.z),aim if aim.length_squared()>0.0001 else actor.ahead(),actor.facing,actor.phase==2)
		actor.sound("blow_throw",from)

func step(delta: float) -> void:
	for index in range(list.size()):
		list[index].step(delta,actor)
		fists[index].follow()

## The elemental died: a hand that was away is gone with it.
func drop() -> void:
	for index in range(list.size()):
		list[index].drop()
		fists[index].follow()

## Shows each hand: over the body `lift` m up like it, free where it is.
func present(lift: float, glow: float) -> void:
	if _pieces.size()!=list.size(): return
	var over := CardinalFacing.screen_to_world(Vector2(0.0,1.0))*ElementalPiece.OVER_BODY_M
	for index in range(list.size()):
		var hand := list[index]
		if hand.away(): _pieces[index].show_part(hand.at,CreatureLook.picture_rise(actor.data,hand.height-picture_height(hand)),hand.clip,hand.clip,hand.facing,hand.pose,glow)
		else: _pieces[index].show_part(actor.global_position+over,lift,actor.clip,"",actor.facing,actor.pose,glow)

func as_data() -> Array:
	return list.map(func(hand: ElementalHand) -> Dictionary: return hand.as_data())

## Whether `saved` holds a state of each of its hands, in order (as_data).
func valid_data(saved: Variant) -> bool:
	if not saved is Array or (saved as Array).size()!=list.size(): return false
	for index in range(list.size()):
		if not list[index].valid_data((saved as Array)[index],actor.data.timing_ms): return false
	return true

## Sets each hand back as `saved` holds it (valid_data was asked first); its
## fist follows it.
func restore(saved: Array) -> void:
	for index in range(list.size()):
		list[index].restore(saved[index])
		fists[index].follow()
