class_name AIProfile
extends Resource
## Réglages d'un niveau de difficulté de l'IA (DESIGN.md §5.5).

@export var id: StringName = &"normal"
## Retard de perception : l'IA réagit à ce qu'elle a vu il y a N ticks.
@export_range(0, 60) var reaction_ticks: int = 16
## Probabilité de garder face à une attaque ou un projectile qui arrive (tirée une fois par menace).
@export_range(0.0, 1.0) var guard_chance: float = 0.35
## Probabilité de tenter un Kawarimi pendant un hitstun (tirée une fois par stun).
@export_range(0.0, 1.0) var kawarimi_chance: float = 0.15
## Probabilité de poursuivre en dash quand l'adversaire est projeté.
@export_range(0.0, 1.0) var pursue_chance: float = 0.4
## Nombre maximum de coups de mêlée enchaînés avant le smash (1 à 4).
@export_range(1, 4) var max_combo: int = 3
## Probabilité de finir un combo par un smash.
@export_range(0.0, 1.0) var smash_chance: float = 0.4
## Probabilité, par seconde, de tirer un projectile à distance.
@export_range(0.0, 5.0) var projectile_rate: float = 0.6
## Probabilité, par seconde, de lancer une technique SP quand le chakra le permet.
@export_range(0.0, 5.0) var sp_rate: float = 0.3
## Probabilité, par seconde, de charger le chakra quand l'adversaire est loin.
@export_range(0.0, 5.0) var charge_rate: float = 0.5
## Se transforme dès que le chakra est plein ; sinon attend d'être en danger (PV < 50 %).
@export var transform_asap: bool = false
## Distance horizontale préférée au corps-à-corps (px).
@export_range(20.0, 200.0) var preferred_range: float = 40.0
## Probabilité, par seconde, de s'approcher en Chakra Dash plutôt qu'en courant.
@export_range(0.0, 5.0) var dash_approach_rate: float = 0.3
