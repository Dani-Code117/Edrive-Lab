class_name EvaluadorGeneralizacion
extends Node

## Evaluador rápido en escena local para:
## 1. Matriz de Generalización (5 mapas diversos x 4 perfiles físicos = 20 escenarios).
## 2. Demostración guiada de Overfitting (entrenamiento en Óvalo Clásico vs prueba en Horquilla Técnica).
## Garantiza limpieza de mundos temporales y restauración del reloj de Engine en cancelación o salida.

signal matriz_progreso(completados: int, total: int, celda: Dictionary)
signal matriz_completada(resultados: Array[Dictionary])
signal overfitting_progreso(generacion: int, total_generaciones: int, mejor: float, promedio: float, peor: float)
signal overfitting_completado(resumen: Dictionary)
signal cancelado

const RUTA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const RUTA_CHECKPOINT := "res://Assets/Escenas/Componentes/checkpoint.tscn"

const PERFILES_MATRIZ: Array[String] = ["Equilibrado", "Velocista", "Drift", "Técnico"]
const PRESETS_MATRIZ: Array[int] = [1, 40, 43] # 1x1 compacto, 7x7 horquilla ancha, 3x3+5x5 península

var _ejecutando: bool = false
var _cancelado: bool = false
var _run_id: int = 0
var _mundo_actual: Node2D = null

var _reloj_guardado: bool = false
var _tps_orig: int = 60
var _scale_orig: float = 1.0
var _max_steps_orig: int = 8


func _exit_tree() -> void:
	_run_id += 1
	_cancelado = true
	_limpiar_mundo_actual()
	_restaurar_reloj()
	_ejecutando = false


func esta_ejecutando() -> bool:
	return _ejecutando


func cancelar() -> void:
	_run_id += 1
	_cancelado = true
	_limpiar_mundo_actual()
	_restaurar_reloj()
	if _ejecutando:
		_ejecutando = false
		cancelado.emit()


static func obtener_mapas_matriz() -> Array[Dictionary]:
	var mapas: Array[Dictionary] = []

	var ovalo := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
	ovalo["ancho_pista"] = 48.0
	mapas.append(ovalo)

	var horquilla := ArquetiposPista.obtener_arquetipo(ArquetiposPista.HORQUILLA_TECNICA, 16)
	horquilla["ancho_pista"] = 48.0
	mapas.append(horquilla)

	for preset_id: int in PRESETS_MATRIZ:
		var ruta := MapaPreset.ruta_para_id(preset_id)
		var agregado := false
		if ResourceLoader.exists(ruta):
			var rec := ResourceLoader.load(ruta) as MapaPreset
			if rec != null:
				var dic := rec.a_diccionario_circuito()
				if bool(dic.get("validacion", {}).get("valido", false)):
					mapas.append(dic)
					agregado = true
		if not agregado:
			var respaldo := ArquetiposPista.obtener_arquetipo(ArquetiposPista.S_ENLAZADAS, 16)
			respaldo["ancho_pista"] = 48.0
			mapas.append(respaldo)

	return mapas


static func obtener_perfil_vehiculo(nombre_perfil: String) -> Dictionary:
	var perfiles := {
		"Equilibrado": {"velocidad_maxima": 0.50, "aceleracion": 0.50, "frenado": 0.50, "control": 0.50, "agarre": 0.50},
		"Velocista": {"velocidad_maxima": 0.95, "aceleracion": 0.85, "frenado": 0.55, "control": 0.40, "agarre": 0.40},
		"Drift": {"velocidad_maxima": 0.75, "aceleracion": 0.85, "frenado": 0.55, "control": 0.85, "agarre": 0.25},
		"Técnico": {"velocidad_maxima": 0.60, "aceleracion": 0.70, "frenado": 0.90, "control": 0.90, "agarre": 0.90},
	}
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var ds: Node = (ml as SceneTree).root.get_node_or_null("DatosSimulacion")
		if ds != null and "ARQUETIPOS_VEHICULO" in ds:
			var dic_ds: Variant = ds.get("ARQUETIPOS_VEHICULO")
			if dic_ds is Dictionary and (dic_ds as Dictionary).has(nombre_perfil):
				return ((dic_ds as Dictionary)[nombre_perfil] as Dictionary).duplicate(true)
	return (perfiles.get(nombre_perfil, perfiles["Equilibrado"]) as Dictionary).duplicate(true)


