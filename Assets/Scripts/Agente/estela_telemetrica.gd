class_name EstelaTelemetrica
extends Node2D

## Estela telemétrica en espacio del mundo (top_level = true, z_index = 1)
## con 4 modos de coloración: Acción, Velocidad, Proximidad a Muros e Intensidad de Giro.

enum ModoColor { ACCION, VELOCIDAD, PROXIMIDAD_MURO, INTENSIDAD_GIRO }

const COLOR_ACELERACION := Color(0.24, 0.90, 0.45, 0.92) # Verde: acelerando
const COLOR_FRENADO := Color(0.98, 0.68, 0.14, 0.92) # Amarillo/Naranja: frenando o sin acelerar
const COLOR_REVERSA := Color(0.10, 0.82, 0.98, 0.92) # Azul/Cian: reversa

const UMBRAL_ACEL: float = 0.05
const UMBRAL_VEL_REVERSA: float = 5.0
const MIN_LONGITUD: int = 10
const MAX_LONGITUD: int = 600
const GROSOR_ESTELA: float = 2.2
const DISTANCIA_MIN_PUNTO: float = 0.20

@export var mostrar_estela: bool = true:
	set(value):
		mostrar_estela = value
		visible = value
		if visible:
			queue_redraw()

@export_range(10, 600, 1) var longitud_maxima_estela: int = 120:
	set(value):
		longitud_maxima_estela = clampi(value, MIN_LONGITUD, MAX_LONGITUD)
		_recortar_a_limite()
		if visible:
			queue_redraw()

@export var modo_color: ModoColor = ModoColor.ACCION:
	set(value):
		modo_color = value
		if visible:
			queue_redraw()

var _puntos: PackedVector2Array = PackedVector2Array()
var _colores_accion: PackedColorArray = PackedColorArray()
var _colores_velocidad: PackedColorArray = PackedColorArray()
var _colores_proximidad: PackedColorArray = PackedColorArray()
var _colores_giro: PackedColorArray = PackedColorArray()
var _pos_referencia: Vector2 = Vector2(INF, INF)


func _ready() -> void:
	top_level = true
	z_index = 1
	z_as_relative = false
	global_position = Vector2.ZERO
	global_rotation = 0.0
	global_scale = Vector2.ONE
	visible = mostrar_estela


func establecer_modo_color(modo: ModoColor) -> void:
	modo_color = modo


func obtener_nombre_modo() -> String:
	match modo_color:
		ModoColor.VELOCIDAD:
			return "Velocidad"
		ModoColor.PROXIMIDAD_MURO:
			return "Muros"
		ModoColor.INTENSIDAD_GIRO:
			return "Giro"
		_:
			return "Acción"


static func calcular_color_accion(acel_cmd: float, velocidad_actual: float) -> Color:
	var acel := acel_cmd if is_finite(acel_cmd) else 0.0
	var vel := velocidad_actual if is_finite(velocidad_actual) else 0.0
	if acel > UMBRAL_ACEL:
		return COLOR_ACELERACION
	if acel < -UMBRAL_ACEL and vel <= UMBRAL_VEL_REVERSA:
		return COLOR_REVERSA
	return COLOR_FRENADO


static func calcular_color_velocidad(velocidad_actual: float, vel_max: float = 180.0) -> Color:
	var ratio := clampf(absf(velocidad_actual) / maxf(vel_max, 1.0), 0.0, 1.0) if is_finite(velocidad_actual) else 0.0
	if ratio < 0.35:
		return Color(0.20, 0.55, 0.98, 0.92).lerp(Color(0.24, 0.90, 0.45, 0.92), ratio / 0.35)
	if ratio < 0.72:
		return Color(0.24, 0.90, 0.45, 0.92).lerp(Color(0.98, 0.68, 0.14, 0.92), (ratio - 0.35) / 0.37)
	return Color(0.98, 0.68, 0.14, 0.92).lerp(Color(0.98, 0.28, 0.28, 0.92), (ratio - 0.72) / 0.28)


