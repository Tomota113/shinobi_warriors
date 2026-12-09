extends RefCounted
## Tests headless de l'étape 1d : IA, intro, pause, revanche, Ryō et palette miroir.
## Lancer avec --fixed-fps 60 pour simuler les combats d'IA rapidement.

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")
const NORMAL: AIProfile = preload("res://data/ai/normal.tres")
const EASY: AIProfile = preload("res://data/ai/easy.tres")
const VERY_HARD: AIProfile = preload("res://data/ai/very_hard.tres")

var _tree: SceneTree
var _assert_cb: Callable


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	await _test_mirror_palette()
	await _test_ai_does_not_act_during_intro()
	await _test_ai_vs_ai_reaches_ko()
	await _test_guard_reaction_scales_with_difficulty()
	await _test_pause_freezes_and_resume()
	await _test_ryo_only_for_router_humans()


func _assert(condition: bool, label: String) -> void:
	_assert_cb.call(condition, label)


func _spawn(play_intro: bool) -> BattleScene:
	var battle: BattleScene = BATTLE_SCENE.instantiate() as BattleScene
	battle.play_intro = play_intro
	_tree.root.add_child(battle)
	await _tree.physics_frame
	await _tree.physics_frame
	return battle


func _cleanup(battle: BattleScene) -> void:
	_tree.paused = false
	Engine.time_scale = 1.0
	if is_instance_valid(battle):
		battle.queue_free()
	await _tree.physics_frame


func _ticks(n: int) -> void:
	for _i: int in range(n):
		await _tree.physics_frame


func _test_mirror_palette() -> void:
	var battle: BattleScene = await _spawn(false)
	var v1: FighterVisual = battle.fighter_p1.get_visual()
	var v2: FighterVisual = battle.fighter_p2.get_visual()
	_assert(v1.palette_index == 0 and v2.palette_index == 1, "Miroir : J2 utilise la palette alternative")
	_assert(v2.get_current_atlas_path().ends_with("_alt.png"), "Miroir : atlas _alt chargé pour J2")
	_assert(battle.battle_hud.p2_panel.get_portrait_path().ends_with("_alt.png"), "Miroir : portrait _alt dans le HUD de J2")
	_assert(battle.battle_hud.p2_panel.get_portrait_texture() != null, "HUD : le portrait de J2 est chargé")
	battle.fighter_p2.chakra = battle.fighter_p2.current_form().max_chakra
	battle.fighter_p2.apply_transformation_advance()
	await _ticks(2)
	_assert(v2.get_current_atlas_path().ends_with("hayato_s2_alt.png"), "Miroir : la palette alternative suit la transformation")
	await _cleanup(battle)


func _test_ai_does_not_act_during_intro() -> void:
	var battle: BattleScene = await _spawn(true)
	battle.set_ai(1, VERY_HARD, 7)
	var start: Vector2 = battle.fighter_p2.global_position
	await _ticks(BattleScene.INTRO_TICKS - 10)
	_assert(battle.phase == BattleScene.Phase.INTRO, "Intro : toujours en cours avant %d ticks" % BattleScene.INTRO_TICKS)
	_assert(battle.fighter_p2.global_position.distance_to(start) < 2.0, "Intro : l'IA ne bouge pas")
	await _ticks(20)
	_assert(battle.phase == BattleScene.Phase.FIGHT, "Intro : le combat commence après l'intro")
	await _cleanup(battle)


func _test_ai_vs_ai_reaches_ko() -> void:
	var battle: BattleScene = await _spawn(false)
	battle.set_ai(0, NORMAL, 11)
	battle.set_ai(1, NORMAL, 23)
	var max_ticks: int = 90 * 60
	var ticks: int = 0
	var hits: Dictionary = {"n": 0}
	battle.combat_world.hit_landed.connect(func(_a: Fighter, _d: Fighter, _m: MoveData, _b: bool) -> void: hits["n"] = int(hits["n"]) + 1)
	while ticks < max_ticks and battle.phase == BattleScene.Phase.FIGHT:
		await _tree.physics_frame
		ticks += 1
	_assert(int(hits["n"]) > 10, "IA vs IA : les deux IA se touchent (%d coups)" % int(hits["n"]))
	_assert(battle.phase != BattleScene.Phase.FIGHT, "IA vs IA (Normal) : K.O. en moins de 90 s simulées (%d ticks)" % ticks)
	await _cleanup(battle)