static func construir_circuito_desde_datos() -> Dictionary:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return {}
	var ds: Node = (ml as SceneTree).root.get_node_or_null("DatosSimulacion")
	if ds == null:
		return {}

	var celdas_var: Variant = ds.get("celdas_asfalto")
	if not (celdas_var is Dictionary) or (celdas_var as Dictionary).is_empty():
		return {}
	var celdas: Dictionary = (celdas_var as Dictionary).duplicate()
	var tiene_meta := bool(ds.get("tiene_meta"))
	var celda_meta: Vector2i = ds.get("celda_meta")
	var tam_celda := int(ds.get("TAMANIO_CELDA")) if "TAMANIO_CELDA" in ds else 16
	var ancho_pista := float(ds.get("ancho_pista")) if "ancho_pista" in ds else 48.0
	var validacion := GeneradorCheckpoints.validar_y_generar(celdas, celda_meta, tiene_meta, tam_celda)
	if not bool(validacion.get("valido", false)):
		return {}

	return {
		"id": 0,
		"clave": "pista_editor",
		"nombre": "Pista del Editor",
		"celdas": celdas,
		"celda_meta": celda_meta,
		"tam_celda": tam_celda,
		"ancho_pista": ancho_pista,
		"validacion": validacion,
	}


static func resolver_red_neuronal(fuente: Variant) -> RedNeuronal:
	if fuente is RedNeuronal:
		return (fuente as RedNeuronal).clonar()
	if fuente is CerebroEntrenado:
		var c := fuente as CerebroEntrenado
		if c.es_valido():
			return RedNeuronal.new(c)
	if fuente is int:
		return RedNeuronal.cargar_nivel_o_fallback(int(fuente))
	return RedNeuronal.cargar_nivel_o_fallback(10)


func ejecutar_matriz_generalizacion(fuente_cerebro: Variant, max_ticks: int = 1100) -> Array[Dictionary]:
	var resultados: Array[Dictionary] = []
	if _ejecutando or not is_inside_tree() or get_tree() == null:
		return resultados

	_ejecutando = true
	_cancelado = false
	_run_id += 1
	var mi_run_id := _run_id
	_guardar_y_acelerar_reloj()

	var red_base := resolver_red_neuronal(fuente_cerebro)
	var mapas := obtener_mapas_matriz()
	var total := mapas.size() * PERFILES_MATRIZ.size()
	var completados := 0

	for mapa: Dictionary in mapas:
		if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
			break

		var redes: Array[RedNeuronal] = []
		var configs: Array[Dictionary] = []
		for perfil_nombre: String in PERFILES_MATRIZ:
			redes.append(red_base.clonar())
			var p := obtener_perfil_vehiculo(perfil_nombre)
			p["nombre"] = "%s (%s)" % [str(mapa.get("nombre", "Mapa")), perfil_nombre]
			p["color"] = Color.CYAN
			p["nivel_ia"] = 10
			p["es_humano"] = false
			configs.append(p)

		var stats := await _evaluar_grupo_en_circuito(redes, configs, mapa, max_ticks)
		if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
			break

		var total_cps: int = (mapa.get("validacion", {}).get("checkpoints", []) as Array).size()
		for i in range(PERFILES_MATRIZ.size()):
			var st: Dictionary = stats[i] if i < stats.size() else {}
			var vueltas_comp := int(st.get("vueltas_completadas", 0))
			var cps := int(st.get("checkpoints", 0))
			var chocado := bool(st.get("chocado", true))
			var vel_media := float(st.get("vel_media", 0.0))

			var estado := "Chocado"
			if vueltas_comp >= 1:
				estado = "Completado"
			elif not chocado and cps > 0:
				estado = "Parcial"
			elif cps >= maxi(3, int(ceil(float(total_cps) * 0.45))):
				estado = "Parcial"

			var celda := {
				"mapa_nombre": str(mapa.get("nombre", "Mapa")),
				"mapa_clave": str(mapa.get("clave", "")),
				"vehiculo_nombre": PERFILES_MATRIZ[i],
				"estado": estado,
				"checkpoints": cps,
				"total_checkpoints": total_cps,
				"vueltas": int(st.get("vueltas", 1)),
				"vueltas_completadas": vueltas_comp,
				"velocidad_promedio": vel_media,
				"chocado": chocado,
				"motivo": str(st.get("motivo", "")),
				"fitness": float(st.get("fitness", 0.0)),
			}
			resultados.append(celda)
			completados += 1
			matriz_progreso.emit(completados, total, celda)

	var fue_cancelado := _cancelado or _run_id != mi_run_id
	if _run_id == mi_run_id:
		_limpiar_mundo_actual()
		_restaurar_reloj()
		_ejecutando = false

	if not fue_cancelado and is_instance_valid(self) and is_inside_tree():
		matriz_completada.emit(resultados)
	return resultados


