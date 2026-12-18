class_name BattleScene
extends Node2D
## Scène de combat : instancie l'arène, les combattants, la caméra et le HUD de combat.

const DEBUG_OVERLAY: bool = false
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const DEFAULT_ARENA_SCENE: PackedScene = preload("res://scenes/arenas/KazaDake.tscn")
const FX_HIT_SPARK_PATH: String = "res://assets/sprites/fx/hit_spark.png"
const FX_TRANSFORM_WAVE_PATH: String = "res://assets/sprites/fx/transform_wave.png"

const AI_PROFILE_DIR: String = "res://data/ai"
const INTRO_READY_TICK: int = 1
const INTRO_FIGHT_TICK: int = 60
const INTRO_TICKS: int = 96
const KO_SLOWMO_SCALE: float = 0.3
const KO_SLOWMO_SECONDS: float = 1.0
const RESULTS_DELAY_SECONDS: float = 2.2
const RYO_WIN: int = 100
const RYO_LOSE: int = 25

enum Phase { INTRO, FIGHT, KO, RESULTS }

@export var arena_scene: PackedScene = DEFAULT_ARENA_SCENE
## Joue l'intro « PRÊT ? / COMBATTEZ ! » (pendant laquelle les joueurs et l'IA ne contrôlent rien).
@export var play_intro: bool = true

@onready var arena_container: Node2D = $ArenaContainer
@onready var fighter_p1: Fighter = $FighterP1
@onready var fighter_p2: Fighter = $FighterP2
@onready var combat_world: CombatWorld = $CombatWorld
@onready var camera: BattleCamera = $BattleCamera
@onready var battle_hud: BattleHUD = $BattleHUD
@onready var p1_label: Label = $HUD/P1Label
@onready var p2_label: Label = $HUD/P2Label
@onready var result_label: Label = $HUD/ResultLabel

var arena: Arena = null
var phase: Phase = Phase.INTRO
var ai_controllers: Array[AIController] = [null, null]
var _dummy_inputs: Array[FighterInput] = []
var _custom_inputs: Array[bool] = [false, false]
var _intro_tick: int = 0
var _paused_for_disconnect: int = -1
var _pause_menu: PixelMenu
var _results_menu: PixelMenu
var _menu_layer: CanvasLayer
var touch_controls: TouchControls
# Autoloads lus par chemin : les scripts lancés avec `-s` (tests) ne voient pas leurs noms globaux.
var _router: Node
var _game_state: Node


func _ready() -> void:
	process_physics_priority = -50
	Engine.time_scale = 1.0
	_router = get_node("/root/InputRouter")
	_game_state = get_node("/root/GameState")
	_dummy_inputs = [FighterInput.new(), FighterInput.new()]

	_setup_arena()

	fighter_p1.opponent = fighter_p2
	fighter_p2.opponent = fighter_p1
	fighter_p1.facing = 1
	fighter_p2.facing = -1

	_sync_slot_input(0, fighter_p1)
	_sync_slot_input(1, fighter_p2)

	combat_world.projectile_parent = self
	combat_world.register_fighter(fighter_p1)
	combat_world.register_fighter(fighter_p2)
	if not combat_world.hit_landed.is_connected(_on_hit_landed):
		combat_world.hit_landed.connect(_on_hit_landed)
	if not combat_world.fighter_ko.is_connected(_on_fighter_ko):
		combat_world.fighter_ko.connect(_on_fighter_ko)
	if not fighter_p1.form_changed.is_connected(_on_form_changed):
		fighter_p1.form_changed.connect(_on_form_changed)
	if not fighter_p2.form_changed.is_connected(_on_form_changed):
		fighter_p2.form_changed.connect(_on_form_changed)
	if not fighter_p1.transform_shockwave_triggered.is_connected(_on_transform_shockwave):
		fighter_p1.transform_shockwave_triggered.connect(_on_transform_shockwave.bind(fighter_p1))
	if not fighter_p2.transform_shockwave_triggered.is_connected(_on_transform_shockwave):
		fighter_p2.transform_shockwave_triggered.connect(_on_transform_shockwave.bind(fighter_p2))

	# Combat miroir : J2 prend la palette alternative (et le portrait assorti).
	if _same_character(fighter_p1, fighter_p2) and fighter_p2.get_visual() != null:
		fighter_p2.get_visual().palette_index = 1

	camera.targets = [fighter_p1, fighter_p2]
	if battle_hud != null:
		battle_hud.bind_fighters(fighter_p1, fighter_p2)
		battle_hud.pause_requested.connect(request_pause)

	_setup_ai()
	_build_touch_controls()
	_build_menus()
	# Bouton retour d'Android : pause au lieu de quitter l'appli.
	get_tree().quit_on_go_back = false
	_router.device_disconnected.connect(_on_device_disconnected)
	_router.device_reconnected.connect(_on_device_reconnected)
	phase = Phase.INTRO if play_intro else Phase.FIGHT
	_build_combo_counters()

	result_label.visible = false
	p1_label.visible = DEBUG_OVERLAY
	p2_label.visible = DEBUG_OVERLAY
	if DEBUG_OVERLAY:
		_update_labels()


