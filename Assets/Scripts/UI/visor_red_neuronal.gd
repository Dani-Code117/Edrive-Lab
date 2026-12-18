class_name VisorRedNeuronal
extends Control

## Visor interactivo XAI de la red neuronal 18 -> 8 -> 2 del vehículo seleccionado.
## Soporta ablación en vivo por clic en entradas/ocultas, tooltips matemáticos
## instantáneos (y = tanh(Σ w_i·x_i + b)) y visualización de pesos dominantes.

const NUM_ENTRADAS: int = 18
const NUM_OCULTA: int = 8
const NUM_SALIDA: int = 2
const ETIQUETAS_SENSORES: Array[String] = [
	"-90°", "-60°", "-40°", "-25°", "-12°", "0°", "+12°", "+25°", "+40°", "+60°", "+90°",
	"-135°", "180°", "+135°", "CPx", "CPy", "Vel", "Mem"
]
const ETIQUETAS_SALIDAS: Array[String] = ["Acel", "Giro"]

const COLOR_FONDO := Color(0.045, 0.062, 0.092, 0.96)
const COLOR_BORDE := Color(0.165, 0.212, 0.282, 1.0)
const COLOR_POSITIVO := Color(0.0, 0.898, 1.0, 1.0)
const COLOR_VERDE := Color(0.24, 0.88, 0.48, 1.0)
const COLOR_NEGATIVO := Color(0.98, 0.34, 0.34, 1.0)
const COLOR_INACTIVO := Color(0.14, 0.19, 0.27, 1.0)
const COLOR_TEXTO := Color(0.84, 0.90, 0.96, 1.0)
const COLOR_TEXTO_TENUE := Color(0.56, 0.64, 0.74, 1.0)

var vehiculo_objetivo: VehiculoAgente = null

var _pos_in: Array[Vector2] = []
var _pos_hid: Array[Vector2] = []
var _pos_out: Array[Vector2] = []
var _r_in: float = 4.0
var _r_hid: float = 7.5
var _r_out: float = 9.0
var _rect_reset_abl: Rect2 = Rect2()
var _tiene_ablacion_cache: bool = false

var _hover_tipo: String = "" # "", "in", "hid", "out"
var _hover_idx: int = -1
var _aviso_temporal: String = ""
var _aviso_timer: float = 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(300, 220)
	mouse_exited.connect(_on_mouse_exited)
	queue_redraw()


func _process(delta: float) -> void:
	if _aviso_timer > 0.0:
		_aviso_timer = maxf(0.0, _aviso_timer - delta)
		if _aviso_timer <= 0.0:
			_aviso_temporal = ""
			queue_redraw()
	if visible and is_visible_in_tree() and vehiculo_objetivo != null and is_instance_valid(vehiculo_objetivo):
		actualizar_visor()


func establecer_vehiculo(vehiculo: VehiculoAgente) -> void:
	vehiculo_objetivo = vehiculo
	_aviso_temporal = ""
	_aviso_timer = 0.0
	queue_redraw()


func actualizar_visor() -> void:
	queue_redraw()


func _on_mouse_exited() -> void:
	if not _hover_tipo.is_empty() or _hover_idx != -1:
		_hover_tipo = ""
		_hover_idx = -1
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pos: Vector2 = (event as InputEventMouseMotion).position
		var hit := _detectar_nodo_en_pos(pos)
		var nt := str(hit.get("tipo", ""))
		var ni := int(hit.get("idx", -1))
		if nt != _hover_tipo or ni != _hover_idx:
			_hover_tipo = nt
			_hover_idx = ni
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _tiene_ablacion_cache:
				limpiar_ablacion()
				accept_event()
				return
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var pos: Vector2 = mb.position
			if _tiene_ablacion_cache and _rect_reset_abl.has_point(pos):
				limpiar_ablacion()
				accept_event()
				return
			var hit := _detectar_nodo_en_pos(pos)
			var tipo := str(hit.get("tipo", ""))
			var idx := int(hit.get("idx", -1))
			if tipo == "in" or tipo == "hid":
				_manejar_clic_nodo(tipo, idx)
				accept_event()


func _detectar_nodo_en_pos(pos: Vector2) -> Dictionary:
	for i in range(_pos_in.size()):
		if pos.distance_to(_pos_in[i]) <= _r_in + 4.5:
			return {"tipo": "in", "idx": i}
	for j in range(_pos_hid.size()):
		if pos.distance_to(_pos_hid[j]) <= _r_hid + 4.5:
			return {"tipo": "hid", "idx": j}
	for k in range(_pos_out.size()):
		if pos.distance_to(_pos_out[k]) <= _r_out + 4.5:
			return {"tipo": "out", "idx": k}
	return {"tipo": "", "idx": -1}


