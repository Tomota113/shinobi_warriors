extends RefCounted
## Tests headless du cœur de combat (Étape 1a) exécutés sur Battle.tscn avec de vrais ticks physiques.

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")

var _tree: SceneTree
var _assert_cb: Callable


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	await _test_jab_single_hit_and_damage()
	await _test_hitstop_freezes_both_fighters()
	await _test_four_hit_combo_buffer()
	await _test_guard_front_vs_back()
	await _test_smash_launches_and_recovers()
	await _test_double_jump_limit()
	await _test_dash_chakra_cost_and_refusal()
	await _test_ko_at_zero_health()


func _assert(condition: bool, label: String) -> void:
	_assert_cb.call(condition, label)


func _spawn_battle() -> Dictionary:
	var battle: BattleScene = BATTLE_SCENE.instantiate() as BattleScene
	_tree.root.add_child(battle)
	await _tree.physics_frame
	await _tree.physics_frame

	var fi1: FighterInput = FighterInput.new()
	var fi2: FighterInput = FighterInput.new()
	battle.set_fighter_input(0, fi1)
	battle.set_fighter_input(1, fi2)
	return {
		"battle": battle,
		"p1": battle.fighter_p1,
		"p2": battle.fighter_p2,
		"fi1": fi1,
		"fi2": fi2,
	}


func _cleanup_battle(battle: BattleScene) -> void:
	if is_instance_valid(battle):
		battle.queue_free()
	await _tree.physics_frame


func _step_idle(fi1: FighterInput, fi2: FighterInput, ticks: int = 1) -> void:
	for _i: int in range(ticks):
		fi1.begin_tick()
		fi2.begin_tick()
		await _tree.physics_frame


func _test_jab_single_hit_and_damage() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	p1.facing = 1
	p2.facing = -1

	var log: Dictionary = {"count": 0, "move_id": &""}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		log["count"] = int(log["count"]) + 1
		log["move_id"] = move.id
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 20)

	_assert(int(log["count"]) == 1, "Combat : un jab au contact touche exactement une fois")
	_assert(log["move_id"] == &"jab1", "Combat : le coup déclenché est jab1")
	_assert(p2.health == 965, "Combat : jab1 inflige 35 dégâts (965 PV restants)")
	_assert(p1.chakra == 53, "Combat : le toucheur gagne +3 chakra (53)")
	_assert(p2.chakra == 51, "Combat : le touché gagne +1 chakra (51)")

	await _cleanup_battle(battle)


func _test_hitstop_freezes_both_fighters() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)

	var log: Dictionary = {"hit": false, "hitstop": 0}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		log["hit"] = true
		log["hitstop"] = move.hitstop
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	var safety: int = 0
	while not bool(log["hit"]) and safety < 20:
		await _step_idle(fi1, fi2, 1)
		safety += 1

	var expected_hitstop: int = int(log["hitstop"])
	_assert(bool(log["hit"]) and expected_hitstop == 3, "Hitstop : coup détecté avec hitstop == 3")
	_assert(
		p1.hitstop_ticks == 3 and p2.hitstop_ticks == 3,
		"Hitstop : les deux combattants reçoivent 3 ticks de hitstop"
	)

	var p1_pos: Vector2 = p1.global_position
	var p2_pos: Vector2 = p2.global_position
	var p1_atk_tick: int = p1.attack_tick
	var p2_stun: int = p2.stun_ticks

	var frozen_all_ticks: bool = true
	for _i: int in range(expected_hitstop):
		await _step_idle(fi1, fi2, 1)
		if (
			p1.global_position != p1_pos
			or p2.global_position != p2_pos
			or p1.attack_tick != p1_atk_tick
			or p2.stun_ticks != p2_stun
		):
			frozen_all_ticks = false

	_assert(frozen_all_ticks, "Hitstop : positions, attack_tick et stun_ticks gelés pendant 3 ticks")
	_assert(p1.hitstop_ticks == 0 and p2.hitstop_ticks == 0, "Hitstop : compteurs revenus à 0")

	await _step_idle(fi1, fi2, 1)
	_assert(
		p1.attack_tick == p1_atk_tick + 1 and p2.stun_ticks == p2_stun - 1,
		"Hitstop : les deux combattants reprennent leur logique au tick suivant"
	)

	await _cleanup_battle(battle)


