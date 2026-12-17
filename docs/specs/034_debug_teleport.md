# 034 Debug Teleport

## Overview

A debug tool for testing the level: press **0** to pause on a map of the level, pick a spot, and press **Enter** to place the player there and resume play. It exists only in debug builds (running from the editor), so exported releases never expose it.

## Goals

- Jump straight to any part of Level 01 to test it, without walking there.
- Reuse the map's baked tile image and coordinate conversion instead of duplicating them.
- Keep the tool out of gameplay code: it is a UI layer in `Main` with explicit references.

## Behavior rules

- **Open:** pressing `0` (top row or keypad) opens the menu and pauses the tree. It does not open while the game is already paused (pause menu, death screen), so it never steals or ends another pause.
- **Choose:** the cursor starts on the player. Left click or drag on the map moves it; the arrow keys (`ui_left`/`ui_right`/`ui_up`/`ui_down`) move it at `cursor_speed` world px/s, × `fast_cursor_multiplier` with Shift. The cursor stays inside the map's world bounds. The current world coordinates are shown top right.
- **Play:** Enter (`ui_accept`) or a double click places the player at the cursor, clears its velocity, resets physics interpolation and the camera's smoothing, closes the menu and resumes the game.
- **Free spot:** if the player's body shape overlaps world collision (`blocking_mask`, layer 1) at the cursor, the spot is lifted in `free_space_step` (24 px) steps, up to `max_free_space_steps` (40), until it fits. If no room is found, the cursor spot is used as is.
- **Cancel:** `0` again or Esc (`ui_cancel`) closes the menu without moving the player and resumes the game.
- While open, the menu marks every unhandled input as handled, so nothing else reacts underneath.
- In release builds the menu ignores input unless `enabled_in_release` is turned on.

## Scene composition

| Node | Owner | Role |
| --- | --- | --- |
| `Main/DebugLayer` (CanvasLayer, layer 100, process always) | `Main.tscn` | Draws above every other layer. It is last in `Main`, so it receives unhandled input first. |
| `DebugLayer/DebugTeleportMenu` | `debug/teleport/DebugTeleportMenu.tscn` | Input, pause, cursor, drawing, placement. |
| `MapProjection` | `map/map_projection.gd` | Baked one-pixel-per-tile image of the tile layers, its world bounds, `fit_rect`, `world_to_map`, `map_to_world`. Shared with `MapOverlay`. |

| Component | Responsibility |
| --- | --- |
| `DebugTeleportMenu` | Toggle key, pause ownership while open, cursor, free-spot search, teleport, drawing. |
| `MapProjection` | Map image and conversions; no input or state beyond the baked image. |
| `MapOverlay` | Unchanged behavior; now bakes through `MapProjection`. |

## Public contracts

```gdscript
class_name DebugTeleportMenu
extends Control

signal opened
signal closed
signal teleported(world_position: Vector2)

@export var player: CharacterBody2D
@export var player_shape: CollisionShape2D
@export var camera: Camera2D
@export var tile_layers: Array[TileMapLayer]
@export var toggle_keys: Array[Key] = [KEY_0, KEY_KP_0]
@export var enabled_in_release: bool = false

func open() -> void
func close() -> void
func toggle() -> void
func play_here() -> void
func is_open() -> bool
func get_cursor_world() -> Vector2
func set_cursor_world(world_position: Vector2) -> void
func find_free_position(target: Vector2) -> Vector2
func teleport_player(world_position: Vector2) -> void
```

```gdscript
class_name MapProjection
extends RefCounted

var texture: ImageTexture
var world_bounds: Rect2

static func bake(tile_layers: Array[TileMapLayer]) -> MapProjection  # null without tiles
func fit_rect(area: Rect2) -> Rect2
func world_to_map(world_position: Vector2, map_rect: Rect2) -> Vector2
func map_to_world(map_position: Vector2, map_rect: Rect2) -> Vector2
```

## Failure handling

- A missing `player` is reported with `push_error` and the menu ignores input.
- A missing `player_shape` skips the free-spot search; the player is placed at the cursor.
- Tile layers without tiles produce a warning and an empty map; Enter still places the player at the cursor.

## Scope limits

No saved bookmarks, named spots, zoom, or panning. The teleport does not cancel dash, knockback, or dialogue, and does not touch checkpoints or the save. Enemies and elevators keep their state.

## Implementation plan

1. Extract `MapProjection` from `MapOverlay`.
2. Add `debug/teleport/DebugTeleportMenu`.
3. Compose `DebugLayer/DebugTeleportMenu` at the end of `Main.tscn`.
4. Add the `debug_teleport` suite; keep the `map` suite passing.

## Acceptance criteria

1. In a debug run, pressing 0 pauses the game and shows the level map with the player and a cursor.
2. Clicking or using the arrows moves the cursor; Enter places the player there and the game continues.
3. Choosing a spot inside a wall places the player just above it.
4. 0 or Esc cancels without moving the player.
5. The menu does not open over the pause menu or the death screen.

Covered by `tests/debug_teleport/`: projection round trip and aspect, 0 and keypad 0 toggling and pausing, play moving the player and resuming, cancel, refusal while paused, lifting out of a wall, and the `Main` wiring.
