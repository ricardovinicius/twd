extends SceneTree

const MENU_SCENE := "res://debug/teleport/DebugTeleportMenu.tscn"
const MAIN_SCENE := "res://Main.tscn"
const TILE_SIZE := 16
const TILE_SCALE := 3.0

var _checks: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	await _test_projection_round_trip()
	await _test_zero_key_opens_and_pauses()
	await _test_play_here_moves_player_and_resumes()
	await _test_cancel_keeps_player_in_place()
	await _test_ignored_while_already_paused()
	await _test_spot_inside_wall_is_lifted()
	_test_main_composition()

	for failure in _failures:
		push_error("FAIL: %s" % failure)

	if _failures.is_empty():
		print("PASS: debug teleport (%d checks)" % _checks)
		quit(0)
	else:
		quit(1)


func _test_projection_round_trip() -> void:
	var world := Node2D.new()
	var tiles := _create_tile_layer([Vector2i(0, 0), Vector2i(9, 4)])
	world.add_child(tiles)
	root.add_child(world)
	await process_frame

	var layers: Array[TileMapLayer] = [tiles]
	var projection := MapProjection.bake(layers)
	_check(projection != null, "Baking tile layers must produce a projection.")

	if projection != null:
		var tile_world := TILE_SIZE * TILE_SCALE
		_check(
			projection.world_bounds.size.is_equal_approx(Vector2(10, 5) * tile_world),
			"The projection must cover the tiles' world area."
		)
		var map_rect := projection.fit_rect(Rect2(0, 0, 1000, 1000))
		_check(is_equal_approx(map_rect.size.x / map_rect.size.y, 2.0), "The map must keep the level's aspect ratio.")
		var world_point := Vector2(200.0, 100.0)
		var back := projection.map_to_world(projection.world_to_map(world_point, map_rect), map_rect)
		_check(back.is_equal_approx(world_point), "Map and world conversions must round-trip.")

	var empty: Array[TileMapLayer] = []
	_check(MapProjection.bake(empty) == null, "Layers without tiles must not produce a projection.")

	await _free_node(world)


func _test_zero_key_opens_and_pauses() -> void:
	var fixture := await _create_fixture()
	var menu: DebugTeleportMenu = fixture.menu

	menu._unhandled_input(_key(KEY_0))
	_check(menu.is_open(), "Pressing 0 must open the debug teleport menu.")
	_check(paused, "Opening the menu must pause the game.")
	_check(menu.get_cursor_world().is_equal_approx(fixture.player.global_position), "The cursor must start on the player.")

	menu._unhandled_input(_key(KEY_0))
	_check(not menu.is_open(), "Pressing 0 again must close the menu.")
	_check(not paused, "Closing the menu must resume the game.")

	menu._unhandled_input(_key(KEY_KP_0))
	_check(menu.is_open(), "Keypad 0 must also open the menu.")
	menu.close()

	await _free_node(fixture.world)


func _test_play_here_moves_player_and_resumes() -> void:
	var fixture := await _create_fixture()
	var menu: DebugTeleportMenu = fixture.menu
	var player: CharacterBody2D = fixture.player
	var target := Vector2(300.0, 60.0)
	var teleports := []
	menu.teleported.connect(func(position: Vector2) -> void: teleports.append(position))

	player.velocity = Vector2(250.0, -400.0)
	menu.open()
	menu.set_cursor_world(target)
	menu.play_here()

	_check(player.global_position.is_equal_approx(target), "Play must move the player to the chosen spot.")
	_check(player.velocity == Vector2.ZERO, "Play must clear the player's velocity.")
	_check(not menu.is_open() and not paused, "Play must close the menu and resume the game.")
	_check(teleports.size() == 1 and teleports[0].is_equal_approx(target), "Play must report the teleport once.")

	await _free_node(fixture.world)


