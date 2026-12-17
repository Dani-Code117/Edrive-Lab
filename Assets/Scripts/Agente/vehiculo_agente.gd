class_name VehiculoAgente
extends CharacterBody2D

## Agente vehículo con 14 sensores RayCast2D (11 frontales + 3 traseros), físicas personalizables
## (velocidad máxima, aceleración, frenado, control y agarre) y control de vueltas.

signal chocado(vehiculo: VehiculoAgente, motivo: String)
signal checkpoint_alcanzado(vehiculo: VehiculoAgente, id_checkpoint: int, vuelta: int)

const ANGULOS_SENSORES: Array[float] = [
	-90.0, -60.0, -40.0, -25.0, -12.0, 0.0, 12.0, 25.0, 40.0, 60.0, 90.0,
	-135.0, 180.0, 135.0,
]
const NUM_SENSORES: int = 14
const NUM_ENTRADAS_IA: int = 18 # 14 RayCast2D + 2 Brújula CP (cos, sin) + 2 Estado (vel, mem_acel)
const LONGITUD_RAYO: float = 160.0
const VEL_MAX_REFERENCIA: float = 180.0
const RUTA_SPRITE_COCHE := "res://Assets/Sprites/coche_base.png"

var _sincronizando_modo_humano: bool = false

@export var control_manual: bool = false:
	set(value):
		control_manual = value
		if not _sincronizando_modo_humano:
			_sincronizando_modo_humano = true
			es_humano = value
			_sincronizando_modo_humano = false

@export var es_humano: bool = false:
	set(value):
		es_humano = value
		if not _sincronizando_modo_humano:
			_sincronizando_modo_humano = true
			control_manual = value
			_sincronizando_modo_humano = false

@export var mostrar_sensores: bool = true
@export var mostrar_estela: bool = true:
	set(value):
		mostrar_estela = value
		_sincronizar_estela_config()

@export_range(10, 600, 1) var longitud_maxima_estela: int = 120:
	set(value):
		longitud_maxima_estela = clampi(value, 10, 600)
		_sincronizar_estela_config()

@export var longitud_rayo: float = LONGITUD_RAYO
@export var tiempo_max_sin_checkpoint: float = 4.0
@export_range(0.0, 0.5, 0.01) var ruido_sensores: float = 0.0:
	set(value):
		ruido_sensores = clampf(value, 0.0, 0.5) if is_finite(value) else 0.0

var nombre_vehiculo: String = "Vehículo"
var color_vehiculo: Color = Color.WHITE
var nivel_ia: int = 1

# Atributos normalizados (0.0 a 1.0)
var attr_velocidad_maxima: float = 0.7
var attr_aceleracion: float = 0.7
var attr_frenado: float = 0.7
var attr_control: float = 0.7
var attr_agarre: float = 0.7

# Parámetros físicos derivados
var vel_max: float = 260.0
var tasa_aceleracion: float = 320.0
var tasa_frenado: float = 400.0
var vel_rotacion: float = 3.6
var factor_agarre: float = 7.0

# Estado en carrera
var esta_chocado: bool = false
var motivo_choque: String = ""
var velocidad_actual: float = 0.0
var ultimo_checkpoint: int = -1
var total_checkpoints: int = 0
var checkpoints_cruzados: int = 0
var vuelta_actual: int = 1
var tiempo_sin_checkpoint: float = 0.0

var lecturas_sensores: PackedFloat64Array = PackedFloat64Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
var ultimas_entradas_ia: PackedFloat64Array = _crear_entradas_iniciales()
var posiciones_checkpoints: PackedVector2Array = PackedVector2Array()
var ultima_aceleracion_ia: float = 0.0
var ultimo_giro_ia: float = 0.0

## Opcional: instancia de RedNeuronal asignada en Fase 4.
var cerebro: Variant = null

@onready var sprite: Sprite2D = $SpriteCoche
@onready var nodo_sensores: Node2D = $Sensores
@onready var dibujo_sensores: Node2D = $DibujoSensores
@onready var estela_telemetrica: EstelaTelemetrica = get_node_or_null("EstelaTelemetrica") as EstelaTelemetrica
var _rayos: Array[RayCast2D] = []
var _frame_ultimo_reinicio: int = -100
var _pos_ultimo_reinicio: Vector2 = Vector2.ZERO
var _ultima_proximidad_muro: float = 1.0
var _rng_ruido: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng_ruido.randomize()
	_configurar_sprite()
	_configurar_rayos()
	_recalcular_fisicas()
	_sincronizar_estela_config()
	dibujo_sensores.draw.connect(_on_dibujo_sensores_draw)


