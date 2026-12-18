class_name ProjectileData
extends Resource
## Données d'un projectile : vitesse, durée de vie, rayon, couleur, impact et propriétés de choc.

@export var velocity: Vector2 = Vector2(360.0, 0.0)
@export var lifetime_ticks: int = 90
@export var radius: float = 6.0
@export var color: Color = Color(0.4, 0.85, 1.0, 1.0)
@export var hit: MoveData
@export var is_major: bool = false
@export var pierce: bool = false
## Rendu : "" = orbe/onde selon is_major, "kunai" = kunai lancé, "clone" = clone d'ombre du lanceur.
@export var visual: StringName = &""
