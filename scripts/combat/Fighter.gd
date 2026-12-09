class_name Fighter
extends CharacterBody2D
## Combattant mince : ressources, physique de base, boîtes et délégation à StateMachine.

signal form_changed(new_index: int)
signal projectile_requested(data: ProjectileData, spawn_pos: Vector2, velocity: Vector2)

const DEBUG_BOXES: bool = true

const BODY_WIDTH: float = 20.0
const BODY_HEIGHT: float = 44.0

const GRAVITY: float = 1150.0
const MAX_FALL_SPEED: float = 520.0
const FAST_DROP_SPEED: float = 680.0
const JUMP_VELOCITY: float = -390.0
const AIR_JUMP_VELOCITY: float = -340.0
const GROUND_FRICTION: float = 900.0
const AIR_ACCEL: float = 1200.0
const AIR_DRAG: float = 200.0

const DASH_COST: int = 10
const DASH_SPEED: float = 440.0
const DASH_TICKS: int = 12
const DASH_HOMING_HALF_ANGLE_DEG: float = 30.0

const GUARD_DAMAGE_REDUCTION: float = 0.8
const SOFT_PUSH_SPEED: float = 180.0
const LAUNCHED_WAKEUP_TICKS: int = 10

const CHAKRA_CHARGE_PER_SEC: float = 36.0
const TRANSFORM_TICKS: int = 40
const TRANSFORM_SHOCKWAVE_TICK: int = 32
const TRANSFORM_SHOCKWAVE_RADIUS: float = 115.0
const TRANSFORM_SHOCKWAVE_KNOCKBACK: float = 340.0
const KAWARIMI_COST: int = 25
const KAWARIMI_COOLDOWN_TICKS: int = 240
const KAWARIMI_INVINCIBLE_TICKS: int = 10
const KAWARIMI_BEHIND_OFFSET: float = 30.0
const LEVITATE_ACCEL: float = 1600.0
const LEVITATE_DECEL: float = 1100.0
const ARENA_MIN_X: float = 16.0
const ARENA_MAX_X: float = 1264.0

@export var fighter_data: FighterData
@export var form_index: int = 0
@export var team: int = 0
@export var body_color_override: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var facing: int = 1

var input: FighterInput
var opponent: Fighter

var health: int = 1000
var chakra: int = 50
var hitstop_ticks: int = 0
var air_jumps_left: int = 0
var stun_ticks: int = 0
var invincible_ticks: int = 0
var kawarimi_cooldown_ticks: int = 0

var active_move: MoveData
var active_move_instance_id: int = 0
var attack_tick: int = 0
var attack_combo_index: int = -1
var attack_connected: bool = false

var pending_move: MoveData
var pending_combo_index: int = -1

var state_machine: StateMachine
var _self_drain_tick: int = 0
var _visual_tick: int = 0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_init_state_machine()
	setup_from_data()


func _physics_process(delta: float) -> void:
	_visual_tick += 1
	if hitstop_ticks > 0:
		hitstop_ticks -= 1
		queue_redraw()
		return

	if invincible_ticks > 0:
		invincible_ticks -= 1
	if kawarimi_cooldown_ticks > 0:
		kawarimi_cooldown_ticks -= 1

	state_machine.physics_update(delta)
	_process_form_passives()
	queue_redraw()


