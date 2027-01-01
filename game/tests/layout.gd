extends SceneTree
const TestPaths = preload("res://core/test_paths.gd")
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL layout: " + message)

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
	scene.status.text = "Crossing repaired. Turn passed to Brindle.\nSee the shared change in the village.\nThe guestbook can wait."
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
	for point in [scene.WALK_MIN, Vector2(scene.WALK_MAX.x, scene.WALK_MIN.y), scene.WALK_MAX, Vector2(scene.WALK_MIN.x, scene.WALK_MAX.y)]:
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
	print("Layout checks: %d assertions, %d failures; 360x800, four art states, three status lines, avatar bounds and taps." % [checks, failures])
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