## J1 tire des projectiles de loin sur J2 (IA) et compte les manches où l'IA se défend
## (garde ou Kawarimi). À distance, seul le temps de réaction et la probabilité de garde comptent.
func _defensive_reactions(profile: AIProfile, seed_value: int) -> int:
	var battle: BattleScene = await _spawn(false)
	var fi1: FighterInput = FighterInput.new()
	battle.set_fighter_input(0, fi1)
	battle.set_ai(1, profile, seed_value)
	var p1: Fighter = battle.fighter_p1
	var p2: Fighter = battle.fighter_p2
	var reactions: int = 0
	for _round: int in range(12):
		p1.global_position.x = 500.0
		p2.global_position.x = 760.0
		p1.facing = 1
		p2.health = p2.current_form().max_health
		var reacted: bool = false
		# 40 ticks : assez pour que le projectile arrive, trop peu pour que l'IA atteigne J1.
		for t: int in range(40):
			fi1.begin_tick()
			fi1.set_action(&"attack_projectile", t == 0)
			p1.global_position.x = 500.0
			await _tree.physics_frame
			var st: StringName = p2.current_state_name()
			if st == &"Guard" or st == &"Blockstun" or st == &"Kawarimi":
				reacted = true
		if reacted:
			reactions += 1
	await _cleanup(battle)
	return reactions


func _test_guard_reaction_scales_with_difficulty() -> void:
	var hard_count: int = await _defensive_reactions(VERY_HARD, 5)
	var easy_count: int = await _defensive_reactions(EASY, 5)
	_assert(hard_count >= 6, "IA Very Hard : garde contre les projectiles (%d/12)" % hard_count)
	_assert(hard_count > easy_count, "IA : Very Hard se défend plus qu'Easy (%d contre %d)" % [hard_count, easy_count])


func _test_pause_freezes_and_resume() -> void:
	var battle: BattleScene = await _spawn(false)
	battle.set_ai(1, NORMAL, 3)
	battle.fighter_p2.global_position.x = 900.0
	await _ticks(5)
	battle.request_pause()
	_assert(battle.is_paused(), "Pause : le jeu est en pause")
	var pos: Vector2 = battle.fighter_p2.global_position
	await _tree.process_frame
	await _tree.process_frame
	await _tree.process_frame
	_assert(battle.fighter_p2.global_position == pos, "Pause : les combattants sont figés")
	battle.resume()
	_assert(not battle.is_paused(), "Pause : la reprise relance le jeu")
	await _ticks(30)
	_assert(battle.fighter_p2.global_position != pos, "Pause : l'IA bouge de nouveau après la reprise")
	await _cleanup(battle)


func _test_ryo_only_for_router_humans() -> void:
	var gs: Node = _tree.root.get_node("/root/GameState")
	var router: Node = _tree.root.get_node("/root/InputRouter")
	var old_path: String = gs.save_path
	gs.save_path = "user://test_flow_save.json"
	var before: int = int(gs.ryo)

	# J1 humain (clavier gauche) bat une IA : +100 seulement.
	router.assign(0, "keyboard_left")
	var battle: BattleScene = await _spawn(false)
	battle.set_ai(1, EASY, 1)
	battle._credit_ryo(0)
	_assert(int(gs.ryo) == before + BattleScene.RYO_WIN, "Ryō : +100 au gagnant humain, rien pour l'IA")
	var results: PixelMenu = battle._results_menu
	var no_subtitle_h: float = PixelMenu.PAD * 2.0 + PixelMenu.ROW_H * 3.0
	_assert(results.size.y > no_subtitle_h, "Résultats : la ligne des Ryō agrandit le cadre (aucune option ne déborde)")
	await _cleanup(battle)

	# Deux humains : +100 au gagnant et +25 au perdant.
	router.assign(1, "keyboard_right")
	battle = await _spawn(false)
	var mid: int = int(gs.ryo)
	battle._credit_ryo(1)
	_assert(int(gs.ryo) == mid + BattleScene.RYO_WIN + BattleScene.RYO_LOSE, "Ryō : +100 / +25 entre deux humains")
	await _cleanup(battle)

	router.unassign(0)
	router.unassign(1)
	gs.ryo = before
	gs.save_path = old_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_flow_save.json"))
