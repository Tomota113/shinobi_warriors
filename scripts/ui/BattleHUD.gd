class_name BattleHUD
extends CanvasLayer
## HUD de combat 640x360 en pixel art : J1/J2 en miroir, bouton pause et annonces centrales.

@onready var root_control: Control = $Root
@onready var p1_panel: FighterHUDPanel = $Root/P1Panel
@onready var p2_panel: FighterHUDPanel = $Root/P2Panel
@onready var pause_button: Control = $Root/PauseButton
@onready var announcer: Announcer = $Root/Announcer

signal pause_requested()

var _fighters: Array[Fighter] = [null, null]
var _pause_redraw_connected: bool = false


static func compute_health_layers(current_hp: int, max_hp: int) -> Dictionary:
	return FighterHUDPanel.compute_health_layers(current_hp, max_hp)


func _ready() -> void:
	layer = 1
	if pause_button != null and not _pause_redraw_connected:
		pause_button.draw.connect(_draw_pause_button)
		pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
		pause_button.gui_input.connect(_on_pause_button_input)
		_pause_redraw_connected = true
		pause_button.queue_redraw()
	var locale_mgr: Node = get_node_or_null("/root/LocaleManager")
	if locale_mgr != null and locale_mgr.has_signal("locale_changed"):
		var cb: Callable = _on_locale_changed
		if not locale_mgr.is_connected("locale_changed", cb):
			locale_mgr.connect("locale_changed", cb)


func bind_fighters(p1: Fighter, p2: Fighter) -> void:
	_disconnect_fighter_signals()
	_fighters = [p1, p2]
	if p1_panel != null:
		p1_panel.bind_fighter(p1)
	if p2_panel != null:
		p2_panel.bind_fighter(p2)

	for slot: int in range(2):
		var f: Fighter = _fighters[slot]
		if f != null:
			var cb: Callable = _on_fighter_form_changed.bind(f)
			if not f.form_changed.is_connected(cb):
				f.form_changed.connect(cb)


func get_panel(slot: int) -> FighterHUDPanel:
	return p1_panel if slot == 0 else p2_panel


func announce_ready() -> void:
	if announcer != null:
		announcer.announce_ready()


func announce_fight() -> void:
	if announcer != null:
		announcer.announce_fight()


func announce_ko() -> void:
	if announcer != null:
		announcer.announce_ko()


func announce_winner(winner_slot: int, queued: bool = false) -> void:
	if announcer != null:
		announcer.announce_winner(winner_slot, queued)


func on_ko(winner_slot: int, winner_is_cpu: bool = false) -> void:
	if announcer == null:
		return
	announcer.announce_ko()
	if winner_is_cpu:
		announcer.announce_key("ANNOUNCE_CPU_WINS", 2.4, Announcer.COLOR_GOLD_ACCENT, true)
	else:
		announcer.announce_winner(winner_slot, true)


func _on_pause_button_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pause_requested.emit()


func _on_fighter_form_changed(_new_index: int, fighter: Fighter) -> void:
	if fighter == null or announcer == null:
		return
	var form: FormData = fighter.current_form()
	if form == null or form.display_name_key.is_empty():
		return
	announcer.announce_transformation(tr(form.display_name_key), form.aura_color)


func _on_locale_changed(_new_locale: String) -> void:
	if p1_panel != null:
		p1_panel.refresh_locale()
	if p2_panel != null:
		p2_panel.refresh_locale()


func _disconnect_fighter_signals() -> void:
	for f: Fighter in _fighters:
		if f != null and is_instance_valid(f):
			var cb: Callable = _on_fighter_form_changed.bind(f)
			if f.form_changed.is_connected(cb):
				f.form_changed.disconnect(cb)


func _draw_pause_button() -> void:
	if pause_button == null:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, pause_button.size)
	pause_button.draw_rect(rect, FighterHUDPanel.COLOR_OUTLINE_DARK)
	pause_button.draw_rect(Rect2(1.0, 1.0, rect.size.x - 2.0, rect.size.y - 2.0), FighterHUDPanel.COLOR_GOLD_DARK)
	pause_button.draw_rect(Rect2(2.0, 2.0, rect.size.x - 4.0, rect.size.y - 4.0), FighterHUDPanel.COLOR_PANEL_BG)

	# Deux barres verticales "||" en ivoire/or
	var cx: float = rect.size.x * 0.5
	var cy: float = rect.size.y * 0.5
	var bar_col: Color = Color(0.95, 0.93, 0.86, 1.0)
	pause_button.draw_rect(Rect2(cx - 5.0, cy - 5.0, 3.0, 10.0), bar_col)
	pause_button.draw_rect(Rect2(cx + 2.0, cy - 5.0, 3.0, 10.0), bar_col)