func _draw() -> void:
	var form: FormData = current_form()
	var body_color: Color = Color(0.22, 0.56, 0.96, 1.0)
	if body_color_override.a > 0.0:
		body_color = body_color_override
	elif form != null:
		body_color = form.body_color

	var state_name: StringName = current_state_name()
	if state_name == &"KO":
		body_color = body_color.darkened(0.5)
		draw_rect(Rect2(-BODY_HEIGHT * 0.5, -BODY_WIDTH * 0.5, BODY_HEIGHT, BODY_WIDTH * 0.5), body_color)
	else:
		_draw_jagged_aura(form, state_name)
		draw_rect(Rect2(-BODY_WIDTH * 0.5, -BODY_HEIGHT, BODY_WIDTH, BODY_HEIGHT), body_color)
		if state_name == &"Guard" or state_name == &"Blockstun":
			var shield_x: float = (BODY_WIDTH * 0.5 + 2.0) * float(facing)
			draw_line(
				Vector2(shield_x, -BODY_HEIGHT + 2.0),
				Vector2(shield_x, -2.0),
				Color(0.4, 0.9, 1.0, 0.9),
				3.0
			)
		var dir: float = float(facing)
		var nose: PackedVector2Array = PackedVector2Array([
			Vector2(dir * (BODY_WIDTH * 0.5 + 7.0), -BODY_HEIGHT + 11.0),
			Vector2(dir * (BODY_WIDTH * 0.5 + 1.0), -BODY_HEIGHT + 7.0),
			Vector2(dir * (BODY_WIDTH * 0.5 + 1.0), -BODY_HEIGHT + 15.0),
		])
		draw_colored_polygon(nose, Color.WHITE)

	if DEBUG_BOXES:
		var hurt_local: Rect2 = Rect2(-BODY_WIDTH * 0.5, -BODY_HEIGHT, BODY_WIDTH, BODY_HEIGHT)
		draw_rect(hurt_local, Color(0.15, 0.9, 0.3, 0.25))
		draw_rect(hurt_local, Color(0.15, 0.9, 0.3, 0.85), false, 1.0)

		var hit_world: Rect2 = get_active_hitbox_world()
		if hit_world.size.x > 0.0 and hit_world.size.y > 0.0:
			var hit_local: Rect2 = Rect2(hit_world.position - global_position, hit_world.size)
			draw_rect(hit_local, Color(0.95, 0.15, 0.15, 0.38))
			draw_rect(hit_local, Color(1.0, 0.2, 0.2, 0.9), false, 1.0)


func setup_from_data() -> void:
	var form: FormData = current_form()
	if form != null:
		health = form.max_health
		chakra = int(form.max_chakra / 2)
		air_jumps_left = form.air_jumps
	else:
		health = 1000
		chakra = 50
		air_jumps_left = 1

	hitstop_ticks = 0
	stun_ticks = 0
	invincible_ticks = 0
	kawarimi_cooldown_ticks = 0
	_self_drain_tick = 0
	_visual_tick = 0
	active_move = null
	pending_move = null
	pending_combo_index = -1
	attack_combo_index = -1
	attack_tick = 0
	attack_connected = false
	velocity = Vector2.ZERO
	state_machine.start(&"Idle")


func current_form() -> FormData:
	if fighter_data == null or fighter_data.forms.is_empty():
		return null
	var idx: int = clampi(form_index, 0, fighter_data.forms.size() - 1)
	return fighter_data.forms[idx]


func current_state_name() -> StringName:
	return state_machine.current_name if state_machine != null else &""


func is_ko() -> bool:
	return health <= 0 or current_state_name() == &"KO"


func is_invincible() -> bool:
	return invincible_ticks > 0 or current_state_name() == &"Transform"


func can_levitate() -> bool:
	var form: FormData = current_form()
	return form != null and form.can_levitate


func air_return_state() -> StringName:
	return &"Levitate" if can_levitate() else &"Air"


func can_transform() -> bool:
	return fighter_data != null and (form_index + 1) < fighter_data.forms.size()


func is_chakra_full() -> bool:
	var form: FormData = current_form()
	var cap: int = form.max_chakra if form != null else 100
	return chakra >= cap


func can_kawarimi() -> bool:
	return chakra >= KAWARIMI_COST and kawarimi_cooldown_ticks <= 0


func try_start_move(move: MoveData, combo_idx: int = -1) -> bool:
	if move == null:
		return false
	if move.chakra_cost > 0 and chakra < move.chakra_cost:
		return false
	queue_move(move, combo_idx)
	return true


