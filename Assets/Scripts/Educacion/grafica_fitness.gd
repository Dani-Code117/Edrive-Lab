class_name GraficaFitness
extends Control

## Gráfica en vivo de evolución del fitness por generación:
## Mejor (cian/esmeralda), Promedio (ámbar) y Peor (coral/rojo).

const COLOR_FONDO := Color(0.043, 0.059, 0.090, 0.96)
const COLOR_BORDE := Color(0.165, 0.212, 0.282, 1.0)
const COLOR_GRID := Color(0.14, 0.19, 0.27, 0.70)
const COLOR_TEXTO := Color(0.86, 0.91, 0.96, 1.0)
const COLOR_TEXTO_TENUE := Color(0.56, 0.64, 0.74, 1.0)

const COLOR_MEJOR := Color(0.12, 0.92, 0.76, 1.0)
const COLOR_PROMEDIO := Color(0.98, 0.76, 0.24, 1.0)
const COLOR_PEOR := Color(0.96, 0.36, 0.38, 1.0)

var _mejores: PackedFloat32Array = PackedFloat32Array()
var _promedios: PackedFloat32Array = PackedFloat32Array()
var _peores: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	clip_contents = true
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(360, 200)
	queue_redraw()


func establecer_historial(
	mejores: PackedFloat32Array,
	promedios: PackedFloat32Array,
	peores: PackedFloat32Array
) -> void:
	_mejores = mejores.duplicate()
	_promedios = promedios.duplicate()
	_peores = peores.duplicate()
	queue_redraw()


func agregar_generacion(mejor: float, promedio: float, peor: float) -> void:
	_mejores.append(mejor if is_finite(mejor) else 0.0)
	_promedios.append(promedio if is_finite(promedio) else 0.0)
	_peores.append(peor if is_finite(peor) else 0.0)
	queue_redraw()


func limpiar() -> void:
	_mejores = PackedFloat32Array()
	_promedios = PackedFloat32Array()
	_peores = PackedFloat32Array()
	queue_redraw()


func obtener_cantidad_generaciones() -> int:
	return _mejores.size()


