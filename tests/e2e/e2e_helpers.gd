extends RefCounted

## Shared opaque-box E2E helpers, dynamic M1/M2/M3 loaders, and independent
## batched headless physics evaluation harness.
##
## IMPORTANT: Zero compile-time class_name references to MapaPreset,
## PresetVehiculo, or EntrenadorMasivo so tests/e2e/ parses and runs cleanly
## even when M1/M2/M3 are partially implemented.

const RUTA_MAPA_PRESET := "res://Assets/Scripts/Pistas/mapa_preset.gd"
const RUTA_PRESET_VEHICULO := "res://Assets/Scripts/Vehiculos/PresetVehiculo.gd"
const RUTA_ENTRENADOR_MASIVO := "res://Assets/Scripts/Ia/EntrenadorMasivo.gd"
const RUTA_ENTRENADOR_GENETICO := "res://Assets/Scripts/Ia/EntrenadorGenetico.gd"
const RUTA_VEHICULO_SCRIPT := "res://Assets/Scripts/Agente/vehiculo_agente.gd"
const RUTA_VEHICULO_ESCENA := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const RUTA_CHECKPOINT_ESCENA := "res://Assets/Escenas/Componentes/checkpoint.tscn"
const RUTA_VISOR_ESCENA := "res://Assets/Escenas/Componentes/visor_red_neuronal.tscn"
const RUTA_MENU_ESCENA := "res://Assets/Escenas/Vistas/menu_principal.tscn"
const RUTA_CREADOR_ESCENA := "res://Assets/Escenas/Vistas/creador_mapa.tscn"
const RUTA_CONFIG_ESCENA := "res://Assets/Escenas/Vistas/configuracion_carrera.tscn"
const RUTA_CARRERA_ESCENA := "res://Assets/Escenas/Vistas/vista_carrera.tscn"
const RUTA_MCP_JSON := "res://.mcp.json"
const RUTA_MCP_PLUGIN_CFG := "res://addons/godot_mcp_toolkit/plugin.cfg"
const RUTA_MCP_RUNTIME := "res://addons/godot_mcp_toolkit/runtime/mcp_runtime_server.gd"

const TOTAL_MAPAS_ESPERADOS: int = 50
const TOTAL_VEHICULOS_ESPERADOS: int = 50
const TICKS_EVAL_COMPLETA: int = 4200
const TICKS_EVAL_BENCH: int = 1800

const PROPIEDADES_MAPA_PRESET := [
	"id",
	"clave",
	"nombre",
	"categoria",
	"descripcion",
	"grosor_celdas",
	"tam_celda",
	"ancho_pista",
	"celda_meta",
	"celdas_asfalto",
	"etiquetas",
]

const METODOS_MAPA_PRESET := [
	"obtener_diccionario_celdas",
	"validar",
	"es_valido",
	"a_diccionario_circuito",
	"ruta_para_id",
	"cargar_todos",
]

const PROPIEDADES_PRESET_VEHICULO := [
	"id",
	"clave",
	"nombre",
	"categoria",
	"descripcion",
	"velocidad_maxima",
	"aceleracion",
	"frenado",
	"control",
	"agarre",
]

const METODOS_PRESET_VEHICULO := [
	"es_valido",
	"a_diccionario",
	"ruta_para_id",
	"cargar_todos",
]


