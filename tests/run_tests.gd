extends SceneTree
## Suite de tests headless (Étape 0 + Étape 1a).
## Exécution : godot4 --headless --fixed-fps 60 --path . -s tests/run_tests.gd

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/autoload/GameState.gd")
const LOCALE_MANAGER_SCRIPT: GDScript = preload("res://scripts/autoload/LocaleManager.gd")
const AUDIO_MANAGER_SCRIPT: GDScript = preload("res://scripts/autoload/AudioManager.gd")
const INPUT_ROUTER_SCRIPT: GDScript = preload("res://scripts/autoload/InputRouter.gd")
const COMBAT_TESTS_SCRIPT: GDScript = preload("res://tests/test_combat.gd")
const HAYATO_TESTS_SCRIPT: GDScript = preload("res://tests/test_hayato.gd")
const VISUAL_TESTS_SCRIPT: GDScript = preload("res://tests/test_visuals.gd")
const ARENA_HUD_TESTS_SCRIPT: GDScript = preload("res://tests/test_arena_hud.gd")
const FLOW_TESTS_SCRIPT: GDScript = preload("res://tests/test_flow.gd")
const TOUCH_TESTS_SCRIPT: GDScript = preload("res://tests/test_touch.gd")

const TEMP_SAVE_PATH: String = "user://test_gamestate_tmp.json"

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run_all_tests.call_deferred()


