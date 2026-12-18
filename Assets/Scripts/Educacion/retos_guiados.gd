class_name RetosGuiados
extends Node

## Verificación automatizada para los 3 retos guiados educativos (R4.5):
## - Reto 1: Ablación sensorial en Nivel 10 (identificar los 3 sensores más críticos).
## - Reto 2: Circuito adversario (Nivel 7 falla y Nivel 10 completa >= 1 vuelta).
## - Reto 3: Ingeniería física (ajustar físicas para que Nivel 6 venza a Nivel 10).

const EvaluadorScript := preload("res://Assets/Scripts/Educacion/evaluador_generalizacion.gd")

const ETIQUETAS_ENTRADAS: Array[String] = [
	"-90° (Izq)", "-60°", "-40°", "-25°", "-12°", "0° (Frente)", "+12°", "+25°", "+40°", "+60°", "+90° (Der)",
	"-135° (Atrás Izq)", "180° (Atrás)", "+135° (Atrás Der)", "CPx (cos)", "CPy (sin)", "Velocidad", "Memoria Acel"
]

var _evaluador: Node = null
var _ejecutando: bool = false
var _cancelado: bool = false
var _run_id: int = 0


func _ready() -> void:
	_asegurar_evaluador()


func _exit_tree() -> void:
	cancelar()


func esta_ejecutando() -> bool:
	return _ejecutando


func cancelar() -> void:
	_run_id += 1
	_cancelado = true
	if _evaluador != null and is_instance_valid(_evaluador):
		_evaluador.cancelar()
		_evaluador._restaurar_reloj()
	_ejecutando = false


func _asegurar_evaluador() -> Node:
	if _evaluador == null or not is_instance_valid(_evaluador):
		_evaluador = EvaluadorScript.new()
		_evaluador.name = "EvaluadorRetos"
		add_child(_evaluador)
	return _evaluador


static func obtener_definiciones_retos() -> Array[Dictionary]:
	return [
		{
			"id": 1,
			"titulo": "Reto 1: Ablación Sensorial Crítica",
			"objetivo": "Mide qué entradas de Nivel 10 provocan mayor caída de desempeño al ser anuladas y selecciona las 3 más críticas en Óvalo Clásico.",
		},
		{
			"id": 2,
			"titulo": "Reto 2: Circuito Adversario (Nivel 7 vs Nivel 10)",
			"objetivo": "Diseña o carga un circuito donde Nivel 7 falle (< 1 vuelta o choque) pero Nivel 10 complete al menos 1 vuelta sin chocar.",
		},
		{
			"id": 3,
			"titulo": "Reto 3: Ingeniería Física (Nivel 6 vence a Nivel 10)",
			"objetivo": "Ajusta los atributos físicos del Vehículo 1 (Nivel 6) frente al Vehículo 2 (Nivel 10) para superarlo en el circuito activo.",
		},
	]