func _test_four_hit_combo_buffer() -> void:
	# Sans appui supplémentaire : 1 seul coup
	var ctx_single: Dictionary = await _spawn_battle()
	var battle_s: BattleScene = ctx_single["battle"]
	var p1_s: Fighter = ctx_single["p1"]
	var p2_s: Fighter = ctx_single["p2"]
	var fi1_s: FighterInput = ctx_single["fi1"]
	var fi2_s: FighterInput = ctx_single["fi2"]

	p1_s.global_position = Vector2(600.0, 300.0)
	p2_s.global_position = Vector2(625.0, 300.0)

	var single_hits: Array[StringName] = []
	battle_s.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		single_hits.append(move.id)
	)

	fi1_s.begin_tick()
	fi1_s.set_action(&"attack_melee", true)
	fi2_s.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1_s, fi2_s, 30)

	_assert(single_hits == [&"jab1"], "Combo : sans input bufferisé, seul jab1 sort")
	await _cleanup_battle(battle_s)

	# Avec appuis dans le buffer : enchaînement des 4 coups
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)

	var combo_hits: Array[StringName] = []
	var state: Dictionary = {"queue_next": false}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		combo_hits.append(move.id)
		if combo_hits.size() < 4:
			state["queue_next"] = true
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	for _tick: int in range(80):
		fi1.begin_tick()
		if bool(state["queue_next"]):
			fi1.set_action(&"attack_melee", true)
			state["queue_next"] = false
		fi2.begin_tick()
		await _tree.physics_frame

	_assert(
		combo_hits == [&"jab1", &"jab2", &"kick", &"finisher"],
		"Combo : les 4 coups s'enchaînent avec le buffer"
	)
	_assert(p2.health == 800, "Combo : 4 coups infligent 200 dégâts cumulés (800 PV)")

	await _cleanup_battle(battle)


func _test_guard_front_vs_back() -> void:
	# Garde de face
	var ctx_front: Dictionary = await _spawn_battle()
	var battle_f: BattleScene = ctx_front["battle"]
	var p1_f: Fighter = ctx_front["p1"]
	var p2_f: Fighter = ctx_front["p2"]
	var fi1_f: FighterInput = ctx_front["fi1"]
	var fi2_f: FighterInput = ctx_front["fi2"]

	p1_f.global_position = Vector2(600.0, 300.0)
	p2_f.global_position = Vector2(625.0, 300.0)

	var front_log: Dictionary = {"blocked": false, "blockstun": false}
	battle_f.combat_world.hit_landed.connect(func(_a: Fighter, d: Fighter, _m: MoveData, blocked: bool) -> void:
		front_log["blocked"] = blocked
		front_log["blockstun"] = d.current_state_name() == &"Blockstun"
	)

	fi1_f.begin_tick()
	fi2_f.begin_tick()
	fi2_f.set_action(&"guard_kawarimi", true)
	await _tree.physics_frame
	_assert(p2_f.current_state_name() == &"Guard", "Garde : P2 entre dans l'état Guard")

	fi1_f.begin_tick()
	fi1_f.set_action(&"attack_melee", true)
	fi2_f.begin_tick()
	fi2_f.set_action(&"guard_kawarimi", true)
	await _tree.physics_frame

	for _i: int in range(15):
		fi1_f.begin_tick()
		fi2_f.begin_tick()
		fi2_f.set_action(&"guard_kawarimi", true)
		await _tree.physics_frame

	_assert(
		bool(front_log["blocked"]) and bool(front_log["blockstun"]),
		"Garde : attaque frontale bloquée -> Blockstun"
	)
	_assert(p2_f.health == 993, "Garde : dégâts réduits de 80 % (35 -> 7 dégâts, 993 PV)")
	await _cleanup_battle(battle_f)

	# Attaque dans le dos pendant Guard
	var ctx_back: Dictionary = await _spawn_battle()
	var battle_b: BattleScene = ctx_back["battle"]
	var p1_b: Fighter = ctx_back["p1"]
	var p2_b: Fighter = ctx_back["p2"]
	var fi1_b: FighterInput = ctx_back["fi1"]
	var fi2_b: FighterInput = ctx_back["fi2"]

	p1_b.global_position = Vector2(600.0, 300.0)
	p2_b.global_position = Vector2(625.0, 300.0)

	fi1_b.begin_tick()
	fi2_b.begin_tick()
	fi2_b.set_action(&"guard_kawarimi", true)
	await _tree.physics_frame

	p1_b.global_position = Vector2(650.0, 300.0)
	p1_b.facing = -1

	var back_log: Dictionary = {"blocked": true, "hitstun": false}
	battle_b.combat_world.hit_landed.connect(func(_a: Fighter, d: Fighter, _m: MoveData, blocked: bool) -> void:
		back_log["blocked"] = blocked
		back_log["hitstun"] = d.current_state_name() == &"Hitstun"
	)

	fi1_b.begin_tick()
	fi1_b.set_action(&"attack_melee", true)
	fi2_b.begin_tick()
	fi2_b.set_action(&"guard_kawarimi", true)
	await _tree.physics_frame

	for _i: int in range(15):
		fi1_b.begin_tick()
		fi2_b.begin_tick()
		fi2_b.set_action(&"guard_kawarimi", true)
		await _tree.physics_frame

	_assert(
		not bool(back_log["blocked"]) and bool(back_log["hitstun"]),
		"Garde : attaque dans le dos traverse la garde"
	)
	_assert(p2_b.health == 965, "Garde : attaque dans le dos inflige 100 % des dégâts (965 PV)")
	await _cleanup_battle(battle_b)