func _manejar_clic_nodo(tipo: String, idx: int) -> void:
	if vehiculo_objetivo == null or not is_instance_valid(vehiculo_objetivo):
		return
	var es_hum := bool(vehiculo_objetivo.get("es_humano")) or vehiculo_objetivo.control_manual
	var cer: Variant = vehiculo_objetivo.cerebro
	if es_hum or cer == null or not (cer is RedNeuronal):
		_aviso_temporal = "Control manual: ablación solo en IA"
		_aviso_timer = 2.0
		queue_redraw()
		return

	var red := cer as RedNeuronal
	if tipo == "in":
		red._asegurar_mascaras(false)
		var ablatado := red.mascara_entradas[idx] == 0
		red.establecer_ablacion_entrada(idx, not ablatado)
	elif tipo == "hid":
		red._asegurar_mascaras(false)
		var ablatado := red.mascara_ocultas[idx] == 0
		red.establecer_ablacion_oculta(idx, not ablatado)

	_reevaluar_si_pausado(red)
	actualizar_visor()


func limpiar_ablacion() -> void:
	if vehiculo_objetivo == null or not is_instance_valid(vehiculo_objetivo):
		return
	var cer: Variant = vehiculo_objetivo.cerebro
	if cer is RedNeuronal:
		var red := cer as RedNeuronal
		red.limpiar_ablacion()
		_reevaluar_si_pausado(red)
		actualizar_visor()


func _reevaluar_si_pausado(red: RedNeuronal) -> void:
	if vehiculo_objetivo == null or not is_instance_valid(vehiculo_objetivo):
		return
	if not vehiculo_objetivo.is_physics_processing():
		var entradas_act := vehiculo_objetivo.ultimas_entradas_ia
		if entradas_act.size() == NUM_ENTRADAS:
			red.evaluar(entradas_act)


