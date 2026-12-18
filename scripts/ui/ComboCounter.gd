class_name ComboCounter
extends Node2D
## Compteur « N COUPS » d'un joueur : grossit à chaque coup enchaîné, s'efface quand le combo casse.

var hits: int = 0
var right_side: bool = false
var _pop: float = 0.0
var _fade: float = 0.0


func add_hit() -> void:
	hits += 1
	_pop = 1.0
	_fade = 1.0
	queue_redraw()


func break_combo() -> void:
	hits = 0


func _process(delta: float) -> void:
	if hits == 0 and _fade > 0.0:
		_fade = maxf(0.0, _fade - delta * 2.0)
		queue_redraw()
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 6.0)
		queue_redraw()


func _draw() -> void:
	if _fade <= 0.0 or (hits < 2 and _fade >= 1.0):
		return
	var shown: int = maxi(hits, 2)
	var font: Font = Announcer._ensure_font()
	var scale_f: float = 2.0 + _pop
	var vw: float = get_viewport_rect().size.x
	var text_num: String = str(shown)
	var text_lbl: String = tr("COMBO_HITS")
	var x: float = vw - 12.0 - font.get_string_size(text_lbl).x * 1.0 - 4.0 - font.get_string_size(text_num).x * scale_f if right_side else 12.0
	draw_set_transform(Vector2(x, 92.0), 0.0, Vector2(scale_f, scale_f))
	var gold: Color = Color(1.0, 0.82, 0.25, _fade)
	draw_string(font, Vector2(1, 1), text_num, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, _fade))
	draw_string(font, Vector2.ZERO, text_num, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gold)
	var num_w: float = font.get_string_size(text_num).x * scale_f
	draw_set_transform(Vector2(x + num_w + 4.0, 92.0), 0.0, Vector2.ONE)
	draw_string(font, Vector2(1, 1), text_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, _fade))
	draw_string(font, Vector2.ZERO, text_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, _fade))