func configurar(cfg: Dictionary) -> void:
	nombre_vehiculo = str(cfg.get("nombre", "Vehículo"))
	var raw_color: Variant = cfg.get("color", Color.WHITE)
	color_vehiculo = raw_color if raw_color is Color else Color.WHITE
	nivel_ia = int(roundf(_sanitizar_float(cfg.get("nivel_ia", 1), 1.0, 10.0, 1.0)))

	if cfg.has("es_humano"):
		es_humano = _sanitizar_bool(cfg.get("es_humano", false))
	elif cfg.has("control_manual"):
		es_humano = _sanitizar_bool(cfg.get("control_manual", false))
	else:
		es_humano = false

	attr_velocidad_maxima = _sanitizar_float(cfg.get("velocidad_maxima", 0.7), 0.0, 1.0, 0.7)
	attr_aceleracion = _sanitizar_float(cfg.get("aceleracion", 0.7), 0.0, 1.0, 0.7)
	attr_frenado = _sanitizar_float(cfg.get("frenado", 0.7), 0.0, 1.0, 0.7)
	attr_control = _sanitizar_float(cfg.get("control", 0.7), 0.0, 1.0, 0.7)
	attr_agarre = _sanitizar_float(cfg.get("agarre", 0.7), 0.0, 1.0, 0.7)

	_recalcular_fisicas()
	if is_node_ready() and sprite != null:
		sprite.modulate = color_vehiculo


func reiniciar_estado(pos: Vector2, rot: float, cant_checkpoints: int = 0) -> void:
	global_position = pos if pos.is_finite() else Vector2.ZERO
	rotation = rot if is_finite(rot) else 0.0
	_frame_ultimo_reinicio = Engine.get_physics_frames()
	_pos_ultimo_reinicio = global_position
	velocity = Vector2.ZERO
	velocidad_actual = 0.0
	esta_chocado = false
	motivo_choque = ""
	ultimo_checkpoint = -1
	total_checkpoints = cant_checkpoints
	checkpoints_cruzados = 0
	vuelta_actual = 1
	tiempo_sin_checkpoint = 0.0
	ultima_aceleracion_ia = 0.0
	ultimo_giro_ia = 0.0
	_ultima_proximidad_muro = 1.0
	if lecturas_sensores.size() != ANGULOS_SENSORES.size():
		lecturas_sensores.resize(ANGULOS_SENSORES.size())
	lecturas_sensores.fill(1.0)
	ultimas_entradas_ia = _construir_entradas_ia()
	if estela_telemetrica != null and is_instance_valid(estela_telemetrica):
		estela_telemetrica.limpiar(global_position)
	_sincronizar_estela_config()
	if sprite != null:
		sprite.modulate = color_vehiculo


func registrar_checkpoint(id_cp: int) -> void:
	if esta_chocado or total_checkpoints <= 0:
		return

	# Ignorar callbacks rezagados de PhysicsServer2D::flush_queries() tras teletransportar al reiniciar.
	var frames_desde_reinicio := Engine.get_physics_frames() - _frame_ultimo_reinicio
	if frames_desde_reinicio >= 1 and frames_desde_reinicio <= 2 and global_position.distance_to(_pos_ultimo_reinicio) < 2.0:
		var cp_area := _buscar_checkpoint_area(id_cp)
		if cp_area != null:
			var col := cp_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if col != null and col.shape is CircleShape2D:
				var radio := (col.shape as CircleShape2D).radius * maxf(cp_area.global_scale.x, cp_area.global_scale.y)
				if cp_area.global_position.distance_to(global_position) > radio + 4.8:
					return

	var esperado := (ultimo_checkpoint + 1) % total_checkpoints
	if id_cp == esperado:
		if id_cp == 0 and ultimo_checkpoint != -1:
			vuelta_actual += 1
		ultimo_checkpoint = id_cp
		checkpoints_cruzados += 1
		tiempo_sin_checkpoint = 0.0
		checkpoint_alcanzado.emit(self, id_cp, vuelta_actual)


