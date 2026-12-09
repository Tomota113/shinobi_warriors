class_name BattleScene
extends Node2D
## Scène de combat de test (Étape 1a) : arène plate 1280 px, 2 Hayato, caméra et HUD minimal.

const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"

@onready var fighter_p1: Fighter = $FighterP1
@onready var fighter_p2: Fighter = $FighterP2
@onready var combat_world: CombatWorld = $CombatWorld
@onready var camera: BattleCamera = $BattleCamera
@onready var p1_label: Label = $HUD/P1Label
@onready var p2_label: Label = $HUD/P2Label
@onready var result_label: Label = $HUD/ResultLabel

var _dummy_inputs: Array[FighterInput] = []
var _custom_inputs: Array[bool] = [false, false]
var _input_router: Node = null


func _ready() -> void:
	process_physics_priority = -50
	_input_router = get_node_or_null("/root/InputRouter")
	_dummy_inputs = [FighterInput.new(), FighterInput.new()]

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

	camera.targets = [fighter_p1, fighter_p2]
	result_label.visible = false
	_update_labels()


func _physics_process(_delta: float) -> void:
	_sync_slot_input(0, fighter_p1)
	_sync_slot_input(1, fighter_p2)
	_update_labels()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_ESCAPE:
			if ResourceLoader.exists(MAIN_SCENE_PATH):
				get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func set_fighter_input(slot: int, custom_input: FighterInput) -> void:
	if slot < 0 or slot > 1:
		return
	_custom_inputs[slot] = custom_input != null
	var fighter: Fighter = fighter_p1 if slot == 0 else fighter_p2
	fighter.input = custom_input


func _sync_slot_input(slot: int, fighter: Fighter) -> void:
	if _custom_inputs[slot]:
		return
	if _input_router != null:
		var device: String = String(_input_router.call("get_device", slot))
		if not device.is_empty():
			fighter.input = _input_router.call("get_input", slot) as FighterInput
			return
	var dummy: FighterInput = _dummy_inputs[slot]
	dummy.begin_tick()
	fighter.input = dummy


func _on_hit_landed(_attacker: Fighter, _defender: Fighter, move: MoveData, blocked: bool) -> void:
	if move != null and move.launches and not blocked:
		camera.shake(10.0, 10)
	elif blocked:
		camera.shake(2.0, 3)
	else:
		camera.shake(4.0, 5)


func _on_form_changed(_new_index: int) -> void:
	camera.shake(7.0, 8)


func _on_fighter_ko(loser: Fighter, _winner: Fighter) -> void:
	var winner_text: String = "J2 gagne" if loser == fighter_p1 else "J1 gagne"
	result_label.text = "%s\n[Échap : retour]" % winner_text
	result_label.visible = true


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
