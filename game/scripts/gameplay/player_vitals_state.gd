class_name PlayerVitalsState
extends RefCounted
## Authoritative bounded player resources (health, rift energy, stamina).
## Only the world authority mutates this; the HUD reads projections.

const FIELDS := ["health","health_max","rift_energy","rift_energy_max","stamina","stamina_max","recovery_delay","revision"]
const DEFAULT_MAX := 100.0
const MAX_LIMIT := 10000.0
## Sprinting and sprint jumps are free (user decision 2026-09-25); stamina
## stays for later actions.
const SPRINT_COST_PER_SECOND := 0.0
const SPRINT_JUMP_COST := 0.0
## Swimming fast with the sprint key empties a full default bar in about
## SWIM_SPRINT_SECONDS (user 2026-10-23, movement package II); land
## sprinting stays free.
const SWIM_SPRINT_SECONDS := 20.0
const SWIM_SPRINT_COST_PER_SECOND := DEFAULT_MAX/SWIM_SPRINT_SECONDS
## Sprinting may only restart above this, so an empty bar cannot flicker.
const SPRINT_RESTART_MIN := 15.0
const RECOVERY_DELAY := 1.2
const RECOVERY_PER_SECOND := 22.0
const MAX_REVISION := 2147483647
## Rift energy (A2, alpha-plan §4.1): refills fully in RIFT_REFILL_SECONDS
## after a short pause following the last spend. The pause is transient (not
## saved).
const RIFT_REFILL_SECONDS := 60.0
const RIFT_RECOVERY_DELAY := 1.0

var health := DEFAULT_MAX
var health_max := DEFAULT_MAX
var rift_energy := DEFAULT_MAX
var rift_energy_max := DEFAULT_MAX
var stamina := DEFAULT_MAX
var stamina_max := DEFAULT_MAX
var recovery_delay := 0.0
var revision := 0
var sprinting := false

static func from_data(value: Variant) -> PlayerVitalsState:
	if not valid_data(value): return null
	var vitals := PlayerVitalsState.new()
	for field: String in FIELDS:
		vitals.set(field,int(value[field]) if field=="revision" else float(value[field]))
	return vitals

static func valid_data(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=FIELDS.size() or not value.has_all(FIELDS): return false
	for field: String in FIELDS:
		var number: Variant = value[field]
		if not (number is int or number is float) or not is_finite(float(number)) or float(number)<0.0: return false
	if float(value.revision)!=floor(float(value.revision)) or float(value.revision)>MAX_REVISION: return false
	for pair: Array in [["health","health_max"],["rift_energy","rift_energy_max"],["stamina","stamina_max"]]:
		var maximum := float(value[pair[1]])
		if maximum<1.0 or maximum>MAX_LIMIT or float(value[pair[0]])>maximum: return false
	return float(value.recovery_delay)<=RECOVERY_DELAY

func as_data() -> Dictionary:
	return {"health":health,"health_max":health_max,"rift_energy":rift_energy,"rift_energy_max":rift_energy_max,
		"stamina":stamina,"stamina_max":stamina_max,"recovery_delay":recovery_delay,"revision":revision}

## Advances exertion by one authority step. Returns whether sprinting is
## authorized for this step; with no stamina the fallback is walking (in
## deep water, `swimming`: the plain swim).
var rift_delay := 0.0

func exert(delta: float, wants_sprint: bool, swimming: bool = false) -> bool:
	if not is_finite(delta) or delta<=0.0 or delta>1.0: return sprinting
	_recover_rift(delta)
	var cost := SWIM_SPRINT_COST_PER_SECOND if swimming else SPRINT_COST_PER_SECOND
	var allowed := wants_sprint and (cost<=0.0 or (stamina>0.0 and (sprinting or stamina>=SPRINT_RESTART_MIN)))
	var before := [stamina,recovery_delay]
	if allowed and cost>0.0:
		stamina = maxf(0.0,stamina-cost*delta)
		recovery_delay = RECOVERY_DELAY
	elif recovery_delay>0.0:
		recovery_delay = maxf(0.0,recovery_delay-delta)
	elif stamina<stamina_max:
		stamina = minf(stamina_max,stamina+RECOVERY_PER_SECOND*delta)
	sprinting = allowed
	if before!=[stamina,recovery_delay]: _bump()
	return allowed

func _recover_rift(delta: float) -> void:
	if rift_delay>0.0:
		rift_delay = maxf(0.0,rift_delay-delta)
	elif rift_energy<rift_energy_max:
		rift_energy = minf(rift_energy_max,rift_energy+rift_energy_max/RIFT_REFILL_SECONDS*delta)
		_bump()

## Rift energy for a tool action; all or nothing, never below zero.
func try_spend_rift(cost: float) -> bool:
	if not is_finite(cost) or cost<0.0 or rift_energy<cost: return false
	if cost==0.0: return true
	rift_energy -= cost
	rift_delay = RIFT_RECOVERY_DELAY
	_bump()
	return true

## A designated strenuous action. Never spends below zero.
func try_spend_stamina(cost: float) -> bool:
	# A free action (sprint jump since 2026-09-26) always succeeds.
	if is_finite(cost) and cost==0.0: return true
	if not is_finite(cost) or cost<0.0 or stamina<cost: return false
	stamina -= cost
	recovery_delay = RECOVERY_DELAY
	_bump()
	return true

## Returns true when damage was applied.
func take_damage(amount: float) -> bool:
	if not is_finite(amount) or amount<=0.0 or health<=0.0: return false
	health = maxf(0.0,health-amount)
	_bump()
	return true

func alive() -> bool:
	return health>0.0

## A4 respawn: full health and stamina, half the rift energy.
func respawn() -> void:
	health = health_max
	rift_energy = rift_energy_max*0.5
	stamina = stamina_max
	recovery_delay = 0.0
	rift_delay = 0.0
	_bump()

## A4 home bonus: adds health and rift energy (clamped, never below zero).
func restore(health_amount: float, rift_amount: float) -> void:
	if not is_finite(health_amount) or not is_finite(rift_amount) or health<=0.0: return
	var before := [health,rift_energy]
	health = clampf(health+maxf(0.0,health_amount),0.0,health_max)
	rift_energy = clampf(rift_energy+maxf(0.0,rift_amount),0.0,rift_energy_max)
	if before!=[health,rift_energy]: _bump()

func rest() -> void:
	health = health_max
	rift_energy = rift_energy_max
	stamina = stamina_max
	recovery_delay = 0.0
	_bump()

func _bump() -> void:
	revision = revision+1 if revision<MAX_REVISION else revision
