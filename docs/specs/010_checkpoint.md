# Feature Overview

The existing checkpoint interaction is a reusable feature under `entities/interactive/checkpoint/`. A level places `Checkpoint.tscn`; the feature owns its detection area, spawn marker, script, and checkpoint menu.

# Behavior Rules

- An overlapping player can open the menu through `PlayerInteractor` with the `interaction` action (E / right shoulder). NPCs and checkpoints share selection and input routing as defined in `011_npcs_and_dialogue.md`.
- `Checkpoint` implements the shared `InteractionTarget` contract using its existing area. It does not listen for input independently, and rejects interaction while dialogue is active.
- Opening the menu pauses gameplay and focuses Save. Repeated interaction creates no duplicate menu.
- Save rests the player through the public `rest_at_checkpoint()` capability with the marker's global position (sets the checkpoint, restores health, respawns enemies) and then persists progress. See `015_save_system.md`.
- Back closes the menu without changing the saved checkpoint.
- Spells opens the spell shop described in `014_spell_shop.md`.
- Either action resumes gameplay and frees the menu.
- Leaving the area disables interaction. A freed player cannot open the menu.
- Player respawn continues to belong to `entities/player/respawn/`, independent of the checkpoint's presentation.

# Implementation Details

```text
Checkpoint (Area2D)
├── CollisionShape2D
├── SpawnPoint (Marker2D)
└── ColorRect

CheckpointMenu (CanvasLayer, created while interacting)
└── MenuHolder
    ├── SaveButton
    └── BackButton
```

| Component | Responsibility |
| --- | --- |
| `Checkpoint` | Report player overlap through the shared interaction contract and open one configured menu at a time when selected. |
| `SpawnPoint` | Provide the world-space respawn location. |
| `CheckpointMenu` | Present Save and Back, request checkpoint changes through the player API, and restore gameplay on close. |
| `RespawnOnDeath` | Own the player's saved checkpoint, health restoration, and respawn lifecycle. |
| `Level01` | Place the reusable checkpoint without embedding its implementation. |

`Checkpoint` receives an exported `spawn_point: Marker2D` and `menu_scene: PackedScene`. Missing configuration reports an error and disables interaction. The menu scene must have a `CheckpointMenu` root. The menu checks whether its player is still valid before saving.

# Scope

This extraction preserves the original level's checkpoint location, collision area, appearance, input, and save behavior. Multiple-player checkpoint selection, new artwork, and a redesigned pause flow are outside this change.

# Implementation Plan

1. Extract the checkpoint nodes into `Checkpoint.tscn`, retaining their world placement through local offsets.
2. Colocate the menu and scripts within the checkpoint feature and update resource references.
3. Verify menu focus, duplicate protection, Save, Back, and respawn integration.

# Acceptance Criteria

1. `Level01` instances the reusable checkpoint at `(95, 3187)` with the original collision and presentation offsets.
   `Level01` also places `Checkpoint2` at `(-5376, 2563)`, on the floor of the west room behind `Door5`. `Door5` opens with `Lever5`; both are level props at the root of the level, not children of `EnemyRespawner`, so resting or dying does not recreate them.
2. Interaction opens one menu, pauses gameplay, and focuses Save.
3. Back leaves the player's spawn destination unchanged.
4. Save changes the spawn destination to the marker's global position.
5. Both close actions resume gameplay and free the menu; the menu can subsequently be reopened.
6. Interaction after leaving the checkpoint does not open a menu.

Run `bash tests/checkpoint/run_tests.sh` for the feature's automated integration checks.
