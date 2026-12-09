class_name KawarimiLog
extends Node2D
## Rondin de bois provisoire et nuage de fumée laissés à l'endroit de départ du Kawarimi.

const LIFETIME_TICKS: int = 30

var ticks_left: int = LIFETIME_TICKS


func _physics_process(_delta: float) -> void:
	ticks_left -= 1
	queue_redraw()
	if ticks_left <= 0:
		queue_free()


func _draw() -> void:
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
