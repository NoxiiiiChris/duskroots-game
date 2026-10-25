extends SceneTree
## The rift tool's words over the player (Documentation/plan/speech-bubbles.md
## §4, user 2026-10-24/25): a tool message goes once to the speech bubble over
## the player for RiftTool.MESSAGE_SECONDS and the HUD does not draw it; a
## discovery (new material, shape, piece, recipe, find) and the mode or layer
## hint after a switch stay in the HUD, as does a message no bubble can show
## (no art, no player). The matter flashes stay in the HUD.

const STOCK := {"earth":40}
const HUD_TEST := preload("res://tests/test_mode_wheel.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## The tool on its own plot without a world, its app holding `player` (the
## mode wheel test's fakes).
func _tool(player: Node3D) -> RiftTool:
	var tool: RiftTool = HUD_TEST.PlotTool.new()
	var app: Node = HUD_TEST.FakeApp.new()
	root.add_child(app)
	app.session.world.memory.credit(STOCK)
	for shape: String in RiftTool.TEMPLATES: app.session.world.memory.learn_shape(shape)
	app.player = player
	if player!=null: app.add_child(player)
	tool.app = app
	tool.dial.tool = tool
	tool.fight.tool = tool
	tool.magic.tool = tool
	app.add_child(tool)
	tool.set_process(false)
	tool.set_process_input(false)
	tool.dial.sync()
	return tool

func run() -> void:
	DuskrootLocale.forced = "de"
	DuskrootLocale.apply("de")
	var made: Array = preload("res://tests/test_world_bubble.gd").fixture()
	var art := BubbleArt.from_data(made[0],made[1])
	var player := Node3D.new()
	var tool := _tool(player)
	var bubbles := OverheadBubbles.of(player,OverheadBubbles.PLAYER_HEAD)
	bubbles.bubble.art = art
	var hud := ModeWheelHud.new()
	hud.configure(tool)
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.FIGHT))
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.BUILD))
	tool.wheel.switch_layer(1)
	hud.step(0.0)
	check(tool.wheel.hint_left>0.0 and not bubbles.showing(),"a mode or layer switch keeps its hint in the HUD, the bubble stays empty")
	tool.say(DuskrootLocale.t("TOOL_PICK_NONE"))
	hud.step(0.0)
	check(hud.message_in_bubble and " ".join(bubbles.bubble.lines)==DuskrootLocale.t("TOOL_PICK_NONE"),"a tool message goes to the player's bubble")
	check(bubbles.bubble.closes-bubbles.bubble.appeared==ceili(RiftTool.MESSAGE_SECONDS*1000.0/InteractPrompt.BEAT_MS),"for the message's time")
	var learned := DuskrootLocale.t("TOOL_LEARNED_MATERIAL") % DuskrootLocale.t("MAT_CLAY")
	tool.say(learned,false)
	hud.step(0.0)
	check(not hud.message_in_bubble and tool.message==learned and " ".join(bubbles.bubble.lines)==DuskrootLocale.t("TOOL_PICK_NONE"),"a discovery stays in the HUD and leaves the bubble as it was")
	tool.say(DuskrootLocale.t("TOOL_NO_ENERGY"))
	hud.step(0.0)
	check(hud.message_in_bubble and " ".join(bubbles.bubble.lines)==DuskrootLocale.t("TOOL_NO_ENERGY"),"the next tool message goes to the bubble again")
	# The HUD carried into another space: the new tool's first message goes to
	# the bubble although its counter equals the old tool's.
	var next := _tool(null)
	next.app.player = player
	hud.configure(next)
	check(not hud.message_in_bubble,"a new tool starts with nothing of the old one in the bubble")
	for i in range(tool.message_serial-1): next.say("x")
	next.say(DuskrootLocale.t("TOOL_GRID_ON"))
	check(next.message_serial==tool.message_serial,"both tools have said as many messages")
	hud.step(0.0)
	check(hud.message_in_bubble and " ".join(bubbles.bubble.lines)==DuskrootLocale.t("TOOL_GRID_ON"),"its message still reaches the bubble")
	# Without a bubble that can show them, the HUD keeps hint and message.
	var bare := _tool(null)
	var bare_hud := ModeWheelHud.new()
	bare_hud.configure(bare)
	bare.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.FIGHT))
	bare.say(DuskrootLocale.t("TOOL_PICK_NONE"))
	bare_hud.step(0.0)
	check(not bare_hud.message_in_bubble,"without a player the HUD keeps the message")
	var artless := Node3D.new()
	var plain := _tool(artless)
	OverheadBubbles.of(artless,OverheadBubbles.PLAYER_HEAD).bubble.art = null
	var plain_hud := ModeWheelHud.new()
	plain_hud.configure(plain)
	plain.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	plain.say(DuskrootLocale.t("TOOL_PICK_NONE"))
	plain_hud.step(0.0)
	check(not plain_hud.message_in_bubble,"without bubble art the HUD keeps it too")
	for made_hud: ModeWheelHud in [hud,bare_hud,plain_hud]: made_hud.free()
	await process_frame
	print("BUBBLE ROUTING TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