func evaluar_reto_1_ablacion(seleccion_usuario: Array = [], max_ticks: int = 900) -> Dictionary:
	if not is_inside_tree():
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "RetosGuiados no está en el árbol de escena."}
	if _ejecutando:
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Ya hay una evaluación de reto en curso."}

	_ejecutando = true
	_cancelado = false
	_run_id += 1
	var mi_run_id := _run_id

	var eval: Node = _asegurar_evaluador()
	eval._cancelado = false
	eval._guardar_y_acelerar_reloj()

	var circuito := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
	circuito["ancho_pista"] = 48.0

	var red_base := RedNeuronal.cargar_nivel_o_fallback(10)
	var cfg := {
		"nombre": "Ablacion",
		"color": Color.CYAN,
		"velocidad_maxima": 0.70,
		"aceleracion": 0.70,
		"frenado": 0.70,
		"control": 0.70,
		"agarre": 0.70,
		"nivel_ia": 10,
		"es_humano": false,
	}

	var redes: Array[RedNeuronal] = [red_base.clonar()]
	var configs: Array[Dictionary] = [cfg.duplicate(true)]
	for idx_ent in range(RedNeuronal.NUM_ENTRADAS):
		var clon := red_base.clonar()
		_aplicar_ablacion_entrada(clon, idx_ent)
		redes.append(clon)
		configs.append(cfg.duplicate(true))

	var stats: Array[Dictionary] = await eval.call("_evaluar_grupo_en_circuito", redes, configs, circuito, max_ticks)
	var interrumpido := _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree()
	if _run_id == mi_run_id:
		if is_instance_valid(eval):
			eval._restaurar_reloj()
		_ejecutando = false
	if interrumpido:
		return {"valido": false, "aprobado": false, "cancelado": true, "mensaje": "Evaluación de ablación cancelada."}
	if stats.is_empty():
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Evaluación de ablación sin resultados."}

	var base_st: Dictionary = stats[0]
	var fit_base := float(base_st.get("fitness", 0.0))
	var cps_base := int(base_st.get("checkpoints", 0))
	var base_chocado := bool(base_st.get("chocado", false))

	var ranking: Array[Dictionary] = []
	for idx_ent in range(RedNeuronal.NUM_ENTRADAS):
		var st: Dictionary = stats[idx_ent + 1] if (idx_ent + 1) < stats.size() else {}
		var fit_i := float(st.get("fitness", 0.0))
		var cps_i := int(st.get("checkpoints", 0))
		var chocado_i := bool(st.get("chocado", false))
		var caida_fit := maxf(0.0, fit_base - fit_i)
		var caida_cps := maxi(0, cps_base - cps_i)
		var penal_choque := 400.0 if (not base_chocado and chocado_i) else 0.0
		var impacto := caida_fit + float(caida_cps) * 150.0 + penal_choque
		ranking.append({
			"indice": idx_ent,
			"etiqueta": ETIQUETAS_ENTRADAS[idx_ent] if idx_ent < ETIQUETAS_ENTRADAS.size() else "E%d" % idx_ent,
			"fitness": fit_i,
			"checkpoints": cps_i,
			"chocado": chocado_i,
			"caida_fitness": caida_fit,
			"caida_checkpoints": caida_cps,
			"impacto": impacto,
		})

	ranking.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["impacto"]), float(b["impacto"])):
			return float(a["impacto"]) > float(b["impacto"])
		return int(a["indice"]) < int(b["indice"])
	)

	var top_3: Array[int] = []
	for k in range(mini(3, ranking.size())):
		top_3.append(int(ranking[k]["indice"]))

	# Permitir empates estadísticos dentro del 1% del impacto del 3.er puesto
	var umbral_empate := float(ranking[2]["impacto"]) * 0.99 if ranking.size() >= 3 else 0.0
	var aceptados: Array[int] = []
	for item: Dictionary in ranking:
		if aceptados.size() < 3 or float(item["impacto"]) >= umbral_empate:
			aceptados.append(int(item["indice"]))

	var unicos_usuario: Array[int] = []
	for s_var: Variant in seleccion_usuario:
		var s := int(s_var)
		if s >= 0 and s < RedNeuronal.NUM_ENTRADAS and not (s in unicos_usuario):
			unicos_usuario.append(s)

	var aciertos := 0
	for s: int in unicos_usuario:
		if s in aceptados:
			aciertos += 1

	var aprobado := (unicos_usuario.size() == 3 and aciertos == 3)
	var nombres_top3 := PackedStringArray()
	for idx_top: int in top_3:
		nombres_top3.append(ETIQUETAS_ENTRADAS[idx_top])

	var msg := ""
	if unicos_usuario.size() != 3:
		msg = "Análisis completado. Top 3 críticos: %s. Selecciona 3 sensores distintos para validar." % ", ".join(nombres_top3)
	elif aprobado:
		msg = "¡Reto 1 superado! Identificaste los 3 sensores más críticos (%s)." % ", ".join(nombres_top3)
	else:
		msg = "Acertaste %d/3 sensores críticos. Según la ablación en vivo, el Top 3 real es: %s." % [aciertos, ", ".join(nombres_top3)]

	return {
		"valido": true,
		"aprobado": aprobado,
		"aciertos": aciertos,
		"seleccion_usuario": unicos_usuario,
		"top_3_sensores": top_3,
		"baseline": base_st,
		"ranking": ranking,
		"mensaje": msg,
	}


