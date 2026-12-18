class_name UltimateCinematic
extends Node2D
## Mise en scène d'une attaque ultime qui touche (purement visuelle) : décor assombri,
## bandeau d'annonce avec le lanceur, rafale de clones autour de la cible, explosion finale.
## La simulation reste figée pendant ce temps grâce au hitstop du coup (MoveData.hitstop).

const TOTAL_TICKS: int = 140
const BANNER_END: int = 34
const CLONE_START: int = 36
const CLONE_EVERY: int = 11
const CLONE_COUNT: int = 5
const FINAL_TICK: int = 100
const CLONE_ANIMS: Array[StringName] = [&"smash", &"kick", &"dash_attack", &"finisher", &"air_attack"]

var _attacker: Fighter
var _defender: Fighter
var _camera: BattleCamera
var _tick: int = 0
var _dim: ColorRect
var _banner_layer: CanvasLayer
var _banner: Node2D
var _banner_sprite: Sprite2D
var _clones: Array[AnimatedSprite2D] = []


func start(attacker: Fighter, defender: Fighter, camera: BattleCamera) -> void:
	_attacker = attacker
	_defender = defender
	_camera = camera
	process_physics_priority = 25
	attacker.z_index = 3
	defender.z_index = 3
	if _camera != null:
		_camera.cinematic_target = defender
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.0, 0.06, 0.0)
	_dim.position = Vector2(-2000.0, -2000.0)
	_dim.size = Vector2(6000.0, 4000.0)
	_dim.z_index = 1
	add_child(_dim)
	_build_banner()
	_sfx(&"cutin")


func _build_banner() -> void:
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 4
	add_child(_banner_layer)
	_banner = Node2D.new()
	_banner.draw.connect(_draw_banner)
	_banner_layer.add_child(_banner)
	var vis: FighterVisual = _attacker.get_visual()
	if vis != null and vis.body_sprite != null and vis.body_sprite.sprite_frames != null:
		var frames: SpriteFrames = vis.body_sprite.sprite_frames
		var anim: StringName = &"transform" if frames.has_animation(&"transform") else &"idle"
		_banner_sprite = Sprite2D.new()
		_banner_sprite.texture = frames.get_frame_texture(anim, mini(3, frames.get_frame_count(anim) - 1))
		_banner_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_banner_sprite.flip_h = _attacker.facing < 0
		_banner_sprite.scale = vis.body_sprite.scale * 2.4
		_banner.add_child(_banner_sprite)


func _physics_process(_delta: float) -> void:
	_tick += 1
	var dim_alpha: float = 0.7 if _tick < FINAL_TICK + 20 else 0.7 * float(TOTAL_TICKS - _tick) / 20.0
	_dim.color.a = minf(float(_tick) / 8.0, 1.0) * dim_alpha

	if _tick <= BANNER_END + 6:
		_banner.queue_redraw()
		var vw: Vector2 = get_viewport_rect().size
		if _banner_sprite != null:
			var slide: float = clampf(float(_tick) / 10.0, 0.0, 1.0)
			_banner_sprite.position = Vector2(lerpf(-80.0, vw.x * 0.3, slide) + float(_tick) * 0.8, vw.y * 0.5 + 10.0)
			_banner_sprite.visible = _tick <= BANNER_END
	elif _banner_layer != null:
		_banner_layer.queue_free()
		_banner_layer = null

	var k: int = _tick - CLONE_START
	if k >= 0 and k % CLONE_EVERY == 0 and k / CLONE_EVERY < CLONE_COUNT:
		_spawn_clone_strike(k / CLONE_EVERY)
	for c: AnimatedSprite2D in _clones:
		if is_instance_valid(c):
			c.modulate.a -= 0.05

	if _tick == FINAL_TICK:
		_final_blast()
	if _tick >= TOTAL_TICKS:
		_finish()


