class_name FishAnchor
extends Node3D
## The node that stands for a data fish (FishBody on the data path,
## fish-manager.md package 4), made at the first ask (a glow light, the rest
## loop, a blow that hit it, an aim that picked it) and freed when it retires.
## What holds a creature by a node holds this: a blow's report, an aim's hover
## and lock, its bar and its damage numbers; its keeper keeps it at the fish's
## place (FishBody.follow). It answers the blows and the aim under a fish
## node's names: its health (`entity`), its radius meta, its figure (`visual`)
## and the hit, which is the body's.

const NODE_NAME := "FishAnchor"

var body: FishBody

## Its health record (given after the anchor may have been made for its look).
var entity: Entity:
	get: return body.entity
## Its figure as an aim reads it (null once the fish retired).
var visual: FishPicture:
	get: return body.picture

static func create(for_body: FishBody) -> FishAnchor:
	var made := FishAnchor.new()
	made.name = NODE_NAME
	made.body = for_body
	made.set_meta(ActorContact.RADIUS_META,for_body.get_meta(ActorContact.RADIUS_META,0.0))
	return made

## A blow's hit: the body's rule.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	return body.take_hit(amount,from,element,push,attacker)
