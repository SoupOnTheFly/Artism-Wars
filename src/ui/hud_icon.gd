## Small hand-drawn HUD icons, so the top of the screen needs no art files:
## "coin" (gold coin), "food" (a big ham bone, for the troop count) and
## "gear" (the options button), "chat" (a speech bubble), "globe" (the
## language) and "sound" (a speaker, crossed out while all sound is off).
extends Control

const UserSettings := preload("res://src/ui/user_settings.gd")

var kind := "coin"


func _init(k: String = "coin", px: float = 26.0) -> void:
	kind = k
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if k == "sound":
		add_to_group("sound_icons")


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size / 2.0
	match kind:
		"coin":
			draw_circle(c, s * 0.48, Color(0.35, 0.22, 0.02))
			draw_circle(c, s * 0.42, Color(0.98, 0.78, 0.2))
			draw_circle(c + Vector2(-s * 0.05, -s * 0.05), s * 0.30, Color(1, 0.88, 0.4))
			draw_arc(c, s * 0.30, 0, TAU, 24, Color(0.75, 0.52, 0.08), maxf(s * 0.06, 1.0))
			draw_circle(c + Vector2(-s * 0.13, -s * 0.15), s * 0.07, Color(1, 1, 0.85, 0.9))
		"food":
			# A big ham on the bone: meat to the upper right, bone with two
			# knobs out the lower left.
			var dir := Vector2(1, -1).normalized()
			var side := Vector2(dir.y, -dir.x)
			var meat := c + dir * s * 0.12
			var knob := c - dir * s * 0.36
			var bone_col := Color(0.97, 0.94, 0.86)
			var ink := Color(0.2, 0.12, 0.08)
			draw_line(knob, meat, ink, s * 0.2)
			for o in [side * s * 0.08, -side * s * 0.08]:
				draw_circle(knob + o - dir * s * 0.02, s * 0.1, ink)
			draw_line(knob, meat, bone_col, s * 0.12)
			for o in [side * s * 0.08, -side * s * 0.08]:
				draw_circle(knob + o - dir * s * 0.02, s * 0.075, bone_col)
			var outline := PackedVector2Array()
			var fill := PackedVector2Array()
			var hi := PackedVector2Array()
			for i in 20:
				var t := TAU * i / 20.0
				var e := dir * cos(t) + side * sin(t)
				var stretch := dir * cos(t) * 0.1
				outline.append(meat + (e * 0.33 + stretch) * s)
				fill.append(meat + (e * 0.28 + stretch * 0.9) * s)
				hi.append(meat + dir * s * 0.05 + side * s * 0.05 + (dir * cos(t) * 0.16 + side * sin(t) * 0.1) * s)
			draw_colored_polygon(outline, Color(0.25, 0.08, 0.05))
			draw_colored_polygon(fill, Color(0.76, 0.3, 0.2))
			draw_colored_polygon(hi, Color(0.92, 0.5, 0.36))
			draw_line(meat - dir * s * 0.3 + side * s * 0.2, meat - dir * s * 0.3 - side * s * 0.2, Color(0.98, 0.88, 0.8), s * 0.07)
		"gear":
			var col := Color(1, 0.93, 0.75)
			for pair in [[Color(0.2, 0.12, 0.08), s * 0.06], [col, 0.0]]:
				var grow: float = pair[1]
				for i in 8:
					var d := Vector2.from_angle(TAU * i / 8.0)
					draw_line(c + d * s * 0.2, c + d * (s * 0.4 + grow), pair[0], s * 0.15 + grow * 2.0)
				draw_circle(c, s * 0.29 + grow, pair[0])
			draw_circle(c, s * 0.13, Color(0.2, 0.12, 0.08))
		"globe":
			var line := maxf(s * 0.06, 1.5)
			draw_circle(c, s * 0.46, Color(0.2, 0.12, 0.08))
			draw_circle(c, s * 0.42, Color(0.3, 0.62, 0.9))
			var ring := PackedVector2Array()
			for i in 25:
				ring.append(c + Vector2(cos(TAU * i / 24.0) * 0.19, sin(TAU * i / 24.0) * 0.4) * s)
			draw_polyline(ring, Color(1, 0.93, 0.75), line, true)
			draw_arc(c, s * 0.4, 0, TAU, 32, Color(1, 0.93, 0.75), line, true)
			draw_line(c - Vector2(s * 0.4, 0), c + Vector2(s * 0.4, 0), Color(1, 0.93, 0.75), line)
			for y in [-0.2, 0.2]:
				draw_line(c + Vector2(-s * 0.34, s * y), c + Vector2(s * 0.34, s * y), Color(1, 0.93, 0.75), line)
		"sound":
			var silent := UserSettings.is_silent()
			for pair in [[Color(0.2, 0.12, 0.08), s * 0.06], [Color(1, 0.93, 0.75), 0.0]]:
				var g: float = pair[1]
				draw_rect(Rect2(c - Vector2(s * 0.4 + g, s * 0.13 + g), Vector2(s * 0.2 + g * 2, s * 0.26 + g * 2)), pair[0])
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3 - g, -s * 0.1 - g), c + Vector2(g, -s * 0.36 - g * 1.5), c + Vector2(g, s * 0.36 + g * 1.5), c + Vector2(-s * 0.3 - g, s * 0.1 + g)]), pair[0])
				if silent:
					for way in [1.0, -1.0]:
						draw_line(c + Vector2(s * 0.12 - g * 0.5, -(s * 0.14 + g * 0.5) * way), c + Vector2(s * 0.4 + g * 0.5, (s * 0.14 + g * 0.5) * way), pair[0], s * 0.08 + g * 2.0)
				else:
					for r in [0.16, 0.32]:
						draw_arc(c + Vector2(s * 0.04, 0), s * r, -0.8, 0.8, 12, pair[0], s * 0.08 + g * 2.0)
		"chat":
			for pair in [[Color(0.2, 0.12, 0.08), s * 0.06], [Color(1, 0.93, 0.75), 0.0]]:
				var g: float = pair[1]
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.26 - g, s * 0.1), c + Vector2(s * 0.02 + g, s * 0.1), c + Vector2(-s * 0.24 - g, s * 0.38 + g)]), pair[0])
				draw_rect(Rect2(c - Vector2(s * 0.38 + g, s * 0.3 + g), Vector2(s * 0.76 + g * 2, s * 0.48 + g * 2)), pair[0])
			for k in 3:
				draw_circle(c + Vector2((k - 1) * s * 0.2, -s * 0.06), s * 0.055, Color(0.2, 0.12, 0.08))
