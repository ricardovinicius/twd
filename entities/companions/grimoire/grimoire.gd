class_name Grimoire
extends Node2D

## Exposes the follow target on the scene root, so a level wires it on the
## instance itself. An override on the CompanionFollow child would be dropped
## when the level is saved in the editor without editable children.

@export var target: Node2D


# Runs before the follow component's _ready(), which validates its target.
func _enter_tree() -> void:
	if target != null:
		($CompanionFollow as CompanionFollowComponent).target = target