func ejecutar_demo_overfitting(opciones: Dictionary = {}) -> Dictionary:
	if _ejecutando or not is_inside_tree() or get_tree() == null:
		return {}

	_ejecutando = true
	_cancelado = false
	_run_id += 1
	var mi_run_id := _run_id
	_guardar_y_acelerar_reloj()

	var tam_pob := clampi(int(opciones.get("tamano_poblacion", 18)), 8, 40)
	var generaciones := clampi(int(opciones.get("generaciones", 15)), 3, 40)
	var max_ticks := clampi(int(opciones.get("max_ticks", 900)), 300, 1800)
	var elitismo := clampi(int(opciones.get("elitismo", 2)), 1, tam_pob)
	var tasa_mut := clampf(float(opciones.get("tasa_mutacion", 0.16)), 0.01, 0.8)
	var sigma := clampf(float(opciones.get("sigma", 0.32)), 0.02, 1.5)
	var semilla := int(opciones.get("semilla", 202642))

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla

	var circuito_train := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
	circuito_train["ancho_pista"] = 48.0
	var circuito_test := ArquetiposPista.obtener_arquetipo(ArquetiposPista.HORQUILLA_TECNICA, 16)
	circuito_test["ancho_pista"] = 48.0

	var poblacion: Array[RedNeuronal] = []
	for i in range(tam_pob):
		var red := RedNeuronal.new()
		red.inicializar_aleatorio(semilla + i * 23, 0.75)
		if i % 2 == 0:
			red.sesgos_salida[0] = rng.randf_range(0.25, 0.75)
		poblacion.append(red)

	var cfg_base := {
		"nombre": "DemoOverfitting",
		"color": Color.CYAN,
		"velocidad_maxima": 0.70,
		"aceleracion": 0.70,
		"frenado": 0.70,
		"control": 0.70,
		"agarre": 0.70,
		"nivel_ia": 1,
		"es_humano": false,
	}
	var cfgs: Array[Dictionary] = []
	for _i in range(tam_pob):
		cfgs.append(cfg_base.duplicate(true))

	var hist_mejor := PackedFloat32Array()
	var hist_prom := PackedFloat32Array()
	var hist_peor := PackedFloat32Array()
	var mejor_global: RedNeuronal = poblacion[0].clonar()
	var mejor_fit_global := -1.0

	for gen in range(generaciones):
		if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
			break

		var stats := await _evaluar_grupo_en_circuito(poblacion, cfgs, circuito_train, max_ticks)
		if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
			break

		var fitnesses := PackedFloat64Array()
		fitnesses.resize(tam_pob)
		var mejor_g := -INF
		var peor_g := INF
		var suma_g := 0.0
		var idx_mejor := 0

		for i in range(tam_pob):
			var fit := float(stats[i].get("fitness", 0.0)) if i < stats.size() else 0.0
			fitnesses[i] = fit
			suma_g += fit
			if fit > mejor_g:
				mejor_g = fit
				idx_mejor = i
			if fit < peor_g:
				peor_g = fit

		var prom_g := suma_g / float(maxi(1, tam_pob))
		if mejor_g > mejor_fit_global:
			mejor_fit_global = mejor_g
			mejor_global = poblacion[idx_mejor].clonar()

		hist_mejor.append(mejor_g)
		hist_prom.append(prom_g)
		hist_peor.append(peor_g)
		overfitting_progreso.emit(gen + 1, generaciones, mejor_g, prom_g, peor_g)

		if gen < generaciones - 1:
			poblacion = EntrenadorGenetico.evolucionar_generacion(poblacion, fitnesses, rng, elitismo, tasa_mut, sigma)

	var resumen := {}
	if not _cancelado and _run_id == mi_run_id and is_instance_valid(self) and is_inside_tree():
		var eval_train := await _evaluar_grupo_en_circuito([mejor_global.clonar()], [cfg_base], circuito_train, 1200)
		var eval_test: Array[Dictionary] = []
		if not _cancelado and _run_id == mi_run_id and is_instance_valid(self) and is_inside_tree():
			eval_test = await _evaluar_grupo_en_circuito([mejor_global.clonar()], [cfg_base], circuito_test, 1200)

		if not _cancelado and _run_id == mi_run_id and is_instance_valid(self) and is_inside_tree():
			var st_train: Dictionary = eval_train[0] if not eval_train.is_empty() else {}
			var st_test: Dictionary = eval_test[0] if not eval_test.is_empty() else {}
			var train_score := float(st_train.get("fitness", 0.0))
			var test_score := float(st_test.get("fitness", 0.0))
			var brecha := train_score - test_score
			var brecha_pct := (brecha / maxf(1.0, train_score)) * 100.0
			var rec_camp := mejor_global.exportar_a_recurso(
				5,
				"Especialista Óvalo (Demo Overfitting)",
				"Entrenado exclusivamente en Óvalo Clásico (%d gen). Evaluado también en Horquilla Técnica." % generaciones,
				train_score
			)
			resumen = {
				"train_nombre": "Óvalo Clásico (Entrenamiento)",
				"test_nombre": "Horquilla Técnica (Prueba Nueva)",
				"train_score": train_score,
				"test_score": test_score,
				"brecha": brecha,
				"brecha_porcentaje": brecha_pct,
				"train_stats": st_train,
				"test_stats": st_test,
				"campeon": rec_camp,
				"historial": {
					"mejores": hist_mejor,
					"promedios": hist_prom,
					"peores": hist_peor,
				},
			}

	var fue_cancelado := _cancelado or _run_id != mi_run_id
	if _run_id == mi_run_id:
		_limpiar_mundo_actual()
		_restaurar_reloj()
		_ejecutando = false

	if not fue_cancelado and not resumen.is_empty() and is_instance_valid(self) and is_inside_tree():
		overfitting_completado.emit(resumen)
	return resumen


