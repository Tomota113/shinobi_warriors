extends RefCounted
## Tests headless de l'étape 2 : commandes tactiles (multitouch, joystick, Étoile, pause).

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/Battle.tscn")

var _tree: SceneTree
var _assert_cb: Callable
var _router: Node


func _init(tree: SceneTree, assert_cb: Callable) -> void:
	_tree = tree
	_assert_cb = assert_cb


func run_all() -> void:
	_router = _tree.root.get_node("/root/InputRouter")
	await _test_hidden_without_touch_player()
	await _test_buttons_and_joystick()
	await _test_touch_drives_fighter()
	await _test_star_and_pause_release()


func _assert(condition: bool, label: String) -> void:
	_assert_cb.call(condition, label)


func _spawn() -> BattleScene:
	var battle: BattleScene = BATTLE_SCENE.instantiate() as BattleScene
	battle.play_intro = false
	_tree.root.add_child(battle)
	await _tree.physics_frame
	await _tree.physics_frame
	return battle


func _cleanup(battle: BattleScene) -> void:
	_tree.paused = false
	_router.unassign(0)
	_router.unassign(1)
	_router.clear_touch()
	battle.queue_free()
	await _tree.physics_frame


func _touch(tc: TouchControls, index: int, pos: Vector2, pressed: bool) -> void:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	tc._input(ev)


func _drag(tc: TouchControls, index: int, pos: Vector2) -> void:
	var ev: InputEventScreenDrag = InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	tc._input(ev)


func _polled() -> FighterInput:
	var fi: FighterInput = _router.get_input(0) as FighterInput
	_router.poll_slot(0)
	return fi


func _test_hidden_without_touch_player() -> void:
	var battle: BattleScene = await _spawn()
	_assert(not battle.touch_controls.visible, "Tactile : masqué quand personne ne joue au tactile")
	await _cleanup(battle)


func _test_buttons_and_joystick() -> void:
	_router.assign(0, "touch")
	var battle: BattleScene = await _spawn()
	var tc: TouchControls = battle.touch_controls
	_assert(tc.visible and tc.fighter == battle.fighter_p1, "Tactile : affiché pour J1 quand J1 joue au tactile")

	var view: Rect2 = tc.get_viewport_rect()
	var inside: bool = true
	for action: StringName in [&"attack_melee", &"attack_projectile", &"guard_kawarimi", &"chakra_charge", &"chakra_dash", &"jutsu_sp1", &"jutsu_sp2", &"fast_drop"]:
		inside = inside and view.has_point(tc.get_button_center(action))
	_assert(inside, "Tactile : tous les boutons sont dans l'écran")

	_touch(tc, 0, tc.get_button_center(&"attack_melee"), true)
	_assert(_polled().is_pressed(&"attack_melee"), "Tactile : le bouton COUP presse la mêlée")
	_touch(tc, 0, tc.get_button_center(&"attack_melee"), false)
	_assert(not _polled().is_pressed(&"attack_melee"), "Tactile : relâcher COUP relâche la mêlée")

	# Glisser d'un bouton à l'autre.
	_touch(tc, 0, tc.get_button_center(&"attack_projectile"), true)
	_drag(tc, 0, tc.get_button_center(&"attack_melee"))
	var fi: FighterInput = _polled()
	_assert(fi.is_pressed(&"attack_melee") and not fi.is_pressed(&"attack_projectile"), "Tactile : glisser de TIR à COUP change d'action")
	_touch(tc, 0, Vector2.ZERO, false)

	# Joystick + garde en même temps (multitouch).
	var rest: Vector2 = tc.get_joystick_rest()
	_touch(tc, 1, rest, true)
	_drag(tc, 1, rest + Vector2(30.0, 0.0))
	_touch(tc, 2, tc.get_button_center(&"guard_kawarimi"), true)
	fi = _polled()
	_assert(fi.move.x > 0.6 and fi.is_pressed(&"guard_kawarimi"), "Tactile : joystick à droite et garde en même temps")
	_assert(not fi.is_pressed(&"jump"), "Tactile : joystick horizontal = pas de saut")
	_drag(tc, 1, rest + Vector2(0.0, -30.0))
	_assert(_polled().is_pressed(&"jump"), "Tactile : joystick vers le haut = saut")
	_drag(tc, 1, rest + Vector2(0.0, -15.0))
	_assert(_polled().is_pressed(&"jump"), "Tactile : le saut tient tant que le joystick reste assez haut")
	_drag(tc, 1, rest)
	_assert(not _polled().is_pressed(&"jump"), "Tactile : revenir au centre relâche le saut")
	_touch(tc, 1, rest, false)
	_touch(tc, 2, Vector2.ZERO, false)
	fi = _polled()
	_assert(fi.move == Vector2.ZERO and not fi.is_pressed(&"guard_kawarimi"), "Tactile : tout est relâché quand on lève les doigts")
	await _cleanup(battle)


func _test_touch_drives_fighter() -> void:
	_router.assign(0, "touch")
	var battle: BattleScene = await _spawn()
	var tc: TouchControls = battle.touch_controls
	var start_x: float = battle.fighter_p1.global_position.x
	var rest: Vector2 = tc.get_joystick_rest()
	_touch(tc, 0, rest, true)
	_drag(tc, 0, rest + Vector2(-35.0, 0.0))
	for _i: int in range(20):
		await _tree.physics_frame
	_assert(battle.fighter_p1.global_position.x < start_x - 20.0, "Tactile : le joystick fait courir J1 en combat")
	_touch(tc, 0, rest, false)
	_touch(tc, 1, tc.get_button_center(&"attack_melee"), true)
	await _tree.physics_frame
	await _tree.physics_frame
	_assert(battle.fighter_p1.current_state_name() == &"Attack", "Tactile : COUP lance une attaque en combat")
	_touch(tc, 1, Vector2.ZERO, false)
	await _cleanup(battle)


func _test_star_and_pause_release() -> void:
	_router.assign(0, "touch")
	var battle: BattleScene = await _spawn()
	var tc: TouchControls = battle.touch_controls
	var p1: Fighter = battle.fighter_p1
	p1.chakra = 0
	_assert(not tc.is_star_visible(), "Tactile : Étoile cachée quand le chakra n'est pas plein")
	_touch(tc, 0, tc.get_button_center(&"awaken_ultimate"), true)
	_assert(not _polled().is_pressed(&"awaken_ultimate"), "Tactile : toucher l'Étoile cachée ne fait rien")
	_touch(tc, 0, Vector2.ZERO, false)
	p1.chakra = p1.current_form().max_chakra
	_assert(tc.is_star_visible(), "Tactile : Étoile visible quand le chakra est plein")
	_touch(tc, 0, tc.get_button_center(&"awaken_ultimate"), true)
	_assert(_polled().is_pressed(&"awaken_ultimate"), "Tactile : l'Étoile lance l'éveil")
	_touch(tc, 0, Vector2.ZERO, false)

	# Un doigt resté appuyé pendant la pause ne doit rien laisser enfoncé à la reprise.
	_touch(tc, 3, tc.get_button_center(&"guard_kawarimi"), true)
	battle.request_pause()
	battle.resume()
	_assert(not _polled().is_pressed(&"guard_kawarimi"), "Tactile : la pause relâche les boutons tenus")
	await _cleanup(battle)
