class_name FighterVisual
extends Node2D
## Rendu complet du combattant : AnimatedSprite2D depuis atlas, shaders (hit flash + aura) et repli vectoriel.

const DEBUG_BOXES: bool = false
const HIT_FLASH_TICKS: int = 2
const HIT_FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")
const AURA_SHADER: Shader = preload("res://assets/shaders/aura.gdshader")

var body_sprite: AnimatedSprite2D
var aura_sprite: AnimatedSprite2D

var _fighter: Fighter
var _body_material: ShaderMaterial
var _aura_material: ShaderMaterial

var _has_atlas: bool = false
var _current_atlas_path: String = ""
var _frame_size: Vector2i = Vector2i(64, 64)
var _anchor: Vector2i = Vector2i(32, 60)
var _current_anim: StringName = &""
var _last_move_instance_id: int = -1
var _hit_flash_ticks: int = 0
var _visual_tick: int = 0
var _initialized: bool = false


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	process_physics_priority = 20
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	aura_sprite = AnimatedSprite2D.new()
	aura_sprite.name = "AuraSprite"
	aura_sprite.z_index = -1
	aura_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_aura_material = ShaderMaterial.new()
	_aura_material.shader = AURA_SHADER
	aura_sprite.material = _aura_material
	add_child(aura_sprite)

	body_sprite = AnimatedSprite2D.new()
	body_sprite.name = "BodySprite"
	body_sprite.z_index = 0
	body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_material = ShaderMaterial.new()
	_body_material.shader = HIT_FLASH_SHADER
	body_sprite.material = _body_material
	add_child(body_sprite)

	_fighter = get_parent() as Fighter
	if _fighter != null:
		if not _fighter.form_changed.is_connected(_on_form_changed):
			_fighter.form_changed.connect(_on_form_changed)
		if not _fighter.hit_received.is_connected(_on_hit_received):
			_fighter.hit_received.connect(_on_hit_received)
	reload_atlas()


func _physics_process(_delta: float) -> void:
	_ensure_initialized()
	if _fighter == null:
		return

	_visual_tick += 1

	var form: FormData = _fighter.current_form()
	var expected_path: String = _resolve_atlas_path(form)
	if expected_path != _current_atlas_path:
		reload_atlas()

	_sync_visuals(form)


## Palette du combattant : 0 = normale, 1 = alternative (« _alt », J2 en combat miroir).
## Si la variante n'existe pas, la palette normale est utilisée.
var palette_index: int = 0:
	set(value):
		if palette_index == value:
			return
		palette_index = value
		if _fighter != null and body_sprite != null:
			reload_atlas()


## Ajoute le suffixe « _alt » à un chemin de ressource si la palette alternative est demandée et existe.
static func resolve_palette_path(base_path: String, palette: int) -> String:
	if palette <= 0 or base_path.is_empty():
		return base_path
	var alt_path: String = "%s_alt.%s" % [base_path.get_basename(), base_path.get_extension()]
	if ResourceLoader.exists(alt_path) or FileAccess.file_exists(alt_path):
		return alt_path
	return base_path


func _resolve_atlas_path(form: FormData) -> String:
	if form == null:
		return ""
	var base: String = ""
	if not form.spritesheet_path.is_empty():
		base = form.spritesheet_path
	elif form.id != &"":
		base = "res://assets/sprites/fighters/%s.png" % String(form.id)
	return resolve_palette_path(base, palette_index)


func reload_atlas() -> void:
	_ensure_initialized()
	var form: FormData = _fighter.current_form() if _fighter != null else null
	var path: String = _resolve_atlas_path(form)
	_current_atlas_path = path
	_current_anim = &""

	if path.is_empty():
		_apply_missing_atlas()
		return

	var atlas: Dictionary = SpriteAtlasLoader.load_atlas(path)
	if not bool(atlas.get("valid", false)):
		_apply_missing_atlas()
		return

	var frames: SpriteFrames = atlas["frames"] as SpriteFrames
	if frames == null:
		_apply_missing_atlas()
		return

	_has_atlas = true
	_frame_size = atlas["frame_size"] as Vector2i
	_anchor = atlas["anchor"] as Vector2i
	var sc: float = float(atlas.get("texel_scale", 1.0))
	body_sprite.scale = Vector2(sc, sc)
	aura_sprite.scale = Vector2(sc, sc)

	body_sprite.sprite_frames = frames
	aura_sprite.sprite_frames = frames
	body_sprite.visible = true
	aura_sprite.visible = true
	_aura_material.set_shader_parameter("cell_size_px", Vector2(float(_frame_size.x), float(_frame_size.y)))

	_sync_visuals(form)