func _setup_arena() -> void:
	for child: Node in arena_container.get_children():
		child.queue_free()

	var scene_to_spawn: PackedScene = arena_scene if arena_scene != null else DEFAULT_ARENA_SCENE
	if scene_to_spawn != null:
		var inst: Node = scene_to_spawn.instantiate()
		if inst is Arena:
			arena = inst as Arena
			arena_container.add_child(arena)

	if arena != null:
		fighter_p1.global_position = arena.get_spawn_position(0)
		fighter_p2.global_position = arena.get_spawn_position(1)
		camera.set_bounds(arena.get_bounds())
	else:
		camera.set_bounds(Rect2(0.0, -900.0, 1280.0, 1260.0))


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
		get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_inside_tree() and get_tree().paused and _pause_menu.visible:
			resume()
		else:
			request_pause()


var _combo_counters: Array[ComboCounter] = []


func _build_combo_counters() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	for slot: int in range(2):
		var cc: ComboCounter = ComboCounter.new()
		cc.right_side = slot == 1
		layer.add_child(cc)
		_combo_counters.append(cc)


## Le combo d'un joueur casse dès que l'adversaire n'est plus étourdi ni projeté.
func _update_combos() -> void:
	for slot: int in range(_combo_counters.size()):
		var victim: Fighter = fighter_p2 if slot == 0 else fighter_p1
		var st: StringName = victim.current_state_name()
		if st != &"Hitstun" and st != &"Launched" and victim.hitstop_ticks <= 0:
			_combo_counters[slot].break_combo()


func _physics_process(_delta: float) -> void:
	_update_combos()
	if phase == Phase.INTRO:
		_update_intro()
	_sync_slot_input(0, fighter_p1)
	_sync_slot_input(1, fighter_p2)
	if DEBUG_OVERLAY:
		_update_labels()


func _update_intro() -> void:
	_intro_tick += 1
	if battle_hud != null:
		if _intro_tick == INTRO_READY_TICK:
			battle_hud.announce_ready()
			_music(&"battle")
		elif _intro_tick == INTRO_FIGHT_TICK:
			battle_hud.announce_fight()
			_sfx(&"gong")
	if _intro_tick >= INTRO_TICKS:
		phase = Phase.FIGHT


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.FIGHT and phase != Phase.INTRO:
		return
	var wants_pause: bool = false
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		wants_pause = key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_ESCAPE
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		wants_pause = jb.pressed and jb.button_index == JOY_BUTTON_START
	if wants_pause:
		get_viewport().set_input_as_handled()
		request_pause()


# --- Pause ---------------------------------------------------------------------

func is_paused() -> bool:
	return get_tree().paused


func request_pause(subtitle: String = "") -> void:
	if phase == Phase.KO or phase == Phase.RESULTS or get_tree().paused:
		return
	_pause_menu.subtitle = subtitle
	_pause_menu.selected = 0
	_pause_menu.visible = true
	_pause_menu.queue_redraw()
	get_tree().paused = true


func resume() -> void:
	_pause_menu.visible = false
	_paused_for_disconnect = -1
	get_tree().paused = false
	_router.clear_touch()
	if touch_controls != null:
		touch_controls.release_all()
	# Les boutons utilisés dans le menu ne doivent pas déclencher d'action en reprenant.
	for slot: int in range(2):
		(_router.get_input(slot) as FighterInput).reset()


func restart_match() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func go_to_main_menu() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("stop_music")
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func _on_device_disconnected(slot: int) -> void:
	if ai_controllers[slot] != null or phase != Phase.FIGHT and phase != Phase.INTRO:
		return
	if not get_tree().paused:
		request_pause(tr("PAUSE_DISCONNECTED_FMT") % (slot + 1))
		_paused_for_disconnect = slot


func _on_device_reconnected(slot: int) -> void:
	if get_tree().paused and _paused_for_disconnect == slot:
		resume()


func _on_menu_activated(item_id: StringName) -> void:
	match item_id:
		&"resume":
			resume()
		&"restart", &"rematch":
			restart_match()
		&"main":
			go_to_main_menu()


