class_name PlayerFall
extends RefCounted
## Follows the player's body through the air and reports its fall when it
## comes down (the player's `fell` signal): the height from the highest
## point of its time in the air to the landing. What that costs is the
## vitals authority's to decide (FallDamage, DuskrootSession). A figure
## that is dying, arriving or shown in the lab does not fall; a body that
## was set down somewhere else starts afresh (forget).

## The owning player (player.gd has no class_name, so it stays untyped).
var player
# The highest the feet have been since the body left the ground (NAN on it).
var _top := NAN

func _init(owner: CharacterBody3D) -> void:
	player = owner

## The body was moved by something other than its own motion (a respawn, a
## ladder, a bed, the streaming guard): its time in the air does not count.
func forget() -> void:
	_top = NAN

## Called every physics frame after the body has moved.
func watch() -> void:
	if player.fate.active() or player.showcase_active:
		_top = NAN
	elif not player.grounded():
		_top = player.position.y if is_nan(_top) else maxf(_top,player.position.y)
	elif not is_nan(_top):
		var height: float = _top-player.position.y
		_top = NAN
		if height>0.0: player.fell.emit(height)
