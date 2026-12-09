class_name EffectBurst
extends Node2D
## Effet visuel ponctuel (étincelle d'impact, onde de choc) avec repli vectoriel si l'atlas manque.

var _sprite: AnimatedSprite2D
var _ticks_left: int = 12
var _total_ticks: int = 12
var _has_sprite: bool = false
var _tint: Color = Color.WHITE
var _fallback_radius: float = 14.0


func setup(
	fx_path: String,
	lifetime_ticks: int = 12,
	tint: Color = Color.WHITE,
	fallback_radius: float = 14.0,
	burst_scale: float = 1.0
) -> void:
	_ticks_left = maxi(1, lifetime_ticks)
	_total_ticks = _ticks_left
	_tint = tint
	_fallback_radius = fallback_radius
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 20

	var atlas: Dictionary = SpriteAtlasLoader.load_atlas(fx_path)
	if bool(atlas.get("valid", false)):
		var frames: SpriteFrames = atlas["frames"] as SpriteFrames
		if frames != null and frames.has_animation(&"play"):
			var frame_size: Vector2i = atlas["frame_size"] as Vector2i
			var anchor: Vector2i = atlas["anchor"] as Vector2i
			_sprite = AnimatedSprite2D.new()
			_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_sprite.sprite_frames = frames
			_sprite.modulate = tint
			_sprite.scale = Vector2(burst_scale, burst_scale)
			_sprite.offset = Vector2(
				float(frame_size.x) * 0.5 - float(anchor.x),
				float(frame_size.y) * 0.5 - float(anchor.y)
			)
			add_child(_sprite)
			_sprite.play(&"play")
			_has_sprite = true


func _physics_process(_delta: float) -> void:
	_ticks_left -= 1
	if not _has_sprite:
		queue_redraw()
	if _ticks_left <= 0:
		queue_free()


func _draw() -> void:
	if _has_sprite:
		return
	var progress: float = 1.0 - float(_ticks_left) / float(maxi(1, _total_ticks))
	var alpha: float = clampf(1.0 - progress, 0.0, 1.0)
	var radius: float = _fallback_radius * (0.45 + 0.75 * progress)
	var col: Color = Color(_tint.r, _tint.g, _tint.b, alpha)
	draw_circle(Vector2.ZERO, radius * 0.45, Color(1.0, 1.0, 1.0, alpha))
	for i: int in range(8):
		var ang: float = (float(i) / 8.0) * TAU
		var p0: Vector2 = Vector2(cos(ang), sin(ang)) * (radius * 0.35)
		var p1: Vector2 = Vector2(cos(ang), sin(ang)) * radius
		draw_line(p0, p1, col, 2.0)