func _buscar_checkpoint_area(id_cp: int) -> CheckpointArea:
	var padre := get_parent()
	if padre == null:
		return null
	var raices: Array[Node] = [padre]
	if padre.get_parent() != null:
		raices.append(padre.get_parent())
	for raiz in raices:
		for hijo in raiz.get_children():
			if hijo is CheckpointArea and (hijo as CheckpointArea).id_checkpoint == id_cp:
				return hijo as CheckpointArea
			if hijo.name == "Checkpoints":
				for cp_hijo in hijo.get_children():
					if cp_hijo is CheckpointArea and (cp_hijo as CheckpointArea).id_checkpoint == id_cp:
						return cp_hijo as CheckpointArea
	return null


func _recalcular_fisicas() -> void:
	vel_max = lerpf(65.0, 180.0, attr_velocidad_maxima)
	tasa_aceleracion = lerpf(60.0, 240.0, attr_aceleracion)
	tasa_frenado = lerpf(75.0, 310.0, attr_frenado)
	vel_rotacion = lerpf(2.0, 5.2, attr_control)
	factor_agarre = lerpf(2.0, 12.0, attr_agarre)


func _configurar_sprite() -> void:
	if ResourceLoader.exists(RUTA_SPRITE_COCHE):
		sprite.texture = load(RUTA_SPRITE_COCHE)
	elif sprite.texture == null:
		sprite.texture = _generar_textura_coche()
	sprite.scale = Vector2(8.0 / 24.0, 8.0 / 24.0)
	sprite.modulate = color_vehiculo


func _configurar_rayos() -> void:
	_rayos.clear()
	for hijo in nodo_sensores.get_children():
		if hijo is RayCast2D:
			_rayos.append(hijo)

	var dist_rayo := _obtener_longitud_rayo()
	if _rayos.is_empty():
		for i in range(ANGULOS_SENSORES.size()):
			var rayo := RayCast2D.new()
			rayo.name = "Ray%d" % i
			nodo_sensores.add_child(rayo)
			_rayos.append(rayo)

	for i in range(_rayos.size()):
		var rayo := _rayos[i]
		if i < ANGULOS_SENSORES.size():
			rayo.target_position = Vector2.RIGHT.rotated(deg_to_rad(ANGULOS_SENSORES[i])) * dist_rayo
		rayo.enabled = true
		rayo.collision_mask = 1 # Layer 1: Muros_Pasto
		rayo.collide_with_areas = false
		rayo.collide_with_bodies = true


