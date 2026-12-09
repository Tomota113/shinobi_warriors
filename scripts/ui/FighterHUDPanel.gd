class_name FighterHUDPanel
extends Control
## Panneau HUD d'un combattant : portrait, barre de vie 4x12 segments, chakra, Sceau Doré et noms.

const PIXEL_FONT_PATH: String = "res://assets/fonts/pixel_font.fnt"
const PORTRAIT_DIR: String = "res://assets/sprites/portraits"

const LAYER_COUNT: int = 4
const SEGMENTS_PER_LAYER: int = 12
const DAMAGE_TRAIL_DELAY: float = 0.5
const DAMAGE_TRAIL_SPEED: float = 0.65
const STAGE_NUMERALS: PackedStringArray = ["I", "II", "III"]

# De la couche du bas (jaune) à la couche du haut (rose, qui se vide en premier)
const LAYER_COLORS: Array[Color] = [
	Color(0.96, 0.82, 0.24, 1.0),
	Color(0.22, 0.85, 0.42, 1.0),
	Color(0.17, 0.84, 0.96, 1.0),
	Color(0.95, 0.29, 0.60, 1.0),
]

const COLOR_OUTLINE_DARK: Color = Color(0.05, 0.06, 0.10, 1.0)
const COLOR_PANEL_BG: Color = Color(0.09, 0.11, 0.16, 0.92)
const COLOR_GOLD_BORDER: Color = Color(0.86, 0.70, 0.26, 1.0)
const COLOR_GOLD_BRIGHT: Color = Color(1.0, 0.88, 0.45, 1.0)
const COLOR_GOLD_DARK: Color = Color(0.48, 0.36, 0.12, 1.0)
const COLOR_DAMAGE_TRAIL: Color = Color(1.0, 0.42, 0.42, 1.0)
const COLOR_CHAKRA_FILL: Color = Color(0.20, 0.86, 0.98, 1.0)
const COLOR_CHAKRA_HI: Color = Color(0.64, 0.96, 1.0, 1.0)
const COLOR_CHAKRA_BG: Color = Color(0.07, 0.11, 0.18, 1.0)
const COLOR_EMBLEM_IDLE: Color = Color(0.48, 0.10, 0.14, 1.0)
const COLOR_EMBLEM_IDLE_DARK: Color = Color(0.26, 0.05, 0.08, 1.0)

const PANEL_SIZE: Vector2 = Vector2(292.0, 68.0)
const PORTRAIT_BOX_SIZE: float = 52.0
const PORTRAIT_SIZE: float = 48.0
const HP_BAR_W: float = 192.0
const HP_BAR_H: float = 14.0
const CHAKRA_BAR_W: float = 192.0
const CHAKRA_BAR_H: float = 8.0
const EMBLEM_SIZE: float = 28.0

static var _portrait_cache: Dictionary = {}
static var _font_cache: Font = null

@export var mirrored: bool = false

var _fighter: Fighter = null
var _portrait_texture: Texture2D = null
var _portrait_path: String = ""
var _last_form_index: int = -1

var _last_health: int = -1
var _real_ratio: float = 1.0
var _trail_ratio: float = 1.0
var _trail_delay_left: float = 0.0
var _emblem_ready: bool = false
var _emblem_pulse_phase: float = 0.0
var _layer_state: Dictionary = {}


static func compute_health_layers(current_hp: int, max_hp: int) -> Dictionary:
	var safe_max: int = maxi(1, max_hp)
	var clamped_hp: int = clampi(current_hp, 0, safe_max)
	if clamped_hp <= 0:
		return {
			"layers_remaining": 0,
			"top_layer_index": -1,
			"under_layer_index": -1,
			"fill_ratio": 0.0,
			"full_segments": 0,
			"total_ratio": 0.0,
		}

	var total_ratio: float = clampf(float(clamped_hp) / float(safe_max), 0.0, 1.0)
	var layer_span: float = 1.0 / float(LAYER_COUNT)
	var layers_remaining: int = clampi(int(ceil(total_ratio * float(LAYER_COUNT) - 1e-6)), 1, LAYER_COUNT)
	var top_idx: int = layers_remaining - 1
	var under_idx: int = top_idx - 1
	var base_ratio: float = float(top_idx) * layer_span
	var fill_ratio: float = clampf((total_ratio - base_ratio) / layer_span, 0.0, 1.0)
	var full_segments: int = clampi(int(floor(fill_ratio * float(SEGMENTS_PER_LAYER) + 1e-6)), 0, SEGMENTS_PER_LAYER)

	return {
		"layers_remaining": layers_remaining,
		"top_layer_index": top_idx,
		"under_layer_index": under_idx,
		"fill_ratio": fill_ratio,
		"full_segments": full_segments,
		"total_ratio": total_ratio,
	}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_font()