func obtener_instantanea_segura() -> Dictionary:
	var entradas := PackedFloat64Array()
	entradas.resize(NUM_ENTRADAS)
	entradas.fill(0.0)

	var ocultas := PackedFloat64Array()
	ocultas.resize(NUM_OCULTA)
	ocultas.fill(0.0)

	var salidas := PackedFloat64Array()
	salidas.resize(NUM_SALIDA)
	salidas.fill(0.0)

	var pesos_oc := PackedFloat64Array()
	pesos_oc.resize(NUM_ENTRADAS * NUM_OCULTA)
	pesos_oc.fill(0.0)

	var pesos_sal := PackedFloat64Array()
	pesos_sal.resize(NUM_OCULTA * NUM_SALIDA)
	pesos_sal.fill(0.0)

	var sesgos_oc := PackedFloat64Array()
	sesgos_oc.resize(NUM_OCULTA)
	sesgos_oc.fill(0.0)

	var sesgos_sal := PackedFloat64Array()
	sesgos_sal.resize(NUM_SALIDA)
	sesgos_sal.fill(0.0)

	var abl_in := PackedByteArray()
	abl_in.resize(NUM_ENTRADAS)
	abl_in.fill(1)

	var abl_hid := PackedByteArray()
	abl_hid.resize(NUM_OCULTA)
	abl_hid.fill(1)

	var tiene_vehiculo := vehiculo_objetivo != null and is_instance_valid(vehiculo_objetivo)
	var nombre_coche := "Sin vehículo seleccionado"
	var nivel_ia := 0
	var color_coche := COLOR_POSITIVO
	var tiene_red := false
	var es_humano := false
	var modo_texto := "Sin vehículo"

	if tiene_vehiculo:
		nombre_coche = vehiculo_objetivo.nombre_vehiculo
		nivel_ia = vehiculo_objetivo.nivel_ia
		color_coche = vehiculo_objetivo.color_vehiculo
		es_humano = bool(vehiculo_objetivo.get("es_humano")) or vehiculo_objetivo.control_manual

		var u_ent_veh: Variant = vehiculo_objetivo.get("ultimas_entradas_ia")
		if u_ent_veh is PackedFloat64Array and u_ent_veh.size() >= NUM_ENTRADAS:
			for i in range(NUM_ENTRADAS):
				entradas[i] = _sanitizar_float(u_ent_veh[i], 0.0, 1.0, 0.0)
		else:
			var sensores: PackedFloat64Array = vehiculo_objetivo.lecturas_sensores
			for i in range(mini(NUM_ENTRADAS, sensores.size())):
				entradas[i] = _sanitizar_float(sensores[i], 0.0, 1.0, 0.0)

		if es_humano:
			tiene_red = false
			modo_texto = "Control Manual"
			salidas[0] = _sanitizar_float(vehiculo_objetivo.ultima_aceleracion_ia, -1.0, 1.0, 0.0)
			salidas[1] = _sanitizar_float(vehiculo_objetivo.ultimo_giro_ia, -1.0, 1.0, 0.0)
		else:
			modo_texto = "IA %d" % nivel_ia
			var cer: Variant = vehiculo_objetivo.cerebro
			if cer != null and (cer is RedNeuronal or (cer is Object and "pesos_oculta" in cer and "pesos_salida" in cer)):
				tiene_red = true
				var u_ent: Variant = cer.get("ultimas_entradas")
				if u_ent is PackedFloat64Array and u_ent.size() >= NUM_ENTRADAS:
					for i in range(NUM_ENTRADAS):
						entradas[i] = _sanitizar_float(u_ent[i], 0.0, 1.0, entradas[i])

				var u_ocu: Variant = cer.get("ultimas_ocultas")
				if u_ocu is PackedFloat64Array:
					for j in range(mini(NUM_OCULTA, u_ocu.size())):
						ocultas[j] = _sanitizar_float(u_ocu[j], -1.0, 1.0, 0.0)

				var u_sal: Variant = cer.get("ultimas_salidas")
				if u_sal is PackedFloat64Array:
					if u_sal.size() > 0:
						salidas[0] = _sanitizar_float(u_sal[0], -1.0, 1.0, 0.0)
					if u_sal.size() > 1:
						salidas[1] = _sanitizar_float(u_sal[1], -1.0, 1.0, 0.0)

				var p_oc: Variant = cer.get("pesos_oculta")
				if p_oc is PackedFloat64Array:
					for idx in range(mini(pesos_oc.size(), p_oc.size())):
						pesos_oc[idx] = _sanitizar_float(p_oc[idx], -10.0, 10.0, 0.0)

				var p_sa: Variant = cer.get("pesos_salida")
				if p_sa is PackedFloat64Array:
					for idx in range(mini(pesos_sal.size(), p_sa.size())):
						pesos_sal[idx] = _sanitizar_float(p_sa[idx], -10.0, 10.0, 0.0)

				var s_oc: Variant = cer.get("sesgos_oculta")
				if s_oc is PackedFloat64Array:
					for idx in range(mini(sesgos_oc.size(), s_oc.size())):
						sesgos_oc[idx] = _sanitizar_float(s_oc[idx], -10.0, 10.0, 0.0)

				var s_sa: Variant = cer.get("sesgos_salida")
				if s_sa is PackedFloat64Array:
					for idx in range(mini(sesgos_sal.size(), s_sa.size())):
						sesgos_sal[idx] = _sanitizar_float(s_sa[idx], -10.0, 10.0, 0.0)

				var m_in: Variant = cer.get("mascara_entradas")
				if m_in is PackedByteArray:
					for idx in range(mini(abl_in.size(), m_in.size())):
						abl_in[idx] = 0 if m_in[idx] == 0 else 1

				var m_hid: Variant = cer.get("mascara_ocultas")
				if m_hid is PackedByteArray:
					for idx in range(mini(abl_hid.size(), m_hid.size())):
						abl_hid[idx] = 0 if m_hid[idx] == 0 else 1
			else:
				salidas[0] = _sanitizar_float(vehiculo_objetivo.ultima_aceleracion_ia, -1.0, 1.0, 0.0)
				salidas[1] = _sanitizar_float(vehiculo_objetivo.ultimo_giro_ia, -1.0, 1.0, 0.0)

	return {
		"tiene_vehiculo": tiene_vehiculo,
		"tiene_red": tiene_red,
		"es_humano": es_humano,
		"modo_texto": modo_texto,
		"nombre": nombre_coche,
		"nivel_ia": nivel_ia,
		"color": color_coche,
		"entradas": entradas,
		"ocultas": ocultas,
		"salidas": salidas,
		"pesos_oculta": pesos_oc,
		"pesos_salida": pesos_sal,
		"sesgos_oculta": sesgos_oc,
		"sesgos_salida": sesgos_sal,
		"ablacion_entradas": abl_in,
		"ablacion_ocultas": abl_hid,
	}


