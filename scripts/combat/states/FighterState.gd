class_name FighterState
extends RefCounted
## Classe de base d'un état de combattant.

var fighter: Fighter


func _init(p_fighter: Fighter) -> void:
	fighter = p_fighter


func enter(_prev: StringName) -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> StringName:
	return &""
