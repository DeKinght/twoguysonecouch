class_name ComputerGlyph
extends Control
## Proste ikony rysowane liniami (darkweb, kafelki aplikacji) - bez plików graficznych.
## Rodzaje: onion, lockpick, crowbar, cutter, drill, mask, gloves, bag, lamp, jammer, skull, lock, star, podium.
## Użycie jako węzeł: ComputerGlyph.make("crowbar", kolor, 64), albo rysowanie w cudzym
## _draw(): ComputerGlyph.draw_glyph(self, "skull", rect, kolor).

var kind: String = ""
var color: Color = Color.WHITE


static func make(glyph_kind: String, glyph_color: Color, side: float) -> ComputerGlyph:
	var g := ComputerGlyph.new()
	g.kind = glyph_kind
	g.color = glyph_color
	g.custom_minimum_size = Vector2(side, side)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	draw_glyph(self, kind, Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side)), color)


static func draw_glyph(ci: CanvasItem, glyph: String, r: Rect2, c: Color) -> void:
	var s: float = r.size.x
	var o: Vector2 = r.position
	var w: float = maxf(1.5, s * 0.07)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var bg := Color(0.04, 0.05, 0.05)
	match glyph:
		"podium":
			# Podium rankingu: 2 - 1 - 3, nad środkiem gwiazdka.
			for col: Array in [[0.1, 0.5], [0.37, 0.36], [0.64, 0.6]]:
				var top: float = col[1]
				ci.draw_rect(Rect2(P.call(col[0], top), Vector2(s * 0.26, s * (0.88 - top))), c)
			var pts := PackedVector2Array()
			for k in 10:
				var rad: float = s * (0.13 if k % 2 == 0 else 0.055)
				var a: float = -PI / 2.0 + k * PI / 5.0
				pts.append(P.call(0.5, 0.19) + Vector2(cos(a), sin(a)) * rad)
			ci.draw_colored_polygon(pts, c)
		"star":
			# Gwiazdka opinii (aplikacja "Opinie").
			var pts := PackedVector2Array()
			for k in 10:
				var rad: float = s * (0.42 if k % 2 == 0 else 0.18)
				var a: float = -PI / 2.0 + k * PI / 5.0
				pts.append(P.call(0.5, 0.54) + Vector2(cos(a), sin(a)) * rad)
			ci.draw_colored_polygon(pts, c)
			pts.append(pts[0])
			ci.draw_polyline(pts, c.darkened(0.25), w * 0.6, true)
		"onion":
			# Cebula: zaostrzona góra, kilka warstw.
			var pts := PackedVector2Array()
			for i in 32:
				var t: float = TAU * i / 32.0
				var x: float = sin(t) * 0.36
				var y: float = -cos(t) * 0.3
				if y < 0.0:
					x *= 1.0 + y * 1.7
					y *= 1.6
				pts.append(P.call(0.5 + x, 0.6 + y))
			ci.draw_colored_polygon(pts, Color(c, 0.18))
			pts.append(pts[0])
			ci.draw_polyline(pts, c, w, true)
			for k in [0.55, 0.22]:
				var layer := PackedVector2Array()
				for p in pts:
					layer.append(P.call(0.5, 0.6).lerp(p, k))
				ci.draw_polyline(layer, Color(c, 0.75), w * 0.7, true)
			ci.draw_line(P.call(0.5, 0.12), P.call(0.58, 0.02), c, w * 0.8, true)
		"lockpick":
			for k in 2:
				var a: Vector2 = P.call(0.18, 0.78 - 0.12 * k)
				var b: Vector2 = P.call(0.82, 0.28 - 0.12 * k)
				ci.draw_arc(a, s * 0.1, 0, TAU, 20, c, w * 0.8, true)
				ci.draw_line(a + (b - a).normalized() * s * 0.1, b, c, w * 0.7, true)
				var tip: Vector2 = b + Vector2(0, s * 0.09) if k == 0 else b + Vector2(s * 0.06, s * 0.03)
				ci.draw_line(b, tip, c, w * 0.7, true)
		"crowbar":
			var pts := PackedVector2Array([P.call(0.84, 0.86), P.call(0.32, 0.34), P.call(0.24, 0.2),
					P.call(0.28, 0.1), P.call(0.38, 0.1), P.call(0.42, 0.17)])
			ci.draw_polyline(pts, c, w * 1.4, true)
			ci.draw_line(P.call(0.84, 0.86), P.call(0.92, 0.8), c, w * 1.2, true)
		"cutter":
			ci.draw_line(P.call(0.12, 0.9), P.call(0.46, 0.46), c, w * 1.3, true)
			ci.draw_line(P.call(0.88, 0.9), P.call(0.54, 0.46), c, w * 1.3, true)
			ci.draw_line(P.call(0.46, 0.46), P.call(0.56, 0.12), c, w, true)
			ci.draw_line(P.call(0.54, 0.46), P.call(0.44, 0.12), c, w, true)
			ci.draw_circle(P.call(0.5, 0.44), s * 0.05, c)
		"drill":
			ci.draw_rect(Rect2(P.call(0.14, 0.26), Vector2(s * 0.5, s * 0.22)), c)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.34, 0.48), P.call(0.52, 0.48),
					P.call(0.46, 0.86), P.call(0.3, 0.86)]), c)
			ci.draw_rect(Rect2(P.call(0.64, 0.31), Vector2(s * 0.08, s * 0.12)), c)
			ci.draw_line(P.call(0.72, 0.37), P.call(0.94, 0.37), c, w * 0.8, true)
		"mask":
			ci.draw_colored_polygon(_ellipse(P.call(0.5, 0.5), s * 0.34, s * 0.42), c)
			ci.draw_colored_polygon(_round_rect(Rect2(P.call(0.26, 0.36), Vector2(s * 0.48, s * 0.14))), bg)
			ci.draw_circle(P.call(0.5, 0.7), s * 0.06, bg)
		"gloves":
			ci.draw_colored_polygon(_round_rect(Rect2(P.call(0.3, 0.42), Vector2(s * 0.4, s * 0.42))), c)
			for i in 4:
				var fx: float = 0.34 + i * 0.105
				ci.draw_line(P.call(fx, 0.44), P.call(fx, 0.16 + absf(i - 1.5) * 0.06), c, s * 0.085, true)
			ci.draw_line(P.call(0.32, 0.6), P.call(0.16, 0.44), c, s * 0.085, true)
			ci.draw_rect(Rect2(P.call(0.3, 0.8), Vector2(s * 0.4, s * 0.06)), bg)
		"bag":
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.2, 0.36), P.call(0.8, 0.36),
					P.call(0.88, 0.88), P.call(0.12, 0.88)]), c)
			ci.draw_arc(P.call(0.5, 0.36), s * 0.18, PI, TAU, 16, c, w, true)
			ci.draw_line(P.call(0.18, 0.56), P.call(0.82, 0.56), bg, w * 0.6, true)
		"lamp":
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.56, 0.5), P.call(0.98, 0.26),
					P.call(0.98, 0.8)]), Color(c, 0.3))
			ci.draw_arc(P.call(0.36, 0.52), s * 0.26, PI * 0.5, PI * 1.5, 20, c, w, true)
			ci.draw_circle(P.call(0.52, 0.52), s * 0.12, c)
			ci.draw_circle(P.call(0.52, 0.52), s * 0.05, bg)
		"jammer":
			ci.draw_colored_polygon(_round_rect(Rect2(P.call(0.18, 0.46), Vector2(s * 0.5, s * 0.4))), c)
			ci.draw_line(P.call(0.3, 0.46), P.call(0.3, 0.16), c, w * 0.8, true)
			ci.draw_line(P.call(0.5, 0.46), P.call(0.5, 0.24), c, w * 0.8, true)
			for k in 2:
				ci.draw_arc(P.call(0.66, 0.4), s * (0.14 + 0.12 * k), -PI * 0.45, PI * 0.05, 10, Color(c, 0.8 - 0.3 * k), w * 0.7, true)
			ci.draw_line(P.call(0.26, 0.64), P.call(0.6, 0.64), bg, w * 0.5, true)
		"skull":
			ci.draw_circle(P.call(0.5, 0.42), s * 0.32, c)
			ci.draw_rect(Rect2(P.call(0.32, 0.58), Vector2(s * 0.36, s * 0.26)), c)
			ci.draw_circle(P.call(0.38, 0.45), s * 0.08, bg)
			ci.draw_circle(P.call(0.62, 0.45), s * 0.08, bg)
			for i in 3:
				ci.draw_line(P.call(0.4 + i * 0.1, 0.72), P.call(0.4 + i * 0.1, 0.84), bg, w * 0.5)
		"lock":
			ci.draw_arc(P.call(0.5, 0.42), s * 0.18, PI, TAU, 14, c, w * 1.1, true)
			ci.draw_line(P.call(0.32, 0.42), P.call(0.32, 0.5), c, w * 1.1)
			ci.draw_line(P.call(0.68, 0.42), P.call(0.68, 0.5), c, w * 1.1)
			ci.draw_colored_polygon(_round_rect(Rect2(P.call(0.22, 0.48), Vector2(s * 0.56, s * 0.4))), c)
			ci.draw_circle(P.call(0.5, 0.64), s * 0.06, bg)
		_:
			ci.draw_circle(r.get_center(), s * 0.3, c)


static func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		var t: float = TAU * i / 24.0
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry))
	return pts


static func _round_rect(r: Rect2) -> PackedVector2Array:
	var rad: float = minf(r.size.x, r.size.y) * 0.25
	var pts := PackedVector2Array()
	var corners: Array[Vector2] = [r.position + Vector2(r.size.x - rad, rad), r.end - Vector2(rad, rad),
			Vector2(r.position.x + rad, r.end.y - rad), r.position + Vector2(rad, rad)]
	for k in 4:
		for i in 5:
			var a: float = -PI * 0.5 + (k + i / 4.0) * PI * 0.5
			pts.append(corners[k] + Vector2(cos(a), sin(a)) * rad)
	return pts
