class_name MovementUnlocks
extends RefCounted
## The movement modes a player body may use beyond walking, jumping and
## swimming (movement package II, user 2026-10-01 and 2026-10-24): the
## ledge pull-up by tiers (PlayerLedge) and the glide (PlayerGlide). Both
## stay locked until the energy tree's Body/Movement branch (A6) unlocks
## them; until then only the test switch opens them (TEST_SWITCH on the
## command line after `--`, or a test that sets them). Serialisable state
## of the body's owner, never saved by the body itself.

## The command-line switch that opens every mode for a play test.
const TEST_SWITCH := "--movement-unlocks"
## Pull-up tiers there are (PlayerLedge.TIER_HEIGHTS).
const MAX_TIER := 3
const FIELDS := ["pullup_tier","glide"]

## The highest pull-up tier unlocked (0: none).
var pullup_tier := 0
## The glide is unlocked.
var glide := false

## Everything open (the test switch, tests).
static func all() -> MovementUnlocks:
	var open := MovementUnlocks.new()
	open.pullup_tier = MAX_TIER
	open.glide = true
	return open

## What the test switch opens: everything with it on the command line,
## else nothing.
static func from_switch() -> MovementUnlocks:
	return all() if TEST_SWITCH in OS.get_cmdline_user_args() else MovementUnlocks.new()

func as_data() -> Dictionary:
	return {"pullup_tier":pullup_tier,"glide":glide}

## Null for anything but a whole, valid record.
static func from_data(value: Variant) -> MovementUnlocks:
	if not value is Dictionary or value.size()!=FIELDS.size() or not value.has_all(FIELDS): return null
	var tier: Variant = value.pullup_tier
	if not (tier is int or tier is float) or not is_finite(float(tier)) or int(tier)!=float(tier) or int(tier)<0 or int(tier)>MAX_TIER: return null
	if not value.glide is bool: return null
	var unlocks := MovementUnlocks.new()
	unlocks.pullup_tier = int(tier)
	unlocks.glide = value.glide
	return unlocks