func _physics_process(delta: float) -> void:
	if _fighter == null or not is_instance_valid(_fighter):
		return

	var form: FormData = _fighter.current_form()
	var max_hp: int = form.max_health if form != null else 1000
	var cur_hp: int = clampi(_fighter.health, 0, maxi(1, max_hp))
	var new_ratio: float = clampf(float(cur_hp) / float(maxi(1, max_hp)), 0.0, 1.0)

	if _last_health < 0:
		_last_health = cur_hp
		_real_ratio = new_ratio
		_trail_ratio = new_ratio
		_trail_delay_left = 0.0
	elif cur_hp < _last_health:
		if new_ratio < _trail_ratio:
			_trail_delay_left = DAMAGE_TRAIL_DELAY
		_real_ratio = new_ratio
		_last_health = cur_hp
	elif cur_hp > _last_health:
		_real_ratio = new_ratio
		_trail_ratio = maxf(_trail_ratio, new_ratio)
		_last_health = cur_hp
	else:
		_real_ratio = new_ratio

	if _trail_ratio > _real_ratio:
		if _trail_delay_left > 0.0:
			_trail_delay_left = maxf(0.0, _trail_delay_left - delta)
		else:
			_trail_ratio = maxf(_real_ratio, _trail_ratio - DAMAGE_TRAIL_SPEED * delta)
	else:
		_trail_ratio = _real_ratio

	_layer_state = compute_health_layers(cur_hp, max_hp)
	_emblem_ready = _fighter.is_chakra_full()
	if _emblem_ready:
		_emblem_pulse_phase += delta * 7.5
	else:
		_emblem_pulse_phase = 0.0

	if _fighter.form_index != _last_form_index:
		_refresh_portrait()

	queue_redraw()


func bind_fighter(fighter: Fighter) -> void:
	if _fighter != null and is_instance_valid(_fighter):
		if _fighter.form_changed.is_connected(_on_fighter_form_changed):
			_fighter.form_changed.disconnect(_on_fighter_form_changed)
		if _fighter.hit_received.is_connected(_on_fighter_hit_received):
			_fighter.hit_received.disconnect(_on_fighter_hit_received)

	_fighter = fighter
	_last_health = -1
	_last_form_index = -1

	if _fighter != null:
		if not _fighter.form_changed.is_connected(_on_fighter_form_changed):
			_fighter.form_changed.connect(_on_fighter_form_changed)
		if not _fighter.hit_received.is_connected(_on_fighter_hit_received):
			_fighter.hit_received.connect(_on_fighter_hit_received)
		_sync_immediate()
	else:
		_portrait_texture = null
		_portrait_path = ""
		_emblem_ready = false
		_layer_state = compute_health_layers(0, 1000)

	queue_redraw()


func is_emblem_ready() -> bool:
	return _emblem_ready


func get_stage_numeral() -> String:
	if _fighter == null:
		return "I"
	var idx: int = clampi(_fighter.form_index, 0, STAGE_NUMERALS.size() - 1)
	return STAGE_NUMERALS[idx]


func get_portrait_path() -> String:
	return _portrait_path


func get_portrait_texture() -> Texture2D:
	return _portrait_texture


func get_damage_trail_ratio() -> float:
	return _trail_ratio


func get_health_layer_state() -> Dictionary:
	return _layer_state


func refresh_locale() -> void:
	queue_redraw()


