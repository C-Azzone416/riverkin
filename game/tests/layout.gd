extends SceneTree
const Walking = preload("res://core/walking.gd")
const Model = preload("res://core/reducer.gd")
const TestPaths = preload("res://core/test_paths.gd")
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL layout: " + message)

func contrast(foreground: Color, background: Color) -> float:
	var ink = foreground.srgb_to_linear()
	var paper = background.srgb_to_linear()
	var a = ink.r * 0.2126 + ink.g * 0.7152 + ink.b * 0.0722
	var b = paper.r * 0.2126 + paper.g * 0.7152 + paper.b * 0.0722
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)

func _initialize() -> void:
	var args = OS.get_cmdline_user_args()
	var runner = TestPaths.runner_args(args)
	var scene_options = TestPaths.scene_args(args)
	if not runner.ok or not scene_options.ok or runner.save != scene_options.save or scene_options.demo != "":
		printerr("Refused unsafe test arguments; player save untouched.")
		quit(2)
		return
	call_deferred("verify_layout")

func verify_layout() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var viewport = scene.get_viewport_rect()
	check(viewport.size.is_equal_approx(Vector2(360, 800)), "phone viewport is 360x800")
	for texture_name in scene.scene_textures:
		scene.world.texture = scene.scene_textures[texture_name]
		await process_frame
		var art = scene.world.get_global_rect()
		check(art.is_equal_approx(scene.ART_RECT), texture_name + " respects requested rect after texture assignment")
		check(viewport.encloses(art), texture_name + " entire scene inside window")
		check(is_equal_approx(art.get_center().x, viewport.get_center().x), "scene centred")
		check(art.position.y >= scene.marker.get_global_rect().end.y, "art below header")
		check(art.end.y < scene.status.get_global_rect().position.y, "art above status label")
		var ratio = scene.world.size / scene.world.texture.get_size()
		check(is_equal_approx(ratio.x, ratio.y), "scene has uniform scaling")
	# Actual node geometry after assigning three wrapped lines, not layout constants.
	scene.status.text = "Bridge repaired. Turn passed to Brindle.\nSee the shared change in the village.\nThe guestbook can wait."
	await process_frame
	check(scene.status.get_line_count() == 3, "status sample wraps to three lines")
	check(scene.status.get_visible_line_count() == 3, "all three status lines visible")
	check(viewport.encloses(scene.status.get_global_rect()), "status inside window")
	check(scene.status.get_minimum_size().y <= scene.status.size.y, "status has space for three lines")
	for index in scene.buttons.size():
		var button = scene.buttons[index]
		check(viewport.encloses(button.get_global_rect()), "button inside window: " + button.text)
		check(scene.status.get_global_rect().end.y < button.get_global_rect().position.y, "status clears button: " + button.text)
		check(button.get_minimum_size().x <= button.size.x, "button text fits: " + button.text)
		for other in range(index + 1, scene.buttons.size()):
			check(not button.get_global_rect().intersects(scene.buttons[other].get_global_rect()), "buttons do not overlap")
	# Avatar bounds and tap mapping use the same transform as the artwork.
	for point in [Vector2(12,130), Vector2(110,130), Vector2(110,295), Vector2(12,295)]:
		check(scene.screen_to_world(scene.world_to_screen(point)).is_equal_approx(point), "coordinate round trip")
		for player in scene.positions:
			scene.positions[player] = point
		scene.target = point
		scene._process(0.0)
		for player in scene.sprites:
			var sprite = scene.sprites[player]
			check(scene.ART_RECT.encloses(sprite.get_global_rect()), "whole avatar inside art: " + player)
			check(sprite.size.is_equal_approx(scene.AVATAR_SIZE * (scene.ART_RECT.size / scene.WORLD_SIZE)), "avatar texture respects display size")
		var tap = InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		tap.position = scene.world_to_screen(point)
		scene._input(tap)
		check(scene.target.is_equal_approx(point), "tap matches avatar coordinates")
	# Reachability must account for every point in a segment, not just its ends.
	for bridge in [false, true]:
		check(Walking.allowed(Vector2(60, 200), bridge), "garden remains walkable")
		check(Walking.allowed(Vector2(162, 142), bridge), "bench clearing is land")
		check(not Walking.allowed(Vector2(150, 220), bridge), "river outside deck is never walkable")
		check(not Walking.segment(Vector2(110, 200), Vector2(163, 200), bridge), "cannot cut across river below bridge")
		check(Walking.segment(Walking.WEST, Walking.EAST, bridge) == bridge, "span passable only after repair")
		var crossing_route = Walking.route(Vector2(83,174), Vector2(162,142), bridge)
		check(crossing_route.is_empty() != bridge, "far bank reachable only via repaired span")
		if bridge:
			var previous = Vector2(83,174)
			for waypoint in crossing_route:
				check(Walking.segment(previous, waypoint, true), "all routed segments safe")
				previous = waypoint
			for x in range(111, 154):
				check(Walking.allowed(Vector2(x,171), true), "continuous walking surface bank to bank")
	for endpoints in [[Vector2(135,249), Vector2(162,142)], [Vector2(162,142), Vector2(135,249)]]:
		var bank_route = Walking.route(endpoints[0], endpoints[1], true)
		check(not bank_route.is_empty(), "curving-bank route found in both directions")
		var previous = endpoints[0]
		for waypoint in bank_route:
			check(Walking.segment(previous, waypoint, true), "curving-bank route has no wet segment")
			previous = waypoint
		check(previous == endpoints[1], "curving-bank route reaches requested destination")
		check(Walking.route(endpoints[0], endpoints[1], false).is_empty(), "curving-bank route needs repaired bridge")
	# Exercise real movement handlers, recovery, header and selection with valid
	# in-memory snapshots. View operations must not mutate state or write saves.
	var fresh = Model.fresh()
	var repaired = Model.reduce(fresh, "p1", {"action_version":1,"id":"view-crossing","player_id":"p1","revision":0,"project":"crossing"}).snapshot
	scene.adapter.ready = true
	scene.adapter.snapshot = fresh.duplicate(true)
	scene.reset_view()
	scene.refresh()
	check(scene.marker.text == "Garden overgrown · Bridge broken", "plain incomplete header")
	check(scene.turn_label.text == "Mica's turn · You are Mica", "turn header has no revision")
	scene.walk_to(Vector2(162,142))
	check(scene.target == scene.positions[scene.selected], "tap cannot reach far bank before repair")
	scene.walk_step(Vector2(162,142))
	check(scene.positions[scene.selected] == Vector2(55,165), "long key step cannot tunnel through river")
	scene.adapter.snapshot = repaired.duplicate(true)
	scene.refresh()
	check(scene.marker.text == "Garden overgrown · Bridge repaired", "plain repaired header")
	check(scene.buttons[3].text == "Inspect bridge", "inspection button uses bridge display name")
	scene.inspect("crossing")
	check(scene.dialog.dialog_text.begins_with("The bridge is complete."), "completed project text uses bridge display name")
	scene.dialog.hide()
	scene.guestbook()
	check(scene.dialog.dialog_text.begins_with("Bridge · turn 1"), "guestbook heading uses bridge display name")
	check(scene.dialog.dialog_text.contains(Model.NOTES.crossing), "guestbook contract note is unchanged")
	scene.dialog.hide()
	scene.walk_to(Vector2(162,142))
	for step in range(500):
		scene._process(0.02)
		check(Walking.allowed(scene.positions[scene.selected], true), "tap route keeps feet dry at each step")
	check(scene.positions[scene.selected].distance_to(Vector2(162,142)) < 0.1, "tap route reaches bench after repair")
	for player in ["p1", "p2"]:
		scene.select_player(player)
		scene._process(0.0)
		for sprite in scene.sprites.values():
			check(sprite.modulate == Color.WHITE and sprite.self_modulate == Color.WHITE, "both avatars retain original colours")
		var ring_center = scene.world_to_screen(scene.positions[player] + Vector2(1,20))
		check(scene.selection_ring.position.is_equal_approx(ring_center), "selection ring follows active avatar")
		for vertex in scene.selection_ring.points:
			check(scene.ART_RECT.has_point(ring_center + vertex), "selection ring stays within scene")
	check(Model.equal(scene.adapter.snapshot, repaired), "movement and selection leave snapshot unchanged")
	# Reset/reload of an unrepaired state cannot strand a previous visitor.
	scene.positions.p1 = Vector2(162,142)
	scene.positions.p2 = Vector2(133,171)
	scene.adapter.snapshot = fresh.duplicate(true)
	scene.refresh()
	for point in scene.positions.values():
		check(Walking.segment(point, Vector2(55,165), false), "reload recovers onto accessible west land")
	scene.reset_view()
	check(scene.positions.p1 == Vector2(55,165) and scene.positions.p2 == Vector2(83,174), "new game resets view positions")
	check(Model.equal(scene.adapter.snapshot, fresh), "recovery leaves turn snapshot unchanged")
	var garden = Model.reduce(fresh, "p1", {"action_version":1,"id":"view-garden","player_id":"p1","revision":0,"project":"garden"}).snapshot
	scene.adapter.snapshot = garden
	scene.refresh()
	check(scene.marker.text == "Garden restored · Bridge broken", "plain restored header")
	check(scene.dialog.get_theme_stylebox("panel", "AcceptDialog").bg_color == Color("f3dfb4"), "guestbook uses warm paper")
	check(scene.dialog.get_ok_button().get_theme_stylebox("normal").bg_color == Color("b8ae99"), "dialog button uses warm grey")
	for button in [scene.buttons[0], scene.dialog.get_ok_button(), scene.choice.get_ok_button()]:
		for state in {"normal":"font_color", "hover":"font_hover_color", "pressed":"font_pressed_color", "focus":"font_focus_color"}:
			var font_key = {"normal":"font_color", "hover":"font_hover_color", "pressed":"font_pressed_color", "focus":"font_focus_color"}[state]
			check(contrast(button.get_theme_color(font_key), button.get_theme_stylebox(state).bg_color) >= 4.5, "button contrast >=4.5:1: " + state)
	# Inspect real popup geometry, including the decoration above the content.
	# Opening/hiding these dialogs never confirms a choice or writes a save.
	scene.guestbook()
	await process_frame
	verify_title_bar(scene.dialog, viewport, scene.DIALOG_TITLE_HEIGHT)
	scene.dialog.hide()
	scene.look()
	await process_frame
	verify_title_bar(scene.dialog, viewport, scene.DIALOG_TITLE_HEIGHT)
	scene.dialog.hide()
	scene.inspect("crossing")
	check(scene.choice.title == "Repair bridge", "choice title uses bridge display name")
	await process_frame
	verify_title_bar(scene.choice, viewport, scene.DIALOG_TITLE_HEIGHT)
	scene.choice.hide()
	scene.reset_prompt()
	await process_frame
	for child in scene.get_children():
		if child is ConfirmationDialog and child != scene.choice:
			verify_title_bar(child, viewport, scene.DIALOG_TITLE_HEIGHT)
			child.hide()
			child.queue_free()
	print("Layout checks: %d assertions, %d failures; 360x800, four art states, three status lines, avatar bounds and taps." % [checks, failures])
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func verify_title_bar(window: Window, viewport: Rect2, height: int) -> void:
	check(window.get_theme_constant("title_height", "Window") == height, "title height is explicit")
	for key in ["embedded_border", "embedded_unfocused_border"]:
		var paper = window.get_theme_stylebox(key, "Window")
		check(paper is StyleBoxFlat and paper.expand_margin_top == height, "paper covers focused/unfocused title: " + key)
		check(paper.bg_color == Color("e7d3a0") and paper.bg_color.a == 1.0, "opaque warm title background")
		check(contrast(window.get_theme_color("title_color", "Window"), paper.bg_color) >= 4.5, "title text contrast")
		for icon_key in ["close", "close_pressed"]:
			var icon = window.get_theme_icon(icon_key, "Window")
			var image = icon.get_image()
			var visible_pixels = 0
			for y in image.get_height():
				for x in image.get_width():
					var ink = image.get_pixel(x,y)
					if ink.a > 0:
						visible_pixels += 1
						check(ink.a == 1 and contrast(ink, paper.bg_color) >= 4.5, "close icon has readable contrast")
			check(visible_pixels > 0, "close icon is visible")
			var close_rect = Rect2(Vector2(window.size.x - window.get_theme_constant("close_h_offset", "Window"), -window.get_theme_constant("close_v_offset", "Window")), icon.get_size())
			check(Rect2(0, -height, window.size.x, height).encloses(close_rect), "close icon sits on title paper")
	var frame = Rect2(Vector2(window.position) - Vector2(0,height), Vector2(window.size) + Vector2(0,height))
	check(viewport.encloses(frame), "dialog and title bar stay inside 360x800")
