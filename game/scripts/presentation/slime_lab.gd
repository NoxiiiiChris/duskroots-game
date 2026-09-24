extends Node3D
## Isolated authoring scene. No main-world, player, registry or save mutation.
const Motion = preload("res://scripts/gameplay/slime_motion.gd")
var slime: SlimeMotion
var camera := Camera3D.new()
var panel := VBoxContainer.new()
var status := Label.new()
var directions := OptionButton.new()
var clips := OptionButton.new()
var paused_button := Button.new()
var target := Node3D.new()
var hit_count := 0
var chosen_clip := "idle"
var interactive := false

func _ready() -> void:
	# The lab's 1x/2x/4x controls refer to physical viewport pixels. The main
	# project's 1440-to-window canvas stretch would otherwise yield fractional zoom.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().content_scale_size = Vector2i.ZERO
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color(0.19,0.21,0.25)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color.WHITE
	settings.ambient_light_energy = 1.0
	environment.environment = settings
	add_child(environment)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(6,5,6)
	add_child(camera)
	camera.look_at(Vector3(0,.6,0))
	camera.current = true
	set_zoom(4)
	var floor_body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20,.2,20)
	var collision := CollisionShape3D.new()
	collision.shape = box
	collision.position.y = -.1
	floor_body.add_child(collision)
	add_child(floor_body)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20,20)
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(.30,.32,.36)
	mesh.material_override = material
	add_child(mesh)
	slime = Motion.new()
	add_child(slime)
	slime.locomotion_enabled = false
	slime.contact_hit.connect(func(_node: Node3D): hit_count += 1)
	add_child(target)
	target.position = CardinalFacing.screen_to_world(Vector2(0,-1.5))
	var target_mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = .12
	cylinder.bottom_radius = .12
	cylinder.height = .65
	target_mesh.mesh = cylinder
	target_mesh.position.y = .325
	target.add_child(target_mesh)
	slime.contact_targets.append(target)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var backdrop := PanelContainer.new()
	backdrop.position = Vector2(16,16)
	backdrop.custom_minimum_size.x = 280
	canvas.add_child(backdrop)
	backdrop.add_child(panel)
	var lab_theme := Theme.new()
	lab_theme.default_font = load("res://art/fonts/Rubik.ttf")
	panel.theme = lab_theme
	panel.add_theme_constant_override("separation",8)
	var title := Label.new()
	title.text = "SLIME · ANIMATION LAB"
	title.add_theme_font_size_override("font_size",20)
	panel.add_child(title)
	for clip in ["idle","walk","attack","death"]: clips.add_item(clip)
	panel.add_child(clips)
	clips.item_selected.connect(func(i: int): select_clip(clips.get_item_text(i)))
	for direction in slime.data.directions: directions.add_item(direction)
	panel.add_child(directions)
	directions.item_selected.connect(func(i: int): slime.facing=directions.get_item_text(i); slime.render_pose())
	paused_button.text = "Pause"
	panel.add_child(paused_button)
	paused_button.pressed.connect(func(): slime.paused=not slime.paused; paused_button.text="Weiter" if slime.paused else "Pause")
	button("Einzelbild weiter",step_frame)
	button("Clip neu starten",func(): select_clip(chosen_clip))
	var colors := OptionButton.new()
	for label in ["Graustufen","Moosgrün","Violett","Kupfer"]: colors.add_item(label)
	panel.add_child(colors)
	colors.item_selected.connect(func(i: int): slime.tint=[Color.WHITE,Color(.45,1,.60),Color(.85,.50,1),Color(1,.68,.38)][i]; slime.render_pose())
	var zoom := OptionButton.new()
	for label in ["1× nativ","2× NN","4× NN"]: zoom.add_item(label)
	zoom.selected = 2
	panel.add_child(zoom)
	zoom.item_selected.connect(func(i: int): set_zoom([1,2,4][i]))
	button("Bewegung testen (WASD)",func(): interactive=true; slime.locomotion_enabled=true; reset_actor())
	button("Angriff (Leertaste)",attack)
	button("Tod jetzt (K)",func(): slime.kill())
	button("Zurücksetzen (R)",reset_actor)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(270,110)
	panel.add_child(status)
	select_clip("idle")

func button(label: String,callback: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.pressed.connect(callback)
	panel.add_child(b)

func set_zoom(factor: int) -> void:
	camera.size = get_viewport().get_visible_rect().size.y*Motion.PIXEL_SIZE/float(factor)

func select_clip(clip: String) -> void:
	chosen_clip = clip
	clips.select(["idle","walk","attack","death"].find(clip))
	directions.select(slime.data.directions.find(slime.facing))
	interactive = false
	target.visible = false
	slime.dead = false
	slime.falling_after_death = false
	slime.height_px = 0
	slime.moving = clip=="walk"
	slime.locomotion_enabled = false
	slime.preview_loop = clip=="attack"
	slime.begin(clip)
	if clip=="death": slime.dead=true

func reset_actor() -> void:
	slime.global_position = Vector3.ZERO
	slime.dead = false
	slime.falling_after_death = false
	slime.height_px = 0
	slime.attack_pending = false
	slime.moving = false
	slime.paused = false
	slime.preview_loop = false
	slime.begin("idle")
	hit_count = 0
	paused_button.text = "Pause"

func step_frame() -> void:
	slime.paused = true
	paused_button.text = "Weiter"
	var i: int = (slime.frame_at(slime.time_ms)+1)%slime.data.timing_ms[slime.state].size()
	slime.time_ms = 0
	for n in i: slime.time_ms += float(slime.data.timing_ms[slime.state][n])
	slime.height_px = slime.sample_height(slime.time_ms)
	slime.render_pose()

func attack() -> void:
	interactive = true
	target.visible = true
	slime.locomotion_enabled = true
	slime.preview_loop = false
	var direction := target.global_position-slime.global_position
	slime.request_attack(direction)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_SPACE: attack()
		elif event.keycode==KEY_K: slime.kill()
		elif event.keycode==KEY_R: reset_actor()

func _physics_process(_delta: float) -> void:
	if slime==null: return
	if interactive:
		var input := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		slime.request_walk(CardinalFacing.screen_to_world(Vector2(input.x,input.z)))
	status.text = "%s · %s\nFrame %02d · %.0f ms\nHöhe %.1f px · Treffer %d\n%s" % [slime.state,slime.facing,slime.visual.frame,slime.time_ms,slime.height_px,hit_count,"Logisch tot" if slime.dead else "Bereit"]
