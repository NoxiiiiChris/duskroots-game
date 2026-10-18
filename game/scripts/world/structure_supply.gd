class_name StructureSupply
extends RefCounted
## Matter held by structures (split out of the StructureAuthority in A4.5):
## chests (store/take, quick-store "stash"), the chests that feed an actor's
## building and fusion on its plot (A4.5 QOL: the memory pays first, then the
## chests nearest first) and matter echoes (A4).

var auth: StructureAuthority

## Quick-store into nearby chests: their distance to the actor (metres).
const STASH_METRES := 12.0

## Echo: share of every material left at the place of death, lifetime.
const ECHO_SHARE := 0.1
const ECHO_MINUTES := 1440

func chest(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := auth.layer.piece(str(intent.id))
	var material: String = intent.material
	var amount: int = intent.amount
	if target.is_empty() or target.kind!="chest": return StructureAuthority.reject("bounds")
	if not MaterialRegistry.valid(material) or amount==0 or absi(amount)>StructureAuthority.MAX_MOVE: return StructureAuthority.reject("invalid")
	if not auth.in_reach(feet,target.column): return StructureAuthority.reject("range")
	if auth.stale(intent,target.column): return StructureAuthority.reject("stale")
	if not auth.may_build(actor,target.column): return StructureAuthority.reject("protected")
	var stored: Dictionary = target.data.matter
	var moved := amount
	auth.layer.note_piece(target.id)
	if amount>0:
		if not auth.charge.call(actor,{material:amount}): return StructureAuthority.reject("material")
		stored[material] = int(stored.get(material,0))+amount
	else:
		moved = -mini(-amount,int(stored.get(material,0)))
		if moved==0: return StructureAuthority.reject("material")
		stored[material] = int(stored[material])+moved
		if int(stored[material])==0: stored.erase(material)
		auth.credit.call(actor,{material:-moved})
	var next := auth.revision()+1
	auth.layer.touch_piece(target.id,next)
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"piece":target,"moved":moved})

func stash(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := auth.layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="chest": return StructureAuthority.reject("bounds")
	if not auth.in_reach(feet,target.column): return StructureAuthority.reject("range")
	if auth.stale(intent,target.column): return StructureAuthority.reject("stale")
	if not auth.may_build(actor,target.column): return StructureAuthority.reject("protected")
	var chests: Array[Dictionary] = []
	var core := auth.plot_at(target.column)
	if bool(intent.nearby) and not core.is_empty():
		for chest: Dictionary in auth.layer.chests():
			var middle := (Vector2(chest.column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
			if StructureAuthority.covers(core,chest.column) and auth.may_build(actor,chest.column) and middle.distance_to(Vector2(feet.x,feet.z))<=STASH_METRES:
				chests.append(chest)
		chests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Vector2(a.column).distance_squared_to(Vector2(feet.x,feet.z)/TerrainEdits.COLUMN_METRES) \
				<Vector2(b.column).distance_squared_to(Vector2(feet.x,feet.z)/TerrainEdits.COLUMN_METRES))
	var total := {}
	var into := {}
	for id: String in MaterialRegistry.IDS.slice(1):
		var extra := int(auth.amount_of.call(actor,id))-int(intent.keep)
		if extra<=0: continue
		var chest := target
		for other: Dictionary in chests:
			if int(other.data.matter.get(id,0))>0:
				chest = other
				break
		total[id] = extra
		if not into.has(chest.id): into[chest.id] = {}
		into[chest.id][id] = extra
	if total.is_empty(): return StructureAuthority.reject("nothing")
	if not auth.charge.call(actor,total): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	for chest_id: String in into:
		auth.layer.note_piece(chest_id)
		var stored: Dictionary = auth.layer.piece(chest_id).data.matter
		for id: String in into[chest_id]: stored[id] = int(stored.get(id,0))+int(into[chest_id][id])
		auth.layer.touch_piece(chest_id,next)
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"piece":target,"moved":total,"chests":into.keys()})

## Leaves ECHO_SHARE of every material of `matter` as an echo at `position`
## (authority side, after the actor's memory was debited by the caller).
## Returns the echo piece, or {} when nothing is left behind.
func drop_echo(actor: String, position: Vector3, share: Dictionary) -> Dictionary:
	if share.is_empty(): return {}
	var column := TerrainEdits.column_at(position.x,position.z)
	var level := TerrainHollows.ground_below(auth.terrain.hollows.spans(column),auth.terrain.height(column),roundi(position.y/TerrainEdits.STEP_METRES))
	var now: int = auth.minutes.call()
	var id := "echo:%s:%d:%d:%d" % [actor.left(40),column.x,column.y,now]
	var serial := 0
	while not auth.layer.piece(id if serial==0 else id+"#"+str(serial)).is_empty(): serial += 1
	if serial>0: id += "#"+str(serial)
	var next := auth.revision()+1
	var value := {"id":id,"kind":"echo","column":column,"level":level,"rot":0,"owner":actor,
		"data":{"matter":share.duplicate(),"expires":now+ECHO_MINUTES}}
	auth.layer.put_piece(value,next)
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return value