func _draw_banner() -> void:
	var vw: Vector2 = get_viewport_rect().size
	var open: float = clampf(float(_tick) / 6.0, 0.0, 1.0) * clampf(float(BANNER_END + 6 - _tick) / 6.0, 0.0, 1.0)
	var h: float = 110.0 * open
	var y: float = vw.y * 0.5 - h * 0.5
	var col: Color = _attacker.current_form().aura_color if _attacker.current_form() != null else Color(0.3, 0.8, 1.0)
	_banner.draw_rect(Rect2(0.0, y, vw.x, h), Color(0.04, 0.02, 0.1, 0.92))
	_banner.draw_rect(Rect2(0.0, y, vw.x, 3.0), col)
	_banner.draw_rect(Rect2(0.0, y + h - 3.0, vw.x, 3.0), col)
	# lignes de vitesse qui défilent
	for i: int in range(18):
		var ly: float = y + 6.0 + fmod(float(i) * 37.0, maxf(1.0, h - 12.0))
		var lx: float = fmod(float(i) * 97.0 - float(_tick) * 22.0, vw.x + 200.0)
		if lx < -100.0:
			lx += vw.x + 200.0
		_banner.draw_line(Vector2(lx, ly), Vector2(lx + 60.0 + float(i % 4) * 25.0, ly), Color(col.r, col.g, col.b, 0.55), 2.0)


func _spawn_clone_strike(index: int) -> void:
	var vis: FighterVisual = _attacker.get_visual()
	var target: Vector2 = _defender.get_center_world()
	var side: float = -1.0 if index % 2 == 0 else 1.0
	if vis != null and vis.body_sprite != null and vis.body_sprite.sprite_frames != null:
		var frames: SpriteFrames = vis.body_sprite.sprite_frames
		var anim: StringName = CLONE_ANIMS[index % CLONE_ANIMS.size()]
		if not frames.has_animation(anim):
			anim = &"idle"
		var clone: AnimatedSprite2D = AnimatedSprite2D.new()
		clone.sprite_frames = frames
		clone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clone.scale = vis.body_sprite.scale
		clone.flip_h = side > 0.0
		clone.offset = Vector2(-vis.body_sprite.offset.x if side > 0.0 else vis.body_sprite.offset.x, vis.body_sprite.offset.y)
		clone.position = Vector2(target.x + side * 22.0, _defender.global_position.y - (14.0 if index == 4 else 0.0))
		clone.modulate = Color(1.0, 1.0, 1.0, 1.6)
		clone.z_index = 4
		add_child(clone)
		clone.play(anim)
		_clones.append(clone)
	var spark: EffectBurst = EffectBurst.new()
	spark.global_position = target + Vector2(randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))
	add_child(spark)
	spark.setup("res://assets/sprites/fx/hit_spark.png", 12, Color.WHITE, 16.0, 1.6)
	_sfx(&"hit_heavy")
	if _camera != null:
		_camera.shake(6.0, 6)


func _final_blast() -> void:
	var col: Color = _attacker.current_form().aura_color if _attacker.current_form() != null else Color(0.3, 0.8, 1.0)
	var wave: EffectBurst = EffectBurst.new()
	wave.global_position = _defender.get_center_world()
	add_child(wave)
	wave.setup("res://assets/sprites/fx/major_wave.png", 30, col, 60.0, 3.0)
	var flash: ColorRect = ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.position = _dim.position
	flash.size = _dim.size
	flash.z_index = 30
	add_child(flash)
	create_tween().tween_property(flash, "color:a", 0.0, 0.35)
	_sfx(&"explosion")
	if _camera != null:
		_camera.shake(14.0, 24)


func _finish() -> void:
	if is_instance_valid(_attacker):
		_attacker.z_index = 0
	if is_instance_valid(_defender):
		_defender.z_index = 0
	if _camera != null:
		_camera.cinematic_target = null
	queue_free()


func _sfx(id: StringName) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", id)
