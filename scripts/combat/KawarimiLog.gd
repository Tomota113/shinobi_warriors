class_name KawarimiLog
extends Node2D
## Rondin de bois et nuage de fumée laissés à l'endroit de départ du Kawarimi.

const LIFETIME_TICKS: int = 30
const FX_KAWARIMI_LOG_PATH: String = "res://assets/sprites/fx/kawarimi_log.png"

var ticks_left: int = LIFETIME_TICKS
var _sprite: AnimatedSprite2D
var _has_sprite: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var atlas: Dictionary = SpriteAtlasLoader.load_atlas(FX_KAWARIMI_LOG_PATH)
	if not bool(atlas.get("valid", false)):
		return
	var frames: SpriteFrames = atlas["frames"] as SpriteFrames
	if frames == null or not frames.has_animation(&"play"):
		return
	var frame_size: Vector2i = atlas["frame_size"] as Vector2i
	var anchor: Vector2i = atlas["anchor"] as Vector2i
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = frames
	_sprite.offset = Vector2(
		float(frame_size.x) * 0.5 - float(anchor.x),
		float(frame_size.y) * 0.5 - float(anchor.y)
	)
	add_child(_sprite)
	_sprite.play(&"play")
	_has_sprite = true


func _physics_process(_delta: float) -> void:
	ticks_left -= 1
	if _has_sprite and _sprite != null:
		_sprite.modulate.a = clampf(float(ticks_left) / 10.0, 0.0, 1.0)
	else:
		queue_redraw()
	if ticks_left <= 0:
		queue_free()


func _draw() -> void:
	if _has_sprite:
		return
	var alpha: float = clampf(float(ticks_left) / 10.0, 0.0, 1.0)
	var elapsed: float = float(LIFETIME_TICKS - ticks_left)
	var puff_expand: float = minf(elapsed * 0.6, 8.0)

	var puff_color: Color = Color(0.75, 0.78, 0.82, 0.55 * alpha)
	draw_circle(Vector2(-10.0 - puff_expand * 0.5, -18.0), 8.0 + puff_expand * 0.3, puff_color)
	draw_circle(Vector2(10.0 + puff_expand * 0.5, -16.0), 8.0 + puff_expand * 0.3, puff_color)
	draw_circle(Vector2(0.0, -28.0 - puff_expand * 0.4), 9.0 + puff_expand * 0.35, puff_color)

	var log_rect: Rect2 = Rect2(-9.0, -24.0, 18.0, 24.0)
	draw_rect(log_rect, Color(0.48, 0.30, 0.14, alpha))
	draw_rect(log_rect, Color(0.22, 0.12, 0.05, alpha), false, 1.5)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(-14.0, -34.0 - puff_expand * 0.3),
			"POOF",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Color(0.92, 0.94, 0.96, alpha)
		)