class _BatchStepper:
	extends Node

	signal completado

	var coches: Array = []
	var max_ticks: int = 4200
	var tick_actual: int = 0
	var terminado: bool = false
	var latched: Array[bool] = []
	var completados: Array[bool] = []
	var ticks_vivos: Array[int] = []
	var ticks_completar: Array[int] = []
	var ticks_frenado: Array[int] = []
	var ticks_reversa: Array[int] = []

	func inicializar(p_coches: Array, p_max_ticks: int) -> void:
		coches = p_coches
		max_ticks = maxi(1, p_max_ticks)
		tick_actual = 0
		terminado = false
		var n := coches.size()
		latched.resize(n)
		latched.fill(false)
		completados.resize(n)
		completados.fill(false)
		ticks_vivos.resize(n)
		ticks_vivos.fill(0)
		ticks_completar.resize(n)
		ticks_completar.fill(-1)
		ticks_frenado.resize(n)
		ticks_frenado.fill(0)
		ticks_reversa.resize(n)
		ticks_reversa.fill(0)

	func _congelar_coche(car: VehiculoAgente) -> void:
		car.set_physics_process(false)
		for r in car._rayos:
			if is_instance_valid(r):
				r.enabled = false
		car.process_mode = Node.PROCESS_MODE_DISABLED

	func _physics_process(_delta: float) -> void:
		if terminado:
			return
		tick_actual += 1
		var activos := 0
		for i in range(coches.size()):
			if latched[i]:
				continue
			var car := coches[i] as VehiculoAgente
			if car == null or not is_instance_valid(car):
				latched[i] = true
				continue
			ticks_vivos[i] = tick_actual
			if car.esta_chocado:
				latched[i] = true
				_congelar_coche(car)
				continue
			if car.ultima_aceleracion_ia < -0.05:
				ticks_frenado[i] += 1
			if car.velocidad_actual < -1.0:
				ticks_reversa[i] += 1
			if car.vuelta_actual >= 2 and not car.esta_chocado:
				completados[i] = true
				latched[i] = true
				ticks_completar[i] = tick_actual
				_congelar_coche(car)
				continue
			activos += 1

		if activos == 0 or tick_actual >= max_ticks:
			terminado = true
			completado.emit()


class _MockCerebroConstante:
	extends RefCounted

	var aceleracion: float = 1.0
	var giro: float = 0.0

	func _init(p_acel: float = 1.0, p_giro: float = 0.0) -> void:
		aceleracion = p_acel
		giro = p_giro

	func evaluar(_entradas: PackedFloat64Array) -> PackedFloat64Array:
		return PackedFloat64Array([aceleracion, giro])


class SuiteTracker:
	extends RefCounted

	var verbose: bool = false
	var checks: int = 0
	var failures: int = 0
	var records: Array[Dictionary] = []

	func _init(p_verbose: bool = false) -> void:
		verbose = p_verbose

	func record(test_id: String, cond: bool, msg: String, detail: String = "") -> bool:
		checks += 1
		records.append({
			"id": test_id,
			"ok": cond,
			"msg": msg,
			"detail": detail,
		})
		if cond:
			print("[PASS] %s: %s" % [test_id, msg])
			if verbose and not detail.is_empty():
				print("       %s" % detail)
		else:
			failures += 1
			printerr("[FAIL] %s: %s" % [test_id, msg])
			if verbose and not detail.is_empty():
				printerr("       %s" % detail)
		return cond


static func cargar_script_dinamico(ruta: String) -> GDScript:
	if not ResourceLoader.exists(ruta):
		return null
	var res: Resource = ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
	if res is Script and not (res as Script).can_instantiate():
		return null
	if res is GDScript:
		return res as GDScript
	return null


static func cargar_recurso_dinamico(ruta: String) -> Resource:
	if not ResourceLoader.exists(ruta):
		return null
	return ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)


static func cargar_mapa_presets_seguro() -> Dictionary:
	var scr := cargar_script_dinamico(RUTA_MAPA_PRESET)
	if scr == null:
		return {"ok": false, "error": "Falta script %s" % RUTA_MAPA_PRESET, "script": null, "presets": []}

	var presets: Array = []
	var faltantes: Array[String] = []
	for i in range(1, TOTAL_MAPAS_ESPERADOS + 1):
		var ruta := ""
		if scr.has_method("ruta_para_id"):
			ruta = str(scr.call("ruta_para_id", i))
		else:
			ruta = "res://Assets/Presets_mapas/mapa_%02d.tres" % i
		if not ResourceLoader.exists(ruta):
			faltantes.append(ruta)
			continue
		var res := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			faltantes.append("%s (load null)" % ruta)
			continue
		presets.append(res)

	if not faltantes.is_empty():
		return {
			"ok": false,
			"error": "Faltan o fallaron %d presets de mapa (ej: %s)" % [faltantes.size(), faltantes[0]],
			"script": scr,
			"presets": presets,
		}
	return {"ok": true, "error": "", "script": scr, "presets": presets}