func _evaluar_grupo_en_circuito(
	redes: Array,
	configs: Array,
	circuito: Dictionary,
	max_ticks: int
) -> Array[Dictionary]:
	var salida: Array[Dictionary] = []
	var mi_run_id := _run_id
	if _cancelado or not is_instance_valid(self) or not is_inside_tree() or get_tree() == null or get_tree().root == null:
		return salida

	var validacion: Dictionary = circuito.get("validacion", {})
	if not bool(validacion.get("valido", false)):
		return salida

	_limpiar_mundo_actual()

	var cps: Array[Vector2i] = validacion["checkpoints"]
	var eje_activo: Array[Vector2i] = validacion.get("eje_central", [] as Array[Vector2i])
	var radios_activos: Array[float] = validacion.get("radios_eje", [] as Array[float])
	var ancho_activo := float(circuito.get("ancho_pista", 48.0))
	var tam := float(circuito.get("tam_celda", 16))
	var pos_salida := Vector2(circuito["celda_meta"]) * tam + Vector2.ONE * (tam * 0.5)
	var rot_salida := float(validacion["rotacion_salida"])
	if not cps.is_empty():
		var pos_cp0 := Vector2(cps[0]) * tam + Vector2.ONE * (tam * 0.5)
		rot_salida = (pos_cp0 - pos_salida).angle()

	var mundo := Node2D.new()
	mundo.name = "MundoEvaluacionEducativa"
	get_tree().root.add_child(mundo)
	_mundo_actual = mundo

	var pista_node := Node2D.new()
	pista_node.name = "PistaEval"
	mundo.add_child(pista_node)
	ConstructorPista.construir_pista_suave(pista_node, circuito["celdas"], true)

	var escena_cp := ResourceLoader.load(RUTA_CHECKPOINT) as PackedScene
	var posiciones_cp: Array[Vector2] = []
	for i in range(cps.size()):
		var pos_cp := Vector2(cps[i]) * tam + Vector2.ONE * (tam * 0.5)
		posiciones_cp.append(pos_cp)
		var cp_node := escena_cp.instantiate() as CheckpointArea
		cp_node.id_checkpoint = i
		cp_node.position = pos_cp
		var idx_eje := eje_activo.find(cps[i])
		var radio_local := float(radios_activos[idx_eje]) if idx_eje >= 0 and idx_eje < radios_activos.size() else 0.0
		var radio_cp := clampf(maxf(radio_local, ancho_activo * 0.5) + 2.0, 16.0, 56.0)
		var col_shape := cp_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col_shape != null:
			var forma := CircleShape2D.new()
			forma.radius = radio_cp
			col_shape.shape = forma
		mundo.add_child(cp_node)

	var escena_car := ResourceLoader.load(RUTA_VEHICULO) as PackedScene
	var coches: Array[VehiculoAgente] = []
	var prev_pos: Array[Vector2] = []
	var cps_packed := PackedVector2Array(posiciones_cp)

	for i in range(redes.size()):
		var car := escena_car.instantiate() as VehiculoAgente
		car.mostrar_sensores = false
		car.mostrar_estela = false
		mundo.add_child(car)
		var cfg: Dictionary = configs[i] if i < configs.size() else {}
		car.configurar(cfg)
		car.posiciones_checkpoints = cps_packed
		car.cerebro = redes[i]
		car.reiniciar_estado(pos_salida, rot_salida, cps.size())
		coches.append(car)
		prev_pos.append(pos_salida)

	var stepper := _StepperEdu.new()
	stepper.inicializar(coches, prev_pos, max_ticks)
	mundo.add_child(stepper)

	if not stepper.terminado:
		await stepper.evaluacion_completada

	if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
		if _run_id == mi_run_id:
			_limpiar_mundo_actual()
		return salida

	for i in range(coches.size()):
		var car := coches[i]
		var dist_i: float = stepper.distancias[i]
		var ticks_i: int = stepper.ticks_vivos[i]
		var siguiente_cp := (car.ultimo_checkpoint + 1) % maxi(1, cps.size())
		var dist_sig := car.global_position.distance_to(posiciones_cp[siguiente_cp]) if not posiciones_cp.is_empty() else 0.0
		var progreso_cp := 1.0 - clampf(dist_sig / 200.0, 0.0, 1.0)
		var fit := EntrenadorGenetico.calcular_fitness(
			car.checkpoints_cruzados,
			car.vuelta_actual,
			progreso_cp,
			dist_i,
			ticks_i,
			car.esta_chocado
		)
		var duracion_s := float(maxi(1, ticks_i)) / 60.0
		salida.append({
			"fitness": fit,
			"checkpoints": car.checkpoints_cruzados,
			"vueltas": car.vuelta_actual,
			"vueltas_completadas": maxi(0, car.vuelta_actual - 1),
			"ticks_primera_vuelta": stepper.ticks_primera_vuelta[i],
			"distancia": dist_i,
			"ticks_vivos": ticks_i,
			"vel_media": dist_i / duracion_s,
			"chocado": car.esta_chocado,
			"motivo": car.motivo_choque,
		})

	if _run_id == mi_run_id:
		_limpiar_mundo_actual()
	if is_inside_tree() and get_tree() != null:
		await get_tree().process_frame
	if _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree():
		return []
	return salida


