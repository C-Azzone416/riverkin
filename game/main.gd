extends Control
const Adapter = preload("res://core/local_adapter.gd")
const Model = preload("res://core/reducer.gd")
const Walking = preload("res://core/walking.gd")
const TestPaths = preload("res://core/test_paths.gd")
const DIALOG_TITLE_HEIGHT = 32
const ENGINE_PIN = "4.8.stable.official.6b1d9928d"
const NAMES = {"p1": "Mica", "p2": "Brindle"}
const PROJECT_LABELS = {"garden": "Garden", "crossing": "Bridge"}
# Uniform 3/2 scale of the 180x320 logical art (3/4 of the PNG).
const ART_RECT = Rect2(45, 90, 270, 480)
const WORLD_SIZE = Vector2(180, 320)
const AVATAR_SIZE = Vector2(24, 30)
const AVATAR_ORIGIN = Vector2(11, 5)
const WALK_MIN = Walking.MIN
const WALK_MAX = Walking.MAX
var adapter
var selected := "p1"
var positions = {"p1": Vector2(55, 165), "p2": Vector2(83, 174)}
var target = Vector2(55, 165)
var route: Array[Vector2] = []
var selection_ring: Line2D
var scene_textures: Dictionary = {}
var avatar_textures: Dictionary = {}
var buttons: Array[Button] = []
var world: TextureRect
var sprites: Dictionary = {}
var turn_label: Label
var marker: Label
var status: Label
var dialog: AcceptDialog
var choice: ConfirmationDialog
var pending: Dictionary = {}
var test_mode := false
var screenshot_dir := ""
var demo_stage := ""
var elapsed := 0.0
var captured := false
var note_ready := true

func paper_style(fill: String, border := "725043") -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func close_icon() -> ImageTexture:
	# Original continuous dark X, with transparent padding inside its hit area.
	var image = Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for i in range(3, 11):
		for thickness in range(2):
			image.set_pixel(i, i + thickness, Color("362e2b"))
			image.set_pixel(i, 13 - i + thickness, Color("362e2b"))
	return ImageTexture.create_from_image(image)

func apply_palette() -> void:
	theme = Theme.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill = {"normal": "b8ae99", "hover": "cdc1a8", "pressed": "a59b87", "disabled": "d3c9b6", "focus": "cdc1a8"}[state]
		theme.set_stylebox(state, "Button", paper_style(fill))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		theme.set_color(state, "Button", Color("362e2b") if state in ["font_pressed_color", "font_focus_color"] else Color("493d3b"))
	theme.set_color("font_color", "Label", Color("493d3b"))
	theme.set_stylebox("panel", "AcceptDialog", paper_style("f3dfb4"))
	theme.set_stylebox("panel", "PopupPanel", paper_style("f3dfb4"))
	theme.set_constant("title_height", "Window", DIALOG_TITLE_HEIGHT)
	theme.set_constant("close_h_offset", "Window", 20)
	theme.set_constant("close_v_offset", "Window", 24)
	theme.set_font_size("title_font_size", "Window", 16)
	for border in ["embedded_border", "embedded_unfocused_border"]:
		var paper = paper_style("e7d3a0")
		# Window draws this style around content; expand upward to cover the title.
		paper.expand_margin_top = DIALOG_TITLE_HEIGHT
		theme.set_stylebox(border, "Window", paper)
	var close = close_icon()
	theme.set_icon("close", "Window", close)
	theme.set_icon("close_pressed", "Window", close)
	theme.set_color("title_color", "Window", Color("493d3b"))
	theme.set_color("title_outline_modulate", "Window", Color.TRANSPARENT)

func label_at(text: String, rect: Rect2, font_size := 15) -> Label:
	var item = Label.new()
	item.text = text
	item.position = rect.position
	item.size = rect.size
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", Color("493d3b"))
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(item)
	return item

func button_at(text: String, rect: Rect2, callback: Callable) -> Button:
	var item = Button.new()
	item.text = text
	item.position = rect.position
	item.size = rect.size
	item.add_theme_font_size_override("font_size", 14)
	item.pressed.connect(callback)
	buttons.append(item)
	add_child(item)
	return item

