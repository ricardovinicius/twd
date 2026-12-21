# Feature Overview

Three vertical shafts in Level 01 are elevators. Each has a platform that travels between a bottom and a top stop and one lever at each landing. Pushing either lever (Push spell) sends the platform to the other stop. Menus can also be navigated with the movement keys (WASD by default).

# Behavior Rules

## Elevator

- The platform starts at its bottom stop (or top, with `start_at_top`) and is solid ground the player can stand on and ride.
- Any state change of a connected switch starts one trip to the other stop. Changes during a trip are ignored.
- Motion is eased at both ends; `speed` sets the average pace.
- While descending, the elevator waits if a character or physics body is in the `CrushGuard` area under the platform, and continues once it is clear.
- Cables are drawn from the platform to an anchor `cable_anchor_height` above the top stop.
- The platform top is flush with each landing floor so the player walks on and off.

## Elevator levers

- `toggle_on_any_push`: each push flips the lever to its other state, whatever direction it comes from (also vertical pushes). The player can therefore use the same lever from the landing and from the platform.
- `blocks_movement = false`: characters walk through the lever; it is drawn behind them. Pushes still reach it.
- `toggle_on_any_push` defaults to false, so door levers keep their direction rule. `blocks_movement` defaults to false for every lever (see `007_door_and_levers.md`).

## Placement (Level 01)

| Elevator | Shaft (x) | Bottom stop (y) | Top stop (y) | Levers |
| --- | --- | --- | --- | --- |
| `ElevatorA` | 1872–2256 | 5376 (shaft floor, left exit) | 3328.5 (left exit) | `ElevatorALeverBottom` (1830, 5392.5), `ElevatorALeverTop` (1830, 3328.5) |
| `ElevatorB` | −1296 to −912 | 3216 (shaft floor, right exit) | 1024.5 (upper corridor) | `ElevatorBLeverBottom` (−870, 3232.5), `ElevatorBLeverTop` (−1340, 1024.5), `ElevatorBLeverTopRight` (−868, 1024.5) |
| `ElevatorC` | 2640–3024 | 6240 (bottom of the shaft, left exit) | 2752.5 (landing under the long corridor, left exit) | `ElevatorCLeverTop` (2598, 2752.5), `ElevatorCLeverBottom` (2598, 6240) |

Landing floors collide 16.5 px below the drawn tile top, while the shaft floors collide at the tile top. Top stops are flush with the landing collision. At the bottom, `ElevatorABottomStep` / `ElevatorBBottomStep` are small invisible ramps over the 16.5 px step so the player walks into and out of the shaft.

Shaft C runs from the landing at row 57 (y 2736 drawn, 2752.5 collision) down to the shaft floor at row 130. The floor tiles that capped the shaft at the top landing (`TileMapPrincipal1` cells x 55…62, y 57…58) are removed so the platform can descend; at rest at the top it is flush with the landing collision. At the bottom the platform rests at the drawn tile top (6240), flush with the two full tiles left of the shaft (cells x 53…54, y 130), so no step ramp is needed; the shaft floor under it collides 16.5 px lower. The elevator does not reach the long corridor: its 10-tile-deep block over the shaft (cells x 55…62, y 37…46) is in place, so the corridor is continuous and `BasicMob5` patrols on solid floor above the shaft.

`ElevatorB` and `ElevatorC` start at the top, so shaft B's corridor is continuous by default and shaft C's top landing has its platform waiting. Shaft B's upper corridor has a lever on each side of the shaft. Switches are locked while an elevator travels, so a lever pushed mid-trip springs back instead of showing a request that would be ignored.

Shaft B was capped by the upper corridor's floor. The 16 floor tiles over the shaft (`TileMapPrincipal1` cells x −27…−20, y 21–22) were removed so the platform reaches the corridor; while the elevator is below, that opening is a drop into the shaft. The striped tiles inside both shafts are decorative and have no collision.

## Menu navigation

- `Settings` mirrors the movement bindings onto `ui_up` / `ui_down` / `ui_left` / `ui_right` (aim_up, aim_down, left, right → W, S, A, D by default). Arrow keys and controller inputs keep working. Remapping a movement key moves its menu binding too.

## Presentation

- The platform is drawn with the same stone floor tiles as the landings (`Platform/FloorTiles`, `tile_set_1.png`), continuing each landing's stone pattern, so a resting elevator blends into the floor. `ElevatorB` overrides the tile phase in Level 01.
- `top_floor_offset` (−16.5) and `bottom_floor_offset` (0) align the art with the drawn floor at each stop; the offset blends between them during a trip.
- Cables are visible only while the elevator travels.
- Elevator nodes come before `Player` in Level 01, so the player and enemies are drawn in front of the platform.
- Elevator C's cables anchor 496.5 px above its top stop, at the underside of the block that seals the shaft from the long corridor.

# Implementation Details

| Component | Responsibility |
| --- | --- |
| `Elevator` (`entities/interactive/elevator/`) | Trip state, platform motion (`AnimatableBody2D`), crush guard, cables. Listens to `SwitchComponent.state_changed`. |
| `Lever` | Optional pass-through collision and toggle mode, forwarded to `LeverImpulseReaction`. |
| `LeverImpulseReaction` | In toggle mode, applies full torque toward the opposite state. |
| `Settings` | Menu navigation keys derived from movement bindings. |

# Out of Scope

Elevator art (placeholder deck and cables), sounds, saving elevator positions (they reset to their start stop on load), and call buttons inside the platform.

# Acceptance Criteria

1. Pushing either lever of an elevator sends it to the other stop; the player rides it and walks off at the landing.
2. The player can push the same lever from the landing and from the platform.
3. The elevator waits instead of descending onto a body.
4. Players walk through elevator levers; door levers still block and remain direction-dependent.
5. W/A/S/D move the focus in the main menu, options, and pause menu.

Run `bash tests/elevator/run_tests.sh` for the automated checks.
