class_name DebugTeleportMenu
extends Control

## Debug tool: press 0 to pause on a map of the level, pick a spot with the
## mouse or the arrow keys, and press Enter to drop the player there and
## resume play. A spot inside a wall is lifted until the player fits.

signal opened
signal closed
signal teleported(world_position: Vector2)

@export_category("Dependencies")
@export var player: CharacterBody2D
## The player's body shape, used to find room at the chosen spot.
@export var player_shape: CollisionShape2D
## Optional: its smoothing is reset so the view jumps with the player.
@export var camera: Camera2D
## Tile layers whose cells are drawn as walls on the map.
@export var tile_layers: Array[TileMapLayer] = []

@export_category("Input")
@export var toggle_keys: Array[Key] = [KEY_0, KEY_KP_0]
## Debug builds only, unless this is turned on.
@export var enabled_in_release: bool = false
## World pixels per second the cursor moves with the arrow keys.
@export_range(10.0, 50000.0, 10.0, "or_greater") var cursor_speed: float = 2400.0
## Speed multiplier while Shift is held.
@export_range(1.0, 20.0, 0.5, "or_greater") var fast_cursor_multiplier: float = 4.0

@export_category("Placement")
## Layers that count as solid when looking for room for the player.
@export_flags_2d_physics var blocking_mask: int = 1
## How far each step lifts a spot that is inside a wall.
@export_range(1.0, 256.0, 1.0, "or_greater") var free_space_step: float = 24.0
@export_range(0, 500, 1, "or_greater") var max_free_space_steps: int = 40

@export_category("Presentation")
@export var screen_margin: float = 72.0
@export var background_color: Color = Color(0.03, 0.05, 0.08, 0.92)
@export var wall_color: Color = Color(0.86, 0.8, 0.64)
@export var player_marker_color: Color = Color(1.0, 0.32, 0.26)
@export var cursor_color: Color = Color(0.35, 0.95, 1.0)
@export var title_text: String = "DEBUG: TELEPORT"
@export var hint_text: String = "Click / arrows: choose spot   Shift: faster   Enter: play here   0 / Esc: cancel"

var _is_open: bool = false
var _projection: MapProjection
var _cursor_world: Vector2 = Vector2.ZERO


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)

	if not is_available():
		set_process_unhandled_input(false)
		return

	if player == null:
		push_error("DebugTeleportMenu: Player must be assigned.")
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if _is_toggle_key(event):
		get_viewport().set_input_as_handled()
		toggle()
		return

	if not _is_open:
		return

	# The game is paused underneath; nothing else should react while open.
	get_viewport().set_input_as_handled()

	if event.is_action_pressed(&"ui_accept"):
		play_here()
	elif event.is_action_pressed(&"ui_cancel"):
		close()


