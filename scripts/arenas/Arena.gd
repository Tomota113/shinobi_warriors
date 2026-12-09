class_name Arena
extends Node2D
## Classe de base réutilisable pour les arènes : bornes, positions de départ, moulins et éclairs.

@export var arena_id: StringName = &""
@export var display_name_key: String = ""
@export var arena_bounds: Rect2 = Rect2(0.0, -900.0, 1280.0, 1260.0)
@export var floor_y: float = 300.0
@export var spawn_p1_default: Vector2 = Vector2(540.0, 300.0)
@export var spawn_p2_default: Vector2 = Vector2(740.0, 300.0)
@export var windmill_paths: Array[NodePath] = []
@export var windmill_speeds: PackedFloat32Array = PackedFloat32Array([0.28, -0.22, 0.32])
@export var lightning_node_path: NodePath = NodePath("")
@export var lightning_min_interval: float = 4.5
@export var lightning_max_interval: float = 8.5

const LIGHTNING_FLASH_DURATION: float = 0.36
const LIGHTNING_SEED: int = 41897

var _windmills: Array[Node2D] = []
var _lightning_node: CanvasItem = null
var _lightning_timer: float = 2.5
var _lightning_flash_elapsed: float = -1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = LIGHTNING_SEED
	_resolve_visual_nodes()
	_lightning_timer = _rng.randf_range(lightning_min_interval * 0.5, lightning_max_interval * 0.8)


func _physics_process(delta: float) -> void:
	for i: int in range(_windmills.size()):
		var node: Node2D = _windmills[i]
		if not is_instance_valid(node):
			continue
		var spd: float = windmill_speeds[i] if i < windmill_speeds.size() else 0.25
		node.rotation += spd * delta

	_update_lightning(delta)


func get_bounds() -> Rect2:
	return Rect2(global_position + arena_bounds.position, arena_bounds.size)


func get_floor_y() -> float:
	return global_position.y + floor_y


func get_spawn_position(slot: int) -> Vector2:
	var marker_name: StringName = &"SpawnP1" if slot == 0 else &"SpawnP2"
	var marker: Node = get_node_or_null(NodePath(String(marker_name)))
	if marker is Node2D:
		return (marker as Node2D).global_position
	var fallback: Vector2 = spawn_p1_default if slot == 0 else spawn_p2_default
	return global_position + fallback


func get_spawn_positions() -> Array[Vector2]:
	return [get_spawn_position(0), get_spawn_position(1)]


func get_windmill_nodes() -> Array[Node2D]:
	return _windmills


func _resolve_visual_nodes() -> void:
	_windmills.clear()
	for path: NodePath in windmill_paths:
		if path.is_empty():
			continue
		var node: Node = get_node_or_null(path)
		if node is Node2D:
			_windmills.append(node as Node2D)

	if not lightning_node_path.is_empty():
		var lnode: Node = get_node_or_null(lightning_node_path)
		if lnode is CanvasItem:
			_lightning_node = lnode as CanvasItem
			_lightning_node.modulate.a = 0.0


func _update_lightning(delta: float) -> void:
	if _lightning_node == null or not is_instance_valid(_lightning_node):
		return

	if _lightning_flash_elapsed >= 0.0:
		_lightning_flash_elapsed += delta
		var alpha: float = 0.0
		if _lightning_flash_elapsed < 0.07:
			alpha = 0.92
		elif _lightning_flash_elapsed < 0.13:
			alpha = 0.18
		elif _lightning_flash_elapsed < 0.22:
			alpha = 0.78
		elif _lightning_flash_elapsed < LIGHTNING_FLASH_DURATION:
			var fade_t: float = (_lightning_flash_elapsed - 0.22) / maxf(0.01, LIGHTNING_FLASH_DURATION - 0.22)
			alpha = clampf((1.0 - fade_t) * 0.72, 0.0, 1.0)
		else:
			alpha = 0.0
			_lightning_flash_elapsed = -1.0
			_lightning_timer = _rng.randf_range(lightning_min_interval, lightning_max_interval)
		_lightning_node.modulate.a = alpha
		return

	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_flash_elapsed = 0.0
		_lightning_node.modulate.a = 0.92