func _test_smash_launches_and_recovers() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)

	var hit_ids: Array[StringName] = []
	var state: Dictionary = {"queue_smash": false, "hold_forward": false, "launched": false}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, d: Fighter, move: MoveData, _b: bool) -> void:
		hit_ids.append(move.id)
		if move.id == &"jab1":
			state["queue_smash"] = true
			state["hold_forward"] = true
		elif move.id == &"smash":
			state["launched"] = d.current_state_name() == &"Launched"
			state["hold_forward"] = false
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	var min_y: float = p2.global_position.y
	var recovered_to_idle: bool = false
	for _tick: int in range(120):
		fi1.begin_tick()
		if bool(state["hold_forward"]):
			fi1.set_move(Vector2(1.0, 0.0))
		if bool(state["queue_smash"]):
			fi1.set_action(&"attack_melee", true)
			state["queue_smash"] = false
		fi2.begin_tick()
		await _tree.physics_frame
		min_y = minf(min_y, p2.global_position.y)
		if bool(state["launched"]) and p2.current_state_name() == &"Idle":
			recovered_to_idle = true
			break

	_assert(hit_ids == [&"jab1", &"smash"], "Smash : annulation depuis jab1 vers smash")
	_assert(bool(state["launched"]), "Smash : met l'adversaire dans l'état Launched")
	_assert(min_y < 290.0, "Smash : projette l'adversaire en l'air")
	_assert(recovered_to_idle, "Smash : l'adversaire retombe et revient à Idle après relevé")
	_assert(p2.health == 875, "Smash : dégâts jab1 (35) + smash (90) appliqués (875 PV)")

	await _cleanup_battle(battle)


func _test_double_jump_limit() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(400.0, 300.0)

	fi1.begin_tick()
	fi1.set_action(&"jump", true)
	fi2.begin_tick()
	await _tree.physics_frame

	_assert(p1.current_state_name() == &"Air", "Saut : passage à Air après saut au sol")
	_assert(p1.air_jumps_left == 1, "Saut : air_jumps_left == 1 au stade 1")

	await _step_idle(fi1, fi2, 10)
	_assert(not p1.is_on_floor(), "Saut : combattant en l'air avant double saut")

	fi1.begin_tick()
	fi1.set_action(&"jump", true)
	fi2.begin_tick()
	await _tree.physics_frame

	_assert(p1.velocity.y < -250.0, "Saut : double saut exécuté (impulsion vers le haut)")
	_assert(p1.air_jumps_left == 0, "Saut : air_jumps_left épuisé à 0")

	await _step_idle(fi1, fi2, 10)
	var vy_before_third: float = p1.velocity.y

	fi1.begin_tick()
	fi1.set_action(&"jump", true)
	fi2.begin_tick()
	await _tree.physics_frame

	_assert(p1.velocity.y > vy_before_third, "Saut : 3e saut en l'air refusé (chute continue)")

	await _cleanup_battle(battle)


func _test_dash_chakra_cost_and_refusal() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.chakra = 20
	fi1.begin_tick()
	fi1.set_action(&"chakra_dash", true)
	fi2.begin_tick()
	await _tree.physics_frame

	_assert(p1.current_state_name() == &"Dash", "Dash : entre en état Dash avec assez de chakra")
	_assert(p1.chakra == 10, "Dash : consomme 10 de chakra (20 -> 10)")

	await _step_idle(fi1, fi2, 15)
	_assert(p1.current_state_name() == &"Idle", "Dash : revient à Idle après la durée du dash")

	p1.chakra = 5
	fi1.begin_tick()
	fi1.set_action(&"chakra_dash", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 1)

	_assert(p1.current_state_name() == &"Idle", "Dash : refusé si chakra < 10")
	_assert(p1.chakra == 5, "Dash : chakra inchangé lors d'un refus")

	await _cleanup_battle(battle)


func _test_ko_at_zero_health() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	p2.health = 20

	var ko_log: Dictionary = {"loser": null, "winner": null}
	battle.combat_world.fighter_ko.connect(func(loser: Fighter, winner: Fighter) -> void:
		ko_log["loser"] = loser
		ko_log["winner"] = winner
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 15)

	_assert(p2.health == 0, "KO : PV bornés à 0")
	_assert(p2.current_state_name() == &"KO", "KO : combattant passe dans l'état KO")
	_assert(
		ko_log["loser"] == p2 and ko_log["winner"] == p1,
		"KO : signal fighter_ko émis avec (P2, P1)"
	)
	_assert(battle.result_label.visible, "KO : message de victoire affiché")

	await _cleanup_battle(battle)