func _build_menus() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 5
	_menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_menu_layer)

	_pause_menu = _make_menu("HUD_PAUSE", [
		{"id": &"resume", "label": "MENU_RESUME"},
		{"id": &"restart", "label": "MENU_RESTART"},
		{"id": &"main", "label": "MENU_MAIN"},
	])
	_results_menu = _make_menu("RESULTS_TITLE", [
		{"id": &"rematch", "label": "MENU_REMATCH"},
		{"id": &"main", "label": "MENU_MAIN"},
	])


## Commandes tactiles affichées seulement si un joueur humain utilise le tactile.
func _build_touch_controls() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	touch_controls = TouchControls.new()
	layer.add_child(touch_controls)
	var slot: int = int(_router.find_slot_for_device("touch"))
	if slot == -1 or ai_controllers[slot] != null or _custom_inputs[slot]:
		touch_controls.visible = false
		return
	touch_controls.fighter = fighter_p1 if slot == 0 else fighter_p2


func _make_menu(title_key: String, items: Array[Dictionary]) -> PixelMenu:
	var menu: PixelMenu = PixelMenu.new()
	menu.title = title_key
	menu.custom_minimum_size = Vector2(220.0, 0.0)
	_menu_layer.add_child(menu)
	menu.set_items(items)
	menu.position = Vector2((get_viewport().get_visible_rect().size.x - menu.size.x) * 0.5, 120.0)
	menu.visible = false
	menu.activated.connect(_on_menu_activated)
	return menu


# --- IA ------------------------------------------------------------------------

func _setup_ai() -> void:
	var fighters: Array[Fighter] = [fighter_p1, fighter_p2]
	for slot: int in range(2):
		if not bool(_game_state.match_ai_slots[slot]) or _custom_inputs[slot]:
			continue
		var profile_path: String = "%s/%s.tres" % [AI_PROFILE_DIR, String(_game_state.difficulty)]
		var profile: AIProfile = load(profile_path) as AIProfile if ResourceLoader.exists(profile_path) else AIProfile.new()
		var ai: AIController = AIController.new()
		ai.setup(fighters[slot], profile, combat_world, Time.get_ticks_usec() + slot)
		ai_controllers[slot] = ai


## Branche une IA sur un slot (utilisé par les tests ; graine fixe pour la reproductibilité).
func set_ai(slot: int, profile: AIProfile, seed_value: int) -> AIController:
	var ai: AIController = AIController.new()
	ai.setup(fighter_p1 if slot == 0 else fighter_p2, profile, combat_world, seed_value)
	ai_controllers[slot] = ai
	_custom_inputs[slot] = false
	return ai


func is_slot_cpu(slot: int) -> bool:
	return ai_controllers[slot] != null


func _same_character(a: Fighter, b: Fighter) -> bool:
	return a.fighter_data != null and b.fighter_data != null and a.fighter_data.id == b.fighter_data.id


func set_fighter_input(slot: int, custom_input: FighterInput) -> void:
	if slot < 0 or slot > 1:
		return
	_custom_inputs[slot] = custom_input != null
	var fighter: Fighter = fighter_p1 if slot == 0 else fighter_p2
	fighter.input = custom_input


func _sync_slot_input(slot: int, fighter: Fighter) -> void:
	if _custom_inputs[slot]:
		return
	if phase == Phase.FIGHT:
		if ai_controllers[slot] != null:
			fighter.input = ai_controllers[slot].update()
			return
		if not String(_router.get_device(slot)).is_empty():
			fighter.input = _router.get_input(slot) as FighterInput
			return
	# Intro, KO, mannequin : aucune commande.
	var dummy: FighterInput = _dummy_inputs[slot]
	dummy.begin_tick()
	fighter.input = dummy


func _on_hit_landed(attacker: Fighter, defender: Fighter, move: MoveData, blocked: bool) -> void:
	var heavy: bool = move != null and (move.launches or move.damage >= 60)
	if not blocked and _combo_counters.size() == 2 and attacker != null:
		_combo_counters[0 if attacker == fighter_p1 else 1].add_hit()
	_sfx(&"guard" if blocked else (&"hit_heavy" if heavy else &"hit_light"))
	if move != null and String(move.id).ends_with("ultimate") and not blocked and attacker != null and defender != null:
		var cine: UltimateCinematic = UltimateCinematic.new()
		add_child(cine)
		cine.start(attacker, defender, camera)
	if move != null and move.launches and not blocked:
		camera.shake(10.0, 10)
		camera.punch(0.25)
	elif blocked:
		camera.shake(2.0, 3)
	else:
		camera.shake(4.0, 5)

	var contact_pos: Vector2 = defender.get_center_world() if defender != null else Vector2.ZERO
	if attacker != null and defender != null:
		var hb: Rect2 = attacker.get_active_hitbox_world()
		var hurt: Rect2 = defender.get_hurtbox_world()
		if hb.size.x > 0.0 and hb.size.y > 0.0:
			var inter: Rect2 = hb.intersection(hurt)
			if inter.size.x > 0.0 and inter.size.y > 0.0:
				contact_pos = inter.get_center()

	var spark: EffectBurst = EffectBurst.new()
	var spark_tint: Color = Color(0.55, 0.92, 1.0, 1.0) if blocked else Color.WHITE
	var spark_scale: float = 1.35 if (move != null and move.launches and not blocked) else 1.0
	spark.global_position = contact_pos
	add_child(spark)
	spark.setup(FX_HIT_SPARK_PATH, 12, spark_tint, 14.0, spark_scale)