static func cargar_vehiculo_presets_seguro() -> Dictionary:
	var scr := cargar_script_dinamico(RUTA_PRESET_VEHICULO)
	if scr == null:
		return {"ok": false, "error": "Falta script %s" % RUTA_PRESET_VEHICULO, "script": null, "presets": []}

	var presets: Array = []
	var faltantes: Array[String] = []
	for i in range(1, TOTAL_VEHICULOS_ESPERADOS + 1):
		var ruta := ""
		if scr.has_method("ruta_para_id"):
			ruta = str(scr.call("ruta_para_id", i))
		else:
			ruta = "res://Assets/Presets_vehiculos/vehiculo_%02d.tres" % i
		if not ResourceLoader.exists(ruta):
			faltantes.append(ruta)
			continue
		var res := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			faltantes.append("%s (load null)" % ruta)
			continue
		presets.append(res)

	if not faltantes.is_empty():
		return {
			"ok": false,
			"error": "Faltan o fallaron %d presets de vehiculo (ej: %s)" % [faltantes.size(), faltantes[0]],
			"script": scr,
			"presets": presets,
		}
	return {"ok": true, "error": "", "script": scr, "presets": presets}


static func cargar_nivel_ia_disco(nivel: int) -> Dictionary:
	var ruta := CerebroEntrenado.ruta_para_nivel(nivel)
	if not ResourceLoader.exists(ruta):
		return {"ok": false, "error": "No existe %s" % ruta, "recurso": null, "red": null}
	var res := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (res is CerebroEntrenado):
		return {"ok": false, "error": "%s no es CerebroEntrenado" % ruta, "recurso": null, "red": null}
	var rec := res as CerebroEntrenado
	if not rec.es_valido():
		return {"ok": false, "error": "%s invalido segun es_valido()" % ruta, "recurso": rec, "red": null}
	var red := RedNeuronal.new(rec)
	return {"ok": true, "error": "", "recurso": rec, "red": red}


static func verificar_genes_en_rango(recurso_o_red: Variant, min_w: float = -10.0, max_w: float = 10.0) -> Dictionary:
	if recurso_o_red == null:
		return {"ok": false, "error": "Objeto nulo"}
	var arrs := [
		{"nombre": "pesos_oculta", "data": recurso_o_red.get("pesos_oculta"), "esperado": 144},
		{"nombre": "sesgos_oculta", "data": recurso_o_red.get("sesgos_oculta"), "esperado": 8},
		{"nombre": "pesos_salida", "data": recurso_o_red.get("pesos_salida"), "esperado": 16},
		{"nombre": "sesgos_salida", "data": recurso_o_red.get("sesgos_salida"), "esperado": 2},
	]
	var total := 0
	for item in arrs:
		var v: Variant = item["data"]
		if not (v is PackedFloat64Array):
			return {"ok": false, "error": "%s no es PackedFloat64Array" % item["nombre"]}
		var pf := v as PackedFloat64Array
		if pf.size() != int(item["esperado"]):
			return {"ok": false, "error": "%s tam=%d != %d" % [item["nombre"], pf.size(), int(item["esperado"])]}
		for i in range(pf.size()):
			var w := pf[i]
			if not is_finite(w) or w < min_w or w > max_w:
				return {"ok": false, "error": "%s[%d]=%s fuera de [%.1f, %.1f]" % [item["nombre"], i, str(w), min_w, max_w]}
			total += 1
	return {"ok": total == 170, "error": "" if total == 170 else "Total genes=%d != 170" % total}