func has_atlas() -> bool:
	return _has_atlas


func get_current_atlas_path() -> String:
	return _current_atlas_path


func get_current_animation() -> StringName:
	return _current_anim


func _apply_missing_atlas() -> void:
	_has_atlas = false
	if body_sprite != null:
		body_sprite.sprite_frames = null
		body_sprite.visible = false
	if aura_sprite != null:
		aura_sprite.sprite_frames = null
		aura_sprite.visible = false
	queue_redraw()


func _on_form_changed(_new_index: int) -> void:
	reload_atlas()


func _on_hit_received(_blocked: bool) -> void:
	_hit_flash_ticks = HIT_FLASH_TICKS
	if _body_material != null:
		_body_material.set_shader_parameter("flash_amount", 1.0)


func _sync_visuals(form: FormData) -> void:
	var state_name: StringName = _fighter.current_state_name()
	var target_anim: StringName = _resolve_animation(state_name)

	if _has_atlas:
		var spd: float = 0.0 if _fighter.hitstop_ticks > 0 else 1.0
		body_sprite.speed_scale = spd
		aura_sprite.speed_scale = spd

		var flipped: bool = _fighter.facing < 0
		var offset_vec: Vector2 = Vector2(
			(float(_frame_size.x) * 0.5 - float(_anchor.x)) * float(_fighter.facing),
			float(_frame_size.y) * 0.5 - float(_anchor.y)
		)
		body_sprite.flip_h = flipped
		aura_sprite.flip_h = flipped
		body_sprite.offset = offset_vec
		aura_sprite.offset = offset_vec

		if body_sprite.sprite_frames != null and not body_sprite.sprite_frames.has_animation(target_anim):
			target_anim = &"idle" if body_sprite.sprite_frames.has_animation(&"idle") else body_sprite.animation

		var restart_attack: bool = (
			state_name == &"Attack"
			and _fighter.active_move_instance_id != _last_move_instance_id
		)
		if state_name == &"Attack":
			_last_move_instance_id = _fighter.active_move_instance_id

		if target_anim != _current_anim or restart_attack:
			_play_anim_sfx(target_anim)
			_current_anim = target_anim
			if body_sprite.sprite_frames != null and body_sprite.sprite_frames.has_animation(target_anim):
				body_sprite.play(target_anim)
				aura_sprite.play(target_anim)
				if restart_attack:
					body_sprite.frame = 0
					aura_sprite.frame = 0
		else:
			if aura_sprite.animation != body_sprite.animation or aura_sprite.frame != body_sprite.frame:
				aura_sprite.play(body_sprite.animation)
				aura_sprite.frame = body_sprite.frame
	else:
		_current_anim = target_anim

	if state_name == &"Charge" and _visual_tick % 50 == 0:
		_sfx(&"charge")
	_update_charge_particles(state_name == &"Charge" or state_name == &"Transform", form)

	# Hit flash shader (2 ticks on hit)
	if _hit_flash_ticks > 0:
		_body_material.set_shader_parameter("flash_amount", 1.0)
		_hit_flash_ticks -= 1
	else:
		_body_material.set_shader_parameter("flash_amount", 0.0)

	# Aura shader parameters
	var aura_col: Color = form.aura_color if form != null else Color(0.25, 0.82, 1.0, 1.0)
	var aura_intensity: float = 0.22
	var aura_speed: float = 3.5
	if state_name == &"KO":
		aura_intensity = 0.0
	elif state_name == &"Transform":
		aura_intensity = 1.6
		aura_speed = 9.0
	elif state_name == &"Charge":
		aura_intensity = 1.35
		aura_speed = 9.0
	elif _fighter.form_index >= 2:
		aura_intensity = 0.75
		aura_speed = 5.5
	elif _fighter.form_index == 1:
		aura_intensity = 0.38
		aura_speed = 4.2

	_aura_material.set_shader_parameter("aura_color", aura_col)
	_aura_material.set_shader_parameter("aura_intensity", aura_intensity)
	_aura_material.set_shader_parameter("aura_speed", aura_speed)
	aura_sprite.visible = _has_atlas and aura_intensity > 0.01

	if not _has_atlas or DEBUG_BOXES:
		queue_redraw()