func texture_file(name: String, avatar := false) -> ImageTexture:
	# Reading raw PNGs needs no .godot import cache, including on first launch.
	var image = Image.load_from_file("res://art/" + name + ".png")
	if avatar:
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).to_html(false) == "f3dfb4":
					image.set_pixel(x, y, Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)

func _ready() -> void:
	var engine = Engine.get_version_info()
	if engine.major != 4 or engine.minor != 8 or engine.patch != 0 or engine.status != "stable" or engine.build != "official" or not engine.hash.begins_with("6b1d9928d"):
		OS.alert("Riverkin requires Godot " + ENGINE_PIN, "Engine version")
		get_tree().quit(2)
		return
	var options = TestPaths.scene_args(OS.get_cmdline_user_args())
	if not options.ok:
		printerr("Refused unsafe test arguments; player save untouched.")
		set_process(false)
		set_process_input(false)
		get_tree().quit(2)
		return
	test_mode = options.test_mode
	demo_stage = options.demo
	screenshot_dir = options.capture
	adapter = Adapter.new(options.save)
	apply_palette()
	RenderingServer.set_default_clear_color(Color("fff0ce"))
	label_at("RIVERKIN  ·  the old inn", Rect2(18, 8, 324, 25), 20)
	turn_label = label_at("", Rect2(18, 36, 324, 24), 16)
	marker = label_at("", Rect2(18, 61, 324, 24), 13)
	world = TextureRect.new()
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_SCALE
	world.position = ART_RECT.position
	world.size = ART_RECT.size
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)
	for name in ["before", "garden-restored", "crossing-repaired", "both-done"]:
		scene_textures[name] = texture_file(name)
	selection_ring = Line2D.new()
	selection_ring.width = 2.0
	selection_ring.default_color = Color("493d3b")
	selection_ring.closed = true
	for i in 24:
		var angle = TAU * i / 24.0
		selection_ring.add_point(Vector2(cos(angle) * 10, sin(angle) * 4) * (ART_RECT.size / WORLD_SIZE))
	add_child(selection_ring)
	avatar_textures.p1 = texture_file("mica", true)
	avatar_textures.p2 = texture_file("brindle", true)
	for player in ["p1", "p2"]:
		var sprite = TextureRect.new()
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_SCALE
		sprite.texture = avatar_textures[player]
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.size = AVATAR_SIZE * (ART_RECT.size / WORLD_SIZE)
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sprite)
		sprites[player] = sprite
	status = label_at("", Rect2(18, 578, 324, 66), 14)
	status.max_lines_visible = 3
	status.clip_text = true
	status.add_theme_constant_override("line_spacing", 1)
	button_at("Be Mica", Rect2(18, 653, 156, 36), func(): select_player("p1"))
	button_at("Be Brindle", Rect2(186, 653, 156, 36), func(): select_player("p2"))
	button_at("Inspect garden", Rect2(18, 695, 156, 38), func(): inspect("garden"))
	button_at("Inspect bridge", Rect2(186, 695, 156, 38), func(): inspect("crossing"))
	button_at("Look", Rect2(18, 739, 74, 38), look)
	button_at("Guestbook", Rect2(98, 739, 112, 38), guestbook)
	button_at("New game", Rect2(216, 739, 126, 38), reset_prompt)
	label_at("Tap the ground or use arrow keys to walk, any time.", Rect2(18, 780, 324, 20), 12)
	dialog = AcceptDialog.new()
	dialog.theme = theme
	dialog.title = "The old inn"
	dialog.min_size = Vector2i(320, 160)
	dialog.dialog_autowrap = true
	add_child(dialog)
	choice = ConfirmationDialog.new()
	choice.theme = theme
	choice.min_size = Vector2i(320, 240)
	choice.dialog_autowrap = true
	choice.get_ok_button().text = "Confirm · Uses your turn"
	choice.confirmed.connect(confirm_choice)
	add_child(choice)
	var loaded = adapter.load_save()
	if loaded.status == "loaded":
		status.text = "Welcome back. Your saved turn is kept."
	else:
		status.text = "Save: %s. Choose New game to begin or reset intentionally." % loaded.reason
	refresh()
	if demo_stage != "" and test_mode:
		call_deferred("demo")