static func distancia_l1_redes(a: RedNeuronal, b: RedNeuronal) -> float:
	if a == null or b == null:
		return 0.0
	var suma := 0.0
	for i in range(mini(a.pesos_oculta.size(), b.pesos_oculta.size())):
		suma += absf(a.pesos_oculta[i] - b.pesos_oculta[i])
	for i in range(mini(a.sesgos_oculta.size(), b.sesgos_oculta.size())):
		suma += absf(a.sesgos_oculta[i] - b.sesgos_oculta[i])
	for i in range(mini(a.pesos_salida.size(), b.pesos_salida.size())):
		suma += absf(a.pesos_salida[i] - b.pesos_salida[i])
	for i in range(mini(a.sesgos_salida.size(), b.sesgos_salida.size())):
		suma += absf(a.sesgos_salida[i] - b.sesgos_salida[i])
	return suma


static func crear_celdas_lazo_sintetico(
	x0: int = 8,
	y0: int = 6,
	x1: int = 34,
	y1: int = 20,
	grosor: int = 3
) -> Dictionary:
	var celdas: Dictionary = {}
	var off_min := -floori(float(grosor - 1) / 2.0)
	var off_max := off_min + grosor - 1
	for x in range(x0, x1 + 1):
		for dy in range(off_min, off_max + 1):
			celdas[Vector2i(x, y0 + dy)] = true
			celdas[Vector2i(x, y1 + dy)] = true
	for y in range(y0, y1 + 1):
		for dx in range(off_min, off_max + 1):
			celdas[Vector2i(x0 + dx, y)] = true
			celdas[Vector2i(x1 + dx, y)] = true
	var arr: Array[Vector2i] = []
	for k in celdas.keys():
		arr.append(k as Vector2i)
	return {
		"celdas": celdas,
		"celdas_array": arr,
		"celda_meta": Vector2i(int((x0 + x1) / 2), y0),
	}


static func diccionario_celdas_desde_preset(preset: Resource) -> Dictionary:
	if preset == null:
		return {}
	if preset.has_method("obtener_diccionario_celdas"):
		var d: Variant = preset.call("obtener_diccionario_celdas")
		if d is Dictionary:
			return (d as Dictionary).duplicate()
	var res: Dictionary = {}
	var raw_arr: Variant = preset.get("celdas_asfalto")
	if raw_arr is Array:
		for c in raw_arr:
			if c is Vector2i:
				res[c as Vector2i] = true
	return res


static func circuito_desde_mapa_preset(preset: Resource) -> Dictionary:
	if preset == null:
		return {"validacion": {"valido": false}}
	if preset.has_method("a_diccionario_circuito"):
		var d: Variant = preset.call("a_diccionario_circuito")
		if d is Dictionary:
			var out := (d as Dictionary).duplicate(true)
			if not out.has("validacion") or not (out["validacion"] is Dictionary):
				var celdas_d: Dictionary = out.get("celdas", diccionario_celdas_desde_preset(preset))
				var meta_v: Vector2i = out.get("celda_meta", preset.get("celda_meta"))
				var tam_v: int = int(out.get("tam_celda", 16))
				out["validacion"] = GeneradorCheckpoints.validar_y_generar(celdas_d, meta_v, true, tam_v)
			return out
	var celdas := diccionario_celdas_desde_preset(preset)
	var meta: Vector2i = preset.get("celda_meta")
	var tam: int = int(preset.get("tam_celda")) if preset.get("tam_celda") != null else 16
	var grosor: int = int(preset.get("grosor_celdas")) if preset.get("grosor_celdas") != null else 3
	var ancho: float = float(preset.get("ancho_pista")) if preset.get("ancho_pista") != null else maxf(float(grosor * tam), 32.0)
	return {
		"id": int(preset.get("id")),
		"clave": str(preset.get("clave")),
		"nombre": str(preset.get("nombre")),
		"categoria": str(preset.get("categoria")),
		"grosor_celdas": grosor,
		"celdas": celdas,
		"celda_meta": meta,
		"tam_celda": tam,
		"ancho_pista": ancho,
		"validacion": GeneradorCheckpoints.validar_y_generar(celdas, meta, true, tam),
	}