func try_awaken_or_ultimate() -> StringName:
	if not is_chakra_full():
		return &""
	if can_transform():
		return &"Transform"
	var form: FormData = current_form()
	if form != null and form.ultimate != null and try_start_move(form.ultimate, -1):
		return &"Attack"
	return &""


func apply_transformation_advance() -> void:
	if not can_transform():
		return
	var old_form: FormData = current_form()
	var old_max_hp: int = old_form.max_health if old_form != null else 1000
	var ratio: float = float(health) / float(maxi(1, old_max_hp))
	var was_alive: bool = health > 0

	form_index += 1
	var new_form: FormData = current_form()
	var new_max_hp: int = new_form.max_health if new_form != null else old_max_hp
	if was_alive:
		health = clampi(int(round(ratio * float(new_max_hp))), 1, new_max_hp)
	else:
		health = 0
	chakra = 0
	_self_drain_tick = 0
	recharge_air_jumps()
	form_changed.emit(form_index)


func request_projectile(proj_data: ProjectileData, spawn_pos: Vector2, proj_vel: Vector2) -> void:
	if proj_data == null:
		return
	projectile_requested.emit(proj_data, spawn_pos, proj_vel)


func spawn_kawarimi_log(origin_pos: Vector2) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var log_node: KawarimiLog = KawarimiLog.new()
	log_node.global_position = origin_pos
	parent_node.add_child(log_node)


func can_dash() -> bool:
	return chakra >= DASH_COST


func spend_chakra(amount: int) -> bool:
	if amount <= 0:
		return true
	if chakra < amount:
		return false
	chakra -= amount
	return true


func add_chakra(amount: int) -> void:
	var form: FormData = current_form()
	var cap: int = form.max_chakra if form != null else 100
	chakra = clampi(chakra + amount, 0, cap)


func recharge_air_jumps() -> void:
	var form: FormData = current_form()
	air_jumps_left = form.air_jumps if form != null else 1


func apply_gravity(delta: float, mult: float = 1.0, max_fall: float = MAX_FALL_SPEED) -> void:
	velocity.y = minf(velocity.y + GRAVITY * mult * delta, max_fall)


func queue_move(move: MoveData, combo_idx: int = -1) -> void:
	pending_move = move
	pending_combo_index = combo_idx


func queue_combo_start() -> bool:
	var form: FormData = current_form()
	if form == null or form.combo.is_empty() or form.combo[0] == null:
		return false
	queue_move(form.combo[0], 0)
	return true


func mark_attack_connected() -> void:
	attack_connected = true


func update_facing_towards_opponent() -> void:
	if opponent == null or opponent.is_ko():
		return
	var dx: float = opponent.global_position.x - global_position.x
	if absf(dx) > 1.0:
		facing = 1 if dx > 0.0 else -1


func get_center_world() -> Vector2:
	return global_position + Vector2(0.0, -BODY_HEIGHT * 0.5)


func get_hurtbox_world() -> Rect2:
	return Rect2(
		global_position + Vector2(-BODY_WIDTH * 0.5, -BODY_HEIGHT),
		Vector2(BODY_WIDTH, BODY_HEIGHT)
	)


func get_active_hitbox_world() -> Rect2:
	if active_move == null:
		return Rect2()
	if attack_tick < active_move.startup or attack_tick >= active_move.startup + active_move.active:
		return Rect2()
	var hb: Rect2 = active_move.hitbox
	if hb.size.x <= 0.0 or hb.size.y <= 0.0:
		return Rect2()
	var world_x: float = (
		global_position.x + hb.position.x
		if facing >= 0
		else global_position.x - hb.position.x - hb.size.x
	)
	return Rect2(world_x, global_position.y + hb.position.y, hb.size.x, hb.size.y)


func is_attack_from_front(attacker: Fighter) -> bool:
	if attacker == null:
		return true
	var dx: float = attacker.global_position.x - global_position.x
	if absf(dx) < 0.001:
		return attacker.facing != facing
	return dx * float(facing) >= 0.0


