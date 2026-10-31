class_name AppInput
extends RefCounted
## The application's unhandled input, in its order: open menus, the session,
## then what the figure does in play, then the pause menu.

var app: DuskrootApp

func _init(host: DuskrootApp) -> void:
	app = host

func route(event: InputEvent) -> void:
	if app.settings_menu!=null and app.settings_menu.is_open():
		if event.is_action_pressed("menu"):
			app.settings_menu.back()
			app.get_viewport().set_input_as_handled()
		return
	if app.world_menu!=null and app.world_menu.is_open():
		if event.is_action_pressed("menu"):
			app.world_menu.back()
			app.get_viewport().set_input_as_handled()
		return
	if app.session.handle_input(event):
		app.get_viewport().set_input_as_handled()
		return
	if app.started and not app.menu_open:
		if app.riftweave!=null and app.riftweave.is_open(): return   # the screen owns the input
		if event.is_action_pressed("riftweave") and not app.panel_open():
			if app.riftweave!=null and app.riftweave.open(): app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("jump"):
			app.player_input.press(PlayerIntent.JUMP)
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and app.base!=null and app.base.interact():
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and app.mobs!=null and app.mobs.interact():
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and app.spaces.interact():
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and app.near_trace!=null and is_instance_valid(app.near_trace) and app.tool!=null \
				and app.tool.read_trace(app.player.actor_id,str(app.near_trace.get_meta("ancient",""))):
			app.player.clips.play_gesture("interact")
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sit"):
			app.player_input.press(PlayerIntent.SIT)
			app.get_viewport().set_input_as_handled()
			return
		# V tapped waves, V held opens the emote wheel; its release decides (EmoteWheel).
		if event.is_action_pressed("emote_wave"):
			app.emote_wheel.night = app.session.night_now()
			app.emote_wheel.press()
			app.get_viewport().set_input_as_handled()
			return
		if event.is_action_released("emote_wave"):
			var choice := app.emote_wheel.release()
			if choice==EmoteWheel.WAVE: app.player.clips.play_gesture("wave")
			elif not choice.is_empty(): app.session.send_emote(choice)
			app.get_viewport().set_input_as_handled()
			return
		var zoom := InputBindings.zoom_step(event)
		if zoom!=0:
			app.camera_rig.zoom_by(AppCamera.ZOOM_STEP*zoom)
			app.get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("menu") and app.started:
		app.audio.play(&"sfx_ui_menu_close" if app.menu_open else &"sfx_ui_menu_open")
		if app.menu_open:
			app.resume()
		else:
			app.show_menu()
		app.get_viewport().set_input_as_handled()