const ANIM_SFX: Dictionary = {
	&"jab": &"swing", &"jab2": &"swing", &"kick": &"swing", &"air_attack": &"swing",
	&"finisher": &"swing_heavy", &"smash": &"swing_heavy", &"dash_attack": &"swing_heavy",
	&"dash": &"dash", &"jump": &"jump", &"throw": &"kunai", &"sp": &"energy_shot",
	&"transform": &"transform", &"kawarimi": &"poof", &"charge": &"charge",
}


func _play_anim_sfx(anim: StringName) -> void:
	if ANIM_SFX.has(anim):
		_sfx(ANIM_SFX[anim])


func _sfx(id: StringName) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", id)


var _charge_particles: CPUParticles2D


## Particules de chakra qui montent autour du corps pendant la charge et la transformation.
func _update_charge_particles(active: bool, form: FormData) -> void:
	if _charge_particles == null:
		if not active:
			return
		_charge_particles = CPUParticles2D.new()
		_charge_particles.amount = 36
		_charge_particles.lifetime = 0.6
		_charge_particles.position = Vector2(0.0, -Fighter.BODY_HEIGHT * 0.5)
		_charge_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_charge_particles.emission_rect_extents = Vector2(Fighter.BODY_WIDTH * 0.8, Fighter.BODY_HEIGHT * 0.5)
		_charge_particles.direction = Vector2(0.0, -1.0)
		_charge_particles.spread = 12.0
		_charge_particles.gravity = Vector2(0.0, -120.0)
		_charge_particles.initial_velocity_min = 30.0
		_charge_particles.initial_velocity_max = 80.0
		_charge_particles.scale_amount_min = 1.0
		_charge_particles.scale_amount_max = 2.5
		_charge_particles.z_index = 2
		_charge_particles.color_ramp = Gradient.new()
		_charge_particles.color_ramp.set_color(0, Color(1, 1, 1, 0.95))
		add_child(_charge_particles)
	var col: Color = form.aura_color if form != null else Color(0.3, 0.85, 1.0)
	_charge_particles.color_ramp.set_color(1, Color(col.r, col.g, col.b, 0.0))
	_charge_particles.emitting = active


func _resolve_animation(state_name: StringName) -> StringName:
	match state_name:
		&"Idle":
			return &"idle"
		&"Run":
			return &"run"
		&"Air":
			return &"jump" if _fighter.velocity.y < 0.0 else &"fall"
		&"Dash":
			return &"dash"
		&"Attack":
			if _fighter.active_move != null and _fighter.active_move.animation != &"":
				return _fighter.active_move.animation
			return &"jab"
		&"Guard", &"Blockstun":
			return &"guard"
		&"Charge":
			return &"charge"
		&"Transform":
			return &"transform"
		&"Kawarimi":
			return &"kawarimi"
		&"Levitate":
			return &"levitate"
		&"Hitstun":
			return &"hitstun"
		&"Launched":
			return &"launched"
		&"KO":
			return &"ko"
		_:
			return &"idle"


func _draw() -> void:
	if _fighter == null:
		return

	if not _has_atlas:
		_draw_fallback_fighter()

	if DEBUG_BOXES:
		var hurt_local: Rect2 = Rect2(
			-Fighter.BODY_WIDTH * 0.5,
			-Fighter.BODY_HEIGHT,
			Fighter.BODY_WIDTH,
			Fighter.BODY_HEIGHT
		)
		draw_rect(hurt_local, Color(0.15, 0.9, 0.3, 0.25))
		draw_rect(hurt_local, Color(0.15, 0.9, 0.3, 0.85), false, 1.0)

		var hit_world: Rect2 = _fighter.get_active_hitbox_world()
		if hit_world.size.x > 0.0 and hit_world.size.y > 0.0:
			var hit_local: Rect2 = Rect2(hit_world.position - _fighter.global_position, hit_world.size)
			draw_rect(hit_local, Color(0.95, 0.15, 0.15, 0.38))
			draw_rect(hit_local, Color(1.0, 0.2, 0.2, 0.9), false, 1.0)


