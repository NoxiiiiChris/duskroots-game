class_name FishVitals
extends RefCounted
## A fish's health and what its fall leaves (fish F6, creatures.md §8.1c;
## user 2026-10-26/27). Its health is its kind's size class's (by the kind's
## body length, runtime.swim.length_m) times its own size. Hit, it flees as
## from a fright (FishBrain.hear); defeated, it is gone until its chunk is
## planned again, as an eaten one (FishSpawner), and leaves fish bones and,
## by chance, the scale of its kind's element in the matter memory, as a
## fragment mob's drops. Plain data, no node: the host decides.

## Size classes by the kind's body length (m): shorter than SMALL_BELOW
## small, shorter than LARGE_FROM middle, else large.
const SMALL := "small"
const MIDDLE := "middle"
const LARGE := "large"
const SMALL_BELOW := 0.5
const LARGE_FROM := 1.0
## Health of each class, times the fish's own size.
const HEALTH := {SMALL:12.0,MIDDLE:25.0,LARGE:50.0}
## What a fall leaves: fish bones (BONES of them, a large fish LARGE_BONES,
## inclusive ranges) and the scale of its element with SCALE_CHANCE.
const BONE := "fish_bone"
const BONES := [1,1]
const LARGE_BONES := [1,2]
const SCALE_PREFIX := "scale_"
const SCALE_CHANCE := 0.3
## Its record's faction and level (a wild animal of the world).
const FACTION := "wild"
const LEVEL := 1

## Its record (health, element) and its kind's size class.
var entity: Entity
var size_class := SMALL

## The vitals of a fish with the id `fish_id` (its spawn's), of `kind`
## (its archetype), its kind's `element` and body `length_m`, and its own
## `size`; null when they cannot be (an unknown element: it stays unhurt).
static func create(fish_id: String, kind: String, element: String, length_m: float, size: float) -> FishVitals:
	var size_class := class_of(length_m)
	var record := Entity.create(fish_id,kind,LEVEL,element,FACTION,float(HEALTH[size_class])*size)
	if record==null: return null
	var vitals := FishVitals.new()
	vitals.entity = record
	vitals.size_class = size_class
	return vitals

## The size class of a kind `length_m` long.
static func class_of(length_m: float) -> String:
	if length_m<SMALL_BELOW: return SMALL
	return MIDDLE if length_m<LARGE_FROM else LARGE

## What the fall of a fish of `element` and `size_class` leaves: material id
## -> amount; `roll_seed` makes it deterministic per fall. A scale whose
## element has no material is left out.
static func drops(element: String, size_class: String, roll_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed
	var span: Array = LARGE_BONES if size_class==LARGE else BONES
	var gains := {BONE:random.randi_range(int(span[0]),int(span[1]))}
	var scale := SCALE_PREFIX+element
	if random.randf()<SCALE_CHANCE and scale in MaterialRegistry.IDS: gains[scale] = 1
	return gains

## Takes a hit of `amount` (`element`'s); true when it defeated the fish.
func take(amount: float, element: String) -> bool:
	return entity.damage(amount,element)

func alive() -> bool:
	return entity.alive()