## The share of `amounts` an echo keeps: floor(ECHO_SHARE x amount) per
## material (essence included), zero amounts dropped.
static func echo_share(amounts: Dictionary) -> Dictionary:
	var result := {}
	for id: String in amounts:
		var part := floori(float(amounts[id])*ECHO_SHARE)
		if part>0: result[id] = part
	return result

## Removes expired echoes; returns their pieces (for the presentation).
func prune_echoes() -> Array[Dictionary]:
	var now: int = auth.minutes.call()
	var gone: Array[Dictionary] = []
	for owner: Vector2i in auth.layer.chunks.keys():
		for value: Dictionary in auth.layer.pieces_in(owner):
			if value.kind=="echo" and int(value.data.expires)<=now: gone.append(value)
	if gone.is_empty(): return gone
	var next := auth.revision()+1
	for value: Dictionary in gone: auth.layer.remove_piece(value.id,next)
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return gone

# --- Terrain protection (TerrainEditAuthority hooks) ----------------------------------

## Chests whose matter `actor` builds and fuses with while standing at
## `feet`: every chest on the plot there when it is the actor's own or the
## actor is trusted on it (not a village's), nearest first.
func feeding_chests(actor: String, feet: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if released() or not feet is Vector3: return result
	var core := auth.plot_at(TerrainEdits.column_at((feet as Vector3).x,(feet as Vector3).z))
	if core.is_empty() or str(core.owner).begins_with("village:") or not auth.trusted(actor,core): return result
	for chest: Dictionary in auth.layer.chests():
		if StructureAuthority.covers(core,chest.column): result.append(chest)
	var at := Vector2((feet as Vector3).x,(feet as Vector3).z)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (Vector2(a.column)+Vector2(0.5,0.5)).distance_squared_to(at/TerrainEdits.COLUMN_METRES) \
			<(Vector2(b.column)+Vector2(0.5,0.5)).distance_squared_to(at/TerrainEdits.COLUMN_METRES))
	return result

## True once the world closed (StructureAuthority.release): the reads
## (feeding_chests, chest_stock, available) then answer that nothing is held,
## so a reader left over for a frame fails closed.
func released() -> bool:
	return auth==null

## The matter in `actor`'s feeding chests: {material: amount}.
func chest_stock(actor: String) -> Dictionary:
	var result := {}
	if released(): return result
	for chest: Dictionary in feeding_chests(actor,auth.terrain.actor_position.call(actor)):
		for id: String in chest.data.matter: result[id] = int(result.get(id,0))+int(chest.data.matter[id])
	return result

## What `actor` can build with: the matter memory plus its feeding chests.
func available(actor: String, id: String) -> int:
	if released(): return 0
	return int(auth.amount_of.call(actor,id))+int(chest_stock(actor).get(id,0))

## Moves `amounts` from the feeding chests into the actor's memory (fusion
## short of matter); all or nothing.
func draw_to_memory(actor: String, amounts: Dictionary) -> bool:
	var chests := feeding_chests(actor,auth.terrain.actor_position.call(actor))
	if not _take(chests,amounts): return false
	auth.credit.call(actor,amounts)
	return true

## Pays building costs, all or nothing: the memory first, the rest from the
## feeding chests nearest first (their change is journaled for undo).
func pay(actor: String, costs: Dictionary) -> bool:
	var own := {}
	var rest := {}
	for id: String in costs:
		var need := int(costs[id])
		var have := mini(need,int(auth.amount_of.call(actor,id)))
		if have>0: own[id] = have
		if need>have: rest[id] = need-have
	if rest.is_empty(): return auth.charge.call(actor,costs)
	var chests := feeding_chests(actor,auth.terrain.actor_position.call(actor))
	if not _holds(chests,rest): return false
	if not own.is_empty() and not auth.charge.call(actor,own): return false
	return _take(chests,rest)

static func _holds(chests: Array[Dictionary], amounts: Dictionary) -> bool:
	for id: String in amounts:
		var stored := 0
		for chest: Dictionary in chests: stored += int(chest.data.matter.get(id,0))
		if stored<int(amounts[id]): return false
	return true

## Takes `amounts` out of `chests` in order (all or nothing).
func _take(chests: Array[Dictionary], amounts: Dictionary) -> bool:
	if not _holds(chests,amounts): return false
	var next := auth.revision()+1
	for id: String in amounts:
		var left := int(amounts[id])
		for chest: Dictionary in chests:
			var stock: Dictionary = chest.data.matter
			var take := mini(left,int(stock.get(id,0)))
			if take<=0: continue
			auth.layer.note_piece(chest.id)
			stock[id] = int(stock[id])-take
			if int(stock[id])==0: stock.erase(id)
			auth.layer.touch_piece(chest.id,next)
			left -= take
			if left==0: break
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return true

# --- Helpers ------------------------------------------------------------------------