func _draw_fallback_fighter() -> void:
	var form: FormData = _fighter.current_form()
	var body_color: Color = Color(0.22, 0.56, 0.96, 1.0)
	if _fighter.body_color_override.a > 0.0:
		body_color = _fighter.body_color_override
	elif form != null:
		body_color = form.body_color

	var state_name: StringName = _fighter.current_state_name()
	if state_name == &"KO":
		body_color = body_color.darkened(0.5)
		draw_rect(
			Rect2(-Fighter.BODY_HEIGHT * 0.5, -Fighter.BODY_WIDTH * 0.5, Fighter.BODY_HEIGHT, Fighter.BODY_WIDTH * 0.5),
			body_color
		)
		return

	_draw_jagged_aura(form, state_name)
	if _hit_flash_ticks > 0:
		body_color = Color.WHITE
	draw_rect(
		Rect2(-Fighter.BODY_WIDTH * 0.5, -Fighter.BODY_HEIGHT, Fighter.BODY_WIDTH, Fighter.BODY_HEIGHT),
		body_color
	)
	if state_name == &"Guard" or state_name == &"Blockstun":
		var shield_x: float = (Fighter.BODY_WIDTH * 0.5 + 2.0) * float(_fighter.facing)
		draw_line(
			Vector2(shield_x, -Fighter.BODY_HEIGHT + 2.0),
			Vector2(shield_x, -2.0),
			Color(0.4, 0.9, 1.0, 0.9),
			3.0
		)
	var dir: float = float(_fighter.facing)
	var nose: PackedVector2Array = PackedVector2Array([
		Vector2(dir * (Fighter.BODY_WIDTH * 0.5 + 7.0), -Fighter.BODY_HEIGHT + 11.0),
		Vector2(dir * (Fighter.BODY_WIDTH * 0.5 + 1.0), -Fighter.BODY_HEIGHT + 7.0),
		Vector2(dir * (Fighter.BODY_WIDTH * 0.5 + 1.0), -Fighter.BODY_HEIGHT + 15.0),
	])
	draw_colored_polygon(nose, Color.WHITE)


func _draw_jagged_aura(form: FormData, state_name: StringName) -> void:
	var base_aura: Color = form.aura_color if form != null else Color(0.25, 0.82, 1.0, 1.0)
	var is_charging: bool = state_name == &"Charge"
	var is_transforming: bool = state_name == &"Transform"

	var pulse: float = 0.5 + 0.5 * sin(float(_visual_tick) * (0.45 if is_charging or is_transforming else 0.18))
	var alpha: float = 0.24 + 0.08 * pulse
	var spike_len: float = 4.0 + 2.5 * pulse
	if is_charging:
		alpha = 0.58 + 0.26 * pulse
		spike_len = 10.0 + 6.0 * pulse
	elif is_transforming:
		alpha = 0.72 + 0.25 * pulse
		spike_len = 14.0 + 8.0 * pulse

	var aura_col: Color = Color(base_aura.r, base_aura.g, base_aura.b, alpha)
	var center: Vector2 = Vector2(0.0, -Fighter.BODY_HEIGHT * 0.5)
	var rx: float = Fighter.BODY_WIDTH * 0.5 + 3.0
	var ry: float = Fighter.BODY_HEIGHT * 0.5 + 3.0
	var segments: int = 16
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(segments):
		var angle: float = (float(i) / float(segments)) * TAU
		var jag: float = spike_len if (i % 2 == 0) else 2.0
		var phase_offset: float = sin(float(_visual_tick) * 0.35 + float(i) * 1.1) * (2.5 if is_charging else 1.0)
		var px: float = center.x + cos(angle) * (rx + jag + phase_offset)
		var py: float = center.y + sin(angle) * (ry + jag + phase_offset)
		pts.append(Vector2(px, py))
	draw_colored_polygon(pts, aura_col)

	if is_charging or is_transforming:
		draw_rect(
			Rect2(-Fighter.BODY_WIDTH * 0.5 - 2.0, -Fighter.BODY_HEIGHT - 2.0, Fighter.BODY_WIDTH + 4.0, Fighter.BODY_HEIGHT + 4.0),
			Color(base_aura.r, base_aura.g, base_aura.b, 0.9),
			false,
			2.0
		)
	if is_transforming:
		var ring_radius: float = 16.0 + 26.0 * pulse
		draw_arc(center, ring_radius, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.8), 2.0)