static func calcular_color_proximidad(prox_muro: float) -> Color:
	var p := clampf(prox_muro, 0.0, 1.0) if is_finite(prox_muro) else 1.0
	if p < 0.15:
		return Color(0.98, 0.22, 0.24, 0.92)
	if p < 0.45:
		return Color(0.98, 0.22, 0.24, 0.92).lerp(Color(0.98, 0.72, 0.16, 0.92), (p - 0.15) / 0.30)
	return Color(0.98, 0.72, 0.16, 0.92).lerp(Color(0.0, 0.898, 1.0, 0.92), clampf((p - 0.45) / 0.35, 0.0, 1.0))


static func calcular_color_giro(giro_cmd: float) -> Color:
	var g := clampf(absf(giro_cmd), 0.0, 1.0) if is_finite(giro_cmd) else 0.0
	return Color(0.25, 0.72, 0.86, 0.92).lerp(Color(0.95, 0.24, 0.85, 0.92), g)


func registrar_punto(
	pos_global: Vector2,
	acel_cmd: float,
	velocidad_actual: float,
	vel_max: float = 180.0,
	prox_muro: float = 1.0,
	giro_cmd: float = 0.0
) -> void:
	if not pos_global.is_finite():
		return
	if _puntos.is_empty():
		if _pos_referencia.is_finite() and pos_global.distance_to(_pos_referencia) < DISTANCIA_MIN_PUNTO:
			return
	elif pos_global.distance_to(_puntos[_puntos.size() - 1]) < DISTANCIA_MIN_PUNTO:
		return

	_puntos.append(pos_global)
	_colores_accion.append(calcular_color_accion(acel_cmd, velocidad_actual))
	_colores_velocidad.append(calcular_color_velocidad(velocidad_actual, vel_max))
	_colores_proximidad.append(calcular_color_proximidad(prox_muro))
	_colores_giro.append(calcular_color_giro(giro_cmd))
	_pos_referencia = pos_global
	_recortar_a_limite()
	if visible:
		queue_redraw()


func limpiar(pos_inicial: Vector2 = Vector2(INF, INF)) -> void:
	_puntos.clear()
	_colores_accion.clear()
	_colores_velocidad.clear()
	_colores_proximidad.clear()
	_colores_giro.clear()
	_pos_referencia = pos_inicial if pos_inicial.is_finite() else Vector2(INF, INF)
	queue_redraw()


func obtener_puntos() -> PackedVector2Array:
	return _puntos.duplicate()


func obtener_colores() -> PackedColorArray:
	return _obtener_arreglo_activo().duplicate()


func _obtener_arreglo_activo() -> PackedColorArray:
	match modo_color:
		ModoColor.VELOCIDAD:
			return _colores_velocidad
		ModoColor.PROXIMIDAD_MURO:
			return _colores_proximidad
		ModoColor.INTENSIDAD_GIRO:
			return _colores_giro
		_:
			return _colores_accion


func _recortar_a_limite() -> void:
	var limite := clampi(longitud_maxima_estela, MIN_LONGITUD, MAX_LONGITUD)
	while _puntos.size() > limite:
		_puntos.remove_at(0)
	while _colores_accion.size() > limite:
		_colores_accion.remove_at(0)
	while _colores_velocidad.size() > limite:
		_colores_velocidad.remove_at(0)
	while _colores_proximidad.size() > limite:
		_colores_proximidad.remove_at(0)
	while _colores_giro.size() > limite:
		_colores_giro.remove_at(0)


func _draw() -> void:
	if not visible or _puntos.is_empty():
		return
	var colores_act := _obtener_arreglo_activo()
	if _puntos.size() == 1:
		var col0 := colores_act[0] if not colores_act.is_empty() else COLOR_FRENADO
		draw_circle(_puntos[0], GROSOR_ESTELA * 0.55, col0)
		return

	var total_seg := maxi(1, _puntos.size() - 1)
	for i in range(1, _puntos.size()):
		var col_seg := colores_act[i] if i < colores_act.size() else COLOR_FRENADO
		col_seg.a *= lerpf(0.20, 0.92, float(i) / float(total_seg))
		draw_line(_puntos[i - 1], _puntos[i], col_seg, GROSOR_ESTELA, true)
