class_name HistogramaGenes
extends Control

## Histograma comparativo de los 170 genes (144 pesos ocultos + 8 sesgos ocultos +
## 16 pesos salida + 2 sesgos salida) entre uno o dos cerebros en [-10.0, 10.0].

const NUM_GENES: int = 170
const NUM_BINS: int = 20
const MIN_VAL: float = -10.0
const MAX_VAL: float = 10.0

const COLOR_FONDO := Color(0.043, 0.059, 0.090, 0.96)
const COLOR_BORDE := Color(0.165, 0.212, 0.282, 1.0)
const COLOR_GRID := Color(0.14, 0.19, 0.27, 0.70)
const COLOR_TEXTO := Color(0.86, 0.91, 0.96, 1.0)
const COLOR_TEXTO_TENUE := Color(0.56, 0.64, 0.74, 1.0)
const COLOR_A := Color(0.0, 0.898, 1.0, 0.58)
const COLOR_A_BORDE := Color(0.0, 0.898, 1.0, 0.95)
const COLOR_B := Color(0.98, 0.45, 0.32, 0.55)
const COLOR_B_BORDE := Color(0.98, 0.45, 0.32, 0.95)

var _genes_a: PackedFloat32Array = PackedFloat32Array()
var _stats_a: Dictionary = {}
var _nombre_a: String = "Cerebro A"

var _genes_b: PackedFloat32Array = PackedFloat32Array()
var _stats_b: Dictionary = {}
var _nombre_b: String = ""


func _ready() -> void:
	clip_contents = true
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(420, 220)
	queue_redraw()


static func extraer_170_genes(fuente: Variant) -> PackedFloat32Array:
	var genes := PackedFloat32Array()
	if fuente == null:
		return genes

	var po: Variant = null
	var so: Variant = null
	var ps: Variant = null
	var ss: Variant = null

	if fuente is CerebroEntrenado:
		var c := fuente as CerebroEntrenado
		po = c.pesos_oculta
		so = c.sesgos_oculta
		ps = c.pesos_salida
		ss = c.sesgos_salida
	elif fuente is RedNeuronal:
		var r := fuente as RedNeuronal
		po = r.pesos_oculta
		so = r.sesgos_oculta
		ps = r.pesos_salida
		ss = r.sesgos_salida
	elif fuente is Object and "pesos_oculta" in fuente and "pesos_salida" in fuente:
		po = fuente.get("pesos_oculta")
		so = fuente.get("sesgos_oculta")
		ps = fuente.get("pesos_salida")
		ss = fuente.get("sesgos_salida")
	else:
		return genes

	for arr_var in [po, so, ps, ss]:
		if arr_var is PackedFloat64Array:
			for v: float in (arr_var as PackedFloat64Array):
				genes.append(v if is_finite(v) else 0.0)
		elif arr_var is PackedFloat32Array:
			for v: float in (arr_var as PackedFloat32Array):
				genes.append(v if is_finite(v) else 0.0)
		elif arr_var is Array:
			for v_var in (arr_var as Array):
				var v := float(v_var)
				genes.append(v if is_finite(v) else 0.0)

	return genes


static func calcular_estadisticas(genes: PackedFloat32Array) -> Dictionary:
	var bins := PackedInt32Array()
	bins.resize(NUM_BINS)
	bins.fill(0)

	var n := genes.size()
	if n == 0:
		return {
			"count": 0,
			"media": 0.0,
			"desviacion": 0.0,
			"minimo": 0.0,
			"maximo": 0.0,
			"bins": bins,
			"max_bin": 1,
		}

	var suma := 0.0
	var minimo := INF
	var maximo := -INF
	var ancho_bin := (MAX_VAL - MIN_VAL) / float(NUM_BINS)

	for g: float in genes:
		var v := g if is_finite(g) else 0.0
		suma += v
		minimo = minf(minimo, v)
		maximo = maxf(maximo, v)
		var b_idx := clampi(int(floor((v - MIN_VAL) / ancho_bin)), 0, NUM_BINS - 1)
		bins[b_idx] += 1

	var media := suma / float(n)
	var sum_sq := 0.0
	for g: float in genes:
		var v := g if is_finite(g) else 0.0
		var d := v - media
		sum_sq += d * d
	var desviacion := sqrt(sum_sq / float(n))

	var max_bin := 1
	for c: int in bins:
		max_bin = maxi(max_bin, c)

	return {
		"count": n,
		"media": media,
		"desviacion": desviacion,
		"minimo": minimo,
		"maximo": maximo,
		"bins": bins,
		"max_bin": max_bin,
	}


