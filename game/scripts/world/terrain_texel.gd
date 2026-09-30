class_name TerrainTexel
extends RefCounted
## GDScript twin of terrain_texel.gdshaderinc (constants and math
## identical): the tops' screen-aligned texel grid, terrain_hash and
## terrain_value_noise, for code that must agree with what the tops draw to
## the texel (the ground cover's tile masks, TerrainMoss).

const TEXELS := TerrainCliffRelief.TEXELS
const SQUASH := TerrainCliffRelief.GROUND_ROWS
const HALF_ROOT := 0.70710678
## terrain_hash's multipliers (32-bit wrap) and its 1 / (2^32 - 1).
const HASH_X := 1597334673
const HASH_Y := 3812015801
const HASH_SCALE := 1.0/4294967295.0
const MASK_32 := 0xFFFFFFFF

## The texel index of world ground point (x, z) (terrain_texel's return).
static func texel(x: float, z: float) -> Vector2:
	var screen := Vector2(x-z,(x+z)*SQUASH)*HALF_ROOT
	return Vector2(floorf(screen.x*TEXELS),floorf(screen.y*TEXELS))

## A texel's centre back in world metres (terrain_texel's `ground`).
static func centre(px: Vector2) -> Vector2:
	var middle := (px+Vector2(0.5,0.5))/TEXELS
	var along := middle.x/HALF_ROOT
	var toward := middle.y/HALF_ROOT/SQUASH
	return Vector2(along+toward,toward-along)*0.5

## terrain_hash: a lattice point's value in [0, 1].
static func lattice_hash(p: Vector2) -> float:
	var qx := (int(p.x)*HASH_X) & MASK_32
	var qy := (int(p.y)*HASH_Y) & MASK_32
	return float(((qx ^ qy)*HASH_X) & MASK_32)*HASH_SCALE

## terrain_value_noise: smooth value noise over unit cells.
static func value_noise(x: Vector2) -> float:
	var i := x.floor()
	var f := x-i
	f = f*f*(Vector2(3.0,3.0)-2.0*f)
	var a := lerpf(lattice_hash(i),lattice_hash(i+Vector2(1.0,0.0)),f.x)
	var b := lerpf(lattice_hash(i+Vector2(0.0,1.0)),lattice_hash(i+Vector2(1.0,1.0)),f.x)
	return lerpf(a,b,f.y)
