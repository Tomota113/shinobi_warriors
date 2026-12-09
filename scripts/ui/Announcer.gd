class_name Announcer
extends Control
## Annonces centrales de combat (PRÊT ?, COMBATTEZ !, K.O. !, VAINQUEUR, transformation) avec animation d'entrée/sortie.

const PIXEL_FONT_PATH: String = "res://assets/fonts/pixel_font.fnt"
const ENTER_DURATION: float = 0.18
const EXIT_DURATION: float = 0.20

const COLOR_OUTLINE_DARK: Color = Color(0.05, 0.06, 0.10, 1.0)
const COLOR_BANNER_BG: Color = Color(0.07, 0.11, 0.18, 0.86)
const COLOR_GOLD_ACCENT: Color = Color(0.95, 0.78, 0.30, 1.0)

static var _font_cache: Font = null

var _queue: Array[Dictionary] = []
var _active: Dictionary = {}
var _elapsed: float = 0.0
var _is_showing: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_ensure_font()


func _physics_process(delta: float) -> void:
	if not _is_showing:
		_start_next_from_queue()
		return

	_elapsed += delta
	var total_dur: float = float(_active.get("duration", 1.5))
	if _elapsed >= total_dur:
		_is_showing = false
		_active.clear()
		_start_next_from_queue()
	queue_redraw()


func announce(
	text: String,
	duration: float = 1.5,
	accent_color: Color = COLOR_GOLD_ACCENT,
	queued: bool = false
) -> void:
	var entry: Dictionary = {
		"text": text,
		"duration": maxf(0.45, duration),
		"accent": accent_color,
	}
	if queued and (_is_showing or not _queue.is_empty()):
		_queue.append(entry)
	else:
		_queue.clear()
		_active = entry
		_elapsed = 0.0
		_is_showing = true
		queue_redraw()


func announce_key(
	key: String,
	duration: float = 1.5,
	accent_color: Color = COLOR_GOLD_ACCENT,
	queued: bool = false
) -> void:
	announce(tr(key), duration, accent_color, queued)


func announce_ready() -> void:
	announce_key("ANNOUNCE_READY", 1.1, Color(0.45, 0.86, 1.0, 1.0), false)


func announce_fight() -> void:
	announce_key("ANNOUNCE_FIGHT", 1.1, COLOR_GOLD_ACCENT, false)


func announce_ko() -> void:
	announce_key("ANNOUNCE_KO", 1.25, Color(0.98, 0.34, 0.36, 1.0), false)


func announce_winner(winner_slot: int, queued: bool = false) -> void:
	var key: String = "ANNOUNCE_P1_WINS" if winner_slot == 0 else "ANNOUNCE_P2_WINS"
	announce_key(key, 2.4, COLOR_GOLD_ACCENT, queued)


func announce_transformation(form_name: String, aura_color: Color) -> void:
	var formatted: String = tr("ANNOUNCE_TRANSFORM_FMT") % form_name.to_upper()
	announce(formatted, 1.5, aura_color, false)


func clear() -> void:
	_queue.clear()
	_active.clear()
	_elapsed = 0.0
	_is_showing = false
	queue_redraw()


func is_announcing() -> bool:
	return _is_showing


func get_current_text() -> String:
	return String(_active.get("text", "")) if _is_showing else ""


func get_queue_size() -> int:
	return _queue.size()


func _start_next_from_queue() -> void:
	if _queue.is_empty():
		return
	_active = _queue.pop_front() as Dictionary
	_elapsed = 0.0
	_is_showing = true
	queue_redraw()


static func _ensure_font() -> Font:
	if _font_cache != null:
		return _font_cache
	if ResourceLoader.exists(PIXEL_FONT_PATH):
		var res: Resource = ResourceLoader.load(PIXEL_FONT_PATH)
		if res is Font:
			_font_cache = res as Font
			return _font_cache
	var ff: FontFile = FontFile.new()
	if FileAccess.file_exists(PIXEL_FONT_PATH):
		ff.load_bitmap_font(PIXEL_FONT_PATH)
		_font_cache = ff
		return _font_cache
	_font_cache = ThemeDB.fallback_font
	return _font_cache


func _draw() -> void:
	if not _is_showing:
		return

	var text: String = String(_active.get("text", ""))
	if text.is_empty():
		return
	var total_dur: float = float(_active.get("duration", 1.5))
	var accent: Color = _active.get("accent", COLOR_GOLD_ACCENT) as Color

	var alpha: float = 1.0
	var slide_y: float = 0.0
	var band_scale_x: float = 1.0
	if _elapsed < ENTER_DURATION:
		var t_in: float = clampf(_elapsed / ENTER_DURATION, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t_in, 3.0)
		alpha = ease_out
		slide_y = (1.0 - ease_out) * -14.0
		band_scale_x = 0.25 + 0.75 * ease_out
	elif _elapsed > total_dur - EXIT_DURATION:
		var t_out: float = clampf((total_dur - _elapsed) / EXIT_DURATION, 0.0, 1.0)
		alpha = t_out
		slide_y = (1.0 - t_out) * -10.0

	var font: Font = _ensure_font()
	var font_size: int = 20
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var center: Vector2 = size * 0.5 + Vector2(0.0, -8.0 + slide_y)

	var band_w: float = maxf(240.0, text_size.x + 56.0) * band_scale_x
	var band_h: float = 38.0
	var band_rect: Rect2 = Rect2(center.x - band_w * 0.5, center.y - band_h * 0.5, band_w, band_h)

	var bg_col: Color = Color(COLOR_BANNER_BG.r, COLOR_BANNER_BG.g, COLOR_BANNER_BG.b, COLOR_BANNER_BG.a * alpha)
	var border_col: Color = Color(accent.r, accent.g, accent.b, alpha)
	var dark_col: Color = Color(COLOR_OUTLINE_DARK.r, COLOR_OUTLINE_DARK.g, COLOR_OUTLINE_DARK.b, alpha)

	draw_rect(Rect2(band_rect.position - Vector2(2.0, 2.0), band_rect.size + Vector2(4.0, 4.0)), dark_col)
	draw_rect(band_rect, bg_col)
	draw_rect(Rect2(band_rect.position.x, band_rect.position.y, band_rect.size.x, 2.0), border_col)
	draw_rect(Rect2(band_rect.position.x, band_rect.position.y + band_rect.size.y - 2.0, band_rect.size.x, 2.0), border_col)

	var text_pos: Vector2 = Vector2(
		round(center.x - text_size.x * 0.5),
		round(center.y + text_size.y * 0.25)
	)
	var text_col: Color = Color(1.0, 0.98, 0.92, alpha)
	draw_string(font, text_pos + Vector2(2.0, 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, dark_col)
	draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_col)