func establecer_cerebros(
	cerebro_a: Variant,
	nombre_a: String = "Cerebro A",
	cerebro_b: Variant = null,
	nombre_b: String = ""
) -> void:
	_genes_a = extraer_170_genes(cerebro_a)
	_stats_a = calcular_estadisticas(_genes_a)
	_nombre_a = nombre_a if not nombre_a.strip_edges().is_empty() else "Cerebro A"

	_genes_b = extraer_170_genes(cerebro_b)
	_stats_b = calcular_estadisticas(_genes_b)
	_nombre_b = nombre_b if not nombre_b.strip_edges().is_empty() else "Cerebro B"
	queue_redraw()


func limpiar() -> void:
	_genes_a = PackedFloat32Array()
	_stats_a = {}
	_genes_b = PackedFloat32Array()
	_stats_b = {}
	queue_redraw()


func obtener_resumen() -> Dictionary:
	return {
		"a": _stats_a.duplicate(true),
		"b": _stats_b.duplicate(true),
	}


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, COLOR_FONDO, true)
	draw_rect(rect, COLOR_BORDE, false, 1.5)

	var fuente := get_theme_default_font()
	if fuente == null:
		fuente = ThemeDB.fallback_font
	draw_string(
		fuente,
		Vector2(12.0, 20.0),
		"DISTRIBUCIÓN DE 170 GENES (Pesos & Sesgos en [-10, +10])",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		COLOR_TEXTO
	)

	var pad_izq := 44.0
	var pad_der := 16.0
	var pad_sup := 48.0
	var pad_inf := 44.0
	var area := Rect2(
		Vector2(pad_izq, pad_sup),
		Vector2(maxf(60.0, size.x - pad_izq - pad_der), maxf(50.0, size.y - pad_sup - pad_inf))
	)

	var tiene_a := not _genes_a.is_empty()
	var tiene_b := not _genes_b.is_empty()
	if not tiene_a and not tiene_b:
		draw_rect(area, COLOR_GRID, false, 1.0)
		draw_string(
			fuente,
			Vector2(area.position.x + 12.0, area.position.y + area.size.y * 0.5 + 4.0),
			"Selecciona uno o dos cerebros para comparar sus 170 genes",
			HORIZONTAL_ALIGNMENT_LEFT,
			int(area.size.x - 24.0),
			12,
			COLOR_TEXTO_TENUE
		)
		return

	var max_bin := 1
	if tiene_a:
		max_bin = maxi(max_bin, int(_stats_a.get("max_bin", 1)))
	if tiene_b:
		max_bin = maxi(max_bin, int(_stats_b.get("max_bin", 1)))

	# Leyenda superior (A y B)
	var x_leg := 12.0
	if tiene_a:
		draw_rect(Rect2(Vector2(x_leg, 28.0), Vector2(10.0, 10.0)), COLOR_A_BORDE, true)
		var txt_a := "%s (μ=%+.2f, σ=%.2f, [%.1f..%.1f])" % [
			_nombre_a,
			float(_stats_a["media"]),
			float(_stats_a["desviacion"]),
			float(_stats_a["minimo"]),
			float(_stats_a["maximo"]),
		]
		draw_string(fuente, Vector2(roundf(x_leg + 14.0), 37.0), txt_a, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COLOR_A_BORDE)
		x_leg += fuente.get_string_size(txt_a, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 28.0

	if tiene_b:
		draw_rect(Rect2(Vector2(x_leg, 28.0), Vector2(10.0, 10.0)), COLOR_B_BORDE, true)
		var txt_b := "%s (μ=%+.2f, σ=%.2f, [%.1f..%.1f])" % [
			_nombre_b,
			float(_stats_b["media"]),
			float(_stats_b["desviacion"]),
			float(_stats_b["minimo"]),
			float(_stats_b["maximo"]),
		]
		draw_string(fuente, Vector2(roundf(x_leg + 14.0), 37.0), txt_b, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COLOR_B_BORDE)

	# Rejilla horizontal
	for i in range(5):
		var frac := float(i) / 4.0
		var y := area.position.y + area.size.y * (1.0 - frac)
		draw_line(Vector2(area.position.x, y), Vector2(area.position.x + area.size.x, y), COLOR_GRID, 1.0)
		var cnt_lbl := int(roundf(float(max_bin) * frac))
		draw_string(fuente, Vector2(4.0, roundf(y + 4.0)), "%d" % cnt_lbl, HORIZONTAL_ALIGNMENT_RIGHT, int(pad_izq - 8.0), 11, COLOR_TEXTO_TENUE)

	# Línea central en 0.0
	var x_cero := area.position.x + area.size.x * 0.5
	draw_line(Vector2(x_cero, area.position.y), Vector2(x_cero, area.position.y + area.size.y), Color(0.55, 0.65, 0.78, 0.55), 1.2)

	# Barras superpuestas por bin
	var ancho_celda := area.size.x / float(NUM_BINS)
	var bins_a: PackedInt32Array = _stats_a.get("bins", PackedInt32Array())
	var bins_b: PackedInt32Array = _stats_b.get("bins", PackedInt32Array())

	for b in range(NUM_BINS):
		var bx := area.position.x + float(b) * ancho_celda
		if tiene_a and b < bins_a.size() and bins_a[b] > 0:
			var h_a := (float(bins_a[b]) / float(max_bin)) * area.size.y
			var r_a := Rect2(Vector2(bx + 1.5, area.position.y + area.size.y - h_a), Vector2(maxf(2.0, ancho_celda - 3.0), h_a))
			draw_rect(r_a, COLOR_A, true)
			draw_rect(r_a, COLOR_A_BORDE, false, 1.0)
		if tiene_b and b < bins_b.size() and bins_b[b] > 0:
			var h_b := (float(bins_b[b]) / float(max_bin)) * area.size.y
			var offset_x := 3.5 if tiene_a else 1.5
			var r_b := Rect2(Vector2(bx + offset_x, area.position.y + area.size.y - h_b), Vector2(maxf(2.0, ancho_celda - (5.0 if tiene_a else 3.0)), h_b))
			draw_rect(r_b, COLOR_B, true)
			draw_rect(r_b, COLOR_B_BORDE, false, 1.0)

	# Etiquetas eje X (-10, -5, 0, +5, +10)
	for marca: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		var frac_x := (marca - MIN_VAL) / (MAX_VAL - MIN_VAL)
		var mx := area.position.x + area.size.x * frac_x
		var lbl := "%+.0f" % marca if marca != 0.0 else "0"
		draw_string(fuente, Vector2(roundf(mx - 14.0), roundf(area.position.y + area.size.y + 16.0)), lbl, HORIZONTAL_ALIGNMENT_CENTER, 28, 11, COLOR_TEXTO_TENUE)

	draw_string(
		fuente,
		Vector2(roundf(area.position.x), roundf(area.position.y + area.size.y + 32.0)),
		"Rango de valores de peso/sesgo (bins de 1.0)",
		HORIZONTAL_ALIGNMENT_CENTER,
		int(area.size.x),
		11,
		COLOR_TEXTO_TENUE
	)
