class_name AIController
extends RefCounted
## IA d'un combattant (DESIGN.md §5.5) : elle ne fait que remplir un FighterInput, comme un joueur.
## Elle voit l'adversaire avec un retard de `profile.reaction_ticks` et ne touche jamais à la physique
## ni aux états. Le hasard passe par une graine pour que les tests soient reproductibles.

const STUN_STATES: Array[StringName] = [&"Hitstun", &"Blockstun", &"Launched"]
const FAR_RANGE: float = 200.0
const THREAT_RANGE: float = 80.0
## Un projectile est une menace s'il arrive sur l'IA en moins de ce nombre de ticks.
const PROJECTILE_THREAT_TICKS: float = 32.0
const TICKS_PER_SECOND: float = 60.0

var profile: AIProfile
var fighter: Fighter
var combat_world: CombatWorld
var input: FighterInput = FighterInput.new()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _history: Array[Dictionary] = []
var _held_prev: Dictionary = {}
var _held_now: Dictionary = {}

var _threat_rolled: bool = false
var _guarding: bool = false
var _stun_rolled: bool = false
var _launch_rolled: bool = false
var _pursuing: bool = false
var _combo_target: int = 1
var _want_smash: bool = false
var _charge_ticks_left: int = 0


func setup(p_fighter: Fighter, p_profile: AIProfile, p_world: CombatWorld = null, seed_value: int = 0) -> void:
	fighter = p_fighter
	profile = p_profile if p_profile != null else AIProfile.new()
	combat_world = p_world
	_rng.seed = seed_value
	reset()


func reset() -> void:
	input.reset()
	_history.clear()
	_held_prev.clear()
	_held_now.clear()
	_threat_rolled = false
	_guarding = false
	_stun_rolled = false
	_launch_rolled = false
	_pursuing = false
	_charge_ticks_left = 0


## À appeler une fois par tick, avant la mise à jour du combattant.
func update() -> FighterInput:
	input.begin_tick()
	_held_now = {}
	if fighter != null and fighter.opponent != null and not fighter.is_ko():
		_record_observation()
		_decide(_delayed_observation())
	_held_prev = _held_now
	return input


# --- Perception ---------------------------------------------------------------

func _record_observation() -> void:
	var opp: Fighter = fighter.opponent
	var form: FormData = opp.current_form()
	_history.append({
		"pos": opp.global_position,
		"state": opp.current_state_name(),
		"attacking": opp.current_state_name() == &"Attack",
		"in_air": not opp.is_on_floor(),
		"health_ratio": float(opp.health) / float(form.max_health if form != null else 1000),
		"projectile_threat": _has_projectile_threat(),
	})
	var keep: int = profile.reaction_ticks + 1
	while _history.size() > keep:
		_history.pop_front()


func _delayed_observation() -> Dictionary:
	return _history[0]


func _has_projectile_threat() -> bool:
	if combat_world == null:
		return false
	var me: Vector2 = fighter.get_center_world()
	for proj: Projectile in combat_world.projectiles:
		if proj == null or proj.is_destroyed or proj.team == fighter.team:
			continue
		var to_me: Vector2 = me - proj.global_position
		var speed: float = proj.velocity.length()
		if speed <= 0.0 or to_me.dot(proj.velocity) <= 0.0:
			continue
		if to_me.length() / (speed / TICKS_PER_SECOND) < PROJECTILE_THREAT_TICKS:
			return true
	return false


# --- Décision -----------------------------------------------------------------

