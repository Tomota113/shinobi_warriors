class_name FormData
extends Resource
## Données d'un stade (forme) d'un combattant : stats, couleurs, coups.

@export var id: StringName = &""
@export var display_name_key: String = ""
@export var spritesheet_path: String = ""
@export var max_health: int = 1000
@export var max_chakra: int = 100
@export var attack_mult: float = 1.0
@export var speed: float = 230.0
@export var air_jumps: int = 1
@export var can_levitate: bool = false
@export var levitate_speed: float = 260.0
@export var aura_color: Color = Color(0.25, 0.82, 1.0, 1.0)
@export var body_color: Color = Color(0.22, 0.56, 0.96, 1.0)
@export var combo: Array[MoveData] = []
@export var smash: MoveData
@export var air_attack: MoveData
@export var dash_attack: MoveData
@export var projectile: MoveData
@export var sp1: MoveData
@export var sp2: MoveData
@export var ultimate: MoveData
@export var burn_percent: float = 0.0
@export var self_drain_interval: int = 0