func select_player(player: String) -> void:
	selected = player
	target = positions[player]
	route.clear()
	status.text = "You are %s. Walk, look, or inspect freely." % NAMES[player]
	refresh()

func refresh() -> void:
	var state = adapter.snapshot.state if adapter.ready else Model.fresh().state
	var garden_done = state.projects.garden == "complete"
	var crossing_done = state.projects.crossing == "complete"
	world.texture = scene_textures["both-done" if garden_done and crossing_done else ("garden-restored" if garden_done else ("crossing-repaired" if crossing_done else "before"))]
	turn_label.text = "%s's turn · You are %s" % [NAMES[state.active_player_id], NAMES[selected]] if adapter.ready else "No save loaded · Choose New game"
	marker.text = "Garden %s · Bridge %s" % ["restored" if garden_done else "overgrown", "repaired" if crossing_done else "broken"]
	recover_positions()

func inspect(project: String) -> void:
	if not adapter.ready:
		status.text = "Load a valid save or intentionally start a New game first."
		return
	var state = adapter.snapshot.state
	if state.projects[project] == "complete":
		dialog.title = "A shared change"
		dialog.dialog_text = "The %s is complete. Enjoy it freely; the other project stays available." % PROJECT_LABELS[project].to_lower()
		dialog.popup_centered()
		return
	pending = {"action_version": 1, "id": "choice-%d-%s-%s" % [state.revision, selected, project], "player_id": selected, "revision": state.revision, "project": project}
	choice.title = "Restore garden" if project == "garden" else "Repair bridge"
	choice.dialog_text = "%s holds the turn. You are %s.\n\n%s\n\nUses your turn. The turn passes automatically.\nThe other project remains available." % [NAMES[state.active_player_id], NAMES[selected], "Make room for roots and a path between the beds." if project == "garden" else "Join the two banks with a continuous timber deck."]
	choice.popup_centered()

func confirm_choice() -> void:
	if pending.is_empty():
		return
	var result = adapter.submit(selected, pending)
	if result.status == "applied":
		status.text = "%s %s. Turn passed to %s.\nSee the change here; the guestbook can wait." % ["Garden" if result.project == "garden" else "Bridge", "restored" if result.project == "garden" else "repaired", NAMES[result.next_player_id]]
		note_ready = false
		get_tree().create_timer(1.2).timeout.connect(func(): note_ready = true)
	elif result.reason == "off_turn":
		status.text = "Refused · off turn. %s still holds the turn.\nYou can keep walking and looking." % NAMES[adapter.snapshot.state.active_player_id]
	else:
		status.text = "Refused · %s. Reload before retry if storage is uncertain." % result.reason
	refresh()

func look() -> void:
	dialog.title = "Aunt Sylvie's gift"
	dialog.dialog_text = "Aunt Sylvie left us her old inn, a quiet garden, and a guestbook.\n\nThe river shines below the mountains. There is room to wander.\n\nWalk and look any time. Only a confirmed project uses a turn."
	dialog.popup_centered()

func guestbook() -> void:
	if not adapter.ready:
		return
	if not note_ready:
		status.text = "Take a moment to see the shared change in the village."
		return
	dialog.title = "The guestbook"
	var notes = adapter.snapshot.state.guestbook
	dialog.dialog_text = "The pages are waiting. No need to hurry." if notes.is_empty() else ""
	for note in notes:
		dialog.dialog_text += "%s · turn %d\n%s\n\n" % [PROJECT_LABELS[note.project], note.revision, note.text]
	dialog.popup_centered()

func reset_prompt() -> void:
	var reset = ConfirmationDialog.new()
	reset.theme = theme
	reset.title = "Start a new village?"
	reset.dialog_text = "This deliberately replaces this local save.\nBoth projects and the guestbook start fresh.\nMica holds the first turn."
	reset.min_size = Vector2i(320, 170)
	reset.dialog_autowrap = true
	reset.get_ok_button().text = "Replace save · New game"
	reset.confirmed.connect(func():
		var result = adapter.new_save()
		pending = {}
		selected = "p1"
		if result.status == "loaded":
			reset_view()
		status.text = "Aunt Sylvie left us the old inn.\nThe garden and guestbook are ours too.\nWalk and look as long as you like." if result.status == "loaded" else "Save refused: " + result.reason
		refresh()
		reset.queue_free())
	reset.canceled.connect(reset.queue_free)
	add_child(reset)
	reset.popup_centered()

