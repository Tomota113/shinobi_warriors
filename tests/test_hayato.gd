extends RefCounted
## Tests headless de l'étape 1b : Hayato (3 stades) et mécaniques shinobi.

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")
const PROJ_MINOR: ProjectileData = preload("res://data/projectiles/hayato_s1_rafale_proj.tres")
const PROJ_MAJOR: ProjectileData = preload("res://data/projectiles/hayato_s1_lame_proj.tres")

var _tree: SceneTree
var _assert_cb: Callable


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	await _test_chakra_charge_rate_and_cap()
	await _test_projectile_single_hit_and_pierce()
	await _test_projectile_clashes()
	await _test_sp_chakra_gating_and_cancel()
	await _test_transformation_stages_1_to_3()
	await _test_stage3_ultimate()
	await _test_kawarimi()
	await _test_levitation()
	await _test_supernova_passive()
	await _test_tiger_claws_multi_hit_and_meteor_rain()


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


func _set_form(fighter: Fighter, stage_index: int) -> void:
	fighter.form_index = stage_index
	fighter.setup_from_data()


func _is_proj_destroyed(proj: Variant) -> bool:
	if not is_instance_valid(proj):
		return true
	var p: Projectile = proj as Projectile
	return p == null or p.is_destroyed


func _test_chakra_charge_rate_and_cap() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.chakra = 0
	var start_pos: Vector2 = p1.global_position

	# 1 tick de transition vers Charge, puis 60 ticks de charge effective (1s)
	fi1.begin_tick()
	fi1.set_action(&"chakra_charge", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Charge", "Charge : entre dans l'état Charge")

	for _i: int in range(60):
		fi1.begin_tick()
		fi1.set_action(&"chakra_charge", true)
		fi2.begin_tick()
		await _tree.physics_frame

	_assert(p1.chakra == 36, "Charge : +36 chakra en 60 ticks (1s)")
	_assert(p1.global_position == start_pos, "Charge : le combattant reste immobile")

	for _i: int in range(130):
		fi1.begin_tick()
		fi1.set_action(&"chakra_charge", true)
		fi2.begin_tick()
		await _tree.physics_frame

	_assert(p1.chakra == 100, "Charge : plafonnée à max_chakra (100)")

	await _step_idle(fi1, fi2, 1)
	_assert(p1.current_state_name() == &"Idle", "Charge : relâcher renvoie à Idle au sol")

	# Charge en lévitation (stade 3) -> retour à Levitate
	_set_form(p1, 2)
	p1.chakra = 0
	p1.global_position = Vector2(500.0, 180.0)
	p1.state_machine.transition_to(&"Levitate")

	fi1.begin_tick()
	fi1.set_action(&"chakra_charge", true)
	fi2.begin_tick()
	await _tree.physics_frame

	for _i: int in range(30):
		fi1.begin_tick()
		fi1.set_action(&"chakra_charge", true)
		fi2.begin_tick()
		await _tree.physics_frame

	_assert(p1.current_state_name() == &"Charge" and p1.chakra == 18, "Charge : fonctionne en lévitation (+18 en 0.5s)")

	await _step_idle(fi1, fi2, 1)
	_assert(p1.current_state_name() == &"Levitate", "Charge : relâcher en lévitation renvoie à Levitate")

	await _cleanup_battle(battle)


func _test_projectile_single_hit_and_pierce() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	p1.global_position = Vector2(500.0, 300.0)
	p2.global_position = Vector2(640.0, 300.0)
	p1.facing = 1
	p2.facing = -1

	var hits: Array[StringName] = []
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		hits.append(move.id)
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_projectile", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 40)

	_assert(hits == [&"s1_projectile_hit"], "Projectile : touche une seule fois")
	_assert(p2.health == 978, "Projectile : Rafale S1 inflige 22 dégâts (978 PV)")
	_assert(battle.combat_world.projectiles.is_empty(), "Projectile : disparaît après avoir touché")
	_assert(p1.chakra == 51, "Projectile : coût 2 + gain toucheur 3 = 51 chakra")

	# Projectile pierce (Rugissement Céleste S2 SP2)
	hits.clear()
	_set_form(p1, 1)
	p1.chakra = 100
	p2.health = 1000
	p1.global_position = Vector2(500.0, 300.0)
	p2.global_position = Vector2(640.0, 300.0)

	fi1.begin_tick()
	fi1.set_action(&"jutsu_sp2", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 40)
	_assert(hits == [&"s2_sp2_hit"], "Projectile pierce : Rugissement Céleste touche une seule fois sa cible")
	_assert(p2.health == 856, "Projectile pierce : 125 * 1.15 = 144 dégâts (856 PV)")
	_assert(not battle.combat_world.projectiles.is_empty(), "Projectile pierce : continue sa course après impact")

	await _cleanup_battle(battle)


func _test_projectile_clashes() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	var clash_log: Dictionary = {"count": 0}
	battle.combat_world.projectiles_clashed.connect(func(_a: Projectile, _b: Projectile) -> void:
		clash_log["count"] = int(clash_log["count"]) + 1
	)

	# 1. Deux mineurs s'annulent
	var m1: Projectile = battle.combat_world.spawn_projectile(PROJ_MINOR, p1, Vector2(580.0, 270.0), 1)
	var m2: Projectile = battle.combat_world.spawn_projectile(PROJ_MINOR, p2, Vector2(610.0, 270.0), -1)
	await _step_idle(fi1, fi2, 5)
	_assert(_is_proj_destroyed(m1) and _is_proj_destroyed(m2), "Projectiles : deux mineurs s'annulent")
	_assert(int(clash_log["count"]) == 0, "Projectiles : deux mineurs n'émettent pas projectiles_clashed")

	# 2. Un majeur détruit un mineur et continue
	var maj: Projectile = battle.combat_world.spawn_projectile(PROJ_MAJOR, p1, Vector2(560.0, 270.0), 1)
	var min_opp: Projectile = battle.combat_world.spawn_projectile(PROJ_MINOR, p2, Vector2(620.0, 270.0), -1)
	await _step_idle(fi1, fi2, 8)
	_assert(_is_proj_destroyed(min_opp) and not _is_proj_destroyed(maj), "Projectiles : un majeur détruit un mineur et continue")
	if is_instance_valid(maj):
		maj.destroy()
	await _step_idle(fi1, fi2, 1)

	# 3. Deux majeurs se détruisent et émettent projectiles_clashed
	var maj1: Projectile = battle.combat_world.spawn_projectile(PROJ_MAJOR, p1, Vector2(570.0, 270.0), 1)
	var maj2: Projectile = battle.combat_world.spawn_projectile(PROJ_MAJOR, p2, Vector2(620.0, 270.0), -1)
	await _step_idle(fi1, fi2, 6)
	_assert(_is_proj_destroyed(maj1) and _is_proj_destroyed(maj2), "Projectiles : deux majeurs se détruisent mutuellement")
	_assert(int(clash_log["count"]) == 1, "Projectiles : deux majeurs émettent projectiles_clashed")

	await _cleanup_battle(battle)


func _test_sp_chakra_gating_and_cancel() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	# Refus sans assez de chakra
	p1.chakra = 20
	fi1.begin_tick()
	fi1.set_action(&"jutsu_sp1", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Idle" and p1.chakra == 20, "SP : refusée si chakra insuffisant")

	await _step_idle(fi1, fi2, 1)

	# Lancement avec assez de chakra
	p1.chakra = 30
	fi1.begin_tick()
	fi1.set_action(&"jutsu_sp1", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(
		p1.current_state_name() == &"Attack" and p1.active_move != null and p1.active_move.id == &"s1_sp1",
		"SP : lancée avec assez de chakra"
	)
	_assert(p1.chakra == 0, "SP : déduit le bon coût (30)")
	await _step_idle(fi1, fi2, 30)

	# Annulation d'un coup de mêlée qui a touché vers SP1
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	p1.chakra = 50
	var hits: Array[StringName] = []
	var state: Dictionary = {"queue_sp1": false}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		hits.append(move.id)
		if move.id == &"jab1":
			state["queue_sp1"] = true
	)

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	for _tick: int in range(60):
		fi1.begin_tick()
		if bool(state["queue_sp1"]):
			fi1.set_action(&"jutsu_sp1", true)
			state["queue_sp1"] = false
		fi2.begin_tick()
		await _tree.physics_frame

	_assert(hits == [&"jab1", &"s1_sp1_hit"], "SP : annulation après touche de mêlée vers SP1")

	await _cleanup_battle(battle)


func _test_transformation_stages_1_to_3() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	var changed_events: Array[int] = []
	p1.form_changed.connect(func(new_idx: int) -> void:
		changed_events.append(new_idx)
	)

	# Refusée si chakra < max
	p1.chakra = 99
	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Idle" and p1.form_index == 0, "Transform : refusée si chakra < max")

	await _step_idle(fi1, fi2, 1)

	# Stade 1 -> Stade 2 avec 50 % PV
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(640.0, 300.0)
	p1.chakra = 100
	p1.health = 500
	p1.facing = 1
	p2.facing = -1

	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Transform", "Transform : entre dans l'état Transform au chakra max")

	# Pendant Transform : attaque mêlée + projectile doivent traverser sans toucher P1
	var p1_proj: Projectile = battle.combat_world.spawn_projectile(PROJ_MINOR, p2, Vector2(630.0, 278.0), -1)
	var shockwave_pushed: bool = false
	for tick: int in range(1, 45):
		fi1.begin_tick()
		fi2.begin_tick()
		if tick == 2:
			fi2.set_action(&"attack_melee", true)
		await _tree.physics_frame
		if p2.global_position.x > 645.0:
			shockwave_pushed = true

	_assert(p1.form_index == 1, "Transform : passe au stade 2 (form_index == 1)")
	_assert(changed_events == [1], "Transform : signal form_changed(1) émis")
	_assert(p1.health == 550, "Transform : ratio de PV conservé (500/1000 -> 550/1100)")
	_assert(p1.chakra == 0, "Transform : chakra remis à 0")
	_assert(p1.air_jumps_left == 2, "Transform : sauts en l'air rechargés (2 au stade 2)")
	_assert(not _is_proj_destroyed(p1_proj) and p1_proj.hit_target_ids.is_empty(), "Transform : projectile traverse pendant l'invincibilité")
	_assert(shockwave_pushed and p2.health == 1000, "Transform : onde de choc repousse à 0 dégât")

	# Stade 2 -> Stade 3 (550/1100 -> 600/1200)
	await _step_idle(fi1, fi2, 1)
	p1.chakra = 100
	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 45)

	_assert(p1.form_index == 2, "Transform : passe au stade 3 (form_index == 2)")
	_assert(changed_events == [1, 2], "Transform : signal form_changed(2) émis")
	_assert(p1.health == 600, "Transform : ratio de PV conservé (550/1100 -> 600/1200)")
	_assert(p1.chakra == 0, "Transform : chakra remis à 0 au stade 3")

	await _cleanup_battle(battle)


func _test_stage3_ultimate() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	_set_form(p1, 2)
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(640.0, 300.0)

	p1.chakra = 99
	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Idle", "Ultime : refusé si chakra < 100")

	await _step_idle(fi1, fi2, 1)

	p1.chakra = 100
	var ult_hit: Dictionary = {"id": &"", "launched": false}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, d: Fighter, move: MoveData, _b: bool) -> void:
		ult_hit["id"] = move.id
		ult_hit["launched"] = d.current_state_name() == &"Launched"
	)

	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame

	_assert(
		p1.current_state_name() == &"Attack" and p1.active_move != null and p1.active_move.id == &"s3_ultimate",
		"Ultime : stade 3 lance Explosion du Cœur"
	)
	_assert(p1.chakra == 0, "Ultime : vide tout le chakra")

	await _step_idle(fi1, fi2, 45)
	_assert(ult_hit["id"] == &"s3_ultimate" and bool(ult_hit["launched"]), "Ultime : touche et projette l'adversaire")
	_assert(p2.health == 639, "Ultime : 260*1.35 (351) + brûlure 1% (10) = 361 dégâts (639 PV)")

	await _cleanup_battle(battle)


