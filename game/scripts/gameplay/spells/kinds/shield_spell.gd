class_name ShieldSpell
extends HeldSpell
## A shield (the Rissschild, spells.md §2): while held a dome of rune cells
## stands round the figure (user 2026-10-17); it catches the one hit that
## reaches it from any side (SpellAuthority.guard: a parry inside its window
## throws the attacker back or sends a projectile back) and breaks.

## The hit is caught: a parry inside the window from raising, else a block;
## either way the shield breaks (SpellAuthority.catch ends it atomically).
func guard(spells: SpellAuthority, actor: String, cast: Dictionary) -> String:
	var answer := SpellAuthority.GUARD_PARRY if float(cast.held)<=spec.value("parry_window_s") else SpellAuthority.GUARD_BLOCK
	spells.catch(actor,cast,answer)
	return answer

func hold_frame(magic: RiftToolMagic, cast: Dictionary, _delta: float) -> void:
	magic.fx.shield(magic.tool.app.player.global_position,str(cast.element),magic.body().heading)

func ended(magic: RiftToolMagic, _cast: Dictionary, how: End) -> void:
	var broken := how==End.BROKEN
	if broken: magic.body().let_go(Callable())
	else: magic.body().finish()
	var spells := magic.authority()
	var answer: String = spells.guarded(magic.tool.actor()) if spells!=null else SpellAuthority.GUARD_NONE
	magic.fx.end_shield(broken,answer)
	# A parry is a strong hit: the world holds a beat (user 2026-10-24).
	if broken and answer==SpellAuthority.GUARD_PARRY: hold_hit(magic)