func _on_transform_shockwave(fighter: Fighter) -> void:
	if fighter == null:
		return
	var form: FormData = fighter.current_form()
	var aura_col: Color = form.aura_color if form != null else Color(0.35, 0.85, 1.0, 1.0)
	var wave: EffectBurst = EffectBurst.new()
	wave.global_position = fighter.get_center_world()
	add_child(wave)
	wave.setup(FX_TRANSFORM_WAVE_PATH, 18, aura_col, 42.0, 1.2)


func _on_form_changed(_new_index: int) -> void:
	camera.shake(7.0, 8)


func _on_fighter_ko(loser: Fighter, _winner: Fighter) -> void:
	if phase == Phase.KO or phase == Phase.RESULTS:
		return
	phase = Phase.KO
	_sfx(&"ko")
	var winner_slot: int = 1 if loser == fighter_p1 else 0
	if battle_hud != null:
		battle_hud.on_ko(winner_slot, is_slot_cpu(winner_slot))
	result_label.text = ""
	result_label.visible = true
	_credit_ryo(winner_slot)

	# Ralenti du K.O., puis écran de résultats (minuteries insensibles au ralenti).
	Engine.time_scale = KO_SLOWMO_SCALE
	var tree: SceneTree = get_tree()
	await tree.create_timer(KO_SLOWMO_SECONDS, true, false, true).timeout
	Engine.time_scale = 1.0
	await tree.create_timer(RESULTS_DELAY_SECONDS, true, false, true).timeout
	if is_inside_tree():
		show_results()


func show_results() -> void:
	phase = Phase.RESULTS
	touch_controls.visible = false
	_results_menu.selected = 0
	_results_menu.visible = true
	_results_menu.queue_redraw()


## +100 Ryō au gagnant humain, +25 au perdant humain (pas pour l'IA ni le mannequin).
func _credit_ryo(winner_slot: int) -> void:
	var lines: PackedStringArray = PackedStringArray()
	var gained: int = 0
	for slot: int in range(2):
		# Seuls les joueurs humains branchés via InputRouter gagnent des Ryō (pas l'IA, ni les tests).
		if is_slot_cpu(slot) or String(_router.get_device(slot)).is_empty():
			continue
		var amount: int = RYO_WIN if slot == winner_slot else RYO_LOSE
		gained += amount
		lines.append(tr("RYO_GAIN_FMT") % [tr("SLOT_P1" if slot == 0 else "SLOT_P2"), amount])
	if gained > 0:
		_game_state.ryo += gained
		_game_state.save_data()
	if _results_menu != null:
		_results_menu.subtitle = "   ".join(lines)


func _update_labels() -> void:
	p1_label.text = _format_fighter_status("J1", fighter_p1)
	p2_label.text = _format_fighter_status("J2", fighter_p2)


func _format_fighter_status(tag: String, fighter: Fighter) -> String:
	var form: FormData = fighter.current_form()
	var max_hp: int = form.max_health if form != null else 1000
	var max_ch: int = form.max_chakra if form != null else 100
	var form_name: String = tr(form.display_name_key) if form != null else tr("FIGHTER_HAYATO")
	var kawarimi_status: String = "CD:%d" % fighter.kawarimi_cooldown_ticks if fighter.kawarimi_cooldown_ticks > 0 else "OK"
	return "%s (S%d %s)\nPV: %d/%d | Chakra: %d/%d\nÉtat: %s | Kawa: %s" % [
		tag,
		fighter.form_index + 1,
		form_name,
		fighter.health,
		max_hp,
		fighter.chakra,
		max_ch,
		String(fighter.current_state_name()),
		kawarimi_status,
	]


func _sfx(id: StringName) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", id)


func _music(id: StringName) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_music", id)
