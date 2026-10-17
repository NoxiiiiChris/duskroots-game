class_name RiftweaveFocus
extends RefCounted
## Which node of the Rissgeflecht has the focus, and where it jumps (plan
## progression.md §6.2, user 2026-10-12 and 2026-10-15): the stick, the pad's
## cross and the arrow keys jump from node to node in their direction, the
## shoulder buttons change the strand, the left stick's press jumps to the
## core; no free cursor. The mouse focuses the node under it. The focus keeps
## its place too, so the seam at both screen edges knows the side it is on.
## Pure: places in canvas units on the root layer, no drawing.

## A node lies in a direction when it is within this angle of it (degrees).
const CONE := 60.0
## How much a sideways offset counts against a node, beside its distance.
const SIDEWAYS := 1.5
## The mouse focuses a node within this distance of its middle (canvas units).
const REACH := 30.0

var tree: RiftweaveTree
## id -> its places on the root layer in canvas units (the sixth seam has two)
var places: Dictionary = {}
var current := RiftweaveTree.CORE
## Where the focus stands: for the seam at both screen edges, the side it is on.
var at := Vector2.ZERO

func configure(source: RiftweaveTree, art: RiftweaveArt) -> void:
	tree = source
	places.clear()
	places[RiftweaveTree.CORE] = [art.socket(RiftweaveTree.CORE)*RiftweaveArt.TEXEL]
	for id: String in tree.nodes:
		var found: Array = []
		for name: String in [id,id+":west",id+":east"]:
			var socket := art.socket(name)
			if socket.x>=0.0: found.append(socket*RiftweaveArt.TEXEL)
		if not found.is_empty(): places[id] = found
	core()

## The place of node `id` nearest to `from` (the sixth seam has two).
func place(id: String, from: Vector2) -> Vector2:
	var all: Array = places.get(id,[from])
	var best: Vector2 = all[0]
	for spot: Vector2 in all:
		if spot.distance_to(from)<best.distance_to(from): best = spot
	return best

## Puts the focus on `id`, on its place nearest to `near`; unknown ids leave it.
func select(id: String, near: Vector2) -> String:
	if places.has(id):
		current = id
		at = place(id,near)
	return current

## The node the focus jumps to in `direction` from where it stands (none: it stays).
func step(direction: Vector2) -> String:
	if direction==Vector2.ZERO: return current
	var way := direction.normalized()
	var best := current
	var best_at := at
	var best_cost := INF
	for id: String in places:
		for spot: Vector2 in places[id]:
			var away: Vector2 = spot-at
			var along := away.dot(way)
			if along<=0.0 or absf(away.angle_to(way))>deg_to_rad(CONE): continue
			var cost := along+absf(away.cross(way))*SIDEWAYS
			if cost<best_cost:
				best_cost = cost
				best = id
				best_at = spot
	current = best
	at = best_at
	return current

## The node of the next strand (+1) or the one before (-1), on the ring the
## focus is on, nearest along the screen; from the core the strand's first node.
func strand(direction: int) -> String:
	var count := tree.branches.size()
	var branch := -1 if current==RiftweaveTree.CORE else int(tree.branches_of(current)[0])
	var target := (branch+direction+count)%count if branch>=0 else (0 if direction>0 else count-1)
	var ring := maxi(1,tree.ring_of(current)) if current!=RiftweaveTree.CORE else 1
	var best := ""
	var best_distance := INF
	for id: String in tree.nodes:
		var entry := tree.node(id)
		if entry.kind==RiftweaveTree.SEAM or int(entry.branch)!=target or tree.ring_of(id)!=ring or not places.has(id): continue
		var distance := absf(place(id,at).x-at.x)
		if distance<best_distance:
			best_distance = distance
			best = id
	return select(best,at) if not best.is_empty() else current

func core() -> String:
	return select(RiftweaveTree.CORE,Vector2.ZERO)

## The node under `point` (canvas units on the root layer), or "" for none.
func under(point: Vector2) -> String:
	for id: String in places:
		for spot: Vector2 in places[id]:
			if spot.distance_to(point)<=REACH: return id
	return ""