func _draw() -> void:
	if size.x <= 8.0 or size.y <= 8.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), COLOR_FONDO, true)
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BORDE, false, 1.5)

	var datos := obtener_instantanea_segura()
	var entradas: PackedFloat64Array = datos["entradas"]
	var ocultas: PackedFloat64Array = datos["ocultas"]
	var salidas: PackedFloat64Array = datos["salidas"]
	var pesos_oc: PackedFloat64Array = datos["pesos_oculta"]
	var pesos_sal: PackedFloat64Array = datos["pesos_salida"]
	var abl_in: PackedByteArray = datos["ablacion_entradas"]
	var abl_hid: PackedByteArray = datos["ablacion_ocultas"]
	var tiene_vehiculo: bool = datos["tiene_vehiculo"]
	var tiene_red: bool = datos["tiene_red"]
	var es_humano: bool = bool(datos.get("es_humano", false))

	var fuente := get_theme_default_font()
	if fuente == null:
		fuente = ThemeDB.fallback_font

	_tiene_ablacion_cache = false
	for b in abl_in:
		if b == 0:
			_tiene_ablacion_cache = true
			break
	if not _tiene_ablacion_cache:
		for b in abl_hid:
			if b == 0:
				_tiene_ablacion_cache = true
				break

	# Encabezado compacto
	var pad_x := 8.0
	var header_h := 24.0
	var footer_h := 16.0
	if tiene_vehiculo:
		var col_titulo: Color = (datos["color"] as Color).lightened(0.28)
		var txt_izq := "%s (Control Manual)" % datos["nombre"] if es_humano else "%s (IA %d)" % [datos["nombre"], datos["nivel_ia"]]
		draw_string(fuente, Vector2(pad_x, 16.0), txt_izq, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.48, 11, col_titulo)
		var txt_der := "Acel %.2f | Giro %+.2f" % [salidas[0], salidas[1]]
		var der_x := size.x * 0.42
		var der_w := size.x * 0.58 - pad_x
		if _tiene_ablacion_cache:
			der_w -= 66.0
		draw_string(fuente, Vector2(der_x, 16.0), txt_der, HORIZONTAL_ALIGNMENT_RIGHT, maxf(der_w, 40.0), 10, COLOR_TEXTO)
		if _tiene_ablacion_cache:
			_rect_reset_abl = Rect2(size.x - 68.0, 3.0, 62.0, 18.0)
			draw_rect(_rect_reset_abl, Color(0.32, 0.12, 0.14, 0.95), true)
			draw_rect(_rect_reset_abl, COLOR_NEGATIVO, false, 1.0)
			draw_string(fuente, Vector2(_rect_reset_abl.position.x + 2.0, 15.0), "Reset Abl", HORIZONTAL_ALIGNMENT_CENTER, 58.0, 10, Color(1.0, 0.85, 0.85))
		else:
			_rect_reset_abl = Rect2()
	else:
		_rect_reset_abl = Rect2()
		draw_string(fuente, Vector2(pad_x, 16.0), "Sin vehículo seleccionado", HORIZONTAL_ALIGNMENT_LEFT, size.x - pad_x * 2.0, 12, COLOR_TEXTO_TENUE)

	draw_line(Vector2(6.0, header_h), Vector2(size.x - 6.0, header_h), COLOR_BORDE, 1.0)

	# Posiciones de las 3 capas (18 -> 8 -> 2)
	var area_top := header_h + 14.0
	var area_bottom := size.y - footer_h - 14.0
	var area_h := maxf(area_bottom - area_top, 40.0)

	var x_in := clampf(size.x * 0.22, 46.0, 90.0)
	var x_hid := size.x * 0.53
	var x_out := minf(size.x * 0.80, size.x - 58.0)

	_pos_in.clear()
	for i in range(NUM_ENTRADAS):
		var t := float(i) / float(NUM_ENTRADAS - 1)
		_pos_in.append(Vector2(x_in, area_top + t * area_h))

	_pos_hid.clear()
	for j in range(NUM_OCULTA):
		var t := (float(j) + 0.35) / float(NUM_OCULTA - 0.3)
		_pos_hid.append(Vector2(x_hid, area_top + t * area_h))

	_pos_out = [
		Vector2(x_out, area_top + area_h * 0.30),
		Vector2(x_out, area_top + area_h * 0.70),
	]

	# 1. Conexiones Entrada -> Oculta
	for j in range(NUM_OCULTA):
		var hid_abl := j < abl_hid.size() and abl_hid[j] == 0
		for i in range(NUM_ENTRADAS):
			var in_abl := i < abl_in.size() and abl_in[i] == 0
			if in_abl or hid_abl:
				draw_line(_pos_in[i], _pos_hid[j], Color(0.25, 0.25, 0.30, 0.08), 0.8)
				continue
			var w := pesos_oc[j * NUM_ENTRADAS + i]
			var act_pre := clampf(entradas[i], 0.0, 1.0)
			_dibujar_conexion(_pos_in[i], _pos_hid[j], w, act_pre, tiene_red)

	# 2. Conexiones Oculta -> Salida
	for k in range(NUM_SALIDA):
		for j in range(NUM_OCULTA):
			var hid_abl := j < abl_hid.size() and abl_hid[j] == 0
			if hid_abl:
				draw_line(_pos_hid[j], _pos_out[k], Color(0.25, 0.25, 0.30, 0.08), 0.8)
				continue
			var w := pesos_sal[k * NUM_OCULTA + j]
			var act_pre := clampf(absf(ocultas[j]), 0.0, 1.0)
			_dibujar_conexion(_pos_hid[j], _pos_out[k], w, act_pre, tiene_red)

	# 3. Nodos de Entrada (18 entradas)
	_r_in = clampf(area_h / 46.0, 3.0, 5.5)
	for i in range(NUM_ENTRADAS):
		var ablatado := i < abl_in.size() and abl_in[i] == 0
		var val := clampf(entradas[i], 0.0, 1.0)
		var col_relleno := Color(0.18, 0.12, 0.14, 0.7) if ablatado else (COLOR_NEGATIVO.lerp(COLOR_POSITIVO, val) if tiene_vehiculo else COLOR_INACTIVO)
		if not ablatado:
			col_relleno.a = 0.35 + 0.65 * val if tiene_vehiculo else 0.45
		draw_circle(_pos_in[i], _r_in, COLOR_FONDO)
		draw_circle(_pos_in[i], _r_in - 1.0, col_relleno)
		var col_borde := COLOR_NEGATIVO if ablatado else (Color(0.95, 0.98, 1.0, 0.85) if (tiene_vehiculo and val < 0.25) else COLOR_BORDE.lightened(0.35))
		draw_arc(_pos_in[i], _r_in, 0.0, TAU, 20, col_borde, 1.3 if ablatado else 1.2)
		if ablatado:
			var d := _r_in * 0.75
			draw_line(_pos_in[i] - Vector2(d, d), _pos_in[i] + Vector2(d, d), COLOR_NEGATIVO, 1.5)
			draw_line(_pos_in[i] + Vector2(d, -d), _pos_in[i] - Vector2(d, -d), COLOR_NEGATIVO, 1.5)
		var col_lbl := COLOR_NEGATIVO if ablatado else COLOR_TEXTO_TENUE
		draw_string(fuente, Vector2(4.0, _pos_in[i].y + 4.0), ETIQUETAS_SENSORES[i], HORIZONTAL_ALIGNMENT_RIGHT, x_in - _r_in - 8.0, 10, col_lbl)

	# 4. Nodos Ocultos (8 neuronas tanh en [-1..1])
	_r_hid = clampf(area_h / 22.0, 6.0, 9.0)
	for j in range(NUM_OCULTA):
		var ablatado := j < abl_hid.size() and abl_hid[j] == 0
		var act := clampf(ocultas[j], -1.0, 1.0)
		var mag := absf(act)
		var base_col := COLOR_NEGATIVO if ablatado else (COLOR_POSITIVO if act >= 0.0 else COLOR_NEGATIVO)
		var col_relleno := Color(0.18, 0.10, 0.12, 0.8) if ablatado else (COLOR_INACTIVO.lerp(base_col, mag) if tiene_red else COLOR_INACTIVO)
		draw_circle(_pos_hid[j], _r_hid, COLOR_FONDO)
		draw_circle(_pos_hid[j], _r_hid - 1.0, col_relleno)
		draw_arc(_pos_hid[j], _r_hid, 0.0, TAU, 22, COLOR_NEGATIVO if ablatado else (base_col if (tiene_red and mag > 0.25) else COLOR_BORDE.lightened(0.35)), 1.6 if ablatado else 1.3)
		if ablatado:
			var d := _r_hid * 0.65
			draw_line(_pos_hid[j] - Vector2(d, d), _pos_hid[j] + Vector2(d, d), COLOR_NEGATIVO, 1.8)
			draw_line(_pos_hid[j] + Vector2(d, -d), _pos_hid[j] - Vector2(d, -d), COLOR_NEGATIVO, 1.8)

	if tiene_vehiculo and es_humano:
		var badge_w := clampf(size.x * 0.34, 96.0, 134.0)
		var badge_h := 24.0
		var badge_rect := Rect2(x_hid - badge_w * 0.5, area_top + area_h * 0.5 - badge_h * 0.5, badge_w, badge_h)
		draw_rect(badge_rect, Color(0.055, 0.085, 0.135, 0.94), true)
		draw_rect(badge_rect, COLOR_POSITIVO, false, 1.4)
		draw_string(fuente, Vector2(badge_rect.position.x + 4.0, badge_rect.position.y + 16.0), "Control Manual", HORIZONTAL_ALIGNMENT_CENTER, badge_w - 8.0, 11, COLOR_POSITIVO)

	# 5. Nodos de Salida (Acel [-1..1], Giro [-1..1])
	var salidas_activas := tiene_red or es_humano
	_r_out = clampf(area_h / 18.0, 7.5, 11.0)
	var acel := clampf(salidas[0], -1.0, 1.0)
	var col_base_acel := COLOR_VERDE if acel >= 0.0 else COLOR_NEGATIVO
	var col_acel := COLOR_INACTIVO.lerp(col_base_acel, absf(acel)) if salidas_activas else COLOR_INACTIVO
	draw_circle(_pos_out[0], _r_out, COLOR_FONDO)
	draw_circle(_pos_out[0], _r_out - 1.2, col_acel)
	draw_arc(_pos_out[0], _r_out, 0.0, TAU, 24, col_base_acel if (salidas_activas and absf(acel) > 0.2) else COLOR_BORDE.lightened(0.4), 1.5)
	draw_string(fuente, Vector2(_pos_out[0].x + _r_out + 6.0, _pos_out[0].y - 1.0), ETIQUETAS_SALIDAS[0], HORIZONTAL_ALIGNMENT_LEFT, 54.0, 11, COLOR_TEXTO)
	draw_string(fuente, Vector2(_pos_out[0].x + _r_out + 6.0, _pos_out[0].y + 11.0), "%+.2f" % acel, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 10, col_base_acel if salidas_activas else COLOR_TEXTO_TENUE)

	var giro := clampf(salidas[1], -1.0, 1.0)
	var col_base_giro := COLOR_POSITIVO if giro >= 0.0 else COLOR_NEGATIVO
	var col_giro := COLOR_INACTIVO.lerp(col_base_giro, absf(giro)) if salidas_activas else COLOR_INACTIVO
	draw_circle(_pos_out[1], _r_out, COLOR_FONDO)
	draw_circle(_pos_out[1], _r_out - 1.2, col_giro)
	draw_arc(_pos_out[1], _r_out, 0.0, TAU, 24, col_base_giro if (salidas_activas and absf(giro) > 0.2) else COLOR_BORDE.lightened(0.4), 1.5)
	draw_string(fuente, Vector2(_pos_out[1].x + _r_out + 6.0, _pos_out[1].y - 1.0), ETIQUETAS_SALIDAS[1], HORIZONTAL_ALIGNMENT_LEFT, 54.0, 11, COLOR_TEXTO)
	draw_string(fuente, Vector2(_pos_out[1].x + _r_out + 6.0, _pos_out[1].y + 11.0), "%+.2f" % giro, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 10, col_base_giro if salidas_activas else COLOR_TEXTO_TENUE)

	# Etiquetas de columna en pie
	var y_pie := size.y - 4.0
	draw_string(fuente, Vector2(x_in - 32.0, y_pie), "Sensores", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 10, COLOR_TEXTO_TENUE)
	draw_string(fuente, Vector2(x_hid - 32.0, y_pie), "Oculta", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 10, COLOR_TEXTO_TENUE)
	draw_string(fuente, Vector2(x_out - 32.0, y_pie), "Salida", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 10, COLOR_TEXTO_TENUE)

	if not tiene_vehiculo:
		var ov_w := minf(size.x - 16.0, 268.0)
		var ov_h := 96.0
		var ov_x := roundf((size.x - ov_w) * 0.5)
		var ov_y := roundf(area_top + (area_h - ov_h) * 0.5)
		var ov_rect := Rect2(ov_x, ov_y, ov_w, ov_h)
		draw_rect(ov_rect, Color(0.04, 0.065, 0.105, 0.94), true)
		draw_rect(ov_rect, Color(0.0, 0.898, 1.0, 0.78), false, 1.3)
		_draw_texto_nitido(fuente, Vector2(ov_x + 8.0, ov_y + 23.0), "Pulsa «Inspeccionar» en una tarjeta", HORIZONTAL_ALIGNMENT_CENTER, ov_w - 16.0, 12, COLOR_POSITIVO)
		_draw_texto_nitido(fuente, Vector2(ov_x + 8.0, ov_y + 41.0), "para ver su red neuronal en vivo", HORIZONTAL_ALIGNMENT_CENTER, ov_w - 16.0, 11, COLOR_TEXTO)
		_draw_texto_nitido(fuente, Vector2(ov_x + 8.0, ov_y + 62.0), "• Hover en nodo: fórmula matemática", HORIZONTAL_ALIGNMENT_CENTER, ov_w - 16.0, 11, COLOR_TEXTO_TENUE)
		_draw_texto_nitido(fuente, Vector2(ov_x + 8.0, ov_y + 80.0), "• Clic en nodo: apagar (ablación)", HORIZONTAL_ALIGNMENT_CENTER, ov_w - 16.0, 11, COLOR_TEXTO_TENUE)
	elif tiene_red:
		var guia_txt := "Ablación activa (clic der. = restaurar)" if _tiene_ablacion_cache else "Clic = apagar nodo · Hover = fórmula"
		var guia_col := Color(0.98, 0.72, 0.28, 0.95) if _tiene_ablacion_cache else Color(0.56, 0.68, 0.78, 0.85)
		_draw_texto_nitido(fuente, Vector2(8.0, header_h + 13.0), guia_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, 10, guia_col)

	if not _aviso_temporal.is_empty():
		var r_aviso := Rect2(8.0, header_h + 4.0, size.x - 16.0, 20.0)
		draw_rect(r_aviso, Color(0.22, 0.14, 0.06, 0.94), true)
		draw_rect(r_aviso, Color(0.98, 0.72, 0.22, 0.9), false, 1.0)
		draw_string(fuente, Vector2(12.0, header_h + 18.0), _aviso_temporal, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 10, Color(1.0, 0.90, 0.65))

	if not _hover_tipo.is_empty() and _hover_idx >= 0:
		_dibujar_tooltip_nodo(fuente, datos)