func _gui_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	var mouse_motion := event as InputEventMouseMotion
	var is_click := mouse_button != null and mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT
	var is_drag := mouse_motion != null and (mouse_motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0

	if not (is_click or is_drag):
		return

	accept_event()
	_set_cursor_from_map((event as InputEventMouse).position)

	if mouse_button != null and mouse_button.double_click:
		play_here()


func _process(delta: float) -> void:
	var direction := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")

	if not direction.is_zero_approx():
		var speed := cursor_speed

		if Input.is_key_pressed(KEY_SHIFT):
			speed *= fast_cursor_multiplier

		set_cursor_world(_cursor_world + direction * speed * delta)

	queue_redraw()


func is_available() -> bool:
	return OS.is_debug_build() or enabled_in_release


func is_open() -> bool:
	return _is_open


func toggle() -> void:
	if _is_open:
		close()
	else:
		open()


## Opens the menu and pauses the game. Ignored while something else (pause
## menu, death screen) already paused it.
func open() -> void:
	if _is_open or not is_instance_valid(player) or get_tree().paused:
		return

	if _projection == null:
		_projection = MapProjection.bake(tile_layers)

		if _projection == null:
			push_warning("DebugTeleportMenu: The assigned tile layers have no tiles; the map is empty.")

	_is_open = true
	_cursor_world = player.global_position
	visible = true
	set_process(true)
	get_tree().paused = true
	queue_redraw()
	opened.emit()


## Closes without moving the player and resumes the game.
func close() -> void:
	if not _is_open:
		return

	_is_open = false
	visible = false
	set_process(false)
	get_tree().paused = false
	closed.emit()


## Moves the player to the cursor (or the nearest free spot above it) and resumes play.
func play_here() -> void:
	if not _is_open:
		return

	var destination := find_free_position(_cursor_world)

	teleport_player(destination)
	close()
	teleported.emit(destination)


func get_cursor_world() -> Vector2:
	return _cursor_world


func set_cursor_world(world_position: Vector2) -> void:
	_cursor_world = world_position

	if _projection != null:
		var bounds := _projection.world_bounds
		_cursor_world = world_position.clamp(bounds.position, bounds.end)

	queue_redraw()


## Lifts `target` in `free_space_step` increments until the player's shape
## fits. Returns `target` unchanged when no room is found or there is no shape.
func find_free_position(target: Vector2) -> Vector2:
	if not is_instance_valid(player_shape) or player_shape.shape == null:
		return target

	var space := player.get_world_2d().direct_space_state
	var shape_offset := player.global_transform.affine_inverse() * player_shape.global_transform
	var query := PhysicsShapeQueryParameters2D.new()

	query.shape = player_shape.shape
	query.collision_mask = blocking_mask
	query.collide_with_areas = false
	query.exclude = [player.get_rid()]

	for step in max_free_space_steps + 1:
		var candidate := target + Vector2(0.0, -free_space_step * step)
		var body_transform := player.global_transform
		body_transform.origin = candidate
		query.transform = body_transform * shape_offset

		if space.intersect_shape(query, 1).is_empty():
			return candidate

	return target


func teleport_player(world_position: Vector2) -> void:
	player.global_position = world_position
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()

	if is_instance_valid(camera):
		camera.reset_smoothing()


func _is_toggle_key(event: InputEvent) -> bool:
	var key_event := event as InputEventKey

	if key_event == null or not key_event.pressed or key_event.echo:
		return false

	return toggle_keys.has(key_event.physical_keycode) or toggle_keys.has(key_event.keycode)


func _set_cursor_from_map(local_position: Vector2) -> void:
	if _projection == null:
		return

	set_cursor_world(_projection.map_to_world(local_position, _get_map_rect()))


func _get_map_rect() -> Rect2:
	var available := Rect2(Vector2.ONE * screen_margin, size - Vector2.ONE * screen_margin * 2.0)

	if _projection == null:
		return Rect2(size * 0.5, Vector2.ZERO)

	return _projection.fit_rect(available)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)
	_draw_labels()

	if _projection == null:
		return

	var map_rect := _get_map_rect()

	draw_texture_rect(_projection.texture, map_rect, false, wall_color)

	if is_instance_valid(player):
		var player_marker := _projection.world_to_map(player.global_position, map_rect)
		draw_circle(player_marker, 6.0, player_marker_color)

	_draw_cursor(_projection.world_to_map(_cursor_world, map_rect))


func _draw_cursor(marker: Vector2) -> void:
	var arm := 12.0

	draw_line(marker + Vector2(-arm, 0.0), marker + Vector2(arm, 0.0), cursor_color, 2.0)
	draw_line(marker + Vector2(0.0, -arm), marker + Vector2(0.0, arm), cursor_color, 2.0)
	draw_arc(marker, arm * 0.6, 0.0, TAU, 24, cursor_color, 2.0)


func _draw_labels() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var text_width := size.x - screen_margin * 2.0
	var coordinates := "x %d   y %d" % [roundi(_cursor_world.x), roundi(_cursor_world.y)]

	draw_string(font, Vector2(screen_margin, screen_margin * 0.7), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size * 2, cursor_color)
	draw_string(font, Vector2(screen_margin, screen_margin * 0.7), coordinates, HORIZONTAL_ALIGNMENT_RIGHT, text_width, font_size, cursor_color)
	draw_string(font, Vector2(screen_margin, size.y - screen_margin * 0.4), hint_text, HORIZONTAL_ALIGNMENT_RIGHT, text_width, font_size, wall_color)
