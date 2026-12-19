extends RefCounted
## Tests headless de l'étape 1c-1 : atlas de sprites, MoveData.animation, FighterVisual et FX.

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")
const HAYATO_DATA: FighterData = preload("res://data/fighters/hayato.tres")

const EXPECTED_ANIMS: Dictionary = {
	&"idle": {"frames": 6, "loop": true},
	&"run": {"frames": 8, "loop": true},
	&"jump": {"frames": 3, "loop": false},
	&"fall": {"frames": 3, "loop": true},
	&"dash": {"frames": 4, "loop": false},
	&"jab": {"frames": 4, "loop": false},
	&"jab2": {"frames": 4, "loop": false},
	&"kick": {"frames": 5, "loop": false},
	&"finisher": {"frames": 6, "loop": false},
	&"smash": {"frames": 6, "loop": false},
	&"air_attack": {"frames": 5, "loop": false},
	&"dash_attack": {"frames": 5, "loop": false},
	&"throw": {"frames": 5, "loop": false},
	&"sp": {"frames": 6, "loop": false},
	&"guard": {"frames": 2, "loop": false},
	&"hitstun": {"frames": 3, "loop": false},
	&"launched": {"frames": 3, "loop": true},
	&"ko": {"frames": 4, "loop": false},
	&"charge": {"frames": 4, "loop": true},
	&"transform": {"frames": 6, "loop": false},
	&"levitate": {"frames": 4, "loop": true},
	&"kawarimi": {"frames": 3, "loop": false},
}

var _tree: SceneTree
var _assert_cb: Callable


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	_test_atlas_loader_hayato_s1()
	_test_all_moves_have_valid_animations()
	await _test_fighter_visual_combat_states_and_fallback()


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


func _test_atlas_loader_hayato_s1() -> void:
	var frames: SpriteFrames = SpriteAtlasLoader.load_sprite_frames("res://assets/sprites/fighters/hayato_s1.png")
	_assert(frames != null, "Atlas : hayato_s1.png chargé en SpriteFrames")
	if frames == null:
		return

	var all_ok: bool = true
	for anim_name: StringName in EXPECTED_ANIMS.keys():
		var spec: Dictionary = EXPECTED_ANIMS[anim_name] as Dictionary
		var expected_count: int = int(spec["frames"])
		var expected_loop: bool = bool(spec["loop"])
		if not frames.has_animation(anim_name):
			all_ok = false
			break
		if frames.get_frame_count(anim_name) != expected_count:
			all_ok = false
			break
		if frames.get_animation_loop(anim_name) != expected_loop:
			all_ok = false
			break

	_assert(all_ok, "Atlas : hayato_s1 possède les 22 animations avec frames et boucles exactes")

	var missing: SpriteFrames = SpriteAtlasLoader.load_sprite_frames("res://assets/sprites/fighters/introuvable.png")
	_assert(missing == null, "Atlas : chemin introuvable retourne null sans planter")


func _test_all_moves_have_valid_animations() -> void:
	var form_frames: Dictionary = {}
	for form: FormData in HAYATO_DATA.forms:
		var sf: SpriteFrames = SpriteAtlasLoader.load_sprite_frames(form.spritesheet_path)
		_assert(sf != null, "FormData : %s possède un atlas valide (%s)" % [String(form.id), form.spritesheet_path])
		form_frames[String(form.id)] = sf

		var moves_to_check: Array[MoveData] = []
		for cm: MoveData in form.combo:
			moves_to_check.append(cm)
		moves_to_check.append(form.smash)
		moves_to_check.append(form.air_attack)
		moves_to_check.append(form.dash_attack)
		moves_to_check.append(form.projectile)
		moves_to_check.append(form.sp1)
		moves_to_check.append(form.sp2)
		if form.ultimate != null:
			moves_to_check.append(form.ultimate)

		var form_moves_ok: bool = sf != null
		for m: MoveData in moves_to_check:
			if m == null or m.animation == &"" or sf == null or not sf.has_animation(m.animation):
				form_moves_ok = false
				break
		_assert(form_moves_ok, "MoveData : tous les coups de %s pointent vers une animation existante" % String(form.id))

	# Vérification exhaustive de tous les .tres dans data/moves/
	var dir: DirAccess = DirAccess.open("res://data/moves")
	_assert(dir != null, "MoveData : dossier data/moves lisible")
	if dir == null:
		return

	var checked_count: int = 0
	var all_files_ok: bool = true
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var move: MoveData = ResourceLoader.load("res://data/moves/%s" % file_name) as MoveData
			var form_key: String = ""
			for candidate: String in form_frames.keys():
				if file_name.begins_with(candidate):
					form_key = candidate
					break
			var sf: SpriteFrames = form_frames.get(form_key, null) as SpriteFrames
			if move == null or move.animation == &"" or sf == null or not sf.has_animation(move.animation):
				all_files_ok = false
			checked_count += 1
		file_name = dir.get_next()
	dir.list_dir_end()

	_assert(checked_count == 31 and all_files_ok, "MoveData : les 31 fichiers .tres de data/moves ont une animation valide")