func evaluar_reto_2_circuito_adversario(
	circuito_personalizado: Dictionary = {},
	max_ticks: int = 1400
) -> Dictionary:
	if not is_inside_tree():
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "RetosGuiados no está en el árbol de escena."}
	if _ejecutando:
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Ya hay una evaluación de reto en curso."}

	var circuito := circuito_personalizado
	if circuito.is_empty() or not bool(circuito.get("validacion", {}).get("valido", false)):
		circuito = EvaluadorScript.construir_circuito_desde_datos()

	if circuito.is_empty() or not bool(circuito.get("validacion", {}).get("valido", false)):
		return {
			"valido": false,
			"aprobado": false,
			"cancelado": false,
			"mensaje": "No hay un circuito válido cargado. Dibuja o carga una pista cerrada en el Editor de Mapas.",
		}

	_ejecutando = true
	_cancelado = false
	_run_id += 1
	var mi_run_id := _run_id

	var eval: Node = _asegurar_evaluador()
	eval._cancelado = false
	eval._guardar_y_acelerar_reloj()

	var red_7 := RedNeuronal.cargar_nivel_o_fallback(7)
	var red_10 := RedNeuronal.cargar_nivel_o_fallback(10)
	var cfg_base := {
		"velocidad_maxima": 0.70,
		"aceleracion": 0.70,
		"frenado": 0.70,
		"control": 0.70,
		"agarre": 0.70,
		"es_humano": false,
	}
	var c7 := cfg_base.duplicate(true)
	c7["nombre"] = "Nivel 7"
	c7["nivel_ia"] = 7
	var c10 := cfg_base.duplicate(true)
	c10["nombre"] = "Nivel 10"
	c10["nivel_ia"] = 10

	var redes: Array[RedNeuronal] = [red_7, red_10]
	var configs: Array[Dictionary] = [c7, c10]
	var stats: Array[Dictionary] = await eval.call("_evaluar_grupo_en_circuito", redes, configs, circuito, max_ticks)
	var interrumpido := _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree()
	if _run_id == mi_run_id:
		if is_instance_valid(eval):
			eval._restaurar_reloj()
		_ejecutando = false
	if interrumpido:
		return {"valido": false, "aprobado": false, "cancelado": true, "mensaje": "Evaluación cancelada."}
	if stats.size() < 2:
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Evaluación incompleta."}

	var s7: Dictionary = stats[0]
	var s10: Dictionary = stats[1]
	var n7_fallo := bool(s7.get("chocado", false)) or int(s7.get("vueltas_completadas", 0)) < 1
	var n10_completo := (not bool(s10.get("chocado", true))) and int(s10.get("vueltas_completadas", 0)) >= 1
	var aprobado := n7_fallo and n10_completo

	var msg := ""
	if aprobado:
		msg = "¡Reto 2 superado! Nivel 7 falló (%d CPs, chocado=%s) mientras Nivel 10 completó %d vuelta(s) limpiamente." % [
			int(s7.get("checkpoints", 0)),
			str(bool(s7.get("chocado", false))),
			int(s10.get("vueltas_completadas", 0)),
		]
	elif not n10_completo:
		msg = "Aún no pasa: Nivel 10 no logró completar 1 vuelta limpia (vueltas=%d, CPs=%d, chocado=%s). Suaviza ligeramente el paso." % [
			int(s10.get("vueltas_completadas", 0)),
			int(s10.get("checkpoints", 0)),
			str(bool(s10.get("chocado", false))),
		]
	else:
		msg = "Aún no pasa: Nivel 7 también completó el circuito (%d vuelta(s)). Agrega curvas cerradas o pasos estrechos 2x2." % [
			int(s7.get("vueltas_completadas", 0)),
		]

	return {
		"valido": true,
		"aprobado": aprobado,
		"nivel_7": s7,
		"nivel_10": s10,
		"nivel_7_fallo": n7_fallo,
		"nivel_10_completo": n10_completo,
		"mensaje": msg,
	}