func _test_cancel_keeps_player_in_place() -> void:
	var fixture := await _create_fixture()
	var menu: DebugTeleportMenu = fixture.menu
	var player: CharacterBody2D = fixture.player
	var start := player.global_position

	menu.open()
	menu.set_cursor_world(Vector2(400.0, 100.0))
	menu.close()

	_check(player.global_position.is_equal_approx(start), "Cancelling must leave the player where it was.")
	_check(not paused, "Cancelling must resume the game.")

	await _free_node(fixture.world)


func _test_ignored_while_already_paused() -> void:
	var fixture := await _create_fixture()
	var menu: DebugTeleportMenu = fixture.menu

	paused = true
	menu._unhandled_input(_key(KEY_0))
	_check(not menu.is_open(), "The menu must not open while the game is already paused.")
	_check(paused, "A refused open must leave the other pause in place.")
	paused = false

	await _free_node(fixture.world)


func _test_spot_inside_wall_is_lifted() -> void:
	var fixture := await _create_fixture()
	var menu: DebugTeleportMenu = fixture.menu
	var player: CharacterBody2D = fixture.player
	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = Vector2(200.0, 200.0)
	wall_shape.shape = rectangle
	wall.add_child(wall_shape)
	wall.position = Vector2(600.0, 500.0)
	fixture.world.add_child(wall)
	await physics_frame
	await physics_frame

	menu.open()
	menu.set_cursor_world(Vector2(600.0, 500.0))
	menu.play_here()

	var wall_top := 400.0
	var player_bottom := player.global_position.y + 20.0
	_check(player_bottom <= wall_top + 0.01, "A spot inside a wall must be lifted until the player fits (bottom %.1f)." % player_bottom)
	_check(is_equal_approx(player.global_position.x, 600.0), "Lifting must keep the chosen horizontal position.")

	await _free_node(fixture.world)


func _test_main_composition() -> void:
	var main := (load(MAIN_SCENE) as PackedScene).instantiate()
	var menu := main.get_node_or_null("DebugLayer/DebugTeleportMenu") as DebugTeleportMenu

	_check(menu != null, "Main must compose the debug teleport menu.")
	if menu != null:
		_check(menu.player == main.get_node("LevelRoot/Player"), "The menu must target the level's player.")
		_check(menu.player_shape == main.get_node("LevelRoot/Player/CollisionShape2D"), "The menu must use the player's body shape.")
		_check(menu.camera == main.get_node("LevelRoot/Player/Camera2D"), "The menu must reset the player's camera.")
		_check(menu.tile_layers.size() == 2, "The menu must draw the level's tile layers.")
		_check(menu.toggle_keys.has(KEY_0), "The menu must open with the 0 key.")

	main.free()


func _create_fixture() -> Dictionary:
	var world := Node2D.new()
	var tiles := _create_tile_layer([Vector2i(0, 0), Vector2i(20, 15)])
	var player := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as DebugTeleportMenu
	var tile_layers: Array[TileMapLayer] = [tiles]

	rectangle.size = Vector2(30.0, 40.0)
	shape.shape = rectangle
	player.add_child(shape)
	player.position = Vector2(100.0, 100.0)
	world.add_child(tiles)
	world.add_child(player)
	menu.player = player
	menu.player_shape = shape
	menu.tile_layers = tile_layers
	world.add_child(menu)
	root.add_child(world)
	await process_frame

	return {"world": world, "player": player, "menu": menu}


func _create_tile_layer(cells: Array[Vector2i]) -> TileMapLayer:
	var image := Image.create_empty(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
	var source := TileSetAtlasSource.new()
	var tile_set := TileSet.new()
	var layer := TileMapLayer.new()

	image.fill(Color.WHITE)
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	source.create_tile(Vector2i.ZERO)
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(source, 0)
	layer.tile_set = tile_set
	layer.scale = Vector2(TILE_SCALE, TILE_SCALE)

	for cell in cells:
		layer.set_cell(cell, 0, Vector2i.ZERO)

	return layer


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	return event


func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	paused = false
	await process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
