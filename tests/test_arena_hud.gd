extends RefCounted
## Tests headless de l'étape 1c-2 : arène Kaza-Dake, arène de test plate, HUD de combat et police pixel.

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")
const KAZA_DAKE_SCENE: PackedScene = preload("res://scenes/arenas/KazaDake.tscn")
const TEST_FLAT_SCENE: PackedScene = preload("res://scenes/arenas/TestFlat.tscn")
const PIXEL_FONT_PATH: String = "res://assets/fonts/pixel_font.fnt"

var _tree: SceneTree
var _assert_cb: Callable


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	_test_pixel_font_and_translations()
	_test_health_bar_layer_calculations()
	await _test_arena_kaza_dake_and_test_flat()
	await _test_battle_hud_emblem_portrait_trail_and_announcer()


func _assert(condition: bool, label: String) -> void:
	_assert_cb.call(condition, label)


func _spawn_battle(custom_arena: PackedScene = null) -> Dictionary:
	var battle: BattleScene = BATTLE_SCENE.instantiate() as BattleScene
	if custom_arena != null:
		battle.arena_scene = custom_arena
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


func _test_pixel_font_and_translations() -> void:
	var font_res: Resource = ResourceLoader.load(PIXEL_FONT_PATH)
	_assert(font_res is Font, "Police : pixel_font.fnt chargée comme Font valide")
	if font_res is Font:
		var font: Font = font_res as Font
		var sz: Vector2 = font.get_string_size("PRÊT ? ÉÈÊÀÇ ! ×4", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		_assert(sz.x > 40.0 and sz.y > 0.0, "Police : mesure une chaîne avec accents français et symbole ×")

	_assert(TranslationServer.translate(&"ANNOUNCE_READY") != "ANNOUNCE_READY", "Traduction : ANNOUNCE_READY présente dans strings.csv")
	_assert(TranslationServer.translate(&"ANNOUNCE_FIGHT") != "ANNOUNCE_FIGHT", "Traduction : ANNOUNCE_FIGHT présente dans strings.csv")
	_assert(TranslationServer.translate(&"ANNOUNCE_KO") != "ANNOUNCE_KO", "Traduction : ANNOUNCE_KO présente dans strings.csv")
	_assert(TranslationServer.translate(&"ANNOUNCE_P1_WINS") != "ANNOUNCE_P1_WINS", "Traduction : ANNOUNCE_P1_WINS présente dans strings.csv")
	_assert(TranslationServer.translate(&"ANNOUNCE_P2_WINS") != "ANNOUNCE_P2_WINS", "Traduction : ANNOUNCE_P2_WINS présente dans strings.csv")


func _test_health_bar_layer_calculations() -> void:
	# 1000/1000 -> 4 couches, couche du dessus (index 3, rose), 12 segments
	var full_st: Dictionary = BattleHUD.compute_health_layers(1000, 1000)
	_assert(
		int(full_st["layers_remaining"]) == 4
		and int(full_st["top_layer_index"]) == 3
		and int(full_st["full_segments"]) == 12,
		"HUD PV : 1000/1000 -> 4 couches (top 3), 12 segments pleins"
	)

	# 875/1000 -> milieu de la 4e couche (875 - 750 = 125 / 250 = 0.5 -> 6 segments)
	var mid_top: Dictionary = BattleHUD.compute_health_layers(875, 1000)
	_assert(
		int(mid_top["layers_remaining"]) == 4
		and int(mid_top["top_layer_index"]) == 3
		and int(mid_top["full_segments"]) == 6,
		"HUD PV : 875/1000 -> 4 couches, 6 segments pleins"
	)

	# 750/1000 -> 3 couches restantes (index 2, cyan), 12 segments
	var l3: Dictionary = BattleHUD.compute_health_layers(750, 1000)
	_assert(
		int(l3["layers_remaining"]) == 3
		and int(l3["top_layer_index"]) == 2
		and int(l3["full_segments"]) == 12,
		"HUD PV : 750/1000 -> 3 couches (top 2), 12 segments pleins"
	)

	# 500/1000 -> 2 couches (index 1, vert), 12 segments
	var l2: Dictionary = BattleHUD.compute_health_layers(500, 1000)
	_assert(
		int(l2["layers_remaining"]) == 2
		and int(l2["top_layer_index"]) == 1
		and int(l2["full_segments"]) == 12,
		"HUD PV : 500/1000 -> 2 couches (top 1), 12 segments pleins"
	)

	# 250/1000 -> 1 couche (index 0, jaune), 12 segments
	var l1: Dictionary = BattleHUD.compute_health_layers(250, 1000)
	_assert(
		int(l1["layers_remaining"]) == 1
		and int(l1["top_layer_index"]) == 0
		and int(l1["under_layer_index"]) == -1
		and int(l1["full_segments"]) == 12,
		"HUD PV : 250/1000 -> 1 couche (top 0), 12 segments pleins"
	)

	# 125/1000 -> 1 couche, 6 segments
	var half_l1: Dictionary = BattleHUD.compute_health_layers(125, 1000)
	_assert(
		int(half_l1["layers_remaining"]) == 1 and int(half_l1["full_segments"]) == 6,
		"HUD PV : 125/1000 -> 1 couche, 6 segments pleins"
	)

	# 1/1000 -> 1 couche restante, 0 segment plein mais fill_ratio > 0
	var sliver: Dictionary = BattleHUD.compute_health_layers(1, 1000)
	_assert(
		int(sliver["layers_remaining"]) == 1
		and int(sliver["full_segments"]) == 0
		and float(sliver["fill_ratio"]) > 0.0,
		"HUD PV : 1/1000 -> 1 couche, 0 segment plein, fill_ratio > 0"
	)

	# 0/1000 -> 0 couche, 0 segment
	var empty: Dictionary = BattleHUD.compute_health_layers(0, 1000)
	_assert(
		int(empty["layers_remaining"]) == 0
		and int(empty["top_layer_index"]) == -1
		and int(empty["full_segments"]) == 0,
		"HUD PV : 0/1000 -> 0 couche, 0 segment"
	)

	# 900/1200 -> 3/4 -> 3 couches, 12 segments
	var scaled_hp: Dictionary = BattleHUD.compute_health_layers(900, 1200)
	_assert(
		int(scaled_hp["layers_remaining"]) == 3 and int(scaled_hp["full_segments"]) == 12,
		"HUD PV : 900/1200 -> 3 couches, 12 segments pleins"
	)


func _test_arena_kaza_dake_and_test_flat() -> void:
	# 1. Bornes et spawns de Kaza-Dake et TestFlat
	var kaza: Arena = KAZA_DAKE_SCENE.instantiate() as Arena
	_assert(kaza != null, "Arène : KazaDake.tscn s'instancie comme Arena")
	if kaza != null:
		var bounds: Rect2 = kaza.get_bounds()
		var sp1: Vector2 = kaza.get_spawn_position(0)
		var sp2: Vector2 = kaza.get_spawn_position(1)
		_assert(
			is_equal_approx(bounds.size.x, 1280.0)
			and bounds.position.y <= -850.0
			and (bounds.position.y + bounds.size.y) >= 340.0,
			"Arène Kaza-Dake : get_bounds() couvre 1280 px et plafond haut pour lévitation"
		)
		_assert(
			bounds.has_point(sp1)
			and bounds.has_point(sp2)
			and is_equal_approx(sp1.y, kaza.get_floor_y())
			and is_equal_approx(sp2.y, kaza.get_floor_y())
			and sp1.x < sp2.x,
			"Arène Kaza-Dake : positions de départ cohérentes dans les bornes et sur le sol"
		)
		kaza.free()

	var flat: Arena = TEST_FLAT_SCENE.instantiate() as Arena
	_assert(flat != null, "Arène : TestFlat.tscn s'instancie comme Arena")
	if flat != null:
		var fb: Rect2 = flat.get_bounds()
		_assert(
			fb.has_point(flat.get_spawn_position(0)) and fb.has_point(flat.get_spawn_position(1)),
			"Arène TestFlat : positions de départ dans get_bounds()"
		)
		flat.free()

	# 2. Intégration dans Battle.tscn : sol solide pendant 120 ticks + moulins + caméra
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	_assert(battle.arena != null and battle.arena.arena_id == &"kaza_dake", "Battle : instancie KazaDake par défaut")
	_assert(not BattleScene.DEBUG_OVERLAY and not battle.p1_label.visible and not battle.p2_label.visible, "Battle : labels de debug cachés par défaut")

	var ab: Rect2 = battle.arena.get_bounds()
	_assert(
		battle.camera.limit_left == int(ab.position.x)
		and battle.camera.limit_right == int(ab.position.x + ab.size.x)
		and battle.camera.limit_top == int(ab.position.y),
		"BattleCamera : limites calées sur Arena.get_bounds()"
	)

	var mills: Array[Node2D] = battle.arena.get_windmill_nodes()
	_assert(mills.size() == 3, "Kaza-Dake : 3 moulins à vent trouvés")
	var initial_rot: float = mills[0].rotation if not mills.is_empty() else 0.0

	await _step_idle(fi1, fi2, 120)

	_assert(
		p1.is_on_floor() and absf(p1.global_position.y - battle.arena.get_floor_y()) <= 2.0,
		"Kaza-Dake : J1 tient debout sur le sol après 120 ticks"
	)
	_assert(
		p2.is_on_floor() and absf(p2.global_position.y - battle.arena.get_floor_y()) <= 2.0,
		"Kaza-Dake : J2 tient debout sur le sol après 120 ticks"
	)
	_assert(
		not mills.is_empty() and absf(mills[0].rotation - initial_rot) > 0.1,
		"Kaza-Dake : les moulins tournent pendant le combat"
	)

	await _cleanup_battle(battle)


func _test_battle_hud_emblem_portrait_trail_and_announcer() -> void:
	var ctx: Dictionary = await _spawn_battle(TEST_FLAT_SCENE)
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	var hud: BattleHUD = battle.battle_hud
	_assert(hud != null, "Battle : BattleHUD présent dans la scène")
	if hud == null:
		await _cleanup_battle(battle)
		return

	var panel1: FighterHUDPanel = hud.get_panel(0)
	var panel2: FighterHUDPanel = hud.get_panel(1)
	_assert(panel1 != null and not panel1.mirrored, "BattleHUD : P1Panel non inversé")
	_assert(panel2 != null and panel2.mirrored, "BattleHUD : P2Panel en miroir")

	# 1. Portrait initial + Emblème Sceau Doré
	_assert(
		panel1.get_portrait_texture() != null and panel1.get_portrait_path().ends_with("hayato_s1.png"),
		"HUD Portrait : J1 charge le portrait hayato_s1.png au démarrage"
	)
	_assert(panel1.get_stage_numeral() == "I", "HUD Emblème : stade initial affiché == 'I'")
	_assert(not panel1.is_emblem_ready(), "HUD Emblème : rouge/normal quand chakra < max")

	p1.chakra = 100
	await _step_idle(fi1, fi2, 1)
	_assert(panel1.is_emblem_ready(), "HUD Emblème : passe à 'prêt' (doré) quand chakra == max")

	p1.chakra = 40
	await _step_idle(fi1, fi2, 1)
	_assert(not panel1.is_emblem_ready(), "HUD Emblème : repasse à 'normal' quand chakra < max")

	# 2. Changement de portrait + annonce sur form_changed (S1 -> S2)
	var tex_s1: Texture2D = panel1.get_portrait_texture()
	p1.chakra = 100
	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 44)

	var tex_s2: Texture2D = panel1.get_portrait_texture()
	_assert(
		p1.form_index == 1
		and panel1.get_portrait_path().ends_with("hayato_s2.png")
		and tex_s2 != null
		and tex_s2 != tex_s1,
		"HUD Portrait : change vers hayato_s2.png sur form_changed"
	)
	_assert(panel1.get_stage_numeral() == "II", "HUD Emblème : stade mis à jour à 'II'")
	_assert(
		hud.announcer.is_announcing() and not hud.announcer.get_current_text().is_empty(),
		"Announcer : affiche le nom de la forme lors de la transformation"
	)

	# 3. Barre de dégâts récents : délai 0.5s puis rattrapage
	p2.health = 500
	await _step_idle(fi1, fi2, 3) # 0.05 s < 0.5 s
	var trail_early: float = panel2.get_damage_trail_ratio()
	_assert(trail_early > 0.9, "HUD Dégâts récents : reste haut pendant le délai de 0.5 s (%.2f)" % trail_early)
	await _step_idle(fi1, fi2, 45) # +0.75 s > 0.5 s
	var trail_late: float = panel2.get_damage_trail_ratio()
	_assert(trail_late < trail_early, "HUD Dégâts récents : rattrape la vie réelle après 0.5 s (%.2f < %.2f)" % [trail_late, trail_early])

	# 4. Announcer : appels Prêt / Combattez / KO / Gagnant
	hud.announce_ready()
	_assert(hud.announcer.get_current_text() == tr("ANNOUNCE_READY"), "Announcer : announce_ready() affiche ANNOUNCE_READY")
	hud.announce_fight()
	_assert(hud.announcer.get_current_text() == tr("ANNOUNCE_FIGHT"), "Announcer : announce_fight() affiche ANNOUNCE_FIGHT")
	hud.on_ko(0)
	_assert(
		hud.announcer.get_current_text() == tr("ANNOUNCE_KO") and hud.announcer.get_queue_size() == 1,
		"Announcer : on_ko(0) affiche K.O. et enfile le gagnant"
	)

	await _cleanup_battle(battle)
