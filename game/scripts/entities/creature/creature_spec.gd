class_name CreatureSpec
extends RefCounted
## A kind's immutable traits (Documentation/plan/creature-architecture.md
## section 5 and 7.3, `game/data/creatures/kinds.json`): aggression, role,
## control, allegiance, the projectile specs its attacks name and the ground
## effects it leaves (GroundEffectSpec, package 6b). They
## describe and switch nothing by themselves: behaviour stays in each kind's
## own parts. What changes (owner, faction, state) is the individual's. Read
## once and shared; a kind missing or with an unknown value is refused whole
## (null, said once).

const DATA_PATH := "res://data/creatures/kinds.json"
const SCHEMA := 1
const AGGRESSIONS: Array[String] = ["passive","neutral","hostile"]
## "" or the role a kind plays (a boss: SimTiers keeps it at full rate).
const ROLE_BOSS := "boss"
const ROLES: Array[String] = ["",ROLE_BOSS]
const CONTROLS: Array[String] = ["own","scripted"]
const ALLEGIANCES: Array[String] = ["wild","companion"]

static var _table := {}
static var _specs := {}
static var _refused := {}

var kind := ""
var aggression := "neutral"
var role := ""
var control := "own"
var allegiance := "wild"
## The projectile spec ids its attacks name (ProjectileSpec).
var throws: Array[String] = []
## The ground effect spec ids it leaves (GroundEffectSpec; what an effect
## leaves in turn is that effect's spec's, not its kind's).
var leaves: Array[String] = []
## The form of its prints in a ground layer where nothing is known of its
## feet ("print", optional: a GroundCoverPrints.FORMS key; "": the plain one).
var print_form := ""

## The spec of `kind_id` (null, said once, when it is missing or refused).
static func of(kind_id: String) -> CreatureSpec:
	if _specs.has(kind_id): return _specs[kind_id]
	if _refused.has(kind_id): return null
	var entry: Variant = _kinds().get(kind_id)
	var spec := CreatureSpec.new()
	var errors := spec._read(entry if entry is Dictionary else {},kind_id)
	if not errors.is_empty():
		_refused[kind_id] = true
		push_warning("CreatureSpec: %s refused (%s)" % [kind_id,", ".join(errors)])
		return null
	_specs[kind_id] = spec
	return spec

static func _kinds() -> Dictionary:
	if _table.is_empty() and FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary and int(parsed.get("schema_version",0))==SCHEMA and parsed.get("kinds") is Dictionary: _table = parsed.kinds
	return _table

## Whether its attacks name the projectile spec `spec_id`.
func throws_spec(spec_id: String) -> bool:
	return throws.has(spec_id)

## Whether it leaves the ground effect spec `spec_id`.
func leaves_spec(spec_id: String) -> bool:
	return leaves.has(spec_id)

func _read(entry: Dictionary, kind_id: String) -> PackedStringArray:
	if entry.is_empty(): return PackedStringArray(["no entry"])
	var errors := PackedStringArray()
	kind = kind_id
	aggression = str(entry.get("aggression",""))
	role = str(entry.get("role",""))
	control = str(entry.get("control",""))
	allegiance = str(entry.get("allegiance",""))
	if not AGGRESSIONS.has(aggression): errors.append("aggression %s" % aggression)
	if not ROLES.has(role): errors.append("role %s" % role)
	if not CONTROLS.has(control): errors.append("control %s" % control)
	if not ALLEGIANCES.has(allegiance): errors.append("allegiance %s" % allegiance)
	for spec_id: Variant in entry.get("throws",[]):
		if ProjectileSpec.of(str(spec_id))==null: errors.append("throws %s, no such projectile" % str(spec_id))
		else: throws.append(str(spec_id))
	for spec_id: Variant in entry.get("leaves",[]):
		if GroundEffectSpec.of(str(spec_id))==null: errors.append("leaves %s, no such ground effect" % str(spec_id))
		else: leaves.append(str(spec_id))
	print_form = str(entry.get("print",""))
	if not print_form.is_empty() and not GroundCoverPrints.FORMS.has(print_form): errors.append("print %s, no such form" % print_form)
	return errors