func _limpiar_mundo_actual() -> void:
	if _mundo_actual != null and is_instance_valid(_mundo_actual):
		_mundo_actual.queue_free()
	_mundo_actual = null


func _guardar_y_acelerar_reloj() -> void:
	if not _reloj_guardado:
		_tps_orig = Engine.physics_ticks_per_second
		_scale_orig = Engine.time_scale
		_max_steps_orig = Engine.max_physics_steps_per_frame
		_reloj_guardado = true
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240


func _restaurar_reloj() -> void:
	if _reloj_guardado:
		Engine.physics_ticks_per_second = _tps_orig
		Engine.time_scale = _scale_orig
		Engine.max_physics_steps_per_frame = _max_steps_orig
		_reloj_guardado = false


class _StepperEdu extends Node:
	signal evaluacion_completada

	var coches: Array[VehiculoAgente] = []
	var prev_pos: Array[Vector2] = []
	var distancias: Array[float] = []
	var ticks_vivos: Array[int] = []
	var ticks_primera_vuelta: Array[int] = []
	var max_ticks: int = 1100
	var tick_actual: int = 0
	var terminado: bool = false

	func inicializar(p_coches: Array[VehiculoAgente], p_prev_pos: Array[Vector2], p_max_ticks: int) -> void:
		coches = p_coches
		prev_pos = p_prev_pos
		max_ticks = p_max_ticks
		var n := coches.size()
		distancias.resize(n)
		distancias.fill(0.0)
		ticks_vivos.resize(n)
		ticks_vivos.fill(0)
		ticks_primera_vuelta.resize(n)
		ticks_primera_vuelta.fill(-1)

	func _physics_process(_delta: float) -> void:
		if terminado:
			return
		tick_actual += 1
		var alguno_vivo := false
		for i in range(coches.size()):
			var car := coches[i]
			if not car.esta_chocado:
				alguno_vivo = true
				ticks_vivos[i] += 1
				var d := car.global_position.distance_to(prev_pos[i])
				if is_finite(d):
					distancias[i] += d
				prev_pos[i] = car.global_position
				if car.vuelta_actual >= 2 and ticks_primera_vuelta[i] < 0:
					ticks_primera_vuelta[i] = tick_actual
		if not alguno_vivo or tick_actual >= max_ticks:
			terminado = true
			set_physics_process(false)
			evaluacion_completada.emit()