func _dibujar_tooltip_nodo(fuente: Font, datos: Dictionary) -> void:
	var tiene_red := bool(datos.get("tiene_red", false))
	var entradas: PackedFloat64Array = datos["entradas"]
	var ocultas: PackedFloat64Array = datos["ocultas"]
	var salidas: PackedFloat64Array = datos["salidas"]
	var pesos_oc: PackedFloat64Array = datos["pesos_oculta"]
	var pesos_sal: PackedFloat64Array = datos["pesos_salida"]
	var sesgos_oc: PackedFloat64Array = datos["sesgos_oculta"]
	var sesgos_sal: PackedFloat64Array = datos["sesgos_salida"]
	var abl_in: PackedByteArray = datos["ablacion_entradas"]
	var abl_hid: PackedByteArray = datos["ablacion_ocultas"]

	var lineas: Array[String] = []
	var ancla := Vector2.ZERO

	if _hover_tipo == "in" and _hover_idx < _pos_in.size():
		ancla = _pos_in[_hover_idx]
		var ab := _hover_idx < abl_in.size() and abl_in[_hover_idx] == 0
		var lbl := ETIQUETAS_SENSORES[_hover_idx] if _hover_idx < ETIQUETAS_SENSORES.size() else ("E%d" % _hover_idx)
		lineas.append("Entrada %d (%s): %.2f %s" % [_hover_idx, lbl, entradas[_hover_idx], "[ABLATADA]" if ab else ""])
		if tiene_red:
			var contribs: Array[Dictionary] = []
			for j in range(NUM_OCULTA):
				var w := pesos_oc[j * NUM_ENTRADAS + _hover_idx]
				contribs.append({"idx": j, "w": w, "abs": absf(w)})
			contribs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["abs"]) > float(b["abs"]))
			var top_txt := "Top w:"
			for k in range(mini(3, contribs.size())):
				top_txt += " H%d(%+.2f)" % [int(contribs[k]["idx"]), float(contribs[k]["w"])]
			lineas.append(top_txt)
			lineas.append("Clic para %s ablación" % ("quitar" if ab else "activar"))
	elif _hover_tipo == "hid" and _hover_idx < _pos_hid.size():
		ancla = _pos_hid[_hover_idx]
		var ab := _hover_idx < abl_hid.size() and abl_hid[_hover_idx] == 0
		var b_val := sesgos_oc[_hover_idx] if _hover_idx < sesgos_oc.size() else 0.0
		var suma_dot := 0.0
		var contribs: Array[Dictionary] = []
		for i in range(NUM_ENTRADAS):
			var w := pesos_oc[_hover_idx * NUM_ENTRADAS + i]
			var x := entradas[i]
			var prod := w * x
			suma_dot += prod
			contribs.append({"lbl": ETIQUETAS_SENSORES[i], "prod": prod, "abs": absf(prod)})
		lineas.append("H%d: y = tanh(Σ w·x + b) = %+.3f %s" % [_hover_idx, ocultas[_hover_idx], "[ABL]" if ab else ""])
		lineas.append("Σ(w·x)=%+.2f | b=%+.2f" % [suma_dot, b_val])
		if tiene_red:
			contribs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["abs"]) > float(b["abs"]))
			var top_txt := "Dom:"
			for k in range(mini(3, contribs.size())):
				top_txt += " %s(%+.2f)" % [str(contribs[k]["lbl"]), float(contribs[k]["prod"])]
			lineas.append(top_txt)
	elif _hover_tipo == "out" and _hover_idx < _pos_out.size():
		ancla = _pos_out[_hover_idx]
		var b_val := sesgos_sal[_hover_idx] if _hover_idx < sesgos_sal.size() else 0.0
		var suma_dot := 0.0
		var contribs: Array[Dictionary] = []
		for j in range(NUM_OCULTA):
			var w := pesos_sal[_hover_idx * NUM_OCULTA + j]
			var h := ocultas[j]
			var prod := w * h
			suma_dot += prod
			contribs.append({"idx": j, "prod": prod, "abs": absf(prod)})
		var nom_out := ETIQUETAS_SALIDAS[_hover_idx] if _hover_idx < ETIQUETAS_SALIDAS.size() else ("S%d" % _hover_idx)
		lineas.append("%s: y = tanh(Σ w·h + b) = %+.3f" % [nom_out, salidas[_hover_idx]])
		lineas.append("Σ(w·h)=%+.2f | b=%+.2f" % [suma_dot, b_val])
		if tiene_red:
			contribs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["abs"]) > float(b["abs"]))
			var top_txt := "Dom:"
			for k in range(mini(3, contribs.size())):
				top_txt += " H%d(%+.2f)" % [int(contribs[k]["idx"]), float(contribs[k]["prod"])]
			lineas.append(top_txt)

	if lineas.is_empty():
		return

	var max_w := 148.0
	for ln in lineas:
		max_w = maxf(max_w, fuente.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0)
	max_w = minf(max_w, size.x - 10.0)
	var box_h := float(lineas.size()) * 15.0 + 8.0
	var tx := roundf(clampf(ancla.x - max_w * 0.5, 5.0, maxf(5.0, size.x - max_w - 5.0)))
	var ty := roundf(ancla.y - box_h - 12.0)
	if ty < 26.0:
		ty = roundf(minf(ancla.y + 12.0, size.y - box_h - 5.0))
	var r_tip := Rect2(tx, ty, max_w, box_h)
	draw_rect(r_tip, Color(0.03, 0.05, 0.085, 0.96), true)
	draw_rect(r_tip, COLOR_POSITIVO, false, 1.0)
	for i in range(lineas.size()):
		_draw_texto_nitido(fuente, Vector2(tx + 6.0, ty + 15.0 + float(i) * 15.0), lineas[i], HORIZONTAL_ALIGNMENT_LEFT, max_w - 12.0, 11, COLOR_TEXTO)


