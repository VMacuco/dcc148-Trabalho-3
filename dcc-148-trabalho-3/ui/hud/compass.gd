extends Control
## Fita de direções. Norte = -Z do mundo.

const INK := Color("#3a2817")
const RED := Color("#7a1a14")
const VISIBLE_DEGREES := 180.0
const CARDINALS := {0: "N", 90: "L", 180: "S", 270: "O"}   # Norte, Leste, Sul, Oeste
const INTERCARDINALS := {45: "NE", 135: "SE", 225: "SO", 315: "NO"}

func _process(_delta: float) -> void:
	queue_redraw()


func _bearing() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var f := -cam.global_basis.z          # direção para onde a câmera olha
	return rad_to_deg(atan2(f.x, -f.z))   # 0 = Norte (-Z), 90 = Leste (+X)


func _draw() -> void:
	var bearing := _bearing()
	var font := get_theme_default_font()
	var ppd := size.x / VISIBLE_DEGREES   # pixels por grau
	var mid := size.x * 0.5

	for a in range(0, 360, 15):
		var delta := wrapf(a - bearing, -180.0, 180.0)
		if absf(delta) > VISIBLE_DEGREES * 0.5:
			continue
		var x := mid + delta * ppd
		var fade := clampf(1.0 - absf(delta) / (VISIBLE_DEGREES * 0.5), 0.0, 1.0)
		var color := INK
		color.a = fade

		if CARDINALS.has(a) or INTERCARDINALS.has(a):
			var text: String = CARDINALS.get(a, INTERCARDINALS.get(a, ""))
			var big := CARDINALS.has(a)
			var fs := 24 if big else 15
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var c := RED if a == 0 else color
			c.a = fade
			draw_string(font, Vector2(x - w * 0.5, size.y * 0.62), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		else:
			draw_line(Vector2(x, size.y - 14.0), Vector2(x, size.y - 6.0), color, 2.0)

	# marcador central (para onde o jogador olha)
	draw_colored_polygon(PackedVector2Array([
		Vector2(mid - 6.0, 0.0), Vector2(mid + 6.0, 0.0), Vector2(mid, 8.0)]), RED)
