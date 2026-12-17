class_name MapProjection
extends RefCounted

## A baked image of tile layers (one pixel per tile) and the world area it
## covers. Converts between world positions and the rectangle the image is
## drawn in, so every map view places things the same way.

var texture: ImageTexture
var world_bounds: Rect2 = Rect2()


## Returns null when the layers have no tiles.
static func bake(tile_layers: Array[TileMapLayer]) -> MapProjection:
	var wall_rects := _collect_wall_rects(tile_layers)

	if wall_rects.is_empty():
		return null

	var tile_world_size := wall_rects[0].size
	var bounds := wall_rects[0]

	for rect in wall_rects:
		bounds = bounds.merge(rect)

	var image_size := Vector2i((bounds.size / tile_world_size).ceil())
	var image := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RGBA8)

	for rect in wall_rects:
		var pixel_position := Vector2i(((rect.position - bounds.position) / tile_world_size).round())
		var pixel_size := Vector2i((rect.size / tile_world_size).ceil()).max(Vector2i.ONE)
		image.fill_rect(Rect2i(pixel_position, pixel_size), Color.WHITE)

	var projection := MapProjection.new()
	projection.world_bounds = Rect2(bounds.position, Vector2(image_size) * tile_world_size)
	projection.texture = ImageTexture.create_from_image(image)
	return projection


## The largest rectangle with the image's aspect ratio, centred in `area`.
func fit_rect(area: Rect2) -> Rect2:
	if texture == null or area.size.x <= 0.0 or area.size.y <= 0.0:
		return Rect2(area.get_center(), Vector2.ZERO)

	var texture_size := Vector2(texture.get_size())
	var scale_factor := minf(area.size.x / texture_size.x, area.size.y / texture_size.y)
	var drawn_size := texture_size * scale_factor

	return Rect2(area.position + (area.size - drawn_size) * 0.5, drawn_size)


func world_to_map(world_position: Vector2, map_rect: Rect2) -> Vector2:
	if world_bounds.size == Vector2.ZERO:
		return map_rect.get_center()

	var normalized := (world_position - world_bounds.position) / world_bounds.size

	return map_rect.position + normalized * map_rect.size


func map_to_world(map_position: Vector2, map_rect: Rect2) -> Vector2:
	if map_rect.size.x <= 0.0 or map_rect.size.y <= 0.0:
		return world_bounds.get_center()

	var normalized := (map_position - map_rect.position) / map_rect.size

	return world_bounds.position + normalized * world_bounds.size


static func _collect_wall_rects(tile_layers: Array[TileMapLayer]) -> Array[Rect2]:
	var rects: Array[Rect2] = []

	for layer in tile_layers:
		if layer == null or layer.tile_set == null:
			continue

		var tile_size := Vector2(layer.tile_set.tile_size) * layer.global_scale.abs()

		for cell in layer.get_used_cells():
			var center := layer.to_global(layer.map_to_local(cell))
			rects.append(Rect2(center - tile_size * 0.5, tile_size))

	return rects