func _test_fighter_visual_combat_states_and_fallback() -> void:
	var ctx: Dictionary = await _spawn_battle()
	var battle: BattleScene = ctx["battle"]
	var p1: Fighter = ctx["p1"]
	var p2: Fighter = ctx["p2"]
	var fi1: FighterInput = ctx["fi1"]
	var fi2: FighterInput = ctx["fi2"]

	var vis1: FighterVisual = p1.get_visual()
	var vis2: FighterVisual = p2.get_visual()
	_assert(vis1 != null and vis1.has_atlas(), "FighterVisual : P1 charge l'atlas hayato_s1 au démarrage")
	_assert(vis1.get_current_atlas_path() == "res://assets/sprites/fighters/hayato_s1.png", "FighterVisual : chemin initial hayato_s1.png")

	# 1. Hitstop visuel + étincelle d'impact + animation launched
	p1.global_position = Vector2(600.0, 300.0)
	p2.global_position = Vector2(625.0, 300.0)
	p1.facing = 1
	p2.facing = -1

	fi1.begin_tick()
	fi1.set_action(&"attack_melee", true)
	fi2.begin_tick()
	await _tree.physics_frame

	# Attendre le hitstop de jab1 et annuler vers smash pour tester Launched
	var hitstop_frozen: bool = false
	var spark_spawned: bool = false
	var queued_smash: bool = false
	for _tick: int in range(60):
		fi1.begin_tick()
		if p1.attack_connected and (p1.active_move == null or p1.active_move.id == &"jab1"):
			fi1.set_move(Vector2(1.0, 0.0))
			if not queued_smash:
				fi1.set_action(&"attack_melee", true)
				queued_smash = true
		fi2.begin_tick()
		await _tree.physics_frame

		if p1.hitstop_ticks > 0 and is_equal_approx(vis1.body_sprite.speed_scale, 0.0):
			hitstop_frozen = true
		for child: Node in battle.get_children():
			if child is EffectBurst:
				spark_spawned = true
		if p2.current_state_name() == &"Launched":
			break

	_assert(hitstop_frozen, "FighterVisual : speed_scale == 0 pendant le hitstop")
	_assert(spark_spawned, "Battle : étincelle d'impact (EffectBurst) créée sur hit_landed")
	_assert(
		p2.current_state_name() == &"Launched"
		and vis2.get_current_animation() == &"launched"
		and vis2.body_sprite.animation == &"launched",
		"FighterVisual : sélectionne l'animation launched dans l'état Launched"
	)

	await _step_idle(fi1, fi2, 20)
	var spark_remaining: bool = false
	for child: Node in battle.get_children():
		if child is EffectBurst:
			spark_remaining = true
	_assert(not spark_remaining, "Battle : l'étincelle d'impact disparaît après sa durée de vie")

	# 2. Changement d'atlas sur form_changed (S1 -> S2)
	p1.chakra = 100
	fi1.begin_tick()
	fi1.set_action(&"awaken_ultimate", true)
	fi2.begin_tick()
	await _tree.physics_frame
	await _step_idle(fi1, fi2, 45)

	_assert(p1.form_index == 1, "FighterVisual : P1 transformé en stade 2")
	_assert(
		vis1.get_current_atlas_path() == "res://assets/sprites/fighters/hayato_s2.png"
		and vis1.has_atlas(),
		"FighterVisual : change d'atlas vers hayato_s2.png sur form_changed"
	)

	# 3. Repli sans crash si un atlas est introuvable
	var missing_form: FormData = FormData.new()
	missing_form.id = &"missing_test"
	missing_form.spritesheet_path = "res://assets/sprites/fighters/missing_nonexistent.png"
	var dummy_data: FighterData = FighterData.new()
	dummy_data.id = &"missing"
	dummy_data.forms = [missing_form]
	p2.fighter_data = dummy_data
	p2.form_index = 0
	p2.setup_from_data()
	await _step_idle(fi1, fi2, 2)
	_assert(not vis2.has_atlas() and not vis2.body_sprite.visible, "FighterVisual : repli propre sans crash si atlas manquant")

	await _cleanup_battle(battle)