func evaluar_reto_3_ingenieria_fisica(
	cfg_nivel6: Dictionary = {},
	cfg_nivel10: Dictionary = {},
	circuito_personalizado: Dictionary = {},
	max_ticks: int = 1400
) -> Dictionary:
	if not is_inside_tree():
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "RetosGuiados no está en el árbol de escena."}
	if _ejecutando:
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Ya hay una evaluación de reto en curso."}

	var circuito := circuito_personalizado
	if circuito.is_empty() or not bool(circuito.get("validacion", {}).get("valido", false)):
		circuito = EvaluadorScript.construir_circuito_desde_datos()
	if circuito.is_empty() or not bool(circuito.get("validacion", {}).get("valido", false)):
		circuito = ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
		circuito["ancho_pista"] = 48.0

	var c6 := _resolver_config_fisica(cfg_nivel6, 0, {"velocidad_maxima": 0.90, "aceleracion": 0.90, "frenado": 0.85, "control": 0.85, "agarre": 0.85})
	c6["nombre"] = "Nivel 6 (Custom)"
	c6["nivel_ia"] = 6
	c6["es_humano"] = false

	var c10 := _resolver_config_fisica(cfg_nivel10, 1, {"velocidad_maxima": 0.70, "aceleracion": 0.70, "frenado": 0.70, "control": 0.70, "agarre": 0.70})
	c10["nombre"] = "Nivel 10 (Referencia)"
	c10["nivel_ia"] = 10
	c10["es_humano"] = false

	_ejecutando = true
	_cancelado = false
	_run_id += 1
	var mi_run_id := _run_id

	var eval: Node = _asegurar_evaluador()
	eval._cancelado = false
	eval._guardar_y_acelerar_reloj()

	var red_6 := RedNeuronal.cargar_nivel_o_fallback(6)
	var red_10 := RedNeuronal.cargar_nivel_o_fallback(10)

	var redes: Array[RedNeuronal] = [red_6, red_10]
	var configs: Array[Dictionary] = [c6, c10]
	var stats: Array[Dictionary] = await eval.call("_evaluar_grupo_en_circuito", redes, configs, circuito, max_ticks)
	var interrumpido := _cancelado or _run_id != mi_run_id or not is_instance_valid(self) or not is_inside_tree()
	if _run_id == mi_run_id:
		if is_instance_valid(eval):
			eval._restaurar_reloj()
		_ejecutando = false
	if interrumpido:
		return {"valido": false, "aprobado": false, "cancelado": true, "mensaje": "Evaluación cancelada."}
	if stats.size() < 2:
		return {"valido": false, "aprobado": false, "cancelado": false, "mensaje": "Evaluación incompleta."}

	var s6: Dictionary = stats[0]
	var s10: Dictionary = stats[1]
	var ch6 := bool(s6.get("chocado", false))
	var ch10 := bool(s10.get("chocado", false))
	var v6 := int(s6.get("vueltas_completadas", 0))
	var v10 := int(s10.get("vueltas_completadas", 0))
	var cps6 := int(s6.get("checkpoints", 0))
	var cps10 := int(s10.get("checkpoints", 0))
	var t6 := int(s6.get("ticks_primera_vuelta", -1))
	var t10 := int(s10.get("ticks_primera_vuelta", -1))

	var n6_vence := false
	if not ch6:
		if v6 > v10:
			n6_vence = true
		elif v6 >= 1 and ch10:
			n6_vence = true
		elif v6 >= 1 and v6 == v10 and t6 > 0 and (t10 <= 0 or t6 < t10):
			n6_vence = true
		elif v6 == v10 and cps6 > cps10:
			n6_vence = true

	var msg := ""
	if n6_vence:
		msg = "¡Reto 3 superado! Nivel 6 venció a Nivel 10 (N6: %d v / %d CPs, N10: %d v / %d CPs)." % [v6, cps6, v10, cps10]
	elif ch6:
		msg = "Nivel 6 chocó (%s). Aumenta frenado/agarre o reduce velocidad máxima." % str(s6.get("motivo", "muro"))
	else:
		msg = "Nivel 10 aún va delante (N6: %d v / %d CPs vs N10: %d v / %d CPs). Ajusta velocidad/control del Vehículo 1." % [v6, cps6, v10, cps10]

	return {
		"valido": true,
		"aprobado": n6_vence,
		"nivel_6": s6,
		"nivel_10": s10,
		"circuito_nombre": str(circuito.get("nombre", "Circuito")),
		"mensaje": msg,
	}


static func _aplicar_ablacion_entrada(red: RedNeuronal, idx_entrada: int) -> void:
	if red == null or idx_entrada < 0 or idx_entrada >= RedNeuronal.NUM_ENTRADAS:
		return
	if red.has_method("establecer_ablacion_entrada"):
		red.call("establecer_ablacion_entrada", idx_entrada, true)
	for j in range(RedNeuronal.NUM_OCULTA):
		var pos := j * RedNeuronal.NUM_ENTRADAS + idx_entrada
		if pos >= 0 and pos < red.pesos_oculta.size():
			red.pesos_oculta[pos] = 0.0


static func _resolver_config_fisica(cfg_manual: Dictionary, idx_ds: int, defecto: Dictionary) -> Dictionary:
	if not cfg_manual.is_empty():
		return cfg_manual.duplicate(true)
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var ds: Node = (ml as SceneTree).root.get_node_or_null("DatosSimulacion")
		if ds != null and "config_vehiculos" in ds:
			var arr: Variant = ds.get("config_vehiculos")
			if arr is Array and idx_ds >= 0 and idx_ds < (arr as Array).size():
				return ((arr as Array)[idx_ds] as Dictionary).duplicate(true)
	return defecto.duplicate(true)