func _test_kawarimi() -> void:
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
	p1.chakra = 50

	# P2 met P1 en Hitstun
	fi1.begin_tick()
	fi2.begin_tick()
	fi2.set_action(&"attack_melee", true)
	await _tree.physics_frame

	var safety: int = 0
	while p1.current_state_name() != &"Hitstun" and safety < 20:
		await _step_idle(fi1, fi2, 1)
		safety += 1
	while p1.hitstop_ticks > 0:
		await _step_idle(fi1, fi2, 1)
	_assert(p1.current_state_name() == &"Hitstun", "Kawarimi : P1 est bien en Hitstun avant permutation")

	# P1 déclenche Kawarimi
	fi1.begin_tick()
	fi1.set_action(&"guard_kawarimi", true)
	fi2.begin_tick()
	await _tree.physics_frame

	var kawa_x: float = p1.global_position.x
	var log_found: bool = false
	for child: Node in battle.get_children():
		if child is KawarimiLog:
			log_found = true
			break

	_assert(kawa_x > p2.global_position.x + 20.0, "Kawarimi : téléporte dans le dos de l'adversaire (~30 px)")
	_assert(p1.facing == -1, "Kawarimi : se retourne vers l'adversaire")
	_assert(p1.chakra == 26, "Kawarimi : coût de 25 appliqué (51 après coup reçu -> 26)")
	_assert(p1.kawarimi_cooldown_ticks > 200, "Kawarimi : recharge de 240 ticks enclenchée")
	_assert(log_found, "Kawarimi : rondin provisoire créé au point de départ")

	await _step_idle(fi1, fi2, 32)
	var log_still_here: bool = false
	for child: Node in battle.get_children():
		if child is KawarimiLog:
			log_still_here = true
			break
	_assert(not log_still_here, "Kawarimi : rondin supprimé après 30 ticks")

	# Refus pendant le cooldown
	p1.state_machine.transition_to(&"Hitstun")
	p1.stun_ticks = 20
	p1.chakra = 60
	fi1.begin_tick()
	fi1.set_action(&"guard_kawarimi", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Hitstun", "Kawarimi : refusé pendant le temps de recharge")

	await _step_idle(fi1, fi2, 1)

	# Refus sans chakra (< 25)
	p1.kawarimi_cooldown_ticks = 0
	p1.chakra = 20
	fi1.begin_tick()
	fi1.set_action(&"guard_kawarimi", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Hitstun", "Kawarimi : refusé si chakra < 25")

	await _cleanup_battle(battle)


func _test_levitation() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	# Impossible aux stades 1 et 2
	for stage: int in [0, 1]:
		_set_form(p1, stage)
		p1.global_position = Vector2(450.0, 300.0)
		await _step_idle(fi1, fi2, 2)
		fi1.begin_tick()
		fi1.set_action(&"jump", true)
		fi2.begin_tick()
		await _tree.physics_frame
		await _step_idle(fi1, fi2, 5)
		var entered_levitate: bool = false
		for _j: int in range(3):
			fi1.begin_tick()
			fi1.set_action(&"jump", true)
			fi2.begin_tick()
			await _tree.physics_frame
			if p1.current_state_name() == &"Levitate":
				entered_levitate = true
			await _step_idle(fi1, fi2, 1)
		_assert(not entered_levitate, "Lévitation : impossible au stade %d" % (stage + 1))

	# Possible au stade 3
	_set_form(p1, 2)
	p1.global_position = Vector2(450.0, 300.0)
	await _step_idle(fi1, fi2, 2)
	fi1.begin_tick()
	fi1.set_action(&"jump", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 6)

	fi1.begin_tick()
	fi1.set_action(&"jump", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Levitate", "Lévitation : stade 3 entre en Levitate depuis Air")

	var y_before: float = p1.global_position.y
	await _step_idle(fi1, fi2, 15)
	_assert(is_equal_approx(p1.global_position.y, y_before) and p1.velocity.y == 0.0, "Lévitation : aucune gravité")

	# Déplacement 2D en lévitation
	fi1.begin_tick()
	fi1.set_move(Vector2(1.0, -1.0))
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.velocity.x > 0.0 and p1.velocity.y < 0.0, "Lévitation : déplacement 2D libre")

	# fast_drop fait sortir vers Air
	fi1.begin_tick()
	fi1.set_action(&"fast_drop", true)
	fi2.begin_tick()
	await _tree.physics_frame
	_assert(p1.current_state_name() == &"Air", "Lévitation : fast_drop ramène en Air")

	# Hitstun en l'air au stade 3 -> reprise en Levitate
	p1.global_position = Vector2(450.0, 140.0)
	p1.state_machine.transition_to(&"Levitate")
	var proj: Projectile = battle.combat_world.spawn_projectile(PROJ_MINOR, p2, Vector2(450.0, 118.0), -1)
	await _step_idle(fi1, fi2, 2)
	_assert(_is_proj_destroyed(proj) and p1.current_state_name() == &"Hitstun", "Lévitation : touché en lévitation passe en Hitstun")
	await _step_idle(fi1, fi2, 18)
	_assert(p1.current_state_name() == &"Levitate", "Lévitation : reprend Levitate à la fin du stun en l'air")

	await _cleanup_battle(battle)


func _test_supernova_passive() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	_set_form(p1, 2)
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)

	# Mêlée : 35 * 1.35 = 47 + 1% de 1000 (10) = 57
	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 18)
	_assert(p2.health == 943, "Supernova : mêlée ajoute 1%% de brûlure (47 + 10 = 57 dégâts, 943 PV)")

	# Projectile : 26 * 1.35 = 35 + 1% de 1000 (10) = 45
	p1.global_position = Vector2(500.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	fi1.begin_tick()
	fi1.set_action(&"attack_projectile", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 30)
	_assert(p2.health == 898, "Supernova : projectile ajoute 1%% de brûlure (35 + 10 = 45 dégâts, 898 PV)")

	# Drain de vie : -1 PV / 20 ticks, plancher à 1 PV
	p1.health = 3
	p1._self_drain_tick = 0
	await _step_idle(fi1, fi2, 20)
	_assert(p1.health == 2, "Supernova : drain perd 1 PV en 20 ticks (3 -> 2)")
	await _step_idle(fi1, fi2, 20)
	_assert(p1.health == 1, "Supernova : drain descend à 1 PV (2 -> 1)")
	await _step_idle(fi1, fi2, 40)
	_assert(p1.health == 1 and not p1.is_ko(), "Supernova : drain s'arrête à 1 PV sans jamais tuer")

	await _cleanup_battle(battle)


func _test_tiger_claws_multi_hit_and_meteor_rain() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	_set_form(p1, 1)
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	p1.chakra = 50

	var claw_hits: int = 0
	var counter: Dictionary = {"count": 0}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, move: MoveData, _b: bool) -> void:
		if move.id == &"s2_sp1":
			counter["count"] = int(counter["count"]) + 1
	)

	fi1.begin_tick()
	fi1.set_action(&"jutsu_sp1", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 45)
	claw_hits = int(counter["count"])
	_assert(claw_hits >= 3, "Griffes du Tigre : touche plusieurs fois en un coup (%d touches)" % claw_hits)

	# Pluie de Météores (stade 3 SP2) -> 3 projectiles en éventail vers le bas
	_set_form(p1, 2)
	p1.global_position = Vector2(500.0, 140.0)
	p1.state_machine.transition_to(&"Levitate")
	p1.chakra = 100

	fi1.begin_tick()
	fi1.set_action(&"jutsu_sp2", true)
	fi2.begin_tick()
	await _tree.physics_frame

	await _step_idle(fi1, fi2, 12)
	var down_projectiles: int = 0
	for p: Projectile in battle.combat_world.projectiles:
		if is_instance_valid(p) and not p.is_destroyed and p.velocity.y > 0.0:
			down_projectiles += 1
	_assert(down_projectiles == 3, "Pluie de Météores : lance 3 projectiles en éventail vers le bas")

	await _cleanup_battle(battle)
