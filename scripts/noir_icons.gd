class_name NoirIcon
extends Control

## Minimal vector-drawn neo-noir HUD icons (no emojis, no chunky clipart).
@export var icon_type: String = "pause"  # "pause", "files", "torch", "compass", "joy"
@export var color: Color = Color(0.93, 0.90, 0.84, 0.90)
@export var active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_active(v: bool) -> void:
	active = v
	queue_redraw()


func _draw() -> void:
	var c := Color(0.82, 0.67, 0.39, 1.0) if active else color
	var s := size
	var cx := s.x * 0.5
	var cy := s.y * 0.5

	match icon_type:
		"pause":
			draw_rect(Rect2(cx - 5.5, cy - 7.5, 3.2, 15.0), c)
			draw_rect(Rect2(cx + 2.3, cy - 7.5, 3.2, 15.0), c)
		"files":
			var pts := PackedVector2Array([
				Vector2(cx - 9, cy - 5),
				Vector2(cx - 2, cy - 5),
				Vector2(cx, cy - 2.5),
				Vector2(cx + 9, cy - 2.5),
				Vector2(cx + 9, cy + 7.5),
				Vector2(cx - 9, cy + 7.5),
				Vector2(cx - 9, cy - 5),
			])
			draw_polyline(pts, c, 1.6, true)
			draw_line(Vector2(cx - 9, cy - 1), Vector2(cx + 9, cy - 1), Color(c.r, c.g, c.b, 0.55), 1.0)
		"torch":
			# Minimal flashlight silhouette + tiny beam rays when active
			draw_line(Vector2(cx - 7, cy + 4), Vector2(cx + 1, cy - 4), c, 3.2, true)
			draw_line(Vector2(cx - 1, cy - 4.5), Vector2(cx + 4.5, cy - 1.5), c, 2.2, true)
			if active:
				draw_line(Vector2(cx + 4, cy - 5), Vector2(cx + 9, cy - 9), c, 1.3, true)
				draw_line(Vector2(cx + 6, cy - 2), Vector2(cx + 10.5, cy - 3), c, 1.3, true)
				draw_line(Vector2(cx + 2, cy - 7), Vector2(cx + 3.5, cy - 11), c, 1.3, true)
		"diamond":
			var r: float = minf(cx, cy) * 0.68
			var d := PackedVector2Array([
				Vector2(cx, cy - r),
				Vector2(cx + r, cy),
				Vector2(cx, cy + r),
				Vector2(cx - r, cy),
				Vector2(cx, cy - r),
			])
			draw_polyline(d, c, 1.5, true)
			draw_circle(Vector2(cx, cy), 1.8, c)
		"swipe":
			draw_arc(Vector2(cx, cy), 14.0, -2.5, 2.5, 20, Color(c.r, c.g, c.b, 0.35), 1.2)
			draw_line(Vector2(cx - 16, cy), Vector2(cx + 16, cy), c, 1.6, true)
			draw_polyline(PackedVector2Array([Vector2(cx - 11, cy - 5), Vector2(cx - 17, cy), Vector2(cx - 11, cy + 5)]), c, 1.5, true)
			draw_polyline(PackedVector2Array([Vector2(cx + 11, cy - 5), Vector2(cx + 17, cy), Vector2(cx + 11, cy + 5)]), c, 1.5, true)
		"pad":
			draw_arc(Vector2(cx, cy), 18.0, 0.0, TAU, 32, Color(c.r, c.g, c.b, 0.6), 1.4)
			draw_circle(Vector2(cx, cy), 5.0, c)
			for p in [Vector2(0, -12), Vector2(0, 12), Vector2(-12, 0), Vector2(12, 0)]:
				draw_circle(Vector2(cx, cy) + p, 1.4, Color(c.r, c.g, c.b, 0.55))