func reset_view() -> void:
	positions = {"p1": Vector2(55, 165), "p2": Vector2(83, 174)}
	target = positions[selected]
	route.clear()

func bridge_ready() -> bool:
	return adapter.ready and adapter.snapshot.state.projects.crossing == "complete"

func recover_positions() -> void:
	# Positions are view-only and may reset on reload/reset. Never strand someone
	# across a crossing that no longer exists, even if their feet are on far land.
	var bridge = bridge_ready()
	for player in positions:
		if not Walking.allowed(positions[player], bridge) or (not bridge and not Walking.segment(positions[player], Vector2(55, 165), false)):
			positions[player] = Vector2(55, 165) if player == "p1" else Vector2(83, 174)
	if not Walking.allowed(target, bridge) or (not bridge and route.size() > 0):
		target = positions[selected]
		route.clear()

func walk_to(point: Vector2) -> void:
	var requested = Walking.route(positions[selected], point, bridge_ready())
	if not requested.is_empty():
		route = requested
		target = route.pop_front()

func walk_step(destination: Vector2) -> void:
	if Walking.segment(positions[selected], destination, bridge_ready()):
		positions[selected] = destination
	else:
		target = positions[selected]
		route.clear()

func world_to_screen(point: Vector2) -> Vector2:
	return ART_RECT.position + point * (ART_RECT.size / WORLD_SIZE)

func screen_to_world(point: Vector2) -> Vector2:
	return (point - ART_RECT.position) * (WORLD_SIZE / ART_RECT.size)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and ART_RECT.has_point(event.position) and not choice.visible and not dialog.visible:
		walk_to(screen_to_world(event.position).clamp(WALK_MIN, WALK_MAX))

func _process(delta: float) -> void:
	var direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO and not choice.visible and not dialog.visible:
		route.clear()
		target = (positions[selected] + direction * 55 * delta).clamp(WALK_MIN, WALK_MAX)
	walk_step(positions[selected].move_toward(target, delta * 55))
	if positions[selected].is_equal_approx(target) and not route.is_empty():
		target = route.pop_front()
	for player in sprites:
		sprites[player].position = world_to_screen(positions[player] - AVATAR_ORIGIN)
		sprites[player].modulate = Color.WHITE
	selection_ring.position = world_to_screen(positions[selected] + Vector2(1, 20))
	if demo_stage != "" and test_mode and not captured:
		elapsed += delta
		if elapsed > 2.0:
			captured = true
			capture()

# Deterministic capture harness: only enabled with an explicitly separate save.
# These call the real scene callbacks and production adapter, not a mock renderer.
func demo() -> void:
	if not test_mode or not TestPaths.isolated(adapter.path):
		get_tree().quit(2)
		return
	if demo_stage != "reopened":
		adapter.new_save()
		reset_view()
		status.text = "Aunt Sylvie left us the old inn.\nThe garden and guestbook are ours too.\nChoose a project whenever you like."
	refresh()
	if demo_stage in ["garden-before", "crossing-before"]:
		inspect("garden" if demo_stage == "garden-before" else "crossing")
	elif demo_stage in ["garden-after", "crossing-after", "turn-passed"]:
		inspect("crossing" if demo_stage == "crossing-after" else "garden")
		choice.hide()
		confirm_choice()
		if demo_stage == "turn-passed":
			select_player("p2")
			status.text = "Turn passed to Brindle. The garden is restored.\nThe bridge is still available."
	elif demo_stage == "off-turn":
		select_player("p2")
		inspect("garden")
		choice.hide()
		confirm_choice()
	elif demo_stage == "reopened":
		status.text = "Closed and reopened · Brindle's saved turn kept.\nThe garden is restored; bridge stays available."

func capture() -> void:
	if screenshot_dir != "":
		await RenderingServer.frame_post_draw
		var error = get_viewport().get_texture().get_image().save_png(screenshot_dir.path_join(demo_stage + ".png"))
		print("Screenshot ", demo_stage, ": ", error)
	get_tree().quit()