func receive_hit(attacker: Fighter, move: MoveData, is_projectile: bool = false, hit_dir_override: int = 0) -> bool:
	if move == null or is_ko() or is_invincible():
		return false

	var attacker_form: FormData = attacker.current_form() if attacker != null else null
	var mult: float = attacker_form.attack_mult if attacker_form != null else 1.0
	var raw_damage: int = maxi(1, int(round(float(move.damage) * mult)))

	var defender_form: FormData = current_form()
	var defender_max_hp: int = defender_form.max_health if defender_form != null else 1000
	var burn_damage: int = 0
	if attacker_form != null and attacker_form.burn_percent > 0.0:
		burn_damage = maxi(1, int(round(float(defender_max_hp) * attacker_form.burn_percent)))

	var atk_facing: int = attacker.facing if attacker != null else -facing
	var from_front: bool = is_attack_from_front(attacker)
	if is_projectile and hit_dir_override != 0:
		atk_facing = hit_dir_override
		from_front = (hit_dir_override != facing)

	var state_name: StringName = current_state_name()
	var blocked: bool = (state_name == &"Guard" or state_name == &"Blockstun") and from_front

	if blocked:
		var final_damage: int = int(round(float(raw_damage) * (1.0 - GUARD_DAMAGE_REDUCTION)))
		health = maxi(0, health - final_damage)
		velocity = Vector2(move.knockback.x * 0.5 * float(atk_facing), 0.0)
		if health <= 0:
			state_machine.transition_to(&"KO")
		else:
			stun_ticks = move.blockstun
			state_machine.transition_to(&"Blockstun")
		return true

	health = maxi(0, health - (raw_damage + burn_damage))
	velocity = Vector2(move.knockback.x * float(atk_facing), move.knockback.y)
	if health <= 0:
		state_machine.transition_to(&"KO")
	else:
		stun_ticks = move.hitstun
		state_machine.transition_to(&"Launched" if move.launches else &"Hitstun")
	return false


func _process_form_passives() -> void:
	var form: FormData = current_form()
	if form == null or form.self_drain_interval <= 0 or is_ko():
		_self_drain_tick = 0
		return
	_self_drain_tick += 1
	if _self_drain_tick >= form.self_drain_interval:
		_self_drain_tick = 0
		if health > 1:
			health = maxi(1, health - 1)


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
	var center: Vector2 = Vector2(0.0, -BODY_HEIGHT * 0.5)
	var rx: float = BODY_WIDTH * 0.5 + 3.0
	var ry: float = BODY_HEIGHT * 0.5 + 3.0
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
			Rect2(-BODY_WIDTH * 0.5 - 2.0, -BODY_HEIGHT - 2.0, BODY_WIDTH + 4.0, BODY_HEIGHT + 4.0),
			Color(base_aura.r, base_aura.g, base_aura.b, 0.9),
			false,
			2.0
		)
	if is_transforming:
		var ring_radius: float = 16.0 + 26.0 * pulse
		draw_arc(center, ring_radius, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.8), 2.0)


func _init_state_machine() -> void:
	state_machine = StateMachine.new()
	state_machine.register(&"Idle", IdleState.new(self))
	state_machine.register(&"Run", RunState.new(self))
	state_machine.register(&"Air", AirState.new(self))
	state_machine.register(&"Dash", DashState.new(self))
	state_machine.register(&"Attack", AttackState.new(self))
	state_machine.register(&"Guard", GuardState.new(self))
	state_machine.register(&"Charge", ChargeState.new(self))
	state_machine.register(&"Transform", TransformState.new(self))
	state_machine.register(&"Kawarimi", KawarimiState.new(self))
	state_machine.register(&"Levitate", LevitateState.new(self))
	state_machine.register(&"Hitstun", HitstunState.new(self))
	state_machine.register(&"Blockstun", BlockstunState.new(self))
	state_machine.register(&"Launched", LaunchedState.new(self))
	state_machine.register(&"KO", KOState.new(self))