func _sync_immediate() -> void:
	if _fighter == null:
		return
	var form: FormData = _fighter.current_form()
	var max_hp: int = form.max_health if form != null else 1000
	var cur_hp: int = clampi(_fighter.health, 0, maxi(1, max_hp))
	_last_health = cur_hp
	_real_ratio = clampf(float(cur_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_trail_ratio = _real_ratio
	_trail_delay_left = 0.0
	_layer_state = compute_health_layers(cur_hp, max_hp)
	_emblem_ready = _fighter.is_chakra_full()
	_refresh_portrait()


func _on_fighter_form_changed(_new_index: int) -> void:
	_refresh_portrait()
	queue_redraw()


func _on_fighter_hit_received(_blocked: bool) -> void:
	if _fighter == null:
		return
	var form: FormData = _fighter.current_form()
	var max_hp: int = form.max_health if form != null else 1000
	var cur_hp: int = clampi(_fighter.health, 0, maxi(1, max_hp))
	var new_ratio: float = clampf(float(cur_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	if new_ratio < _trail_ratio:
		_trail_delay_left = DAMAGE_TRAIL_DELAY
	_real_ratio = new_ratio
	_last_health = cur_hp
	_layer_state = compute_health_layers(cur_hp, max_hp)
	queue_redraw()


func _refresh_portrait() -> void:
	if _fighter == null:
		return
	_last_form_index = _fighter.form_index
	var form: FormData = _fighter.current_form()
	var form_id: String = String(form.id) if form != null and form.id != &"" else "hayato_s1"
	var palette: int = _fighter.get_visual().palette_index if _fighter.get_visual() != null else 0
	var path: String = FighterVisual.resolve_palette_path("%s/%s.png" % [PORTRAIT_DIR, form_id], palette)
	_portrait_path = path
	_portrait_texture = _load_portrait(path)


static func _load_portrait(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		_portrait_cache[path] = tex
	return tex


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
	var font: Font = _ensure_font()
	var w: float = size.x

	# Positions en miroir J1 (gauche) / J2 (droite)
	var portrait_x: float = w - PORTRAIT_BOX_SIZE if mirrored else 0.0
	var bars_x: float = (portrait_x - 4.0 - HP_BAR_W) if mirrored else (PORTRAIT_BOX_SIZE + 4.0)
	var emblem_x: float = (bars_x - 4.0 - EMBLEM_SIZE) if mirrored else (bars_x + HP_BAR_W + 4.0)

	# 1. Portrait 48x48 dans cadre or 52x52
	var portrait_rect: Rect2 = Rect2(portrait_x, 2.0, PORTRAIT_BOX_SIZE, PORTRAIT_BOX_SIZE)
	draw_rect(portrait_rect, COLOR_OUTLINE_DARK)
	draw_rect(Rect2(portrait_rect.position + Vector2(1.0, 1.0), portrait_rect.size - Vector2(2.0, 2.0)), COLOR_GOLD_BORDER)
	var inner_rect: Rect2 = Rect2(portrait_rect.position + Vector2(2.0, 2.0), Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE))
	draw_rect(inner_rect, COLOR_PANEL_BG)

	if _portrait_texture != null:
		if mirrored:
			# Un Rect2 de taille négative n'est pas dessiné : on retourne via la transformation.
			draw_set_transform(Vector2(inner_rect.end.x, inner_rect.position.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(_portrait_texture, Rect2(Vector2.ZERO, inner_rect.size), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(_portrait_texture, inner_rect, false)

	# 2. Barre de vie 12 segments multi-couches + dégâts récents
	var hp_rect: Rect2 = Rect2(bars_x, 6.0, HP_BAR_W, HP_BAR_H)
	_draw_health_bar(hp_rect)

	# 3. Barre de chakra (4 graduations à 25%)
	var chakra_rect: Rect2 = Rect2(bars_x, 22.0, CHAKRA_BAR_W, CHAKRA_BAR_H)
	_draw_chakra_bar(chakra_rect)

	# 4. Indicateur xN (nombre de couches restantes)
	var layers_rem: int = int(_layer_state.get("layers_remaining", 4))
	var mult_text: String = "×%d" % layers_rem
	var mult_pos_x: float = (bars_x - 24.0) if mirrored else (bars_x + HP_BAR_W + 6.0)
	var mult_color: Color = LAYER_COLORS[clampi(layers_rem - 1, 0, LAYER_COLORS.size() - 1)] if layers_rem > 0 else Color(0.6, 0.6, 0.65, 1.0)
	_draw_pixel_text(font, Vector2(mult_pos_x, 15.0), mult_text, 10, mult_color)

	# 5. Emblème Sceau Doré au bout des barres
	var emblem_rect: Rect2 = Rect2(emblem_x, 6.0, EMBLEM_SIZE, EMBLEM_SIZE)
	_draw_seal_emblem(font, emblem_rect)

	# 6. Nom du ninja + nom de la forme courante (via tr())
	var fighter_name: String = "NINJA"
	var form_name: String = ""
	if _fighter != null:
		if _fighter.fighter_data != null and not _fighter.fighter_data.display_name_key.is_empty():
			fighter_name = tr(_fighter.fighter_data.display_name_key)
		var form: FormData = _fighter.current_form()
		if form != null and not form.display_name_key.is_empty():
			form_name = tr(form.display_name_key)

	var name_y: float = 42.0
	var form_y: float = 53.0
	if mirrored:
		var text_right: float = bars_x + HP_BAR_W
		var nw: float = font.get_string_size(fighter_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var fw: float = font.get_string_size(form_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		_draw_pixel_text(font, Vector2(text_right - nw, name_y), fighter_name, 10, Color(0.97, 0.98, 1.0, 1.0))
		_draw_pixel_text(font, Vector2(text_right - fw, form_y), form_name, 10, COLOR_GOLD_BRIGHT)
	else:
		_draw_pixel_text(font, Vector2(bars_x, name_y), fighter_name, 10, Color(0.97, 0.98, 1.0, 1.0))
		_draw_pixel_text(font, Vector2(bars_x, form_y), form_name, 10, COLOR_GOLD_BRIGHT)


func _draw_health_bar(bar_rect: Rect2) -> void:
	# Cadre extérieur sombre + liseré or
	draw_rect(Rect2(bar_rect.position - Vector2(2.0, 2.0), bar_rect.size + Vector2(4.0, 4.0)), COLOR_OUTLINE_DARK)
	draw_rect(Rect2(bar_rect.position - Vector2(1.0, 1.0), bar_rect.size + Vector2(2.0, 2.0)), COLOR_GOLD_DARK)
	draw_rect(bar_rect, COLOR_PANEL_BG)

	var layers_rem: int = int(_layer_state.get("layers_remaining", 0))
	var top_idx: int = int(_layer_state.get("top_layer_index", -1))
	var under_idx: int = int(_layer_state.get("under_layer_index", -1))
	var fill_ratio: float = float(_layer_state.get("fill_ratio", 0.0))

	# Couche inférieure visible sous la couche active
	if under_idx >= 0 and under_idx < LAYER_COLORS.size():
		draw_rect(bar_rect, LAYER_COLORS[under_idx].darkened(0.12))

	# Barre de dégâts récents (rouge clair) dans la couche active
	if _trail_ratio > _real_ratio:
		var layer_span: float = 1.0 / float(LAYER_COUNT)
		var base_ratio: float = float(maxi(0, top_idx)) * layer_span
		var trail_layer_fill: float = clampf((_trail_ratio - base_ratio) / layer_span, 0.0, 1.0)
		if trail_layer_fill > 0.0:
			var trail_w: float = round(bar_rect.size.x * trail_layer_fill)
			var trail_x: float = (bar_rect.position.x + bar_rect.size.x - trail_w) if mirrored else bar_rect.position.x
			draw_rect(Rect2(trail_x, bar_rect.position.y, trail_w, bar_rect.size.y), COLOR_DAMAGE_TRAIL)

	# Couche active de vie
	if layers_rem > 0 and top_idx >= 0 and top_idx < LAYER_COLORS.size():
		var col: Color = LAYER_COLORS[top_idx]
		var fill_w: float = maxf(1.0, round(bar_rect.size.x * fill_ratio)) if _fighter != null and _fighter.health > 0 else 0.0
		if fill_w > 0.0:
			var fx: float = (bar_rect.position.x + bar_rect.size.x - fill_w) if mirrored else bar_rect.position.x
			draw_rect(Rect2(fx, bar_rect.position.y, fill_w, bar_rect.size.y), col)
			draw_rect(Rect2(fx, bar_rect.position.y, fill_w, 2.0), col.lightened(0.28))
			draw_rect(Rect2(fx, bar_rect.position.y + bar_rect.size.y - 2.0, fill_w, 2.0), col.darkened(0.28))

	# 12 segments séparés par un trait sombre (11 traits verticaux à pas entier de 16 px)
	var seg_w: float = bar_rect.size.x / float(SEGMENTS_PER_LAYER)
	for s: int in range(1, SEGMENTS_PER_LAYER):
		var sx: float = bar_rect.position.x + float(s) * seg_w
		draw_line(
			Vector2(sx, bar_rect.position.y),
			Vector2(sx, bar_rect.position.y + bar_rect.size.y),
			COLOR_OUTLINE_DARK,
			1.0
		)


func _draw_chakra_bar(bar_rect: Rect2) -> void:
	draw_rect(Rect2(bar_rect.position - Vector2(2.0, 2.0), bar_rect.size + Vector2(4.0, 4.0)), COLOR_OUTLINE_DARK)
	draw_rect(Rect2(bar_rect.position - Vector2(1.0, 1.0), bar_rect.size + Vector2(2.0, 2.0)), Color(0.18, 0.24, 0.34, 1.0))
	draw_rect(bar_rect, COLOR_CHAKRA_BG)

	var ratio: float = 0.0
	if _fighter != null:
		var form: FormData = _fighter.current_form()
		var max_ch: int = form.max_chakra if form != null else 100
		ratio = clampf(float(_fighter.chakra) / float(maxi(1, max_ch)), 0.0, 1.0)

	var fill_w: float = round(bar_rect.size.x * ratio)
	if fill_w > 0.0:
		var fx: float = (bar_rect.position.x + bar_rect.size.x - fill_w) if mirrored else bar_rect.position.x
		var fill_col: Color = COLOR_GOLD_BRIGHT if _emblem_ready else COLOR_CHAKRA_FILL
		var hi_col: Color = Color(1.0, 0.96, 0.72, 1.0) if _emblem_ready else COLOR_CHAKRA_HI
		draw_rect(Rect2(fx, bar_rect.position.y, fill_w, bar_rect.size.y), fill_col)
		draw_rect(Rect2(fx, bar_rect.position.y, fill_w, 2.0), hi_col)

	# 4 graduations à 25 % (3 traits internes)
	var step_w: float = bar_rect.size.x * 0.25
	for q: int in range(1, 4):
		var qx: float = bar_rect.position.x + float(q) * step_w
		draw_line(
			Vector2(qx, bar_rect.position.y),
			Vector2(qx, bar_rect.position.y + bar_rect.size.y),
			COLOR_OUTLINE_DARK,
			1.0
		)


func _draw_seal_emblem(font: Font, rect: Rect2) -> void:
	var c: Vector2 = rect.get_center()
	var r_outer: float = rect.size.x * 0.5
	var r_mid: float = r_outer - 2.0
	var r_inner: float = r_outer - 4.0

	var pulse: float = 0.5 + 0.5 * sin(_emblem_pulse_phase) if _emblem_ready else 0.0
	var border_col: Color = COLOR_GOLD_BRIGHT.lerp(Color.WHITE, pulse * 0.45) if _emblem_ready else COLOR_GOLD_DARK
	var fill_col: Color = COLOR_GOLD_BORDER.lerp(COLOR_GOLD_BRIGHT, pulse * 0.65) if _emblem_ready else COLOR_EMBLEM_IDLE
	var core_col: Color = COLOR_GOLD_BRIGHT if _emblem_ready else COLOR_EMBLEM_IDLE_DARK

	# Halo pulsant quand prêt
	if _emblem_ready:
		var glow_pts: PackedVector2Array = _diamond_pts(c, r_outer + 2.0 + pulse * 1.5)
		draw_colored_polygon(glow_pts, Color(1.0, 0.86, 0.32, 0.25 + 0.25 * pulse))

	draw_colored_polygon(_diamond_pts(c, r_outer), COLOR_OUTLINE_DARK)
	draw_colored_polygon(_diamond_pts(c, r_mid), border_col)
	draw_colored_polygon(_diamond_pts(c, r_inner), fill_col)
	draw_colored_polygon(_diamond_pts(c, r_inner - 2.0), core_col)

	var numeral: String = get_stage_numeral()
	var tw: float = font.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var text_col: Color = COLOR_OUTLINE_DARK if _emblem_ready else Color(0.96, 0.90, 0.80, 1.0)
	if _emblem_ready:
		draw_string(font, Vector2(round(c.x - tw * 0.5), round(c.y + 4.0)), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_col)
	else:
		_draw_pixel_text(font, Vector2(round(c.x - tw * 0.5), round(c.y + 4.0)), numeral, 10, text_col)


func _diamond_pts(center: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(center.x, center.y - radius),
		Vector2(center.x + radius, center.y),
		Vector2(center.x, center.y + radius),
		Vector2(center.x - radius, center.y),
	])


func _draw_pixel_text(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	if text.is_empty():
		return
	var p: Vector2 = Vector2(round(pos.x), round(pos.y))
	draw_string(font, p + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_OUTLINE_DARK)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