static func circuito_desde_arquetipo(idx: int) -> Dictionary:
	var arq := ArquetiposPista.obtener_arquetipo(idx, 16)
	arq["ancho_pista"] = 48.0
	return arq


static func perfil_desde_preset_vehiculo(preset: Resource) -> Dictionary:
	if preset == null:
		return {}
	if preset.has_method("a_diccionario"):
		var d: Variant = preset.call("a_diccionario")
		if d is Dictionary:
			var out := (d as Dictionary).duplicate(true)
			if not out.has("color"):
				out["color"] = Color.CYAN
			if not out.has("nivel_ia"):
				out["nivel_ia"] = 10
			if not out.has("es_humano"):
				out["es_humano"] = false
			return out
	return {
		"id": int(preset.get("id")),
		"clave": str(preset.get("clave")),
		"nombre": str(preset.get("nombre")),
		"categoria": str(preset.get("categoria")),
		"velocidad_maxima": float(preset.get("velocidad_maxima")),
		"aceleracion": float(preset.get("aceleracion")),
		"frenado": float(preset.get("frenado")),
		"control": float(preset.get("control")),
		"agarre": float(preset.get("agarre")),
		"arquetipo": DatosSimulacion.ARQUETIPO_PERSONALIZADO,
		"color": Color.CYAN,
		"nivel_ia": 10,
		"es_humano": false,
	}


static func perfil_desde_arquetipo_oficial(nombre_arq: String) -> Dictionary:
	var base: Dictionary = DatosSimulacion.ARQUETIPOS_VEHICULO.get(nombre_arq, {})
	var out := base.duplicate(true)
	out["nombre"] = nombre_arq
	out["arquetipo"] = nombre_arq
	out["color"] = Color.CYAN
	out["nivel_ia"] = 10
	out["es_humano"] = false
	return out


static func es_cuantizado_centecimal(v: float) -> bool:
	if not is_finite(v):
		return false
	if v < -1e-6 or v > 1.0 + 1e-6:
		return false
	return absf(v * 100.0 - roundf(v * 100.0)) < 1e-3


static func vector_atributos_vehiculo(obj: Variant) -> Array[float]:
	var vec: Array[float] = []
	for clave: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		if obj is Dictionary:
			vec.append(float((obj as Dictionary).get(clave, 0.0)))
		elif obj is Object:
			vec.append(float((obj as Object).get(clave)))
		else:
			vec.append(0.0)
	return vec


static func distancia_l1_atributos(a: Array[float], b: Array[float]) -> float:
	var s := 0.0
	for i in range(mini(a.size(), b.size())):
		s += absf(a[i] - b[i])
	return s


static func buscar_preset_vehiculo_extremo(presets: Array, tipo: String) -> Resource:
	for p_var in presets:
		var p := p_var as Resource
		if p == null:
			continue
		var vel := float(p.get("velocidad_maxima"))
		var acel := float(p.get("aceleracion"))
		var fren := float(p.get("frenado"))
		var ctrl := float(p.get("control"))
		var agarre := float(p.get("agarre"))
		match tipo:
			"all_min":
				if vel <= 0.001 and acel <= 0.001 and fren <= 0.001 and ctrl <= 0.001 and agarre <= 0.001:
					return p
			"all_max":
				if vel >= 0.999 and acel >= 0.999 and fren >= 0.999 and ctrl >= 0.999 and agarre >= 0.999:
					return p
			"high_grip_low_speed":
				if agarre >= 0.85 and vel <= 0.25:
					return p
			"high_speed_low_grip":
				if vel >= 0.85 and agarre <= 0.25:
					return p
			"high_speed_low_grip_zero_brake":
				if vel >= 0.85 and agarre <= 0.25 and fren <= 0.05:
					return p
	return null


static func buscar_mapa_por_grosor(presets: Array, grosor: int) -> Resource:
	for p_var in presets:
		var p := p_var as Resource
		if p != null and int(p.get("grosor_celdas")) == grosor:
			return p
	return null