func _decide(seen: Dictionary) -> void:
	var my_state: StringName = fighter.current_state_name()
	var to_opp: Vector2 = (seen["pos"] as Vector2) - fighter.global_position
	var dist: float = absf(to_opp.x)
	var dir: float = signf(to_opp.x) if absf(to_opp.x) > 1.0 else float(fighter.facing)

	# 1. Sous les coups : Kawarimi éventuel, tiré une fois par stun.
	if my_state in STUN_STATES:
		if not _stun_rolled:
			_stun_rolled = true
			if _roll(profile.kawarimi_chance) and fighter.can_kawarimi():
				_press(&"guard_kawarimi")
		return
	_stun_rolled = false

	# 2. Menace visible (avec retard) : garde, tirée une fois par menace.
	var threat: bool = (bool(seen["attacking"]) and dist < THREAT_RANGE) or bool(seen["projectile_threat"])
	if threat:
		if not _threat_rolled:
			_threat_rolled = true
			_guarding = _roll(profile.guard_chance)
		if _guarding and my_state != &"Attack":
			_hold(&"guard_kawarimi")
			return
	else:
		_threat_rolled = false
		_guarding = false

	# 3. Combo en cours.
	if my_state == &"Attack":
		_continue_combo(dist, dir)
		return

	# 4. Transformation ou ultime quand le chakra est plein.
	if fighter.is_chakra_full():
		var form: FormData = fighter.current_form()
		var my_ratio: float = float(fighter.health) / float(form.max_health if form != null else 1000)
		if fighter.can_transform() and (profile.transform_asap or my_ratio < 0.5):
			_press(&"awaken_ultimate")
			return
		if not fighter.can_transform() and form != null and form.ultimate != null and dist < 70.0:
			_press(&"awaken_ultimate")
			return

	# 5. Poursuite d'un adversaire projeté.
	if seen["state"] == &"Launched":
		if not _launch_rolled:
			_launch_rolled = true
			_pursuing = _roll(profile.pursue_chance)
		if _pursuing and fighter.can_dash() and to_opp.length() > 50.0:
			input.set_move(to_opp.normalized())
			_press(&"chakra_dash")
			return
	else:
		_launch_rolled = false
		_pursuing = false

	# 6. Lévitation (stade 3) pour aller chercher un adversaire en l'air.
	if my_state == &"Levitate":
		input.set_move(to_opp.normalized() if to_opp.length() > profile.preferred_range else Vector2.ZERO)
		if to_opp.length() <= profile.preferred_range + 8.0:
			_start_combo()
		return
	if fighter.can_levitate() and bool(seen["in_air"]) and to_opp.y < -60.0:
		_press(&"jump")
		input.set_move(to_opp.normalized())
		return

	# 7. Distance.
	if dist > FAR_RANGE:
		_far_behaviour(dir)
	elif dist > profile.preferred_range + 8.0:
		_charge_ticks_left = 0
		input.set_move(Vector2(dir, 0.0))
		if _per_second(profile.projectile_rate * 0.5):
			_press(&"attack_projectile")
	else:
		_charge_ticks_left = 0
		if _per_second(profile.sp_rate) and _can_afford(fighter.current_form().sp2 if fighter.current_form() != null else null):
			_press(&"jutsu_sp2")
		else:
			_start_combo()


func _far_behaviour(dir: float) -> void:
	var form: FormData = fighter.current_form()
	if _charge_ticks_left > 0:
		_charge_ticks_left -= 1
		_hold(&"chakra_charge")
		return
	if form != null and fighter.chakra < form.max_chakra and _per_second(profile.charge_rate):
		_charge_ticks_left = _rng.randi_range(40, 90)
		_hold(&"chakra_charge")
		return
	if _per_second(profile.sp_rate) and _can_afford(form.sp1 if form != null else null):
		_press(&"jutsu_sp1")
		return
	if _per_second(profile.projectile_rate):
		_press(&"attack_projectile")
		return
	if _per_second(profile.dash_approach_rate) and fighter.can_dash():
		input.set_move(Vector2(dir, 0.0))
		_press(&"chakra_dash")
		return
	input.set_move(Vector2(dir, 0.0))


func _start_combo() -> void:
	_combo_target = _rng.randi_range(1, profile.max_combo)
	_want_smash = _roll(profile.smash_chance)
	_press(&"attack_melee")


func _continue_combo(dist: float, dir: float) -> void:
	if dist > 70.0 or fighter.attack_combo_index < 0:
		return
	var hits_done: int = fighter.attack_combo_index + 1
	if hits_done >= _combo_target:
		if _want_smash:
			input.set_move(Vector2(dir, 0.0))
			_press(&"attack_melee")
		return
	_press(&"attack_melee")


# --- Outils -------------------------------------------------------------------

## Appui bref : on relâche un tick sur deux pour créer un front montant.
func _press(action: StringName) -> void:
	if bool(_held_prev.get(action, false)):
		return
	input.set_action(action, true)
	_held_now[action] = true


## Maintien continu (garde, charge).
func _hold(action: StringName) -> void:
	input.set_action(action, true)
	_held_now[action] = true


func _roll(chance: float) -> bool:
	return _rng.randf() < chance


func _per_second(rate: float) -> bool:
	return _rng.randf() < rate / TICKS_PER_SECOND


func _can_afford(move: MoveData) -> bool:
	return move != null and fighter.chakra >= move.chakra_cost