func _run_all_tests() -> void:
	print("=== Shinobi Warriors: Dual Era — Tests Étape 0 ===")
	_test_fighter_input_buffer()
	_test_fighter_input_edges_and_move()
	_test_input_router()
	_test_game_state()
	_test_locale_and_audio_managers()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 1a (Combat) ===")
	var combat_tests: RefCounted = COMBAT_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await combat_tests.run_all()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 1b (Hayato 3 stades) ===")
	var hayato_tests: RefCounted = HAYATO_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await hayato_tests.run_all()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 1c-1 (Visuels) ===")
	var visual_tests: RefCounted = VISUAL_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await visual_tests.run_all()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 1c-2 (Arène & HUD) ===")
	var arena_hud_tests: RefCounted = ARENA_HUD_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await arena_hud_tests.run_all()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 1d (IA, déroulé du match) ===")
	var flow_tests: RefCounted = FLOW_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await flow_tests.run_all()

	print("=== Shinobi Warriors: Dual Era — Tests Étape 2 (Tactile) ===")
	var touch_tests: RefCounted = TOUCH_TESTS_SCRIPT.new(self, Callable(self, "_assert"))
	await touch_tests.run_all()

	print("=== Résumé : %d réussi(s), %d échoué(s) ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _test_fighter_input_buffer() -> void:
	var fi: FighterInput = FighterInput.new()
	fi.begin_tick() # Tick 1 (N)
	fi.set_action(&"attack_melee", true)
	_assert(fi.buffered(&"attack_melee"), "Buffer actif au tick N")

	for offset: int in range(1, FighterInput.BUFFER_TICKS + 1):
		fi.begin_tick() # Ticks N+1 .. N+8
		_assert(fi.buffered(&"attack_melee"), "Buffer actif à N+%d" % offset)

	fi.begin_tick() # Tick N+9
	_assert(not fi.buffered(&"attack_melee"), "Buffer expiré à N+9")

	# Vérifie consume()
	fi.begin_tick()
	fi.set_action(&"chakra_dash", true)
	_assert(fi.buffered(&"chakra_dash"), "Buffer actif avant consume()")
	fi.consume(&"chakra_dash")
	_assert(not fi.buffered(&"chakra_dash"), "Buffer vidé immédiatement par consume()")


func _test_fighter_input_edges_and_move() -> void:
	var fi: FighterInput = FighterInput.new()

	# Tick 1 : repos
	fi.begin_tick()
	_assert(not fi.is_pressed(&"jump"), "Repos : is_pressed faux")
	_assert(not fi.is_just_pressed(&"jump"), "Repos : is_just_pressed faux")
	_assert(not fi.is_just_released(&"jump"), "Repos : is_just_released faux")

	# Tick 2 : pression
	fi.begin_tick()
	fi.set_action(&"jump", true)
	_assert(fi.is_pressed(&"jump"), "Pression : is_pressed vrai")
	_assert(fi.is_just_pressed(&"jump"), "Pression : is_just_pressed vrai")
	_assert(not fi.is_just_released(&"jump"), "Pression : is_just_released faux")

	# Tick 3 : maintien
	fi.begin_tick()
	fi.set_action(&"jump", true)
	_assert(fi.is_pressed(&"jump"), "Maintien : is_pressed vrai")
	_assert(not fi.is_just_pressed(&"jump"), "Maintien : is_just_pressed faux")
	_assert(not fi.is_just_released(&"jump"), "Maintien : is_just_released faux")

	# Tick 4 : relâchement
	fi.begin_tick()
	fi.set_action(&"jump", false)
	_assert(not fi.is_pressed(&"jump"), "Relâchement : is_pressed faux")
	_assert(not fi.is_just_pressed(&"jump"), "Relâchement : is_just_pressed faux")
	_assert(fi.is_just_released(&"jump"), "Relâchement : is_just_released vrai")

	# Tick 5 : repos après relâchement
	fi.begin_tick()
	_assert(not fi.is_just_released(&"jump"), "Post-relâchement : is_just_released faux")

	# Vecteur move : diagonale normalisée et analogique conservé
	fi.set_move(Vector2(1.0, 1.0))
	_assert(is_equal_approx(fi.move.length(), 1.0), "Move diagonal borné à norme 1.0")
	fi.set_move(Vector2(0.4, 0.0))
	_assert(is_equal_approx(fi.move.length(), 0.4), "Move analogique conservé à 0.4")


func _test_input_router() -> void:
	var router: Node = INPUT_ROUTER_SCRIPT.new()

	_assert(router.call("get_device", 0) == "", "InputRouter : slot 0 libre au départ")
	_assert(router.call("get_device", 1) == "", "InputRouter : slot 1 libre au départ")
	_assert(router.call("get_input", 0) is FighterInput, "InputRouter : slot 0 fournit un FighterInput")

	# Assign / réassignation / unassign
	_assert(bool(router.call("assign", 0, "keyboard_left")), "assign(0, keyboard_left) réussit")
	_assert(router.call("get_device", 0) == "keyboard_left", "get_device(0) == keyboard_left")
	_assert(bool(router.call("assign", 1, "keyboard_left")), "réassignation vers slot 1 réussit")
	_assert(router.call("get_device", 0) == "", "ancien slot 0 libéré après réassignation")
	_assert(router.call("get_device", 1) == "keyboard_left", "slot 1 détient keyboard_left")

	router.call("unassign", 1)
	_assert(router.call("get_device", 1) == "", "unassign(1) libère le slot 1")

	# try_join clavier gauche (touche physique W)
	var ev_left: InputEventKey = InputEventKey.new()
	ev_left.pressed = true
	ev_left.physical_keycode = KEY_W
	_assert(int(router.call("try_join", ev_left)) == 0, "try_join(KEY_W) assigne le slot 0")
	_assert(router.call("get_device", 0) == "keyboard_left", "slot 0 == keyboard_left")
	_assert(int(router.call("try_join", ev_left)) == -1, "try_join doublon keyboard_left refusé (-1)")

	# try_join clavier droit (Flèche haut)
	var ev_right: InputEventKey = InputEventKey.new()
	ev_right.pressed = true
	ev_right.physical_keycode = KEY_UP
	_assert(int(router.call("try_join", ev_right)) == 1, "try_join(KEY_UP) assigne le slot 1")
	_assert(router.call("get_device", 1) == "keyboard_right", "slot 1 == keyboard_right")

	# try_join quand tous les slots sont pris
	var ev_joy: InputEventJoypadButton = InputEventJoypadButton.new()
	ev_joy.pressed = true
	ev_joy.device = 0
	ev_joy.button_index = JOY_BUTTON_A
	_assert(int(router.call("try_join", ev_joy)) == -1, "try_join refusé quand J1 et J2 sont occupés")

	# Déconnexion à chaud d'une manette : slot réservé, signal device_disconnected, puis reconnexion
	router.call("unassign", 1)
	_assert(int(router.call("try_join", ev_joy)) == 1, "try_join(joypad:0) assigne le slot 1 libre")

	var disconnected_slots: Array[int] = []
	var reconnected_slots: Array[int] = []
	router.connect("device_disconnected", func(slot: int) -> void:
		disconnected_slots.append(slot)
	)
	router.connect("device_reconnected", func(slot: int) -> void:
		reconnected_slots.append(slot)
	)
	router.call("_on_joy_connection_changed", 0, false)
	_assert(disconnected_slots == [1], "device_disconnected(1) émis à la déconnexion de joypad:0")
	_assert(router.call("get_device", 1) == "joypad:0", "slot 1 reste réservé à joypad:0 après déconnexion")
	_assert(bool(router.call("is_slot_disconnected", 1)), "slot 1 marqué déconnecté")
	_assert(int(router.call("try_join", ev_right)) == -1, "slot réservé non réattribué à un autre périphérique")

	var slot1_fi: FighterInput = router.call("get_input", 1) as FighterInput
	slot1_fi.begin_tick()
	slot1_fi.set_action(&"attack_melee", true)
	slot1_fi.set_move(Vector2.RIGHT)
	router.call("poll_slot", 1)
	_assert(
		not slot1_fi.is_pressed(&"attack_melee") and slot1_fi.move == Vector2.ZERO,
		"FighterInput du slot déconnecté reste vide à chaque tick"
	)

	router.call("_on_joy_connection_changed", 0, true)
	_assert(reconnected_slots == [1], "device_reconnected(1) émis à la reconnexion de joypad:0")
	_assert(not bool(router.call("is_slot_disconnected", 1)), "slot 1 réactivé après reconnexion")
	_assert(router.call("get_device", 1) == "joypad:0", "slot 1 toujours associé à joypad:0")

	router.free()


func _test_game_state() -> void:
	_remove_temp_save()
	var gs: Node = GAME_STATE_SCRIPT.new()

	# Fichier absent -> défauts
	_assert(not bool(gs.call("load_data", TEMP_SAVE_PATH)), "GameState : fichier absent retourne false")
	_assert(gs.get("language") == "fr" and gs.get("difficulty") == "normal", "GameState : défauts appliqués (absent)")

	# Fichier corrompu -> défauts sans crash
	var bad_file: FileAccess = FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	bad_file.store_string("{json_corrompu:::")
	bad_file.close()
	_assert(not bool(gs.call("load_data", TEMP_SAVE_PATH)), "GameState : JSON corrompu retourne false")
	_assert(gs.get("language") == "fr" and int(gs.get("ryo")) == 0, "GameState : défauts restaurés après JSON corrompu")

	# Fichier avec racine non-Dictionnaire
	var array_file: FileAccess = FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	array_file.store_string("[1, 2, 3]")
	array_file.close()
	_assert(not bool(gs.call("load_data", TEMP_SAVE_PATH)), "GameState : racine non-Dictionnaire rejetée")

	# Champs invalides / hors bornes ramenés aux défauts
	var partial_file: FileAccess = FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	partial_file.store_string('{"language":"jp","difficulty":"impossible","record_survie":-5,"ryo":250}')
	partial_file.close()
	_assert(bool(gs.call("load_data", TEMP_SAVE_PATH)), "GameState : JSON valide chargé")
	_assert(gs.get("language") == "fr", "GameState : langue invalide ramenée à 'fr'")
	_assert(gs.get("difficulty") == "normal", "GameState : difficulté invalide ramenée à 'normal'")
	_assert(int(gs.get("record_survie")) == 0, "GameState : record négatif borné à 0")
	_assert(int(gs.get("ryo")) == 250, "GameState : ryo valide conservé")

	# Aller-retour sauvegarde / rechargement
	gs.set("language", "en")
	gs.set("difficulty", "very_hard")
	gs.set("record_survie", 14)
	gs.set("ryo", 1200)
	_assert(bool(gs.call("save_data", TEMP_SAVE_PATH)), "GameState : save_data réussit")
	gs.call("reset_defaults")
	_assert(bool(gs.call("load_data", TEMP_SAVE_PATH)), "GameState : rechargement réussit")
	_assert(
		gs.get("language") == "en"
		and gs.get("difficulty") == "very_hard"
		and int(gs.get("record_survie")) == 14
		and int(gs.get("ryo")) == 1200,
		"GameState : valeurs persistées intactes après rechargement"
	)

	gs.free()
	_remove_temp_save()


func _test_locale_and_audio_managers() -> void:
	var lm: Node = LOCALE_MANAGER_SCRIPT.new()
	lm.call("load_translations")
	_assert(bool(lm.call("set_locale", "fr")), "LocaleManager : set_locale('fr') réussit")
	_assert(String(lm.call("translate_key", &"MENU_SURVIVAL")) == "Survie", "LocaleManager : MENU_SURVIVAL en FR == 'Survie'")
	_assert(bool(lm.call("set_locale", "en")), "LocaleManager : set_locale('en') réussit")
	_assert(String(lm.call("translate_key", &"MENU_SURVIVAL")) == "Survival", "LocaleManager : MENU_SURVIVAL en EN == 'Survival'")
	_assert(not bool(lm.call("set_locale", "jp")), "LocaleManager : locale inconnue rejetée")
	lm.free()

	var am: Node = AUDIO_MANAGER_SCRIPT.new()
	am.call("play_sfx", &"unknown_sfx")
	am.call("play_music", &"unknown_music")
	_assert(true, "AudioManager : ids inconnus gérés sans crash")
	am.free()


func _remove_temp_save() -> void:
	if FileAccess.file_exists(TEMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH))