static func estimar_curva_min_cos(eje: Array) -> float:
	var min_cos := 1.0
	var n := eje.size()
	if n < 5:
		return 1.0
	for i in range(n):
		var a := Vector2(eje[(i - 2 + n) % n] as Vector2i)
		var b := Vector2(eje[i] as Vector2i)
		var c := Vector2(eje[(i + 2) % n] as Vector2i)
		var v1 := (b - a).normalized()
		var v2 := (c - b).normalized()
		if v1.length_squared() > 0.01 and v2.length_squared() > 0.01:
			min_cos = minf(min_cos, v1.dot(v2))
	return min_cos


static func cargar_pista_en_datos_simulacion(ds: Node, circuito: Dictionary) -> void:
	var val: Dictionary = circuito.get("validacion", {})
	var cps_typed: Array[Vector2i] = []
	for c in val.get("checkpoints", []):
		cps_typed.append(c as Vector2i)
	var eje_typed: Array[Vector2i] = []
	for e in val.get("eje_central", []):
		eje_typed.append(e as Vector2i)
	var radios_typed: Array[float] = []
	for r in val.get("radios_eje", []):
		radios_typed.append(float(r))
	var ancho := float(circuito.get("ancho_pista", 48.0))
	if ancho <= 0.0:
		ancho = maxf(float(int(circuito.get("grosor_celdas", 3)) * 16), 32.0)
	ds.guardar_pista(
		circuito.get("celdas", {}),
		circuito.get("celda_meta", Vector2i(-1, -1)),
		cps_typed,
		float(val.get("rotacion_salida", 0.0)),
		eje_typed,
		radios_typed,
		ancho
	)


static func restaurar_estado_global(ds: Node = null) -> void:
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8
	for kc: Key in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var ev := InputEventKey.new()
		ev.keycode = kc
		ev.physical_keycode = kc
		ev.pressed = false
		Input.parse_input_event(ev)
	Input.flush_buffered_events()
	if ds != null:
		ds.limpiar_pista()
		ds.restaurar_config_vehiculos_defecto()