func _draw_texto_nitido(fuente: Font, pos: Vector2, texto: String, alineacion: HorizontalAlignment, ancho: float, tam: int, col: Color) -> void:
	draw_string(fuente, Vector2(roundf(pos.x), roundf(pos.y)), texto, alineacion, ancho, tam, col)


func _dibujar_conexion(p0: Vector2, p1: Vector2, peso: float, act_presinaptica: float, tiene_red: bool) -> void:
	if not tiene_red:
		draw_line(p0, p1, Color(0.28, 0.35, 0.45, 0.16), 1.0)
		return
	var mag := clampf(absf(peso) / 2.5, 0.0, 1.0)
	if mag < 0.02:
		draw_line(p0, p1, Color(0.35, 0.42, 0.52, 0.10), 1.0)
		return
	var alpha := clampf(0.10 + mag * (0.25 + 0.62 * act_presinaptica), 0.08, 0.90)
	var col := COLOR_POSITIVO if peso >= 0.0 else COLOR_NEGATIVO
	col.a = alpha
	var grosor := 0.9 + mag * (0.7 + 1.1 * act_presinaptica)
	draw_line(p0, p1, col, grosor)


func _sanitizar_float(valor: Variant, min_val: float, max_val: float, defecto: float) -> float:
	if valor is float or valor is int:
		var num := float(valor)
		if is_finite(num):
			return clampf(num, min_val, max_val)
	return clampf(defecto, min_val, max_val)