func obtener_historial() -> Dictionary:
	return {
		"mejores": _mejores.duplicate(),
		"promedios": _promedios.duplicate(),
		"peores": _peores.duplicate(),
	}


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, COLOR_FONDO, true)
	draw_rect(rect, COLOR_BORDE, false, 1.5)

	var fuente := get_theme_default_font()
	if fuente == null:
		fuente = ThemeDB.fallback_font
	var n := _mejores.size()

	# Encabezado y leyenda
	var pad_izq := 54.0
	var pad_der := 16.0
	var pad_sup := 34.0
	var pad_inf := 28.0
	var area := Rect2(
		Vector2(pad_izq, pad_sup),
		Vector2(maxf(40.0, size.x - pad_izq - pad_der), maxf(40.0, size.y - pad_sup - pad_inf))
	)

	draw_string(
		fuente,
		Vector2(12.0, 20.0),
		"EVOLUCIÓN DE FITNESS (%d gen)" % n,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		COLOR_TEXTO
	)

	_dibujar_leyenda(fuente, size.x - pad_der)

	if n == 0:
		draw_rect(area, COLOR_GRID, false, 1.0)
		draw_string(
			fuente,
			Vector2(area.position.x + 12.0, area.position.y + area.size.y * 0.5 + 4.0),
			"Inicia el entrenamiento para visualizar las curvas de fitness",
			HORIZONTAL_ALIGNMENT_LEFT,
			int(area.size.x - 24.0),
			12,
			COLOR_TEXTO_TENUE
		)
		return

	var min_val := INF
	var max_val := -INF
	for arr in [_mejores, _promedios, _peores]:
		for v: float in arr:
			if is_finite(v):
				min_val = minf(min_val, v)
				max_val = maxf(max_val, v)
	if not is_finite(min_val) or not is_finite(max_val):
		min_val = 0.0
		max_val = 100.0
	min_val = minf(0.0, min_val)
	if max_val - min_val < 10.0:
		max_val = min_val + 10.0
	else:
		max_val *= 1.08

	# Rejilla horizontal (4 divisiones)
	var pasos_y := 4
	for i in range(pasos_y + 1):
		var frac := float(i) / float(pasos_y)
		var y := area.position.y + area.size.y * (1.0 - frac)
		draw_line(Vector2(area.position.x, y), Vector2(area.position.x + area.size.x, y), COLOR_GRID, 1.0)
		var val_etq := lerpf(min_val, max_val, frac)
		var texto_y := "%.0f" % val_etq
		draw_string(
			fuente,
			Vector2(roundf(6.0), roundf(y + 4.0)),
			texto_y,
			HORIZONTAL_ALIGNMENT_RIGHT,
			int(pad_izq - 12.0),
			11,
			COLOR_TEXTO_TENUE
		)

	# Rejilla vertical (generaciones)
	var pasos_x := mini(5, maxi(1, n - 1))
	for j in range(pasos_x + 1):
		var fx := float(j) / float(pasos_x) if n > 1 else 0.0
		var x := area.position.x + area.size.x * fx
		draw_line(Vector2(x, area.position.y), Vector2(x, area.position.y + area.size.y), COLOR_GRID, 1.0)
		var gen_num := 1 if n == 1 else int(roundf(lerpf(1.0, float(n), fx)))
		draw_string(
			fuente,
			Vector2(roundf(x - 14.0), roundf(area.position.y + area.size.y + 16.0)),
			"G%d" % gen_num,
			HORIZONTAL_ALIGNMENT_CENTER,
			32,
			11,
			COLOR_TEXTO_TENUE
		)

	# Curvas (Peor -> Promedio -> Mejor para claridad visual)
	_dibujar_serie(area, _peores, min_val, max_val, COLOR_PEOR, 1.8)
	_dibujar_serie(area, _promedios, min_val, max_val, COLOR_PROMEDIO, 2.2)
	_dibujar_serie(area, _mejores, min_val, max_val, COLOR_MEJOR, 2.8)


func _dibujar_leyenda(fuente: Font, x_derecha: float) -> void:
	var items := [
		{"etq": "Mejor", "col": COLOR_MEJOR, "arr": _mejores},
		{"etq": "Prom", "col": COLOR_PROMEDIO, "arr": _promedios},
		{"etq": "Peor", "col": COLOR_PEOR, "arr": _peores},
	]
	var cursor := x_derecha
	for idx in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[idx]
		var arr: PackedFloat32Array = it["arr"]
		var etq: String = it["etq"]
		if not arr.is_empty():
			etq = "%s: %.0f" % [etq, arr[arr.size() - 1]]
		var ancho := fuente.get_string_size(etq, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		cursor -= ancho
		draw_string(fuente, Vector2(roundf(cursor), 20.0), etq, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COLOR_TEXTO)
		cursor -= 14.0
		draw_rect(Rect2(Vector2(cursor, 11.0), Vector2(9.0, 9.0)), it["col"], true)
		cursor -= 12.0


func _dibujar_serie(
	area: Rect2,
	serie: PackedFloat32Array,
	min_val: float,
	max_val: float,
	color: Color,
	grosor: float
) -> void:
	var n := serie.size()
	if n == 0:
		return
	var rango := maxf(1e-5, max_val - min_val)
	var puntos := PackedVector2Array()
	for i in range(n):
		var fx := 0.5 if n == 1 else float(i) / float(n - 1)
		var v := serie[i] if is_finite(serie[i]) else min_val
		var fy := clampf((v - min_val) / rango, 0.0, 1.0)
		var px := area.position.x + area.size.x * fx
		var py := area.position.y + area.size.y * (1.0 - fy)
		puntos.append(Vector2(px, py))

	if puntos.size() >= 2:
		draw_polyline(puntos, color, grosor, true)

	var ultimo := puntos[puntos.size() - 1]
	draw_circle(ultimo, grosor + 1.5, color)