static func evaluar_lote_en_mapa(
	tree: SceneTree,
	circuito: Dictionary,
	entradas: Array,
	max_ticks: int = TICKS_EVAL_COMPLETA,
	acelerar_reloj: bool = true
) -> Array[Dictionary]:
	var resultados: Array[Dictionary] = []
	if tree == null or tree.root == null or entradas.is_empty():
		return resultados

	var val: Dictionary = circuito.get("validacion", {})
	if not bool(val.get("valido", false)):
		for _i in range(entradas.size()):
			resultados.append({
				"completado": false,
				"vueltas": 1,
				"checkpoints": 0,
				"chocado": true,
				"motivo": "CircuitoInvalido",
				"ticks_vivos": 0,
				"ticks_completar": -1,
				"ticks_frenado": 0,
				"ticks_reversa": 0,
			})
		return resultados

	var cps: Array = val.get("checkpoints", [])
	var eje: Array = val.get("eje_central", [])
	var radios: Array = val.get("radios_eje", [])
	var tam: float = float(circuito.get("tam_celda", 16))
	var ancho: float = float(circuito.get("ancho_pista", maxf(float(int(circuito.get("grosor_celdas", 3))) * tam, 32.0)))
	var meta: Vector2i = circuito.get("celda_meta", Vector2i(-1, -1))
	var pos_salida := Vector2(meta) * tam + Vector2.ONE * (tam * 0.5)
	var rot_salida := float(val.get("rotacion_salida", 0.0))
	if not cps.is_empty():
		var pos_cp0 := Vector2(cps[0] as Vector2i) * tam + Vector2.ONE * (tam * 0.5)
		rot_salida = (pos_cp0 - pos_salida).angle()

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	if acelerar_reloj:
		Engine.physics_ticks_per_second = 3600
		Engine.time_scale = 60.0
		Engine.max_physics_steps_per_frame = 240

	var mundo := Node2D.new()
	mundo.name = "E2EWorldBatch"
	tree.root.add_child(mundo)

	var pista_node := Node2D.new()
	pista_node.name = "Pista"
	mundo.add_child(pista_node)
	ConstructorPista.construir_pista_suave(pista_node, circuito.get("celdas", {}), true)

	var ps_cp := ResourceLoader.load(RUTA_CHECKPOINT_ESCENA) as PackedScene
	var pos_cps := PackedVector2Array()
	for i in range(cps.size()):
		var cp_celda := cps[i] as Vector2i
		var pos_cp := Vector2(cp_celda) * tam + Vector2.ONE * (tam * 0.5)
		pos_cps.append(pos_cp)
		var cp_node := ps_cp.instantiate() as CheckpointArea
		cp_node.id_checkpoint = i
		cp_node.visible = false
		cp_node.position = pos_cp
		var idx_eje := eje.find(cp_celda)
		var radio_local := float(radios[idx_eje]) if idx_eje >= 0 and idx_eje < radios.size() else 0.0
		var radio_cp := clampf(maxf(radio_local, ancho * 0.5) + 2.0, 16.0, 48.0)
		var col_shape := cp_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col_shape != null:
			var forma := CircleShape2D.new()
			forma.radius = radio_cp
			col_shape.shape = forma
		mundo.add_child(cp_node)

	var ps_car := ResourceLoader.load(RUTA_VEHICULO_ESCENA) as PackedScene
	var coches: Array = []
	for i in range(entradas.size()):
		var ent: Dictionary = entradas[i]
		var cfg: Dictionary = ent.get("perfil", {})
		var car := ps_car.instantiate() as VehiculoAgente
		car.mostrar_sensores = false
		car.mostrar_estela = false
		mundo.add_child(car)
		car.configurar(cfg)
		car.posiciones_checkpoints = pos_cps
		car.cerebro = ent.get("red", null)
		car.reiniciar_estado(pos_salida, rot_salida, cps.size())
		coches.append(car)

	var stepper := _BatchStepper.new()
	stepper.inicializar(coches, max_ticks)
	mundo.add_child(stepper)

	if not stepper.terminado:
		await stepper.completado

	for i in range(coches.size()):
		var car := coches[i] as VehiculoAgente
		var comp := stepper.completados[i] or (car.vuelta_actual >= 2 and not car.esta_chocado)
		resultados.append({
			"completado": comp,
			"vueltas": car.vuelta_actual,
			"checkpoints": car.checkpoints_cruzados,
			"chocado": car.esta_chocado,
			"motivo": car.motivo_choque,
			"ticks_vivos": stepper.ticks_vivos[i],
			"ticks_completar": stepper.ticks_completar[i],
			"ticks_frenado": stepper.ticks_frenado[i],
			"ticks_reversa": stepper.ticks_reversa[i],
		})

	if is_instance_valid(mundo):
		mundo.queue_free()
		await tree.process_frame

	if acelerar_reloj:
		Engine.physics_ticks_per_second = tps_orig
		Engine.time_scale = scale_orig
		Engine.max_physics_steps_per_frame = max_steps_orig

	return resultados


static func crear_mock_cerebro_constante(acel: float = 1.0, giro: float = 0.0) -> RefCounted:
	return _MockCerebroConstante.new(acel, giro)


static func listar_archivos_recursivo(ruta_dir: String, excluir_dirs: Array[String] = [".godot", ".git"]) -> Array[String]:
	var archivos: Array[String] = []
	var da := DirAccess.open(ruta_dir)
	if da == null:
		return archivos
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item == "." or item == "..":
			item = da.get_next()
			continue
		var full := ruta_dir.path_join(item)
		if da.current_is_dir():
			if not (item in excluir_dirs):
				archivos.append_array(listar_archivos_recursivo(full, excluir_dirs))
		else:
			archivos.append(full)
		item = da.get_next()
	da.list_dir_end()
	return archivos