func _physics_process(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		return

	if not global_position.is_finite():
		global_position = Vector2.ZERO
	if not is_finite(rotation):
		rotation = 0.0
	if not is_finite(velocidad_actual):
		velocidad_actual = 0.0
	if not velocity.is_finite():
		velocity = Vector2.ZERO

	_actualizar_sensores()

	if mostrar_sensores:
		dibujo_sensores.visible = true
		dibujo_sensores.queue_redraw()
	else:
		dibujo_sensores.visible = false

	if esta_chocado:
		return

	if total_checkpoints > 0 and not (es_humano or control_manual):
		if not is_finite(tiempo_sin_checkpoint) or tiempo_sin_checkpoint < 0.0:
			tiempo_sin_checkpoint = 0.0
		tiempo_sin_checkpoint += delta
		var max_sin_cp := tiempo_max_sin_checkpoint if (is_finite(tiempo_max_sin_checkpoint) and tiempo_max_sin_checkpoint >= 0.0) else 4.0
		if tiempo_sin_checkpoint >= max_sin_cp:
			_marcar_chocado("Atascado")
			return
	elif es_humano or control_manual:
		tiempo_sin_checkpoint = 0.0

	var entradas_tick := _construir_entradas_ia()
	ultimas_entradas_ia = entradas_tick

	var comandos := _obtener_comandos(entradas_tick)
	var acel_cmd: float = comandos.x
	var giro_cmd: float = comandos.y
	ultima_aceleracion_ia = acel_cmd
	ultimo_giro_ia = giro_cmd

	if acel_cmd > 0.05:
		velocidad_actual = move_toward(velocidad_actual, acel_cmd * vel_max, tasa_aceleracion * delta)
	elif acel_cmd < -0.05:
		# Frenado activo / reversa suave en modo manual
		velocidad_actual = move_toward(velocidad_actual, acel_cmd * vel_max * 0.4, tasa_frenado * delta)
	else:
		velocidad_actual = move_toward(velocidad_actual, 0.0, tasa_frenado * delta)

	if not (es_humano or control_manual) or absf(velocidad_actual) > 0.01:
		rotation += giro_cmd * vel_rotacion * delta

	var vel_objetivo := transform.x * velocidad_actual
	velocity = velocity.lerp(vel_objetivo, clampf(factor_agarre * delta, 0.0, 1.0))

	move_and_slide()
	if estela_telemetrica != null and is_instance_valid(estela_telemetrica):
		estela_telemetrica.registrar_punto(global_position, acel_cmd, velocidad_actual, vel_max, _ultima_proximidad_muro, giro_cmd)
	if get_slide_collision_count() > 0:
		_marcar_chocado("Chocado")


func _obtener_longitud_rayo() -> float:
	return _sanitizar_float(longitud_rayo, 10.0, 2000.0, LONGITUD_RAYO)


func _actualizar_sensores() -> void:
	var dist_rayo := _obtener_longitud_rayo()
	var min_prox := 1.0
	for i in range(mini(_rayos.size(), ANGULOS_SENSORES.size())):
		var rayo := _rayos[i]
		rayo.force_raycast_update()
		var lectura := 1.0
		if rayo.is_colliding():
			var dist := global_position.distance_to(rayo.get_collision_point())
			lectura = _sanitizar_float(dist / dist_rayo, 0.0, 1.0, 1.0)
		min_prox = minf(min_prox, lectura)
		if ruido_sensores > 0.0:
			var delta_ruido := _rng_ruido.randfn(0.0, ruido_sensores)
			if is_finite(delta_ruido):
				lectura = clampf(lectura + delta_ruido, 0.0, 1.0)
		lecturas_sensores[i] = lectura
	_ultima_proximidad_muro = min_prox


func _obtener_comandos(entradas_ia: PackedFloat64Array = PackedFloat64Array()) -> Vector2:
	if es_humano or control_manual:
		var empuje_adelante := maxf(
			1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0,
			Input.get_action_strength("ui_up")
		)
		var empuje_atras := maxf(
			1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0,
			Input.get_action_strength("ui_down")
		)
		var acel := empuje_adelante - empuje_atras

		var giro_der := maxf(
			1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0,
			Input.get_action_strength("ui_right")
		)
		var giro_izq := maxf(
			1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0,
			Input.get_action_strength("ui_left")
		)
		var giro := giro_der - giro_izq
		return Vector2(_sanitizar_float(acel, -1.0, 1.0, 0.0), _sanitizar_float(giro, -1.0, 1.0, 0.0))

	if cerebro != null and cerebro.has_method("evaluar"):
		var entradas_eval := entradas_ia if entradas_ia.size() == NUM_ENTRADAS_IA else _construir_entradas_ia()
		var salida: Variant = cerebro.evaluar(entradas_eval)
		if (salida is PackedFloat64Array or salida is PackedFloat32Array or salida is Array) and salida.size() >= 2:
			return Vector2(
				_sanitizar_float(salida[0], -1.0, 1.0, 0.0),
				_sanitizar_float(salida[1], -1.0, 1.0, 0.0)
			)

	return Vector2.ZERO


static func _crear_entradas_iniciales() -> PackedFloat64Array:
	var arr := PackedFloat64Array()
	arr.resize(NUM_ENTRADAS_IA)
	arr.fill(1.0)
	arr[15] = 0.5
	arr[16] = 0.5
	arr[17] = 0.5
	return arr


func _sanitizar_bool(valor: Variant) -> bool:
	if valor is bool:
		return valor
	if valor is int:
		return valor != 0
	return false


func _sincronizar_estela_config() -> void:
	var nodo_estela: EstelaTelemetrica = estela_telemetrica
	if nodo_estela == null:
		nodo_estela = get_node_or_null("EstelaTelemetrica") as EstelaTelemetrica
	if nodo_estela == null or not is_instance_valid(nodo_estela):
		return
	nodo_estela.mostrar_estela = mostrar_estela
	nodo_estela.longitud_maxima_estela = clampi(longitud_maxima_estela, 10, 600)


func _construir_entradas_ia() -> PackedFloat64Array:
	var entradas := PackedFloat64Array()
	entradas.resize(NUM_ENTRADAS_IA)
	for i in range(NUM_SENSORES):
		entradas[i] = lecturas_sensores[i] if i < lecturas_sensores.size() else 1.0

	# Brújula al siguiente checkpoint: (cos(ang_rel)+1)*0.5, (sin(ang_rel)+1)*0.5
	var cp_cos := 1.0
	var cp_sin := 0.5
	if not posiciones_checkpoints.is_empty():
		var idx_sig := (ultimo_checkpoint + 1) % posiciones_checkpoints.size()
		var vec_cp := posiciones_checkpoints[idx_sig] - global_position
		if vec_cp.length_squared() > 1e-4:
			var ang_rel := angle_difference(rotation, vec_cp.angle())
			cp_cos = _sanitizar_float((cos(ang_rel) + 1.0) * 0.5, 0.0, 1.0, 1.0)
			cp_sin = _sanitizar_float((sin(ang_rel) + 1.0) * 0.5, 0.0, 1.0, 0.5)
	entradas[14] = cp_cos
	entradas[15] = cp_sin

	# Estado de movimiento y memoria de la acción previa
	var vel_norm := (velocidad_actual / VEL_MAX_REFERENCIA + 1.0) * 0.5
	entradas[16] = _sanitizar_float(vel_norm, 0.0, 1.0, 0.5)
	entradas[17] = _sanitizar_float((ultima_aceleracion_ia + 1.0) * 0.5, 0.0, 1.0, 0.5)
	return entradas


func _sanitizar_float(valor: Variant, min_val: float, max_val: float, defecto: float) -> float:
	var num := defecto
	if valor is float or valor is int:
		num = float(valor)
	elif valor is String and valor.is_valid_float():
		num = float(valor)
	else:
		return clampf(defecto, min_val, max_val)

	if not is_finite(num):
		return clampf(defecto, min_val, max_val)
	return clampf(num, min_val, max_val)


func _marcar_chocado(motivo: String) -> void:
	if esta_chocado:
		return
	esta_chocado = true
	motivo_choque = motivo
	velocity = Vector2.ZERO
	velocidad_actual = 0.0
	if sprite != null:
		sprite.modulate = color_vehiculo.darkened(0.55)
	chocado.emit(self, motivo)


func _on_dibujo_sensores_draw() -> void:
	if not mostrar_sensores or esta_chocado:
		return
	var dist_rayo := _obtener_longitud_rayo()
	for i in range(mini(_rayos.size(), ANGULOS_SENSORES.size())):
		var norm := _sanitizar_float(lecturas_sensores[i], 0.0, 1.0, 1.0)
		var dir := Vector2.RIGHT.rotated(deg_to_rad(ANGULOS_SENSORES[i]))
		var fin := dir * (norm * dist_rayo)
		var col := Color(1.0 - norm, norm, 0.2, 0.75)
		dibujo_sensores.draw_line(Vector2.ZERO, fin, col, 1.5)
		if norm < 0.99:
			dibujo_sensores.draw_circle(fin, 2.5, col)


func _generar_textura_coche() -> ImageTexture:
	var w := 24
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Llantas
	_pintar_rect(img, 3, 0, 5, 2, Color(0.12, 0.12, 0.14, 1.0))
	_pintar_rect(img, 3, 12, 5, 2, Color(0.12, 0.12, 0.14, 1.0))
	_pintar_rect(img, 16, 0, 5, 2, Color(0.12, 0.12, 0.14, 1.0))
	_pintar_rect(img, 16, 12, 5, 2, Color(0.12, 0.12, 0.14, 1.0))

	# Carrocería
	_pintar_rect(img, 2, 2, 20, 10, Color(0.92, 0.92, 0.92, 1.0))
	_pintar_rect(img, 22, 3, 2, 8, Color(0.84, 0.84, 0.84, 1.0))
	_pintar_rect(img, 7, 4, 8, 6, Color(0.20, 0.26, 0.34, 1.0)) # Cabina

	return ImageTexture.create_from_image(img)


func _pintar_rect(img: Image, x0: int, y0: int, rw: int, rh: int, col: Color) -> void:
	for x in range(x0, x0 + rw):
		for y in range(y0, y0 + rh):
			img.set_pixel(x, y, col)
