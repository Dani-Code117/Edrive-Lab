class_name EntrenadorMasivo
extends SceneTree

## Motor de evaluación matricial y neuroevolución masiva de alto rendimiento (100% GDScript).
## Soporta mundos de colisión persistentes empaquetados en grilla espacial, checkpoints O(1),
## modo canónico exacto con CheckpointArea, paralelización por procesos (--worker/--workers=N)
## y entrenamiento evolutivo multi-escala de los 10 niveles (nivel_01.tres..nivel_10.tres).
##
## IMPORTANTE: Cargar o instanciar este script NUNCA inicia entrenamiento ni muta .tres.

const RUTA_VEHICULO_ESCENA := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const RUTA_CHECKPOINT_ESCENA := "res://Assets/Escenas/Componentes/checkpoint.tscn"
const RUTA_PRESETS_IA := "res://Assets/Presets_ia"

const STRIDE_EMPAQUETADO_DEFECTO := Vector2(1100.0, 800.0)
const TICKS_EVAL_DEFECTO: int = 4200
const TICKS_BENCH_DEFECTO: int = 1800
const BATCH_MAPAS_EVAL: int = 10
const DISTANCIA_MIN_NIVELES: float = 0.12

const PERFIL_TECNICO := {"velocidad_maxima": 0.60, "aceleracion": 0.70, "frenado": 0.90, "control": 0.90, "agarre": 0.90}
const PERFIL_DRIFT := {"velocidad_maxima": 0.75, "aceleracion": 0.85, "frenado": 0.55, "control": 0.85, "agarre": 0.25}
const PERFIL_VELOCISTA := {"velocidad_maxima": 0.95, "aceleracion": 0.85, "frenado": 0.55, "control": 0.40, "agarre": 0.40}
const PERFIL_HIPER := {"velocidad_maxima": 1.0, "aceleracion": 1.0, "frenado": 0.55, "control": 0.40, "agarre": 0.35}
const PERFIL_ALL_MAX := {"velocidad_maxima": 1.0, "aceleracion": 1.0, "frenado": 1.0, "control": 1.0, "agarre": 1.0}
const WAYPOINTS_INEDITO: Array[Vector2i] = [
	Vector2i(5, 4),
	Vector2i(22, 4),
	Vector2i(26, 9),
	Vector2i(39, 9),
	Vector2i(41, 13),
	Vector2i(41, 22),
	Vector2i(25, 22),
	Vector2i(21, 17),
	Vector2i(14, 22),
	Vector2i(5, 22),
	Vector2i(3, 18),
	Vector2i(3, 8),
	Vector2i(5, 4),
]


func _init() -> void:
	# Estrictamente vacío y libre de efectos secundarios (T2-F8-04).
	pass


func _initialize() -> void:
	var cli := parsear_argumentos_cli(OS.get_cmdline_user_args())
	var modo := str(cli.get("modo", "seguro"))
	if modo in ["entrenar", "evaluar", "worker", "worker_pop"]:
		call_deferred("_ejecutar_cli")
		return

	_imprimir_uso_seguro()
	quit(0)


static func _imprimir_uso_seguro() -> void:
	print("EntrenadorMasivo: Modo seguro (no se ejecutó entrenamiento ni evaluación).")
	print("Uso:")
	print("  godot --headless --path . --script res://Assets/Scripts/Ia/EntrenadorMasivo.gd -- --evaluar [--canonico] [--nivel=10] [--workers=4]")
	print("  godot --headless --path . --script res://Assets/Scripts/Ia/EntrenadorMasivo.gd -- --entrenar [--gen=80] [--pop=32] [--workers=4] [--dry-run]")


static func parsear_argumentos_cli(args: PackedStringArray) -> Dictionary:
	var cfg: Dictionary = {
		"modo": "seguro",
		"ayuda": false,
		"modo_rapido": true,
		"dry_run": false,
		"guardar_en_disco": true,
		"incluir_oficiales": true,
		"solo_n10": false,
		"sembrar_desde_disco": true,
		"imprimir_progreso": true,
		"nivel": 10,
		"ruta_cerebro": "",
		"dir_salida": RUTA_PRESETS_IA,
		"ruta_entrada_json": "",
		"ruta_salida_json": "",
		"map_ids": _rango_enteros(1, MapaPreset.TOTAL_PRESETS),
		"vehicle_ids": _rango_enteros(PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID),
		"oficial_ids": [0, 1, 2],
		"max_generaciones": 80,
		"tamano_poblacion": 32,
		"max_ticks": TICKS_EVAL_DEFECTO,
		"workers": 1,
		"semilla": 202612,
		"stride": STRIDE_EMPAQUETADO_DEFECTO,
		"verificar_canonico": true,
	}

	var i := 0
	while i < args.size():
		var raw := str(args[i]).strip_edges()
		var clave := raw
		var valor := ""
		var tiene_eq := raw.find("=") >= 0
		if tiene_eq:
			var pos := raw.find("=")
			clave = raw.substr(0, pos)
			valor = raw.substr(pos + 1)

		match clave:
			"--help", "-h":
				cfg["ayuda"] = true
			"--entrenar", "--train":
				cfg["modo"] = "entrenar"
			"--evaluar", "--eval":
				cfg["modo"] = "evaluar"
			"--worker":
				cfg["modo"] = "worker"
			"--worker-pop", "--worker_pop":
				cfg["modo"] = "worker_pop"
			"--canonico":
				cfg["modo_rapido"] = false
			"--rapido":
				cfg["modo_rapido"] = true
			"--dry-run", "--dry_run":
				cfg["dry_run"] = true
				cfg["guardar_en_disco"] = false
			"--sin-disco", "--sin_disco":
				cfg["guardar_en_disco"] = false
			"--sin-oficiales", "--sin_oficiales":
				cfg["incluir_oficiales"] = false
				cfg["oficial_ids"] = []
			"--solo-n10", "--solo_n10":
				cfg["solo_n10"] = true
			"--sin-sembrar", "--sin_sembrar":
				cfg["sembrar_desde_disco"] = false
			"--sin-canonico", "--sin_canonico":
				cfg["verificar_canonico"] = false
			"--silencioso", "--quiet":
				cfg["imprimir_progreso"] = false
			"--nivel":
				var val_n := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_n != "":
					i += 1
				cfg["nivel"] = clampi(int(val_n), 1, 10)
			"--cerebro":
				var val_c := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_c != "":
					i += 1
				cfg["ruta_cerebro"] = val_c
			"--dir-salida", "--dir_salida":
				var val_d := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_d != "":
					i += 1
				var dir_limpio := val_d.strip_edges()
				if not dir_limpio.is_empty():
					cfg["dir_salida"] = dir_limpio
			"--entrada":
				var val_e := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_e != "":
					i += 1
				cfg["ruta_entrada_json"] = val_e
			"--salida":
				var val_s := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_s != "":
					i += 1
				cfg["ruta_salida_json"] = val_s
			"--mapas":
				var val_m := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_m != "":
					i += 1
				cfg["map_ids"] = _parsear_lista_enteros(val_m, 1, MapaPreset.TOTAL_PRESETS)
			"--vehiculos":
				var val_v := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_v != "":
					i += 1
				cfg["vehicle_ids"] = _parsear_lista_enteros(val_v, PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID)
			"--oficiales":
				var val_o := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_o != "":
					i += 1
				var of_parsed := _parsear_lista_enteros(val_o, 0, 2)
				cfg["oficial_ids"] = of_parsed
				cfg["incluir_oficiales"] = not of_parsed.is_empty()
			"--gen":
				var val_g := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_g != "":
					i += 1
				cfg["max_generaciones"] = maxi(1, int(val_g))
			"--pop":
				var val_p := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_p != "":
					i += 1
				cfg["tamano_poblacion"] = maxi(2, int(val_p))
			"--ticks":
				var val_t := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_t != "":
					i += 1
				cfg["max_ticks"] = maxi(1, int(val_t))
			"--workers":
				var val_w := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_w != "":
					i += 1
				cfg["workers"] = clampi(int(val_w), 1, 32)
			"--seed":
				var val_sd := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_sd != "":
					i += 1
				cfg["semilla"] = int(val_sd)
			"--stride-x":
				var val_sx := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_sx != "":
					i += 1
				var st_x: Vector2 = cfg["stride"]
				cfg["stride"] = Vector2(maxf(400.0, float(val_sx)), st_x.y)
			"--stride-y":
				var val_sy := valor if tiene_eq else (_siguiente_arg(args, i))
				if not tiene_eq and val_sy != "":
					i += 1
				var st_y: Vector2 = cfg["stride"]
				cfg["stride"] = Vector2(st_y.x, maxf(300.0, float(val_sy)))
		i += 1

	return cfg


static func _siguiente_arg(args: PackedStringArray, idx: int) -> String:
	if idx + 1 < args.size():
		return str(args[idx + 1]).strip_edges()
	return ""


static func _rango_enteros(desde: int, hasta: int) -> Array[int]:
	var res: Array[int] = []
	for k in range(desde, hasta + 1):
		res.append(k)
	return res


static func _parsear_lista_enteros(texto: String, min_v: int, max_v: int) -> Array[int]:
	var limpio := texto.strip_edges()
	var res: Array[int] = []
	if limpio.is_empty() or limpio == "ninguno" or limpio == "none":
		return res
	var vistos := {}
	for parte in limpio.split(",", false):
		var p := parte.strip_edges()
		if p.find("..") >= 0:
			var extremos := p.split("..", false)
			if extremos.size() == 2:
				var a := clampi(int(extremos[0]), min_v, max_v)
				var b := clampi(int(extremos[1]), min_v, max_v)
				for k in range(mini(a, b), maxi(a, b) + 1):
					if not vistos.has(k):
						vistos[k] = true
						res.append(k)
		elif p.is_valid_int():
			var val := clampi(int(p), min_v, max_v)
			if not vistos.has(val):
				vistos[val] = true
				res.append(val)
	return res


static func clamp_red_neuronal(red: RedNeuronal) -> void:
	if red == null:
		return
	var lim := RedNeuronal.LIMITE_PESO
	_clamp_arreglo(red.pesos_oculta, RedNeuronal.TOTAL_PESOS_OCULTA, lim)
	_clamp_arreglo(red.sesgos_oculta, RedNeuronal.NUM_OCULTA, lim)
	_clamp_arreglo(red.pesos_salida, RedNeuronal.TOTAL_PESOS_SALIDA, lim)
	_clamp_arreglo(red.sesgos_salida, RedNeuronal.NUM_SALIDA, lim)


static func _clamp_arreglo(arr: PackedFloat64Array, tam: int, lim: float) -> void:
	if arr.size() != tam:
		arr.resize(tam)
	for i in range(tam):
		var v := arr[i]
		if not is_finite(v):
			arr[i] = 0.0
		else:
			arr[i] = clampf(v, -lim, lim)


static func crear_semilla_multiescala(variante: int = 0) -> RedNeuronal:
	var red := RedNeuronal.new()
	red._inicializar_buffers()

	var tabla_rep := [2.30, 2.35, 2.25, 2.40, 2.30, 2.20, 2.45, 2.32]
	var tabla_brep := [1.85, 1.90, 1.80, 1.95, 1.85, 1.75, 2.00, 1.88]
	var tabla_cp := [2.15, 2.20, 2.10, 2.25, 2.15, 2.28, 2.08, 2.18]
	var tabla_wvel4 := [-9.10, -8.85, -8.65, -9.30, -9.00, -8.75, -9.40, -8.95]
	var tabla_b4 := [3.45, 3.60, 3.40, 3.80, 3.55, 3.35, 3.95, 3.70]
	var tabla_wvel5 := [-7.40, -7.20, -7.05, -7.55, -7.30, -7.10, -7.65, -7.25]
	var tabla_b5 := [2.05, 2.15, 2.00, 2.25, 2.10, 1.95, 2.30, 2.12]
	var tabla_bout0 := [-4.65, -4.55, -4.50, -4.72, -4.60, -4.45, -4.75, -4.58]

	var v_idx := posmod(variante, 8)
	var w_rep: float = tabla_rep[v_idx]
	var b_rep: float = tabla_brep[v_idx]
	var w_cp: float = tabla_cp[v_idx]
	var w_vel4: float = tabla_wvel4[v_idx]
	var b4: float = tabla_b4[v_idx]
	var w_vel5: float = tabla_wvel5[v_idx]
	var b5: float = tabla_b5[v_idx]
	var b_out0: float = tabla_bout0[v_idx]

	# h0: repulsor muro izquierdo corto alcance (estrictamente simétrico con h1 para pasillos 1x1)
	red.pesos_oculta[0 * RedNeuronal.NUM_ENTRADAS + 1] = -2.5
	red.pesos_oculta[0 * RedNeuronal.NUM_ENTRADAS + 2] = -5.0
	red.pesos_oculta[0 * RedNeuronal.NUM_ENTRADAS + 3] = -7.0
	red.pesos_oculta[0 * RedNeuronal.NUM_ENTRADAS + 4] = -5.0
	red.sesgos_oculta[0] = b_rep

	# h1: repulsor muro derecho exactamente simétrico a h0
	red.pesos_oculta[1 * RedNeuronal.NUM_ENTRADAS + 9] = -2.5
	red.pesos_oculta[1 * RedNeuronal.NUM_ENTRADAS + 8] = -5.0
	red.pesos_oculta[1 * RedNeuronal.NUM_ENTRADAS + 7] = -7.0
	red.pesos_oculta[1 * RedNeuronal.NUM_ENTRADAS + 6] = -5.0
	red.sesgos_oculta[1] = b_rep

	# h2: brújula derecha 360° + sesgo espacial lateral simétrico
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 15] = 3.5
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 14] = -2.5
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 7] = 0.45
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 8] = 0.55
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 9] = 0.45
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 1] = -0.45
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 2] = -0.55
	red.pesos_oculta[2 * RedNeuronal.NUM_ENTRADAS + 3] = -0.45
	red.sesgos_oculta[2] = -0.45

	# h3: brújula izquierda 360° exactamente espejo de h2
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 15] = -3.5
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 14] = -2.5
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 1] = 0.45
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 2] = 0.55
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 3] = 0.45
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 7] = -0.45
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 8] = -0.55
	red.pesos_oculta[3 * RedNeuronal.NUM_ENTRADAS + 9] = -0.45
	red.sesgos_oculta[3] = 3.05

	# h4: frenado anticipado a alta velocidad / bajo agarre (cubre distancia de frenado ~216 px)
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 5] = 3.6
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 4] = 1.9
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 6] = 1.9
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 3] = 1.05
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 7] = 1.05
	if v_idx == 2 or v_idx == 4 or v_idx == 6:
		var w_r28 := 0.85 if v_idx == 2 else (1.10 if v_idx == 4 else 1.35)
		var w_cp4 := 0.65 if v_idx == 2 else (0.90 if v_idx == 4 else 1.15)
		red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 2] = w_r28
		red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 8] = w_r28
		red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 14] = w_cp4
		b4 -= (w_r28 * 1.1 + w_cp4 * 0.75)
	red.pesos_oculta[4 * RedNeuronal.NUM_ENTRADAS + 16] = w_vel4
	red.sesgos_oculta[4] = b4

	# h5: limitador por ancho de corredor + giro + anti-calado a baja velocidad (v01)
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 14] = 3.6
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 1] = 0.9
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 2] = 0.9
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 8] = 0.9
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 9] = 0.9
	red.pesos_oculta[5 * RedNeuronal.NUM_ENTRADAS + 16] = w_vel5
	red.sesgos_oculta[5] = b5

	# h6: guardia trasera en reversa
	red.pesos_oculta[6 * RedNeuronal.NUM_ENTRADAS + 12] = 2.5
	red.pesos_oculta[6 * RedNeuronal.NUM_ENTRADAS + 11] = 1.0
	red.pesos_oculta[6 * RedNeuronal.NUM_ENTRADAS + 13] = 1.0
	red.sesgos_oculta[6] = -1.1

	# h7: reversa de emergencia a distancia de parachoques (< 20 px)
	red.pesos_oculta[7 * RedNeuronal.NUM_ENTRADAS + 5] = 9.0
	red.pesos_oculta[7 * RedNeuronal.NUM_ENTRADAS + 4] = 3.0
	red.pesos_oculta[7 * RedNeuronal.NUM_ENTRADAS + 6] = 3.0
	red.sesgos_oculta[7] = -1.15 if v_idx == 0 else -0.85

	# Salida 0 (aceleración/freno)
	red.pesos_salida[0 * RedNeuronal.NUM_OCULTA + 4] = 3.0
	red.pesos_salida[0 * RedNeuronal.NUM_OCULTA + 5] = 2.8
	red.pesos_salida[0 * RedNeuronal.NUM_OCULTA + 6] = -0.45
	red.pesos_salida[0 * RedNeuronal.NUM_OCULTA + 7] = 2.8
	red.sesgos_salida[0] = b_out0

	# Salida 1 (dirección simétrica)
	red.pesos_salida[1 * RedNeuronal.NUM_OCULTA + 0] = w_rep
	red.pesos_salida[1 * RedNeuronal.NUM_OCULTA + 1] = -w_rep
	red.pesos_salida[1 * RedNeuronal.NUM_OCULTA + 2] = w_cp
	red.pesos_salida[1 * RedNeuronal.NUM_OCULTA + 3] = -w_cp
	red.sesgos_salida[1] = 0.0

	clamp_red_neuronal(red)
	return red


func _resolver_arbol(opciones: Dictionary) -> SceneTree:
	if opciones.has("arbol") and opciones["arbol"] is SceneTree:
		return opciones["arbol"] as SceneTree
	if root != null:
		return self
	return Engine.get_main_loop() as SceneTree


func evaluar_matriz_completa(opciones: Dictionary = {}, red_override: RedNeuronal = null) -> Dictionary:
	var arbol := _resolver_arbol(opciones)
	return await evaluar_matriz_en_arbol(arbol, red_override, opciones)


func entrenar_masivo(opciones: Dictionary = {}) -> Dictionary:
	var arbol := _resolver_arbol(opciones)
	return await entrenar_masivo_en_arbol(arbol, opciones)


func _ejecutar_cli() -> void:
	var cli := parsear_argumentos_cli(OS.get_cmdline_user_args())
	if bool(cli.get("ayuda", false)):
		_imprimir_uso_seguro()
		quit(0)
		return

	var modo := str(cli.get("modo", "seguro"))
	match modo:
		"evaluar":
			var red := _cargar_red_desde_cli(cli)
			if red == null:
				printerr("EntrenadorMasivo CLI: No se pudo cargar el cerebro especificado.")
				quit(1)
				return
			var res := await evaluar_matriz_en_arbol(self, red, cli)
			print("EntrenadorMasivo EVAL: %d/%d presets + %d/%d oficiales = %d/%d (%.2f%%) | modo=%s | %d ms" % [
				int(res["preset_pass"]), int(res["preset_total"]),
				int(res["oficial_pass"]), int(res["oficial_total"]),
				int(res["total_pass"]), int(res["total_combos"]),
				float(res["tasa"]) * 100.0,
				("rapido" if bool(res["modo_rapido"]) else "canonico"),
				int(res["duracion_ms"]),
			])
			if not (res["fallos"] as Array).is_empty():
				var conteo_mapas := {}
				for f_v in (res["fallos"] as Array):
					if f_v is Dictionary:
						var fd: Dictionary = f_v as Dictionary
						var mk: String = ("of_%d" % int(fd.get("oficial_idx", -1))) if bool(fd.get("es_oficial", false)) else str(fd.get("map_clave", "map_%d" % int(fd.get("map_id", 0))))
						conteo_mapas[mk] = int(conteo_mapas.get(mk, 0)) + 1
				var top_mapas: Array = []
				for mk in conteo_mapas.keys():
					top_mapas.append({"mapa": mk, "n": int(conteo_mapas[mk])})
				top_mapas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["n"]) > int(b["n"]))
				if top_mapas.size() > 10:
					top_mapas.resize(10)
				print("  Fallos por mapa: %s" % str(top_mapas))
				var muestra := (res["fallos"] as Array).slice(0, 15)
				print("  Primeros fallos: %s" % str(muestra))
			quit(0 if bool(res.get("ok", false)) else 1)
		"worker":
			var ok_w := await _ejecutar_cli_worker(cli)
			quit(0 if ok_w else 1)
		"worker_pop":
			var ok_wp := await _ejecutar_cli_worker_pop(cli)
			quit(0 if ok_wp else 1)
		"entrenar":
			var res_e := await entrenar_masivo_en_arbol(self, cli)
			print("EntrenadorMasivo ENTRENAR: ok=%s | niveles=%d | pass=%d/%d | %d ms" % [
				str(res_e.get("ok", false)),
				(res_e.get("recursos", []) as Array).size(),
				int(res_e.get("total_pass", 0)),
				int(res_e.get("total_combos", 0)),
				int(res_e.get("duracion_ms", 0)),
			])
			quit(0 if bool(res_e.get("ok", false)) else 1)
		_:
			_imprimir_uso_seguro()
			quit(0)


static func _cargar_red_desde_cli(cli: Dictionary) -> RedNeuronal:
	var ruta := str(cli.get("ruta_cerebro", "")).strip_edges()
	if ruta.is_empty():
		var niv := clampi(int(cli.get("nivel", 10)), 1, 10)
		ruta = CerebroEntrenado.ruta_para_nivel(niv)
	if not ResourceLoader.exists(ruta):
		return null
	var rec := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE) as CerebroEntrenado
	if rec == null or not rec.es_valido():
		return null
	return RedNeuronal.new(rec)


func _ejecutar_cli_worker(cli: Dictionary) -> bool:
	var red := _cargar_red_desde_cli(cli)
	var ruta_salida := str(cli.get("ruta_salida_json", "")).strip_edges()
	if red == null or ruta_salida.is_empty():
		printerr("EntrenadorMasivo WORKER: faltan --cerebro valido o --salida.")
		return false

	var opts := cli.duplicate(true)
	opts["workers"] = 1
	opts["imprimir_progreso"] = false
	var res := await evaluar_matriz_en_arbol(self, red, opts)

	var dir_padre := ruta_salida.get_base_dir()
	if not dir_padre.is_empty():
		var dir_abs := ProjectSettings.globalize_path(dir_padre) if (dir_padre.begins_with("res://") or dir_padre.begins_with("user://")) else dir_padre
		DirAccess.make_dir_recursive_absolute(dir_abs)

	var fa := FileAccess.open(ruta_salida, FileAccess.WRITE)
	if fa == null:
		printerr("EntrenadorMasivo WORKER: no se pudo escribir salida JSON en %s" % ruta_salida)
		return false
	fa.store_string(JSON.stringify(res))
	fa.close()
	return bool(res.get("ok", false))


func _ejecutar_cli_worker_pop(cli: Dictionary) -> bool:
	var ruta_entrada := str(cli.get("ruta_entrada_json", "")).strip_edges()
	var ruta_salida := str(cli.get("ruta_salida_json", "")).strip_edges()
	if ruta_entrada.is_empty() or ruta_salida.is_empty() or not FileAccess.file_exists(ruta_entrada):
		printerr("EntrenadorMasivo WORKER_POP: faltan --entrada o --salida validos.")
		return false

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta_entrada))
	if not (parsed is Dictionary):
		return false
	var payload: Dictionary = parsed as Dictionary
	var redes_arr: Array = payload.get("redes", [])
	var pares_desc: Array = payload.get("pares", [])
	var max_ticks := maxi(1, int(payload.get("max_ticks", TICKS_EVAL_DEFECTO)))
	var modo_rapido := bool(payload.get("modo_rapido", true))
	var st_arr: Array = payload.get("stride", [STRIDE_EMPAQUETADO_DEFECTO.x, STRIDE_EMPAQUETADO_DEFECTO.y])
	var stride := Vector2(float(st_arr[0]), float(st_arr[1])) if st_arr.size() >= 2 else STRIDE_EMPAQUETADO_DEFECTO

	var poblacion: Array[RedNeuronal] = []
	for r_var in redes_arr:
		if r_var is Dictionary:
			var r := _deserializar_red_dict(r_var as Dictionary)
			clamp_red_neuronal(r)
			poblacion.append(r)

	var pares := _reconstruir_pares_desde_desc(pares_desc)
	if poblacion.is_empty() or pares.is_empty():
		return false

	var modo_bench_estricto := bool(payload.get("modo_bench_estricto", false))

	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var slots := mini(poblacion.size(), maxi(1, int(payload.get("batch_slots", poblacion.size()))))
	var mundo := _construir_mundo_para_pares(self, pares, modo_rapido, stride, slots)
	var eval_res := await _evaluar_poblacion_en_pares(mundo, poblacion, pares, max_ticks, modo_bench_estricto)
	_destruir_mundo_empaquetado(mundo)
	await process_frame

	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8

	var fits: PackedFloat64Array = eval_res["fitnesses"]
	var tasas: PackedFloat64Array = eval_res["tasas"]
	var total_cps: PackedInt64Array = eval_res.get("total_cps", PackedInt64Array())
	var pass_masks: Array = eval_res.get("pass_masks", [])
	var fits_out: Array[float] = []
	var tasas_out: Array[float] = []
	var cps_out: Array[int] = []
	for i in range(fits.size()):
		fits_out.append(fits[i])
		tasas_out.append(tasas[i])
		cps_out.append(int(total_cps[i]) if i < total_cps.size() else 0)

	var dir_padre := ruta_salida.get_base_dir()
	if not dir_padre.is_empty():
		var dir_abs := ProjectSettings.globalize_path(dir_padre) if (dir_padre.begins_with("res://") or dir_padre.begins_with("user://")) else dir_padre
		DirAccess.make_dir_recursive_absolute(dir_abs)

	var fa := FileAccess.open(ruta_salida, FileAccess.WRITE)
	if fa == null:
		return false
	fa.store_string(JSON.stringify({
		"ok": true,
		"fitnesses": fits_out,
		"tasas": tasas_out,
		"total_cps": cps_out,
		"pass_masks": pass_masks,
	}))
	fa.close()
	return true


static func evaluar_matriz_en_arbol(
	arbol: SceneTree,
	red: RedNeuronal,
	opciones: Dictionary = {}
) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var map_ids: Array[int] = _extraer_ids(opciones.get("map_ids", _rango_enteros(1, MapaPreset.TOTAL_PRESETS)), 1, MapaPreset.TOTAL_PRESETS)
	var vehicle_ids: Array[int] = _extraer_ids(opciones.get("vehicle_ids", _rango_enteros(PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID)), PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID)
	var incluir_oficiales: bool = bool(opciones.get("incluir_oficiales", true))
	var oficial_ids: Array[int] = _extraer_ids(opciones.get("oficial_ids", [0, 1, 2] if incluir_oficiales else []), 0, 2)
	if not incluir_oficiales:
		oficial_ids.clear()

	var max_ticks: int = maxi(1, int(opciones.get("max_ticks", TICKS_EVAL_DEFECTO)))
	var modo_rapido: bool = bool(opciones.get("modo_rapido", true))
	var stride: Vector2 = opciones.get("stride", STRIDE_EMPAQUETADO_DEFECTO)
	var workers: int = clampi(int(opciones.get("workers", 1)), 1, 32)
	var batch_defecto: int = BATCH_MAPAS_EVAL if modo_rapido else 1
	var batch_mapas: int = maxi(1, int(opciones.get("batch_mapas", batch_defecto)))

	var preset_total := map_ids.size() * vehicle_ids.size()
	var oficial_total := oficial_ids.size() * DatosSimulacion.ORDEN_ARQUETIPOS.size()
	var total_combos := preset_total + oficial_total

	if arbol == null or arbol.root == null:
		return {
			"ok": false,
			"error": "SceneTree inválido",
			"preset_pass": 0,
			"preset_total": preset_total,
			"oficial_pass": 0,
			"oficial_total": oficial_total,
			"total_pass": 0,
			"total_combos": total_combos,
			"tasa": 0.0,
			"fallos": [],
			"modo_rapido": modo_rapido,
			"duracion_ms": Time.get_ticks_msec() - t0,
		}

	if red == null:
		return {
			"ok": false,
			"error": "Red neuronal nula",
			"preset_pass": 0,
			"preset_total": preset_total,
			"oficial_pass": 0,
			"oficial_total": oficial_total,
			"total_pass": 0,
			"total_combos": total_combos,
			"tasa": 0.0,
			"fallos": [],
			"modo_rapido": modo_rapido,
			"duracion_ms": Time.get_ticks_msec() - t0,
		}

	if total_combos == 0:
		return {
			"ok": true,
			"preset_pass": 0,
			"preset_total": 0,
			"oficial_pass": 0,
			"oficial_total": 0,
			"total_pass": 0,
			"total_combos": 0,
			"tasa": 1.0,
			"fallos": [],
			"modo_rapido": modo_rapido,
			"duracion_ms": Time.get_ticks_msec() - t0,
		}

	var red_eval := red.clonar()
	clamp_red_neuronal(red_eval)

	var total_trabajos := map_ids.size() + oficial_ids.size()
	if workers > 1 and total_trabajos >= 2:
		var res_workers := await _evaluar_con_workers(arbol, red_eval, map_ids, vehicle_ids, oficial_ids, max_ticks, modo_rapido, stride, workers)
		if bool(res_workers.get("_sharding_ok", false)):
			res_workers.erase("_sharding_ok")
			res_workers["duracion_ms"] = Time.get_ticks_msec() - t0
			return res_workers

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var circuitos_preset := _cargar_circuitos_preset(map_ids)
	var perfiles_preset := _cargar_perfiles_preset(vehicle_ids)
	var circuitos_of := _cargar_circuitos_oficiales(oficial_ids)
	var perfiles_of := _cargar_perfiles_oficiales()

	var preset_pass := 0
	var oficial_pass := 0
	var fallos: Array[Dictionary] = []

	if not circuitos_preset.is_empty() and not perfiles_preset.is_empty():
		var idx_m := 0
		while idx_m < circuitos_preset.size():
			var fin_m := mini(idx_m + batch_mapas, circuitos_preset.size())
			var sub_circs: Array[Dictionary] = []
			for k in range(idx_m, fin_m):
				sub_circs.append(circuitos_preset[k])

			var mundo := _construir_mundo_empaquetado(arbol, sub_circs, perfiles_preset.size(), modo_rapido, stride)
			var lote_res := await _simular_mundo_empaquetado(mundo, red_eval, perfiles_preset, max_ticks)
			_destruir_mundo_empaquetado(mundo)
			await arbol.process_frame

			for mi in range(sub_circs.size()):
				var circ := sub_circs[mi]
				for vi in range(perfiles_preset.size()):
					var slot := mi * perfiles_preset.size() + vi
					var r: Dictionary = lote_res[slot]
					if bool(r.get("completado", false)):
						preset_pass += 1
					else:
						fallos.append({
							"es_oficial": false,
							"map_id": int(circ.get("id", 0)),
							"map_clave": str(circ.get("clave", "")),
							"veh_id": int(perfiles_preset[vi].get("id", 0)),
							"veh_clave": str(perfiles_preset[vi].get("clave", "")),
							"vueltas": int(r.get("vueltas", 1)),
							"checkpoints": int(r.get("checkpoints", 0)),
							"total_checkpoints": int(r.get("total_checkpoints", 0)),
							"chocado": bool(r.get("chocado", false)),
							"motivo": str(r.get("motivo", "")),
							"ticks_vivos": int(r.get("ticks_vivos", 0)),
							"ticks_completar": int(r.get("ticks_completar", -1)),
							"ticks_frenado": int(r.get("ticks_frenado", 0)),
							"ticks_reversa": int(r.get("ticks_reversa", 0)),
						})
			idx_m = fin_m

	if not circuitos_of.is_empty() and not perfiles_of.is_empty():
		var idx_o := 0
		var batch_of := circuitos_of.size() if modo_rapido else mini(batch_mapas, circuitos_of.size())
		while idx_o < circuitos_of.size():
			var fin_o := mini(idx_o + batch_of, circuitos_of.size())
			var sub_of: Array[Dictionary] = []
			for k in range(idx_o, fin_o):
				sub_of.append(circuitos_of[k])
			var mundo_of := _construir_mundo_empaquetado(arbol, sub_of, perfiles_of.size(), modo_rapido, stride)
			var lote_of := await _simular_mundo_empaquetado(mundo_of, red_eval, perfiles_of, max_ticks)
			_destruir_mundo_empaquetado(mundo_of)
			await arbol.process_frame

			for mi in range(sub_of.size()):
				var circ_o := sub_of[mi]
				for vi in range(perfiles_of.size()):
					var slot_o := mi * perfiles_of.size() + vi
					var ro: Dictionary = lote_of[slot_o]
					if bool(ro.get("completado", false)):
						oficial_pass += 1
					else:
						fallos.append({
							"es_oficial": true,
							"oficial_idx": int(circ_o.get("oficial_idx", idx_o + mi)),
							"map_clave": str(circ_o.get("clave", "")),
							"veh_nombre": str(perfiles_of[vi].get("nombre", "")),
							"vueltas": int(ro.get("vueltas", 1)),
							"checkpoints": int(ro.get("checkpoints", 0)),
							"total_checkpoints": int(ro.get("total_checkpoints", 0)),
							"chocado": bool(ro.get("chocado", false)),
							"motivo": str(ro.get("motivo", "")),
							"ticks_vivos": int(ro.get("ticks_vivos", 0)),
							"ticks_completar": int(ro.get("ticks_completar", -1)),
							"ticks_frenado": int(ro.get("ticks_frenado", 0)),
							"ticks_reversa": int(ro.get("ticks_reversa", 0)),
						})
			idx_o = fin_o

	Engine.physics_ticks_per_second = tps_orig
	Engine.time_scale = scale_orig
	Engine.max_physics_steps_per_frame = max_steps_orig

	var total_pass := preset_pass + oficial_pass
	var tasa := float(total_pass) / float(maxi(1, total_combos))
	return {
		"ok": true,
		"preset_pass": preset_pass,
		"preset_total": preset_total,
		"oficial_pass": oficial_pass,
		"oficial_total": oficial_total,
		"total_pass": total_pass,
		"total_combos": total_combos,
		"tasa": tasa,
		"fallos": fallos,
		"modo_rapido": modo_rapido,
		"duracion_ms": Time.get_ticks_msec() - t0,
	}


static func _evaluar_con_workers(
	arbol: SceneTree,
	red: RedNeuronal,
	map_ids: Array[int],
	vehicle_ids: Array[int],
	oficial_ids: Array[int],
	max_ticks: int,
	modo_rapido: bool,
	stride: Vector2,
	workers: int
) -> Dictionary:
	var run_id := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var tmp_rel := "user://entrenador_masivo_tmp/%s" % run_id
	var tmp_abs := ProjectSettings.globalize_path(tmp_rel)
	var err_dir := DirAccess.make_dir_recursive_absolute(tmp_abs)
	if err_dir != OK:
		return {"_sharding_ok": false}

	var red_clon := red.clonar()
	clamp_red_neuronal(red_clon)
	var cerebro_rel := "%s/candidato.tres" % tmp_rel
	var rec_tmp := EntrenadorGenetico.crear_recurso_nivel(10, red_clon, 0.0)
	if ResourceSaver.save(rec_tmp, cerebro_rel) != OK:
		_limpiar_dir_recursivo(tmp_abs)
		return {"_sharding_ok": false}

	var num_w := mini(workers, maxi(1, map_ids.size() + (1 if not oficial_ids.is_empty() else 0)))
	var map_shards: Array = []
	for _w in range(num_w):
		map_shards.append([])
	for idx in range(map_ids.size()):
		(map_shards[idx % num_w] as Array).append(map_ids[idx])

	var exe := OS.get_executable_path()
	var proj_path := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var veh_csv := _unir_enteros(vehicle_ids)
	var proc_infos: Array[Dictionary] = []

	for w in range(num_w):
		var m_shard: Array = map_shards[w]
		var of_shard: Array[int] = []
		if w == 0:
			of_shard = oficial_ids
		if m_shard.is_empty() and of_shard.is_empty():
			continue

		var out_rel := "%s/worker_%d.json" % [tmp_rel, w]
		var args := PackedStringArray([
			"--headless",
			"--path", proj_path,
			"--script", "res://Assets/Scripts/Ia/EntrenadorMasivo.gd",
			"--",
			"--worker",
			"--cerebro=%s" % cerebro_rel,
			"--salida=%s" % out_rel,
			"--ticks=%d" % max_ticks,
			"--stride-x=%.1f" % stride.x,
			"--stride-y=%.1f" % stride.y,
		])
		args.append("--rapido" if modo_rapido else "--canonico")
		args.append("--mapas=%s" % (_unir_enteros(m_shard) if not m_shard.is_empty() else "none"))
		args.append("--vehiculos=%s" % (veh_csv if not veh_csv.is_empty() else "none"))
		if of_shard.is_empty():
			args.append("--sin-oficiales")
		else:
			args.append("--oficiales=%s" % _unir_enteros(of_shard))

		var pid := OS.create_process(exe, args, false)
		if pid <= 0:
			for info in proc_infos:
				var p_old := int(info["pid"])
				if OS.is_process_running(p_old):
					OS.kill(p_old)
			_limpiar_dir_recursivo(tmp_abs)
			return {"_sharding_ok": false}
		proc_infos.append({"pid": pid, "out_rel": out_rel})

	var limite_ms := Time.get_ticks_msec() + 1800000
	while Time.get_ticks_msec() < limite_ms:
		var alguno_vivo := false
		for info in proc_infos:
			if OS.is_process_running(int(info["pid"])):
				alguno_vivo = true
				break
		if not alguno_vivo:
			break
		await arbol.create_timer(0.05).timeout

	var preset_pass := 0
	var preset_total := 0
	var oficial_pass := 0
	var oficial_total := 0
	var fallos: Array[Dictionary] = []
	var todo_ok := true

	for info in proc_infos:
		var pid := int(info["pid"])
		if OS.is_process_running(pid):
			OS.kill(pid)
			todo_ok = false
			continue
		var out_rel := str(info["out_rel"])
		if not FileAccess.file_exists(out_rel):
			todo_ok = false
			continue
		var txt := FileAccess.get_file_as_string(out_rel)
		var parsed: Variant = JSON.parse_string(txt)
		if not (parsed is Dictionary):
			todo_ok = false
			continue
		var d: Dictionary = parsed as Dictionary
		if not bool(d.get("ok", false)):
			todo_ok = false
			continue
		preset_pass += int(d.get("preset_pass", 0))
		preset_total += int(d.get("preset_total", 0))
		oficial_pass += int(d.get("oficial_pass", 0))
		oficial_total += int(d.get("oficial_total", 0))
		var f_arr: Variant = d.get("fallos", [])
		if f_arr is Array:
			for f_item in (f_arr as Array):
				if f_item is Dictionary:
					fallos.append(_normalizar_fallo_json(f_item as Dictionary))

	_limpiar_dir_recursivo(tmp_abs)
	if not todo_ok:
		return {"_sharding_ok": false}

	var total_pass := preset_pass + oficial_pass
	var total_combos := preset_total + oficial_total
	return {
		"_sharding_ok": true,
		"workers_usados": proc_infos.size(),
		"ok": true,
		"preset_pass": preset_pass,
		"preset_total": preset_total,
		"oficial_pass": oficial_pass,
		"oficial_total": oficial_total,
		"total_pass": total_pass,
		"total_combos": total_combos,
		"tasa": float(total_pass) / float(maxi(1, total_combos)),
		"fallos": fallos,
		"modo_rapido": modo_rapido,
	}


static func _normalizar_fallo_json(item: Dictionary) -> Dictionary:
	var norm := item.duplicate(true)
	for k in ["map_id", "veh_id", "oficial_idx", "vueltas", "checkpoints", "total_checkpoints", "ticks_vivos", "ticks_completar", "ticks_frenado", "ticks_reversa"]:
		if norm.has(k):
			norm[k] = int(norm[k])
	for k_bool in ["es_oficial", "chocado"]:
		if norm.has(k_bool):
			norm[k_bool] = bool(norm[k_bool])
	for k_str in ["map_clave", "veh_clave", "veh_nombre", "motivo"]:
		if norm.has(k_str):
			norm[k_str] = str(norm[k_str])
	return norm


static func _limpiar_dir_recursivo(ruta_abs: String) -> void:
	if ruta_abs.is_empty() or not DirAccess.dir_exists_absolute(ruta_abs):
		return
	var da := DirAccess.open(ruta_abs)
	if da != null:
		da.list_dir_begin()
		var nombre := da.get_next()
		while not nombre.is_empty():
			if nombre != "." and nombre != "..":
				var sub := ruta_abs.path_join(nombre)
				if da.current_is_dir():
					_limpiar_dir_recursivo(sub)
				else:
					DirAccess.remove_absolute(sub)
			nombre = da.get_next()
		da.list_dir_end()
	DirAccess.remove_absolute(ruta_abs)


static func _unir_enteros(arr: Array) -> String:
	var partes := PackedStringArray()
	for v in arr:
		partes.append(str(int(v)))
	return ",".join(partes)


static func _extraer_ids(raw: Variant, min_v: int, max_v: int) -> Array[int]:
	var res: Array[int] = []
	var vistos := {}
	if raw is Array:
		for item in (raw as Array):
			var v := clampi(int(item), min_v, max_v)
			if not vistos.has(v):
				vistos[v] = true
				res.append(v)
	return res


static func _cargar_circuitos_preset(map_ids: Array[int]) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for mid in map_ids:
		var ruta := MapaPreset.ruta_para_id(mid)
		if not ResourceLoader.exists(ruta):
			continue
		var mp := ResourceLoader.load(ruta) as MapaPreset
		if mp == null:
			continue
		var circ := mp.a_diccionario_circuito()
		circ["es_oficial"] = false
		lista.append(circ)
	return lista


static func _cargar_circuitos_oficiales(oficial_ids: Array[int]) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for oid in oficial_ids:
		var arq := ArquetiposPista.obtener_arquetipo(oid, 16)
		arq["ancho_pista"] = 48.0
		arq["es_oficial"] = true
		arq["oficial_idx"] = oid
		lista.append(arq)
	return lista


static func _cargar_perfiles_preset(vehicle_ids: Array[int]) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for vid in vehicle_ids:
		var ruta := PresetVehiculo.ruta_para_id(vid)
		if not ResourceLoader.exists(ruta):
			continue
		var pv := ResourceLoader.load(ruta) as PresetVehiculo
		if pv == null:
			continue
		var d := pv.a_diccionario()
		d["color"] = Color.CYAN
		d["nivel_ia"] = 10
		d["es_humano"] = false
		d["es_oficial"] = false
		lista.append(d)
	return lista


static func _cargar_perfiles_oficiales() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for arq_name: String in DatosSimulacion.ORDEN_ARQUETIPOS:
		var base: Dictionary = DatosSimulacion.ARQUETIPOS_VEHICULO.get(arq_name, {})
		var d := base.duplicate(true)
		d["nombre"] = arq_name
		d["arquetipo"] = arq_name
		d["color"] = Color.CYAN
		d["nivel_ia"] = 10
		d["es_humano"] = false
		d["es_oficial"] = true
		lista.append(d)
	return lista


static func _construir_mundo_empaquetado(
	arbol: SceneTree,
	circuitos: Array[Dictionary],
	slots_por_mapa: int,
	modo_rapido: bool,
	stride: Vector2
) -> Dictionary:
	var mundo := Node2D.new()
	mundo.name = "EntrenadorMasivoMundo"
	arbol.root.add_child(mundo)

	var ps_car := ResourceLoader.load(RUTA_VEHICULO_ESCENA) as PackedScene
	var ps_cp := null if modo_rapido else (ResourceLoader.load(RUTA_CHECKPOINT_ESCENA) as PackedScene)

	var n_mapas := circuitos.size()
	var cols := maxi(1, ceili(sqrt(float(maxi(1, n_mapas)))))

	var map_metas: Array[Dictionary] = []
	var coches: Array[VehiculoAgente] = []
	var slot_map_idx: Array[int] = []
	var slot_cp_positions: Array[PackedVector2Array] = []
	var slot_cp_radii_sq: Array[PackedFloat64Array] = []
	var slot_pos_salida: Array[Vector2] = []

	for mi in range(n_mapas):
		var circ := circuitos[mi]
		var col := mi % cols
		var fila := int(mi / cols)
		var offset := Vector2(float(col) * stride.x, float(fila) * stride.y)

		var pista_node := Node2D.new()
		pista_node.name = "Pista_%d" % mi
		pista_node.position = offset
		mundo.add_child(pista_node)

		var val: Dictionary = circ.get("validacion", {})
		var valido := bool(val.get("valido", false))
		var cps: Array = val.get("checkpoints", [])
		var eje: Array = val.get("eje_central", [])
		var radios: Array = val.get("radios_eje", [])
		var tam: float = float(circ.get("tam_celda", 16))
		var ancho: float = float(circ.get("ancho_pista", maxf(float(int(circ.get("grosor_celdas", 3))) * tam, 32.0)))
		var meta: Vector2i = circ.get("celda_meta", Vector2i(-1, -1))
		var pos_salida_local := Vector2(meta) * tam + Vector2.ONE * (tam * 0.5)
		var pos_salida := offset + pos_salida_local
		var rot_salida := float(val.get("rotacion_salida", 0.0))

		var pos_cps := PackedVector2Array()
		var rads_sq := PackedFloat64Array()

		if valido:
			ConstructorPista.construir_pista_suave(pista_node, circ.get("celdas", {}), true)
			if modo_rapido:
				var a_liberar: Array[Node] = []
				for hijo in pista_node.get_children():
					if not (hijo is StaticBody2D):
						a_liberar.append(hijo)
				for hijo in a_liberar:
					pista_node.remove_child(hijo)
					hijo.free()

			for ci in range(cps.size()):
				var cp_celda := cps[ci] as Vector2i
				var pos_cp_local := Vector2(cp_celda) * tam + Vector2.ONE * (tam * 0.5)
				var pos_cp := offset + pos_cp_local
				pos_cps.append(pos_cp)
				var idx_eje := eje.find(cp_celda)
				var radio_local := float(radios[idx_eje]) if idx_eje >= 0 and idx_eje < radios.size() else 0.0
				var radio_cp := clampf(maxf(radio_local, ancho * 0.5) + 2.0, 16.0, 48.0)
				rads_sq.append(radio_cp * radio_cp)

				if not modo_rapido and ps_cp != null:
					var cp_node := ps_cp.instantiate() as CheckpointArea
					cp_node.id_checkpoint = ci
					cp_node.visible = false
					cp_node.position = pos_cp_local
					var col_shape := cp_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
					if col_shape != null:
						var forma := CircleShape2D.new()
						forma.radius = radio_cp
						col_shape.shape = forma
					pista_node.add_child(cp_node)

			if not pos_cps.is_empty():
				rot_salida = (pos_cps[0] - pos_salida).angle()

		map_metas.append({
			"valido": valido,
			"offset": offset,
			"pos_salida": pos_salida,
			"rot_salida": rot_salida,
			"pos_cps": pos_cps,
			"rads_sq": rads_sq,
			"total_cps": pos_cps.size(),
		})

		for _si in range(slots_por_mapa):
			var car := ps_car.instantiate() as VehiculoAgente
			car.mostrar_sensores = false
			car.mostrar_estela = false
			pista_node.add_child(car)
			_desactivar_coche(car)
			coches.append(car)
			slot_map_idx.append(mi)
			slot_cp_positions.append(pos_cps)
			slot_cp_radii_sq.append(rads_sq)
			slot_pos_salida.append(pos_salida)

	var stepper := _StepperMasivo.new()
	stepper.name = "StepperMasivo"
	stepper.process_physics_priority = 100
	stepper.configurar_geometria(
		coches,
		slot_cp_positions,
		slot_cp_radii_sq,
		slot_pos_salida,
		modo_rapido
	)
	stepper.set_physics_process(false)
	mundo.add_child(stepper)

	return {
		"arbol": arbol,
		"mundo": mundo,
		"stepper": stepper,
		"coches": coches,
		"ps_car": ps_car,
		"map_metas": map_metas,
		"slot_map_idx": slot_map_idx,
		"slots_por_mapa": slots_por_mapa,
		"modo_rapido": modo_rapido,
		"wave_count": 0,
	}


static func _simular_mundo_empaquetado(
	mundo_dict: Dictionary,
	red: Variant,
	perfiles: Array[Dictionary],
	max_ticks: int
) -> Array[Dictionary]:
	var asignaciones: Array[Dictionary] = []
	var map_metas: Array[Dictionary] = mundo_dict["map_metas"]
	for _mi in range(map_metas.size()):
		for vi in range(perfiles.size()):
			asignaciones.append({"perfil": perfiles[vi], "red": red})
	return await _simular_mundo_asignaciones(mundo_dict, asignaciones, max_ticks)


static func _simular_mundo_asignaciones(
	mundo_dict: Dictionary,
	asignaciones: Array[Dictionary],
	max_ticks: int
) -> Array[Dictionary]:
	var arbol: SceneTree = mundo_dict.get("arbol", null) as SceneTree
	var coches: Array[VehiculoAgente] = mundo_dict["coches"]
	var map_metas: Array[Dictionary] = mundo_dict["map_metas"]
	var slot_map_idx: Array[int] = mundo_dict["slot_map_idx"]
	var stepper := mundo_dict["stepper"] as _StepperMasivo
	var wave_count := int(mundo_dict.get("wave_count", 0))

	if wave_count == 0:
		if arbol != null:
			await arbol.physics_frame
	else:
		var ps_car: PackedScene = mundo_dict.get("ps_car", null) as PackedScene
		if ps_car == null:
			ps_car = ResourceLoader.load(RUTA_VEHICULO_ESCENA) as PackedScene
		for i in range(coches.size()):
			var old_car := coches[i]
			if old_car != null and is_instance_valid(old_car):
				var padre := old_car.get_parent()
				if padre != null:
					padre.remove_child(old_car)
				old_car.free()
				if padre != null and ps_car != null:
					var new_car := ps_car.instantiate() as VehiculoAgente
					new_car.mostrar_sensores = false
					new_car.mostrar_estela = false
					padre.add_child(new_car)
					_desactivar_coche(new_car)
					coches[i] = new_car
		stepper.coches = coches
		if arbol != null:
			await arbol.process_frame
	mundo_dict["wave_count"] = wave_count + 1

	var activos_iniciales: Array[bool] = []
	activos_iniciales.resize(coches.size())
	activos_iniciales.fill(false)

	for i in range(coches.size()):
		var car := coches[i]
		if i >= asignaciones.size():
			_desactivar_coche(car)
			continue
		var asig: Dictionary = asignaciones[i]
		if asig.is_empty():
			_desactivar_coche(car)
			continue
		var mi := slot_map_idx[i]
		var meta_m: Dictionary = map_metas[mi]
		if not bool(meta_m["valido"]):
			_desactivar_coche(car)
			continue
		var pos_salida: Vector2 = meta_m["pos_salida"]
		var rot_salida: float = float(meta_m["rot_salida"])
		var pos_cps: PackedVector2Array = meta_m["pos_cps"]
		var cfg: Dictionary = asig.get("perfil", {})
		var red_slot: Variant = asig.get("red", null)
		_reactivar_coche(car, cfg, red_slot, pos_salida, rot_salida, pos_cps)
		activos_iniciales[i] = true

	stepper.iniciar_oleada(activos_iniciales, max_ticks)
	stepper.set_physics_process(true)
	if not stepper.terminado:
		await stepper.completado
	stepper.set_physics_process(false)

	var resultados: Array[Dictionary] = []
	resultados.resize(coches.size())
	for i in range(coches.size()):
		var car := coches[i]
		var mi := slot_map_idx[i]
		var meta_m: Dictionary = map_metas[mi]
		if not activos_iniciales[i]:
			resultados[i] = {
				"completado": false,
				"vueltas": 1,
				"checkpoints": 0,
				"total_checkpoints": int(meta_m["total_cps"]),
				"progreso_cp": 0.0,
				"distancia": 0.0,
				"oscilacion": 0.0,
				"chocado": true,
				"motivo": "CircuitoInvalido",
				"ticks_vivos": 0,
				"ticks_completar": -1,
				"ticks_frenado": 0,
				"ticks_frenado_bench": 0,
				"ticks_reversa": 0,
			}
			continue

		var comp := stepper.completados[i] or (car.vuelta_actual >= 2 and not car.esta_chocado)
		var pos_cps: PackedVector2Array = meta_m["pos_cps"]
		var prog_cp := 0.0
		if not comp and not pos_cps.is_empty():
			var sig_cp := (car.ultimo_checkpoint + 1) % pos_cps.size()
			var p_sig := pos_cps[sig_cp]
			var p_prev: Vector2 = meta_m["pos_salida"] if car.ultimo_checkpoint < 0 else pos_cps[car.ultimo_checkpoint]
			var seg_len := maxf(p_prev.distance_to(p_sig), 1.0)
			prog_cp = clampf(1.0 - (car.global_position.distance_to(p_sig) / seg_len), 0.0, 1.0)

		var tv := maxi(1, stepper.ticks_vivos[i])
		resultados[i] = {
			"completado": comp,
			"vueltas": car.vuelta_actual,
			"checkpoints": car.checkpoints_cruzados,
			"total_checkpoints": pos_cps.size(),
			"progreso_cp": prog_cp,
			"distancia": stepper.distancias[i],
			"oscilacion": stepper.suma_oscilacion[i] / float(tv),
			"chocado": car.esta_chocado,
			"motivo": car.motivo_choque,
			"ticks_vivos": stepper.ticks_vivos[i],
			"ticks_completar": stepper.ticks_completar[i],
			"ticks_frenado": stepper.ticks_frenado[i],
			"ticks_frenado_bench": stepper.ticks_frenado_bench[i],
			"ticks_reversa": stepper.ticks_reversa[i],
		}
		_desactivar_coche(car)

	return resultados


static func _destruir_mundo_empaquetado(mundo_dict: Dictionary) -> void:
	var mundo: Variant = mundo_dict.get("mundo", null)
	if mundo is Node and is_instance_valid(mundo):
		(mundo as Node).queue_free()


static func _establecer_sensores_activos(car: VehiculoAgente, activo: bool) -> void:
	if car == null or car.nodo_sensores == null:
		return
	for hijo in car.nodo_sensores.get_children():
		if hijo is RayCast2D:
			(hijo as RayCast2D).enabled = activo


static func _desactivar_coche(car: VehiculoAgente) -> void:
	if car == null:
		return
	car.set_physics_process(false)
	car.collision_layer = 0
	car.collision_mask = 0
	_establecer_sensores_activos(car, false)


static func _reactivar_coche(
	car: VehiculoAgente,
	cfg: Dictionary,
	red: Variant,
	pos_salida: Vector2,
	rot_salida: float,
	pos_cps: PackedVector2Array
) -> void:
	car.collision_layer = 2
	car.collision_mask = 1
	_establecer_sensores_activos(car, true)
	car.mostrar_sensores = false
	car.mostrar_estela = false
	car.configurar(cfg)
	car.posiciones_checkpoints = pos_cps
	car.cerebro = red
	car.reiniciar_estado(pos_salida, rot_salida, pos_cps.size())
	car.set_physics_process(true)


static func entrenar_masivo_en_arbol(
	arbol: SceneTree,
	opciones: Dictionary = {}
) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	if arbol == null or arbol.root == null:
		return {"ok": false, "error": "SceneTree inválido", "recursos": [], "duracion_ms": 0}

	var dir_salida: String = str(opciones.get("dir_salida", RUTA_PRESETS_IA)).strip_edges().trim_suffix("/")
	if dir_salida.is_empty():
		dir_salida = RUTA_PRESETS_IA
	var guardar_en_disco: bool = bool(opciones.get("guardar_en_disco", true))
	var dry_run: bool = bool(opciones.get("dry_run", false))
	var solo_n10: bool = bool(opciones.get("solo_n10", false))
	var map_ids: Array[int] = _extraer_ids(opciones.get("map_ids", _rango_enteros(1, MapaPreset.TOTAL_PRESETS)), 1, MapaPreset.TOTAL_PRESETS)
	var vehicle_ids: Array[int] = _extraer_ids(opciones.get("vehicle_ids", _rango_enteros(PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID)), PresetVehiculo.MIN_ID, PresetVehiculo.MAX_ID)
	var incluir_oficiales: bool = bool(opciones.get("incluir_oficiales", true))
	var oficial_ids: Array[int] = _extraer_ids(opciones.get("oficial_ids", [0, 1, 2] if incluir_oficiales else []), 0, 2)
	if not incluir_oficiales:
		oficial_ids.clear()

	var tamano_poblacion: int = maxi(4, int(opciones.get("tamano_poblacion", 32)))
	var max_generaciones: int = maxi(1, int(opciones.get("max_generaciones", 80)))
	var max_ticks: int = maxi(1, int(opciones.get("max_ticks", TICKS_EVAL_DEFECTO)))
	var modo_rapido: bool = bool(opciones.get("modo_rapido", true))
	var workers: int = clampi(int(opciones.get("workers", 1)), 1, 32)
	var semilla: int = int(opciones.get("semilla", 202612))
	var sembrar_desde_disco: bool = bool(opciones.get("sembrar_desde_disco", true))
	var imprimir_progreso: bool = bool(opciones.get("imprimir_progreso", true))
	var verificar_canonico: bool = bool(opciones.get("verificar_canonico", true))
	var stride: Vector2 = opciones.get("stride", STRIDE_EMPAQUETADO_DEFECTO)

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla

	var circuitos_preset := _cargar_circuitos_preset(map_ids)
	var perfiles_preset := _cargar_perfiles_preset(vehicle_ids)
	var circuitos_of := _cargar_circuitos_oficiales(oficial_ids)
	var perfiles_of := _cargar_perfiles_oficiales()

	# 1. Pool inicial de semillas (puras 18 -> 8 -> 2 en [-10, 10])
	var poblacion: Array[RedNeuronal] = []
	var hof_redes: Array[RedNeuronal] = []
	var hof_fits: Array[float] = []

	var red_novato := RedNeuronal.new()
	red_novato.inicializar_aleatorio(semilla + 17, 0.85)
	clamp_red_neuronal(red_novato)
	_registrar_en_hof(hof_redes, hof_fits, red_novato, 0.0)

	if sembrar_desde_disco:
		for niv_s in [10, 8, 5, 1]:
			var ruta_s := CerebroEntrenado.ruta_para_nivel(niv_s)
			if ResourceLoader.exists(ruta_s):
				var rec_s := ResourceLoader.load(ruta_s, "", ResourceLoader.CACHE_MODE_IGNORE) as CerebroEntrenado
				if rec_s != null and rec_s.es_valido():
					var rs := RedNeuronal.new(rec_s)
					clamp_red_neuronal(rs)
					if niv_s >= 5:
						poblacion.append(rs)
					_registrar_en_hof(hof_redes, hof_fits, rs, 0.0)

	for v_ms in range(8):
		var rms := crear_semilla_multiescala(v_ms)
		poblacion.append(rms)
		_registrar_en_hof(hof_redes, hof_fits, rms, 0.0)

	for v_eg in range(4):
		var reg := EntrenadorGenetico._crear_semilla_brujula_frenado(v_eg)
		clamp_red_neuronal(reg)
		poblacion.append(reg)
		_registrar_en_hof(hof_redes, hof_fits, reg, 0.0)

	while poblacion.size() < tamano_poblacion:
		var base := poblacion[rng.randi_range(0, mini(poblacion.size() - 1, 7))].clonar()
		base.mutar(0.25, rng.randf_range(0.08, 0.25), rng)
		clamp_red_neuronal(base)
		poblacion.append(base)
	if poblacion.size() > tamano_poblacion:
		poblacion.resize(tamano_poblacion)

	# 2. Construcción de pares curriculares (Hard Core Set restringido a los IDs activos)
	var pares_nucleo := _construir_pares_nucleo(circuitos_preset, perfiles_preset, circuitos_of, perfiles_of)
	if pares_nucleo.is_empty():
		return {"ok": false, "error": "Sin pares válidos para entrenar", "recursos": [], "duracion_ms": Time.get_ticks_msec() - t0}

	var pares_activos: Array[Dictionary] = pares_nucleo.duplicate()
	var nucleo_keys := {}
	var failure_keys := {}
	for p in pares_activos:
		var k_str := str(p["key"])
		nucleo_keys[k_str] = true
		failure_keys[k_str] = true

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var campeon: RedNeuronal = poblacion[0].clonar()
	var campeon_pares: RedNeuronal = poblacion[0].clonar()
	var campeon_auditado: RedNeuronal = null
	var ultimo_campeon_auditado: RedNeuronal = null
	var mejor_fit_global := -INF
	var mejor_fit_pares := -INF
	var mejor_pass_pares: int = -1
	var mejor_tasa_nucleo := 0.0
	var mejor_audit_pass := -1
	var mejor_audit_prog := -1.0
	var audit_gen0_pass := -1
	var audit_gen0_prog := -1.0
	var aud0_combos_ref := 0
	var mejor_bench_fallos: int = 999999
	var bench_fallo_activo := false
	var audit_canon_final: Dictionary = {}
	var bench_ok_final := false
	var sigma_boost_gens := 0
	var gens_sin_mejora := 0
	var gens_desde_hem := 0
	var inyectar_diversos := false
	var recentrar_en_campeon := false
	var es_smoke_acotado := (circuitos_preset.size() * perfiles_preset.size() <= 16 and max_generaciones <= 5)

	if solo_n10 and sembrar_desde_disco and not es_smoke_acotado:
		var ruta_n10_disco := CerebroEntrenado.ruta_para_nivel(10)
		if ResourceLoader.exists(ruta_n10_disco):
			var rec_n10 := ResourceLoader.load(ruta_n10_disco, "", ResourceLoader.CACHE_MODE_IGNORE) as CerebroEntrenado
			if rec_n10 != null and rec_n10.es_valido():
				var red_n10_disco := RedNeuronal.new(rec_n10)
				clamp_red_neuronal(red_n10_disco)
				Engine.physics_ticks_per_second = tps_orig
				Engine.time_scale = scale_orig
				Engine.max_physics_steps_per_frame = max_steps_orig
				var aud0 := await evaluar_matriz_en_arbol(arbol, red_n10_disco, {
					"map_ids": map_ids,
					"vehicle_ids": vehicle_ids,
					"incluir_oficiales": incluir_oficiales,
					"oficial_ids": oficial_ids,
					"max_ticks": max_ticks,
					"modo_rapido": modo_rapido,
					"workers": workers,
					"stride": stride,
				})
				var aud0_pass := int(aud0.get("total_pass", 0))
				var aud0_combos := int(aud0.get("total_combos", 0))
				var aud0_prog := _calcular_progreso_auditoria(aud0)
				if imprimir_progreso:
					print("  [Audit Gen 000 Disco] matrix=%d/%d (%.2f%%) prog=%.4f" % [
						aud0_pass, aud0_combos, float(aud0.get("tasa", 0.0)) * 100.0, aud0_prog
					])
				mejor_audit_pass = aud0_pass
				mejor_audit_prog = aud0_prog
				audit_gen0_pass = aud0_pass
				audit_gen0_prog = aud0_prog
				aud0_combos_ref = aud0_combos
				campeon_auditado = red_n10_disco.clonar()
				campeon = campeon_auditado.clonar()
				if aud0_pass < aud0_combos:
					ultimo_campeon_auditado = red_n10_disco.clonar()
					var ag0 := _sembrar_fallos_gen0_a_buffer(
						aud0.get("fallos", []), circuitos_preset, perfiles_preset, circuitos_of, perfiles_of,
						pares_activos, failure_keys, 16, nucleo_keys
					)
					if ag0 > 0 and imprimir_progreso:
						print("  [Gen 000 Seed] +%d fallos reales (peores + cercanos a meta) -> pares=%d" % [ag0, pares_activos.size()])
				Engine.physics_ticks_per_second = 3600
				Engine.time_scale = 60.0
				Engine.max_physics_steps_per_frame = 240

	var gen := 0
	var mundo_ent: Dictionary = {}
	var pares_mundo_actual := -1
	var pares_version := 0
	var mundo_version := -1
	var batch_slots: int = clampi(int(opciones.get("batch_slots", tamano_poblacion)), 1, 32)
	var slots_ent: int = mini(tamano_poblacion, batch_slots)

	while gen < max_generaciones:
		var sigma_base := _calcular_sigma_recocido(gen, max_generaciones)
		var sigma := sigma_base
		var en_finetuning := (aud0_combos_ref > 0 and mejor_audit_pass >= int(float(aud0_combos_ref) * 0.80))
		if en_finetuning:
			sigma = clampf(sigma_base * 0.35, 0.015, 0.085)
			if sigma_boost_gens > 0:
				sigma = maxf(sigma, 0.055 + 0.006 * float(sigma_boost_gens - 1))
				sigma_boost_gens -= 1
		elif sigma_boost_gens > 0:
			sigma = maxf(sigma_base, 0.14 + 0.01 * float(sigma_boost_gens - 1))
			sigma_boost_gens -= 1

		var eval_gen: Dictionary = {}
		var sharded_ok := false
		if workers > 1 and poblacion.size() >= workers * 2 and pares_activos.size() >= 4:
			Engine.physics_ticks_per_second = tps_orig
			Engine.time_scale = scale_orig
			Engine.max_physics_steps_per_frame = max_steps_orig
			var eval_w := await _evaluar_poblacion_con_workers(
				arbol, poblacion, pares_activos, max_ticks, modo_rapido, stride, workers, batch_slots, bench_fallo_activo
			)
			Engine.physics_ticks_per_second = 3600
			Engine.time_scale = 60.0
			Engine.max_physics_steps_per_frame = 240
			if bool(eval_w.get("_sharding_ok", false)):
				eval_w.erase("_sharding_ok")
				eval_gen = eval_w
				sharded_ok = true

		if not sharded_ok:
			if mundo_ent.is_empty() or pares_mundo_actual != pares_activos.size() or mundo_version != pares_version:
				_destruir_mundo_empaquetado(mundo_ent)
				if not mundo_ent.is_empty():
					await arbol.process_frame
				mundo_ent = _construir_mundo_para_pares(arbol, pares_activos, modo_rapido, stride, slots_ent)
				pares_mundo_actual = pares_activos.size()
				mundo_version = pares_version
			eval_gen = await _evaluar_poblacion_en_pares(mundo_ent, poblacion, pares_activos, max_ticks, bench_fallo_activo)
		var fits: PackedFloat64Array = eval_gen["fitnesses"]
		var tasas: PackedFloat64Array = eval_gen["tasas"]
		var pass_masks: Array = eval_gen.get("pass_masks", [])

		var orden := _ordenar_indices_desc(fits)
		var idx_best := orden[0]
		var mejor_en_gen := poblacion[idx_best]
		var pass_best := roundi(tasas[idx_best] * float(pares_activos.size()))
		if pass_best > mejor_pass_pares or (pass_best == mejor_pass_pares and fits[idx_best] > mejor_fit_pares + 250.0):
			mejor_pass_pares = pass_best
			mejor_fit_pares = fits[idx_best]
			campeon_pares = mejor_en_gen.clonar()
			gens_sin_mejora = 0
		else:
			if fits[idx_best] > mejor_fit_pares:
				mejor_fit_pares = fits[idx_best]
				campeon_pares = mejor_en_gen.clonar()
			gens_sin_mejora += 1

		if campeon_auditado == null and fits[idx_best] > mejor_fit_global:
			mejor_fit_global = fits[idx_best]
			mejor_tasa_nucleo = tasas[idx_best]
			campeon = mejor_en_gen.clonar()
		elif fits[idx_best] > mejor_fit_global:
			mejor_fit_global = fits[idx_best]
			mejor_tasa_nucleo = tasas[idx_best]

		for oi in range(mini(4, orden.size())):
			var idx_o := orden[oi]
			_registrar_en_hof(hof_redes, hof_fits, poblacion[idx_o], fits[idx_o])

		if imprimir_progreso:
			print("  [Gen %03d/%03d] mejor_fit=%.1f nucleo_pass=%.1f%% (%d/%d) sigma=%.3f pares=%d" % [
				gen + 1, max_generaciones, fits[idx_best], tasas[idx_best] * 100.0, pass_best, pares_activos.size(), sigma, pares_activos.size()
			])

		gens_desde_hem += 1
		var cand_audit := mejor_en_gen if tasas[idx_best] >= 1.0 else campeon_pares
		var cand_es_nuevo := (ultimo_campeon_auditado == null) or (_distancia_l1(cand_audit, ultimo_campeon_auditado) > 1e-4)
		var activar_hem := (tasas[idx_best] >= 1.0) or (gens_desde_hem >= 6 and tasas[idx_best] >= 0.65)
		if activar_hem and not es_smoke_acotado and cand_es_nuevo:
			# Auditar matriz completa con Hard-Example Mining (evitando re-auditar campeón idéntico)
			gens_desde_hem = 0
			ultimo_campeon_auditado = cand_audit.clonar()
			Engine.physics_ticks_per_second = tps_orig
			Engine.time_scale = scale_orig
			Engine.max_physics_steps_per_frame = max_steps_orig
			var aud := await evaluar_matriz_en_arbol(arbol, cand_audit, {
				"map_ids": map_ids,
				"vehicle_ids": vehicle_ids,
				"incluir_oficiales": incluir_oficiales,
				"oficial_ids": oficial_ids,
				"max_ticks": max_ticks,
				"modo_rapido": modo_rapido,
				"workers": workers,
				"stride": stride,
			})
			var aud_pass := int(aud["total_pass"])
			var aud_combos := int(aud["total_combos"])
			var aud_prog := _calcular_progreso_auditoria(aud)
			if imprimir_progreso:
				print("  [Audit Gen %03d] matrix=%d/%d (%.2f%%) prog=%.4f" % [
					gen + 1, aud_pass, aud_combos, float(aud.get("tasa", 0.0)) * 100.0, aud_prog
				])

			var mejoro_audit := aud_pass > mejor_audit_pass or (aud_pass == mejor_audit_pass and aud_prog > mejor_audit_prog)
			if aud_pass < mejor_audit_pass and campeon_auditado != null:
				recentrar_en_campeon = true
			if aud_pass < aud_combos and mejoro_audit:
				mejor_audit_pass = aud_pass
				mejor_audit_prog = aud_prog
				campeon_auditado = cand_audit.clonar()
				campeon = campeon_auditado.clonar()
				mejor_tasa_nucleo = tasas[idx_best]
				if solo_n10 and guardar_en_disco and not dry_run:
					var rec_ckpt := EntrenadorGenetico.crear_recurso_nivel(10, campeon_auditado, mejor_fit_global)
					_guardar_recurso_nivel(rec_ckpt, dir_salida, 10)

			var mask_best: Array = pass_masks[idx_best] if idx_best < pass_masks.size() else []
			var mino_nuevos := false

			if aud_pass == aud_combos:
				var canon_ok := true
				var aud_can: Dictionary = aud
				if verificar_canonico and modo_rapido:
					aud_can = await evaluar_matriz_en_arbol(arbol, cand_audit, {
						"map_ids": map_ids,
						"vehicle_ids": vehicle_ids,
						"incluir_oficiales": incluir_oficiales,
						"oficial_ids": oficial_ids,
						"max_ticks": max_ticks,
						"modo_rapido": false,
						"workers": workers,
						"stride": stride,
					})
					if imprimir_progreso:
						print("  [Audit Canon Gen %03d] matrix=%d/%d (%.2f%%)" % [
							gen + 1, int(aud_can["total_pass"]), int(aud_can["total_combos"]), float(aud_can.get("tasa", 0.0)) * 100.0
						])
					if int(aud_can["total_pass"]) < int(aud_can["total_combos"]):
						canon_ok = false
						var ag_c := _agregar_fallos_a_buffer(
							aud_can["fallos"], circuitos_preset, perfiles_preset, circuitos_of, perfiles_of,
							pares_activos, failure_keys, 12, nucleo_keys, mask_best
						)
						if ag_c > 0:
							mino_nuevos = true
						if int(aud_can["total_pass"]) > mejor_audit_pass or (int(aud_can["total_pass"]) == mejor_audit_pass and aud_prog > mejor_audit_prog):
							mejor_audit_pass = int(aud_can["total_pass"])
							mejor_audit_prog = aud_prog
							campeon_auditado = cand_audit.clonar()
							campeon = campeon_auditado.clonar()
							if solo_n10 and guardar_en_disco and not dry_run:
								var rec_ckc := EntrenadorGenetico.crear_recurso_nivel(10, campeon_auditado, mejor_fit_global)
								_guardar_recurso_nivel(rec_ckc, dir_salida, 10)

				if canon_ok:
					var bench := await _auditar_campeon_benchmark(arbol, cand_audit, stride)
					var fallos_desc_arr: Array = bench.get("fallos_desc", [])
					if bool(bench["ok"]):
						mejor_audit_pass = aud_combos
						mejor_audit_prog = 1.0
						mejor_bench_fallos = 0
						bench_fallo_activo = false
						campeon_auditado = cand_audit.clonar()
						campeon = campeon_auditado.clonar()
						audit_canon_final = aud_can
						bench_ok_final = true
						if solo_n10 and guardar_en_disco and not dry_run:
							var rec_ok := EntrenadorGenetico.crear_recurso_nivel(10, campeon_auditado, mejor_fit_global)
							_guardar_recurso_nivel(rec_ok, dir_salida, 10)
						Engine.physics_ticks_per_second = 3600
						Engine.time_scale = 60.0
						Engine.max_physics_steps_per_frame = 240
						break
					else:
						bench_fallo_activo = true
						if aud_combos > mejor_audit_pass or fallos_desc_arr.size() <= mejor_bench_fallos:
							mejor_audit_pass = aud_combos
							mejor_audit_prog = 1.0
							mejor_bench_fallos = fallos_desc_arr.size()
							campeon_auditado = cand_audit.clonar()
							campeon = campeon_auditado.clonar()
							audit_canon_final = aud_can
							if solo_n10 and guardar_en_disco and not dry_run:
								var rec_bf := EntrenadorGenetico.crear_recurso_nivel(10, campeon_auditado, mejor_fit_global)
								_guardar_recurso_nivel(rec_bf, dir_salida, 10)
						if imprimir_progreso:
							print("  [Audit Bench Gen %03d] fallos=%s" % [gen + 1, str(fallos_desc_arr)])
						var fallos_pares: Array = bench.get("fallos_pares", [])
						var ag_b := _agregar_pares_sinteticos_a_buffer(
							fallos_pares, pares_activos, failure_keys, nucleo_keys, mask_best, 64
						)
						if ag_b > 0:
							mino_nuevos = true
						sigma_boost_gens = maxi(sigma_boost_gens, 6)
						mejor_fit_pares = -INF
						mejor_pass_pares = -1
						gens_sin_mejora = 0
						if tasas[idx_best] >= 1.0:
							ultimo_campeon_auditado = null
			else:
				var ag_f := _agregar_fallos_a_buffer(
					aud["fallos"], circuitos_preset, perfiles_preset, circuitos_of, perfiles_of,
					pares_activos, failure_keys, 12, nucleo_keys, mask_best
				)
				if ag_f > 0:
					mino_nuevos = true

			Engine.physics_ticks_per_second = 3600
			Engine.time_scale = 60.0
			Engine.max_physics_steps_per_frame = 240

			if mino_nuevos:
				pares_version += 1
				sigma_boost_gens = maxi(sigma_boost_gens, 6)
				mejor_fit_pares = -INF
				mejor_pass_pares = -1
				gens_sin_mejora = 0
			elif gens_sin_mejora >= 6:
				sigma_boost_gens = maxi(sigma_boost_gens, 6)
				gens_sin_mejora = 0
				inyectar_diversos = true
		elif gens_sin_mejora >= 6 and sigma_boost_gens == 0:
			sigma_boost_gens = 6
			gens_sin_mejora = 0
			inyectar_diversos = true

		if solo_n10 and guardar_en_disco and not dry_run and not es_smoke_acotado and (gen + 1) % 5 == 0:
			var aud_mejoro_gen0 := audit_gen0_pass < 0 or mejor_audit_pass > audit_gen0_pass or (mejor_audit_pass == audit_gen0_pass and mejor_audit_prog > audit_gen0_prog)
			var red_ckpt_p: RedNeuronal = null
			if campeon_auditado != null and aud_mejoro_gen0:
				red_ckpt_p = campeon_auditado
			elif campeon_auditado == null and not sembrar_desde_disco:
				red_ckpt_p = campeon_pares
			if red_ckpt_p != null:
				var rc_p := red_ckpt_p.clonar()
				clamp_red_neuronal(rc_p)
				_guardar_recurso_nivel(EntrenadorGenetico.crear_recurso_nivel(10, rc_p, mejor_fit_global), dir_salida, 10)

		if gen + 1 < max_generaciones:
			poblacion = _generar_descendencia_es(poblacion, fits, orden, sigma, rng, tamano_poblacion)
			if recentrar_en_campeon and campeon_auditado != null and not poblacion.is_empty():
				recentrar_en_campeon = false
				poblacion[0] = campeon_auditado.clonar()
				for ri in range(1, mini(4, poblacion.size())):
					var r_rec := campeon_auditado.clonar()
					r_rec.mutar(0.18, maxf(0.025, sigma * 0.5), rng)
					clamp_red_neuronal(r_rec)
					poblacion[ri] = r_rec
			if inyectar_diversos and poblacion.size() >= 6:
				inyectar_diversos = false
				var num_div := mini(3, maxi(2, int(tamano_poblacion / 10)))
				for di in range(num_div):
					var base_d := (campeon_auditado if campeon_auditado != null else campeon_pares).clonar()
					base_d.mutar(0.30, 0.25, rng)
					clamp_red_neuronal(base_d)
					var pos_d := poblacion.size() - 1 - di
					if pos_d >= 2:
						poblacion[pos_d] = base_d
			if campeon_auditado != null and not bench_fallo_activo:
				var ya_presente := false
				for pr in poblacion:
					if _distancia_l1(pr, campeon_auditado) < 1e-4:
						ya_presente = true
						break
				if not ya_presente and not poblacion.is_empty():
					poblacion[poblacion.size() - 1] = campeon_auditado.clonar()
		gen += 1

	_destruir_mundo_empaquetado(mundo_ent)
	if not mundo_ent.is_empty():
		await arbol.process_frame

	Engine.physics_ticks_per_second = tps_orig
	Engine.time_scale = scale_orig
	Engine.max_physics_steps_per_frame = max_steps_orig

	if not es_smoke_acotado and campeon_pares != null and (ultimo_campeon_auditado == null or _distancia_l1(campeon_pares, ultimo_campeon_auditado) > 1e-4):
		var aud_post := await evaluar_matriz_en_arbol(arbol, campeon_pares, {
			"map_ids": map_ids,
			"vehicle_ids": vehicle_ids,
			"incluir_oficiales": incluir_oficiales,
			"oficial_ids": oficial_ids,
			"max_ticks": max_ticks,
			"modo_rapido": modo_rapido,
			"workers": workers,
			"stride": stride,
		})
		var ap_pass := int(aud_post.get("total_pass", 0))
		var ap_combos := int(aud_post.get("total_combos", 0))
		var ap_prog := _calcular_progreso_auditoria(aud_post)
		if imprimir_progreso:
			print("  [Audit Post-Loop] matrix=%d/%d (%.2f%%) prog=%.4f" % [
				ap_pass, ap_combos, float(aud_post.get("tasa", 0.0)) * 100.0, ap_prog
			])
		if ap_pass > mejor_audit_pass or (ap_pass == mejor_audit_pass and ap_prog > mejor_audit_prog):
			mejor_audit_pass = ap_pass
			mejor_audit_prog = ap_prog
			campeon_auditado = campeon_pares.clonar()
			campeon = campeon_auditado.clonar()

	if campeon_auditado != null:
		campeon = campeon_auditado.clonar()
	else:
		campeon = campeon_pares.clonar()
	clamp_red_neuronal(campeon)

	# 3. Evaluación final del campeón (honra verificar_canonico en modo no-smoke)
	var eval_final: Dictionary
	if not audit_canon_final.is_empty() and campeon_auditado != null and _distancia_l1(campeon, campeon_auditado) < 1e-6:
		eval_final = audit_canon_final
	else:
		var modo_eval_final := modo_rapido if (es_smoke_acotado or not verificar_canonico) else false
		eval_final = await evaluar_matriz_en_arbol(arbol, campeon, {
			"map_ids": map_ids,
			"vehicle_ids": vehicle_ids,
			"incluir_oficiales": incluir_oficiales,
			"oficial_ids": oficial_ids,
			"max_ticks": max_ticks,
			"modo_rapido": modo_eval_final,
			"workers": workers,
			"stride": stride,
		})

	# 4. Selección de 10 niveles monotónicos (N1..N10) o solo N10
	var recursos: Array[CerebroEntrenado] = []
	var redes_niveles: Array[RedNeuronal] = []
	var progresion_ok := true
	if solo_n10:
		clamp_red_neuronal(campeon)
		var fit_n10 := mejor_fit_global if is_finite(mejor_fit_global) else float(eval_final.get("total_pass", 0))
		var rec10 := EntrenadorGenetico.crear_recurso_nivel(10, campeon, fit_n10)
		recursos.append(rec10)
		redes_niveles.append(campeon)
		if guardar_en_disco and not dry_run:
			_guardar_recurso_nivel(rec10, dir_salida, 10)
	else:
		var seleccion := await _seleccionar_niveles_hof(
			arbol, hof_redes, campeon, red_novato,
			circuitos_preset, perfiles_preset, circuitos_of, perfiles_of,
			max_ticks, modo_rapido, es_smoke_acotado, stride, rng, workers
		)
		if not es_smoke_acotado:
			var total_pares_hof := mini(circuitos_preset.size(), 10) * mini(perfiles_preset.size(), 5) + circuitos_of.size() * perfiles_of.size()
			var chk_prog := _verificar_progresion_multigate(seleccion, maxi(1, total_pares_hof))
			progresion_ok = bool(chk_prog.get("ok", false))
			if imprimir_progreso:
				print("  [HoF Multigate] progresion_ok=%s detalles=%s" % [str(progresion_ok), str(chk_prog)])
		for niv in range(1, 11):
			var item: Dictionary = seleccion[niv - 1]
			var r_niv := (item["red"] as RedNeuronal).clonar()
			clamp_red_neuronal(r_niv)
			var fit_niv := float(item.get("fitness", 0.0))
			var rec_niv := EntrenadorGenetico.crear_recurso_nivel(niv, r_niv, fit_niv)
			recursos.append(rec_niv)
			redes_niveles.append(r_niv)
			if guardar_en_disco and not dry_run:
				_guardar_recurso_nivel(rec_niv, dir_salida, niv)

	return {
		"ok": true,
		"progresion_ok": progresion_ok,
		"recursos": recursos,
		"redes": redes_niveles,
		"campeon": campeon,
		"mejor_fitness": mejor_fit_global,
		"tasa_nucleo": mejor_tasa_nucleo,
		"benchmark_ok": bench_ok_final,
		"preset_pass": int(eval_final.get("preset_pass", 0)),
		"preset_total": int(eval_final.get("preset_total", 0)),
		"oficial_pass": int(eval_final.get("oficial_pass", 0)),
		"oficial_total": int(eval_final.get("oficial_total", 0)),
		"total_pass": int(eval_final.get("total_pass", 0)),
		"total_combos": int(eval_final.get("total_combos", 0)),
		"tasa": float(eval_final.get("tasa", 0.0)),
		"dir_salida": dir_salida,
		"guardado": guardar_en_disco and not dry_run,
		"duracion_ms": Time.get_ticks_msec() - t0,
	}


static func _construir_pares_nucleo(
	circuitos_preset: Array[Dictionary],
	perfiles_preset: Array[Dictionary],
	circuitos_of: Array[Dictionary],
	perfiles_of: Array[Dictionary]
) -> Array[Dictionary]:
	var pares: Array[Dictionary] = []
	if circuitos_preset.size() * perfiles_preset.size() <= 16:
		for c in circuitos_preset:
			for p in perfiles_preset:
				pares.append(_crear_par(c, p))
		for co in circuitos_of:
			for po in perfiles_of:
				pares.append(_crear_par(co, po))
		return pares

	var circ_by_id := {}
	for c in circuitos_preset:
		circ_by_id[int(c.get("id", -1))] = c
	var perf_by_id := {}
	for p in perfiles_preset:
		perf_by_id[int(p.get("id", -1))] = p

	var usados_keys := {}
	var agregar_si_existe := func(mid: int, vid: int) -> void:
		if circ_by_id.has(mid) and perf_by_id.has(vid):
			var par := _crear_par(circ_by_id[mid] as Dictionary, perf_by_id[vid] as Dictionary)
			var k := str(par["key"])
			if not usados_keys.has(k):
				usados_keys[k] = true
				pares.append(par)

	# Cobertura curada de núcleo resoluble (20 pares preset + 8 oficiales = 28 pares) para activar HEM temprano
	for mid in [30, 48, 44, 6]:
		for vid in [1, 3, 18]:
			agregar_si_existe.call(mid, vid)
	for pair_mv in [[41, 3], [41, 18], [50, 3], [50, 25], [15, 1], [15, 3], [9, 3], [1, 1]]:
		agregar_si_existe.call(int(pair_mv[0]), int(pair_mv[1]))

	if pares.size() < 16:
		var sel_c := _seleccionar_circuitos_nucleo(circuitos_preset)
		var sel_p := _seleccionar_perfiles_nucleo(perfiles_preset)
		for c in sel_c:
			for p in sel_p:
				if pares.size() >= 36:
					break
				var par := _crear_par(c, p)
				var k := str(par["key"])
				if not usados_keys.has(k):
					usados_keys[k] = true
					pares.append(par)

	# Pares oficiales clave SIN truncar con resize(36)
	if not circuitos_of.is_empty() and not perfiles_of.is_empty():
		var of_by_idx := {}
		for co in circuitos_of:
			of_by_idx[int(co.get("oficial_idx", -1))] = co
		var perf_of_by_name := {}
		for po in perfiles_of:
			perf_of_by_name[str(po.get("nombre", ""))] = po

		var agregar_of := func(oid: int, vnom: String) -> void:
			if of_by_idx.has(oid) and perf_of_by_name.has(vnom):
				var par := _crear_par(of_by_idx[oid] as Dictionary, perf_of_by_name[vnom] as Dictionary)
				var k := str(par["key"])
				if not usados_keys.has(k):
					usados_keys[k] = true
					pares.append(par)

		# Horquilla x Equilibrado, Velocista, Drift, Técnico
		for vnom in ["Equilibrado", "Velocista", "Drift", "Técnico"]:
			agregar_of.call(ArquetiposPista.HORQUILLA_TECNICA, vnom)
		# S-Enlazadas x Equilibrado, Velocista
		for vnom in ["Equilibrado", "Velocista"]:
			agregar_of.call(ArquetiposPista.S_ENLAZADAS, vnom)
		# Óvalo x Equilibrado, Técnico
		for vnom in ["Equilibrado", "Técnico"]:
			agregar_of.call(ArquetiposPista.OVALO_CLASICO, vnom)

		# Si ningún par oficial coincidió (subset personalizado), añadir pares oficiales disponibles
		var tiene_of := false
		for p in pares:
			if str(p["key"]).begins_with("of_"):
				tiene_of = true
				break
		if not tiene_of:
			for co in circuitos_of:
				for po in perfiles_of:
					var par := _crear_par(co, po)
					var k := str(par["key"])
					if not usados_keys.has(k):
						usados_keys[k] = true
						pares.append(par)

		var circ_espd := _obtener_circuito_sintetico(97)
		if not circ_espd.is_empty():
			var par_espd_vel := _crear_par(circ_espd, _perfil_desde_const(PERFIL_VELOCISTA, "vel"))
			var k_espd := str(par_espd_vel["key"])
			if not usados_keys.has(k_espd):
				usados_keys[k_espd] = true
				pares.append(par_espd_vel)

	return pares


static func _seleccionar_circuitos_nucleo(circuitos: Array[Dictionary]) -> Array[Dictionary]:
	var sel: Array[Dictionary] = []
	var usados := {}
	for preferred_id in [30, 48, 44, 6, 41, 50, 15, 9, 1]:
		for c in circuitos:
			if int(c.get("id", -1)) == preferred_id and not usados.has(preferred_id):
				sel.append(c)
				usados[preferred_id] = true
				break
	for g in [1, 2, 3, 5, 7]:
		if sel.size() >= 9:
			break
		for c in circuitos:
			if int(c.get("grosor_celdas", 3)) == g and not usados.has(int(c.get("id", -1))):
				sel.append(c)
				usados[int(c.get("id", -1))] = true
				break
	for c in circuitos:
		if sel.size() >= 9:
			break
		var cid := int(c.get("id", -1))
		if not usados.has(cid):
			sel.append(c)
			usados[cid] = true
	return sel


static func _seleccionar_perfiles_nucleo(perfiles: Array[Dictionary]) -> Array[Dictionary]:
	var sel: Array[Dictionary] = []
	var usados := {}
	for preferred_vid in [1, 3, 7, 18, 25, 26]:
		for p in perfiles:
			if int(p.get("id", -1)) == preferred_vid and not usados.has(preferred_vid):
				sel.append(p)
				usados[preferred_vid] = true
				break
	var criterios := [
		func(p: Dictionary) -> float: return -(float(p["velocidad_maxima"]) + float(p["aceleracion"]) + float(p["frenado"]) + float(p["control"]) + float(p["agarre"])),
		func(p: Dictionary) -> float: return float(p["velocidad_maxima"]) + float(p["aceleracion"]) - float(p["frenado"]) - float(p["agarre"]) - float(p["control"]),
		func(p: Dictionary) -> float: return float(p["agarre"]) + float(p["frenado"]) - float(p["velocidad_maxima"]),
		func(p: Dictionary) -> float: return float(p["velocidad_maxima"]) + float(p["aceleracion"]) + float(p["frenado"]) + float(p["control"]) + float(p["agarre"]),
	]
	for crit in criterios:
		if sel.size() >= 6:
			break
		var best_p: Dictionary = {}
		var best_s := -INF
		for p in perfiles:
			var pid := int(p.get("id", -1))
			if usados.has(pid):
				continue
			var s := float(crit.call(p))
			if s > best_s:
				best_s = s
				best_p = p
		if not best_p.is_empty():
			sel.append(best_p)
			usados[int(best_p.get("id", -1))] = true
	return sel


static func _crear_par(circ: Dictionary, perfil: Dictionary) -> Dictionary:
	var es_of := bool(circ.get("es_oficial", false))
	var cid := int(circ.get("id", 0))
	var vid := int(perfil.get("id", 0))
	var p_tag := str(perfil.get("clave", perfil.get("nombre", str(vid))))
	var key := ""
	if es_of:
		key = "of_%d_%s" % [int(circ.get("oficial_idx", 0)), p_tag]
	elif cid >= 95:
		key = "syn_%d_%s" % [cid, p_tag]
	elif vid <= 0:
		key = "p_%d_%s" % [cid, p_tag]
	else:
		key = "p_%d_%d" % [cid, vid]
	return {"circuito": circ, "perfil": perfil, "key": key}


static func _calcular_progreso_auditoria(aud: Dictionary) -> float:
	var total := maxi(1, int(aud.get("total_combos", 1)))
	var pass_cnt := int(aud.get("total_pass", 0))
	var sum_prog := float(pass_cnt)
	var fallos: Array = aud.get("fallos", [])
	for f_v in fallos:
		if f_v is Dictionary:
			var f := f_v as Dictionary
			var cps := float(f.get("checkpoints", 0))
			var tot_cp := maxf(1.0, float(f.get("total_checkpoints", 1)))
			sum_prog += clampf(cps / tot_cp, 0.0, 0.99)
	return sum_prog / float(total)


static func _evictar_par_no_nucleo(
	pares_activos: Array[Dictionary],
	failure_keys: Dictionary,
	nucleo_keys: Dictionary,
	local_mask: Array
) -> bool:
	# Preferir evictar un par no-núcleo que ya pasó en la evaluación más reciente
	for i in range(pares_activos.size()):
		var k := str(pares_activos[i]["key"])
		if nucleo_keys.has(k):
			continue
		var ya_paso := (i < local_mask.size() and int(local_mask[i]) == 1)
		if ya_paso:
			pares_activos.remove_at(i)
			if i < local_mask.size():
				local_mask.remove_at(i)
			failure_keys.erase(k)
			return true
	return false


static func _agregar_fallos_a_buffer(
	fallos: Array,
	circuitos_preset: Array[Dictionary],
	perfiles_preset: Array[Dictionary],
	circuitos_of: Array[Dictionary],
	perfiles_of: Array[Dictionary],
	pares_activos: Array[Dictionary],
	failure_keys: Dictionary,
	limite_nuevos: int,
	nucleo_keys: Dictionary = {},
	ultimo_pass_mask: Array = []
) -> int:
	# Ordenar fallos por peor progreso (checkpoints / total_checkpoints asc, ticks_vivos asc)
	var ordenados: Array[Dictionary] = []
	for f_var in fallos:
		if f_var is Dictionary:
			ordenados.append(f_var as Dictionary)
	ordenados.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa := float(a.get("checkpoints", 0)) / maxf(1.0, float(a.get("total_checkpoints", 1)))
		var fb := float(b.get("checkpoints", 0)) / maxf(1.0, float(b.get("total_checkpoints", 1)))
		if not is_equal_approx(fa, fb):
			return fa < fb
		return int(a.get("ticks_vivos", 0)) < int(b.get("ticks_vivos", 0))
	)

	var local_mask: Array = ultimo_pass_mask.duplicate()
	var agregados := 0
	for f in ordenados:
		if agregados >= limite_nuevos:
			break
		var circ_found: Dictionary = {}
		var perf_found: Dictionary = {}
		if bool(f.get("es_oficial", false)):
			var oid := int(f.get("oficial_idx", -1))
			var vnom := str(f.get("veh_nombre", ""))
			for c in circuitos_of:
				if int(c.get("oficial_idx", -2)) == oid:
					circ_found = c
					break
			for p in perfiles_of:
				if str(p.get("nombre", "")) == vnom:
					perf_found = p
					break
		else:
			var mid := int(f.get("map_id", -1))
			var vid := int(f.get("veh_id", -1))
			for c in circuitos_preset:
				if int(c.get("id", -2)) == mid:
					circ_found = c
					break
			for p in perfiles_preset:
				if int(p.get("id", -2)) == vid:
					perf_found = p
					break
		if not circ_found.is_empty() and not perf_found.is_empty():
			var par := _crear_par(circ_found, perf_found)
			if not failure_keys.has(par["key"]):
				if pares_activos.size() >= 60:
					if not _evictar_par_no_nucleo(pares_activos, failure_keys, nucleo_keys, local_mask):
						break
				failure_keys[par["key"]] = true
				pares_activos.append(par)
				local_mask.append(0)
				agregados += 1
	return agregados


static func _sembrar_fallos_gen0_a_buffer(
	fallos: Array,
	circuitos_preset: Array[Dictionary],
	perfiles_preset: Array[Dictionary],
	circuitos_of: Array[Dictionary],
	perfiles_of: Array[Dictionary],
	pares_activos: Array[Dictionary],
	failure_keys: Dictionary,
	limite_nuevos: int,
	nucleo_keys: Dictionary = {}
) -> int:
	var ordenados: Array[Dictionary] = []
	for f_var in fallos:
		if f_var is Dictionary:
			ordenados.append(f_var as Dictionary)
	if ordenados.is_empty():
		return 0
	ordenados.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa := float(a.get("checkpoints", 0)) / maxf(1.0, float(a.get("total_checkpoints", 1)))
		var fb := float(b.get("checkpoints", 0)) / maxf(1.0, float(b.get("total_checkpoints", 1)))
		if not is_equal_approx(fa, fb):
			return fa < fb
		return int(a.get("ticks_vivos", 0)) < int(b.get("ticks_vivos", 0))
	)
	var intercalados: Array[Dictionary] = []
	var lo := 0
	var hi := ordenados.size() - 1
	while lo <= hi and intercalados.size() < limite_nuevos * 2:
		intercalados.append(ordenados[lo])
		lo += 1
		if lo <= hi:
			intercalados.append(ordenados[hi])
			hi -= 1
	return _agregar_fallos_a_buffer(
		intercalados, circuitos_preset, perfiles_preset, circuitos_of, perfiles_of,
		pares_activos, failure_keys, limite_nuevos, nucleo_keys, []
	)


static func _agregar_pares_sinteticos_a_buffer(
	fallos_pares: Array,
	pares_activos: Array[Dictionary],
	failure_keys: Dictionary,
	nucleo_keys: Dictionary,
	ultimo_pass_mask: Array,
	cap_max: int = 64
) -> int:
	var local_mask: Array = ultimo_pass_mask.duplicate()
	var agregados := 0
	for item_v in fallos_pares:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v as Dictionary
		var circ: Dictionary = item.get("circuito", {})
		var perf: Dictionary = item.get("perfil", {})
		if circ.is_empty() or perf.is_empty():
			continue
		var par := _crear_par(circ, perf)
		if not failure_keys.has(par["key"]):
			if pares_activos.size() >= cap_max:
				if not _evictar_par_no_nucleo(pares_activos, failure_keys, nucleo_keys, local_mask):
					break
			failure_keys[par["key"]] = true
			pares_activos.append(par)
			local_mask.append(0)
			agregados += 1
	return agregados


static func _construir_mundo_para_pares(
	arbol: SceneTree,
	pares: Array[Dictionary],
	modo_rapido: bool,
	stride: Vector2,
	slots_por_mapa: int = 1
) -> Dictionary:
	var circs: Array[Dictionary] = []
	for p in pares:
		circs.append(p["circuito"] as Dictionary)
	return _construir_mundo_empaquetado(arbol, circs, maxi(1, slots_por_mapa), modo_rapido, stride)


static func _evaluar_poblacion_en_pares(
	mundo_ent: Dictionary,
	poblacion: Array[RedNeuronal],
	pares: Array[Dictionary],
	max_ticks: int,
	modo_bench_estricto: bool = false
) -> Dictionary:
	var n_pop := poblacion.size()
	var pop_clamped: Array[RedNeuronal] = []
	pop_clamped.resize(n_pop)
	for ci in range(n_pop):
		var r_src := poblacion[ci]
		if r_src != null:
			var r_cl := r_src.clonar()
			clamp_red_neuronal(r_cl)
			pop_clamped[ci] = r_cl
		else:
			pop_clamped[ci] = null
	var n_pares := pares.size()
	var slots_por_mapa: int = maxi(1, int(mundo_ent.get("slots_por_mapa", 1)))
	var fits := PackedFloat64Array()
	fits.resize(n_pop)
	var tasas := PackedFloat64Array()
	tasas.resize(n_pop)
	var total_cps := PackedInt64Array()
	total_cps.resize(n_pop)
	var pass_masks: Array = []
	pass_masks.resize(n_pop)

	var ci_inicio := 0
	while ci_inicio < n_pop:
		var batch_size := mini(slots_por_mapa, n_pop - ci_inicio)
		var asigs: Array[Dictionary] = []
		for pi in range(n_pares):
			var perf: Dictionary = pares[pi]["perfil"]
			for si in range(slots_por_mapa):
				if si < batch_size:
					asigs.append({"perfil": perf, "red": pop_clamped[ci_inicio + si]})
				else:
					asigs.append({})

		var res := await _simular_mundo_asignaciones(mundo_ent, asigs, max_ticks)

		for si in range(batch_size):
			var ci := ci_inicio + si
			var pass_cnt := 0
			var cps_sum := 0
			var suma_score := 0.0
			var min_score := INF
			var suma_osc := 0.0
			var pmask: Array[int] = []
			pmask.resize(n_pares)
			for pi in range(n_pares):
				var slot := pi * slots_por_mapa + si
				var r: Dictionary = res[slot]
				var comp := bool(r["completado"])
				var tot_cp := maxi(1, int(r["total_checkpoints"]))
				var cps := int(r["checkpoints"])
				var prog := float(r["progreso_cp"])
				var chocado := bool(r["chocado"])
				cps_sum += cps
				pmask[pi] = 0
				var sc := 0.0
				var circ_p: Dictionary = pares[pi].get("circuito", {})
				var es_of := bool(circ_p.get("es_oficial", false))
				var tc := int(r["ticks_completar"])
				var exige_rapidez_of := es_of and max_ticks > TICKS_BENCH_DEFECTO
				if comp:
					if exige_rapidez_of and (tc <= 0 or tc > TICKS_BENCH_DEFECTO):
						sc = 5500.0 + float(maxi(0, max_ticks - tc)) * 0.15
					else:
						pass_cnt += 1
						pmask[pi] = 1
						if es_of:
							sc = 11500.0 + float(maxi(0, TICKS_BENCH_DEFECTO - tc)) * 0.50
						else:
							sc = 10000.0 + float(maxi(0, max_ticks - tc)) * 0.15
						if modo_bench_estricto:
							var tfb := int(r.get("ticks_frenado_bench", 0))
							if tc > 0 and tc <= TICKS_BENCH_DEFECTO:
								sc += 120.0
							if tfb > 0:
								sc += 80.0
				else:
					sc = (float(cps) / float(tot_cp)) * 6000.0 + prog * 600.0 + (150.0 if (not chocado and cps > 0) else 0.0)
				suma_score += sc
				min_score = minf(min_score, sc)
				suma_osc += float(r["oscilacion"])

			var tasa_c := float(pass_cnt) / float(maxi(1, n_pares))
			tasas[ci] = tasa_c
			total_cps[ci] = cps_sum
			pass_masks[ci] = pmask
			fits[ci] = float(pass_cnt) * 10000.0 + (suma_score / float(maxi(1, n_pares))) + min_score * 3.0 - (suma_osc / float(maxi(1, n_pares))) * 15.0

		ci_inicio += batch_size

	return {"fitnesses": fits, "tasas": tasas, "total_cps": total_cps, "pass_masks": pass_masks}


static func _serializar_red_dict(red: RedNeuronal) -> Dictionary:
	var po: Array[float] = []
	for v in red.pesos_oculta:
		po.append(v)
	var so: Array[float] = []
	for v in red.sesgos_oculta:
		so.append(v)
	var ps: Array[float] = []
	for v in red.pesos_salida:
		ps.append(v)
	var ss: Array[float] = []
	for v in red.sesgos_salida:
		ss.append(v)
	return {"po": po, "so": so, "ps": ps, "ss": ss}


static func _deserializar_red_dict(d: Dictionary) -> RedNeuronal:
	var red := RedNeuronal.new()
	red._inicializar_buffers()
	var po: Array = d.get("po", [])
	for i in range(mini(po.size(), red.pesos_oculta.size())):
		red.pesos_oculta[i] = float(po[i])
	var so: Array = d.get("so", [])
	for i in range(mini(so.size(), red.sesgos_oculta.size())):
		red.sesgos_oculta[i] = float(so[i])
	var ps: Array = d.get("ps", [])
	for i in range(mini(ps.size(), red.pesos_salida.size())):
		red.pesos_salida[i] = float(ps[i])
	var ss: Array = d.get("ss", [])
	for i in range(mini(ss.size(), red.sesgos_salida.size())):
		red.sesgos_salida[i] = float(ss[i])
	return red


static func _crear_circuito_inedito() -> Dictionary:
	var celdas := ArquetiposPista.construir_celdas_trazo(WAYPOINTS_INEDITO, 1)
	var meta := Vector2i(13, 4)
	var val := GeneradorCheckpoints.validar_y_generar(celdas, meta, true, 16)
	return {
		"id": 99,
		"clave": "inedito_l_chicana",
		"nombre": "Circuito Inédito",
		"celdas": celdas,
		"celda_meta": meta,
		"tam_celda": 16,
		"ancho_pista": 48.0,
		"validacion": val,
	}


static func _obtener_circuito_sintetico(sint_id: int) -> Dictionary:
	match sint_id:
		99:
			return _crear_circuito_inedito()
		98:
			return EntrenadorGenetico.crear_circuito_estrecho_2x2()
		97:
			return EntrenadorGenetico.crear_circuito_espolon_agudo()
		96:
			return EntrenadorGenetico.crear_circuito_horquilla_espolon_izq()
		95:
			return EntrenadorGenetico.crear_circuito_lazo_peninsula()
		_:
			return {}


static func _reconstruir_pares_desde_desc(pares_desc: Array) -> Array[Dictionary]:
	var map_ids_set := {}
	var veh_ids_set := {}
	var of_ids_set := {}
	var sint_ids_set := {}
	for item_v in pares_desc:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v as Dictionary
		if bool(item.get("es_oficial", false)):
			of_ids_set[int(item.get("oficial_idx", 0))] = true
		elif int(item.get("sintetico_id", 0)) >= 95:
			sint_ids_set[int(item.get("sintetico_id", 0))] = true
		else:
			map_ids_set[int(item.get("map_id", 1))] = true
		if not item.has("perfil_dict") and not bool(item.get("es_oficial", false)):
			var vid := int(item.get("veh_id", 0))
			if vid > 0:
				veh_ids_set[vid] = true

	var m_ids: Array[int] = []
	for k in map_ids_set.keys():
		m_ids.append(int(k))
	var v_ids: Array[int] = []
	for k in veh_ids_set.keys():
		v_ids.append(int(k))
	var o_ids: Array[int] = []
	for k in of_ids_set.keys():
		o_ids.append(int(k))

	var circs_p := {}
	for c in _cargar_circuitos_preset(m_ids):
		circs_p[int(c.get("id", -1))] = c
	var circs_s := {}
	for sid_k in sint_ids_set.keys():
		var sid := int(sid_k)
		var cs := _obtener_circuito_sintetico(sid)
		if not cs.is_empty():
			circs_s[sid] = cs
	var perfs_p := {}
	for p in _cargar_perfiles_preset(v_ids):
		perfs_p[int(p.get("id", -1))] = p
	var circs_o := {}
	for c in _cargar_circuitos_oficiales(o_ids):
		circs_o[int(c.get("oficial_idx", -1))] = c
	var perfs_o := {}
	if not o_ids.is_empty():
		for p in _cargar_perfiles_oficiales():
			perfs_o[str(p.get("nombre", ""))] = p

	var pares: Array[Dictionary] = []
	for item_v in pares_desc:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v as Dictionary
		var circ_sel: Dictionary = {}
		if bool(item.get("es_oficial", false)):
			var oid := int(item.get("oficial_idx", -1))
			if circs_o.has(oid):
				circ_sel = circs_o[oid]
		elif int(item.get("sintetico_id", 0)) >= 95:
			var sid := int(item.get("sintetico_id", 0))
			if circs_s.has(sid):
				circ_sel = circs_s[sid]
		else:
			var mid := int(item.get("map_id", -1))
			if circs_p.has(mid):
				circ_sel = circs_p[mid]
		if circ_sel.is_empty():
			continue

		var perf_sel: Dictionary = {}
		if item.has("perfil_dict") and item["perfil_dict"] is Dictionary:
			perf_sel = (item["perfil_dict"] as Dictionary).duplicate(true)
		elif bool(item.get("es_oficial", false)):
			var vnom := str(item.get("veh_nombre", ""))
			if perfs_o.has(vnom):
				perf_sel = perfs_o[vnom]
		else:
			var vid := int(item.get("veh_id", -1))
			if perfs_p.has(vid):
				perf_sel = perfs_p[vid]
		if not perf_sel.is_empty():
			pares.append(_crear_par(circ_sel, perf_sel))
	return pares


static func _evaluar_poblacion_con_workers(
	arbol: SceneTree,
	poblacion: Array[RedNeuronal],
	pares: Array[Dictionary],
	max_ticks: int,
	modo_rapido: bool,
	stride: Vector2,
	workers: int,
	batch_slots: int,
	modo_bench_estricto: bool = false
) -> Dictionary:
	var n_pop := poblacion.size()
	var num_w := mini(workers, n_pop)
	if num_w < 2:
		return {"_sharding_ok": false}

	var run_id := "%d_%d_pop" % [OS.get_process_id(), Time.get_ticks_usec()]
	var tmp_rel := "user://entrenador_masivo_tmp/%s" % run_id
	var tmp_abs := ProjectSettings.globalize_path(tmp_rel)
	if DirAccess.make_dir_recursive_absolute(tmp_abs) != OK:
		return {"_sharding_ok": false}

	var pares_desc: Array[Dictionary] = []
	for p in pares:
		var c: Dictionary = p["circuito"]
		var pf: Dictionary = p["perfil"]
		var desc := {}
		if bool(c.get("es_oficial", false)):
			desc["es_oficial"] = true
			desc["oficial_idx"] = int(c.get("oficial_idx", 0))
			desc["veh_nombre"] = str(pf.get("nombre", ""))
		elif int(c.get("id", 0)) >= 95:
			desc["es_oficial"] = false
			desc["sintetico_id"] = int(c.get("id", 0))
			desc["perfil_dict"] = pf
		else:
			desc["es_oficial"] = false
			desc["map_id"] = int(c.get("id", 1))
			var vid := int(pf.get("id", 0))
			if vid > 0:
				desc["veh_id"] = vid
			else:
				desc["perfil_dict"] = pf
		if bool(c.get("es_oficial", false)) and not bool(pf.get("es_oficial", false)):
			desc["perfil_dict"] = pf
		pares_desc.append(desc)

	var idx_shards: Array = []
	for _w in range(num_w):
		idx_shards.append([])
	for ci in range(n_pop):
		(idx_shards[ci % num_w] as Array).append(ci)

	var exe := OS.get_executable_path()
	var proj_path := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var proc_infos: Array[Dictionary] = []

	for w in range(num_w):
		var indices: Array = idx_shards[w]
		if indices.is_empty():
			continue
		var redes_w: Array[Dictionary] = []
		for ci_v in indices:
			var r_src := poblacion[int(ci_v)]
			var r_cl := r_src.clonar() if r_src != null else RedNeuronal.new()
			clamp_red_neuronal(r_cl)
			redes_w.append(_serializar_red_dict(r_cl))
		var in_rel := "%s/pop_in_%d.json" % [tmp_rel, w]
		var out_rel := "%s/pop_out_%d.json" % [tmp_rel, w]
		var fa_in := FileAccess.open(in_rel, FileAccess.WRITE)
		if fa_in == null:
			for info in proc_infos:
				var p_old := int(info["pid"])
				if OS.is_process_running(p_old):
					OS.kill(p_old)
			_limpiar_dir_recursivo(tmp_abs)
			return {"_sharding_ok": false}
		fa_in.store_string(JSON.stringify({
			"redes": redes_w,
			"pares": pares_desc,
			"max_ticks": max_ticks,
			"modo_rapido": modo_rapido,
			"stride": [stride.x, stride.y],
			"batch_slots": batch_slots,
			"modo_bench_estricto": modo_bench_estricto,
		}))
		fa_in.close()

		var args := PackedStringArray([
			"--headless",
			"--path", proj_path,
			"--script", "res://Assets/Scripts/Ia/EntrenadorMasivo.gd",
			"--",
			"--worker-pop",
			"--entrada=%s" % in_rel,
			"--salida=%s" % out_rel,
		])
		var pid := OS.create_process(exe, args, false)
		if pid <= 0:
			for info in proc_infos:
				var p_old := int(info["pid"])
				if OS.is_process_running(p_old):
					OS.kill(p_old)
			_limpiar_dir_recursivo(tmp_abs)
			return {"_sharding_ok": false}
		proc_infos.append({"pid": pid, "out_rel": out_rel, "indices": indices})

	var limite_ms := Time.get_ticks_msec() + 1800000
	while Time.get_ticks_msec() < limite_ms:
		var alguno_vivo := false
		for info in proc_infos:
			if OS.is_process_running(int(info["pid"])):
				alguno_vivo = true
				break
		if not alguno_vivo:
			break
		await arbol.create_timer(0.05).timeout

	var fits := PackedFloat64Array()
	fits.resize(n_pop)
	var tasas := PackedFloat64Array()
	tasas.resize(n_pop)
	var total_cps := PackedInt64Array()
	total_cps.resize(n_pop)
	var pass_masks: Array = []
	pass_masks.resize(n_pop)
	var todo_ok := true

	for info in proc_infos:
		var pid := int(info["pid"])
		if OS.is_process_running(pid):
			OS.kill(pid)
			todo_ok = false
			continue
		var out_rel := str(info["out_rel"])
		if not FileAccess.file_exists(out_rel):
			todo_ok = false
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(out_rel))
		if not (parsed is Dictionary):
			todo_ok = false
			continue
		var d: Dictionary = parsed as Dictionary
		if not bool(d.get("ok", false)):
			todo_ok = false
			continue
		var f_arr: Array = d.get("fitnesses", [])
		var t_arr: Array = d.get("tasas", [])
		var c_arr: Array = d.get("total_cps", [])
		var m_arr: Array = d.get("pass_masks", [])
		var indices: Array = info["indices"]
		if f_arr.size() != indices.size() or t_arr.size() != indices.size():
			todo_ok = false
			continue
		for k in range(indices.size()):
			var orig_ci := int(indices[k])
			fits[orig_ci] = float(f_arr[k])
			tasas[orig_ci] = float(t_arr[k])
			total_cps[orig_ci] = int(c_arr[k]) if k < c_arr.size() else 0
			pass_masks[orig_ci] = m_arr[k] if k < m_arr.size() else []

	_limpiar_dir_recursivo(tmp_abs)
	if not todo_ok:
		return {"_sharding_ok": false}
	return {"_sharding_ok": true, "fitnesses": fits, "tasas": tasas, "total_cps": total_cps, "pass_masks": pass_masks}


static func _calcular_sigma_recocido(gen: int, max_gen: int) -> float:
	if max_gen <= 1:
		return 0.08
	var t := clampf(float(gen) / float(max_gen - 1), 0.0, 1.0)
	return lerpf(0.24, 0.015, t)


static func _ordenar_indices_desc(valores: PackedFloat64Array) -> Array[int]:
	var idx: Array[int] = []
	for i in range(valores.size()):
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool:
		return valores[a] > valores[b]
	)
	return idx


static func _generar_descendencia_es(
	poblacion: Array[RedNeuronal],
	_fits: PackedFloat64Array,
	orden: Array[int],
	sigma: float,
	rng: RandomNumberGenerator,
	tam_objetivo: int
) -> Array[RedNeuronal]:
	var nueva: Array[RedNeuronal] = []
	var mu := clampi(int(tam_objetivo / 4), 2, mini(8, orden.size()))
	for e in range(mu):
		var elite := poblacion[orden[e]].clonar()
		clamp_red_neuronal(elite)
		nueva.append(elite)

	while nueva.size() < tam_objetivo:
		var p_idx := orden[rng.randi_range(0, mini(mu - 1, orden.size() - 1))]
		var padre := poblacion[p_idx]
		if rng.randf() < 0.20 and mu >= 2:
			var otro := poblacion[orden[rng.randi_range(0, mini(mu - 1, orden.size() - 1))]]
			if _distancia_l1(padre, otro) < 12.0:
				var hijo_c := _interpolar_redes(padre, otro, rng.randf_range(0.25, 0.75))
				hijo_c.mutar(0.18, sigma * 0.6, rng)
				clamp_red_neuronal(hijo_c)
				nueva.append(hijo_c)
				continue

		# Perturbación antitética ES (pares +delta / -delta)
		var hijo_pos := padre.clonar()
		var hijo_neg := padre.clonar()
		var tasa_m := 0.20 if rng.randf() < 0.6 else 0.08
		_aplicar_perturbacion_antitetica(hijo_pos, hijo_neg, tasa_m, sigma, rng)
		clamp_red_neuronal(hijo_pos)
		nueva.append(hijo_pos)
		if nueva.size() < tam_objetivo:
			clamp_red_neuronal(hijo_neg)
			nueva.append(hijo_neg)

	if nueva.size() > tam_objetivo:
		nueva.resize(tam_objetivo)
	return nueva


static func _aplicar_perturbacion_antitetica(
	pos: RedNeuronal,
	neg: RedNeuronal,
	tasa: float,
	sigma: float,
	rng: RandomNumberGenerator
) -> void:
	for arr_i in range(4):
		var ap: PackedFloat64Array
		var an: PackedFloat64Array
		match arr_i:
			0:
				ap = pos.pesos_oculta
				an = neg.pesos_oculta
			1:
				ap = pos.sesgos_oculta
				an = neg.sesgos_oculta
			2:
				ap = pos.pesos_salida
				an = neg.pesos_salida
			_:
				ap = pos.sesgos_salida
				an = neg.sesgos_salida
		for k in range(ap.size()):
			if rng.randf() < tasa:
				var d := rng.randfn(0.0, sigma)
				if is_finite(d):
					ap[k] += d
					an[k] -= d


static func _registrar_en_hof(
	hof_redes: Array[RedNeuronal],
	hof_fits: Array[float],
	red: RedNeuronal,
	fit: float
) -> void:
	if red == null:
		return
	var cl := red.clonar()
	clamp_red_neuronal(cl)
	for existente in hof_redes:
		if _distancia_l1(existente, cl) < 0.08:
			return
	hof_redes.append(cl)
	hof_fits.append(fit)


static func _interpolar_redes(a: RedNeuronal, b: RedNeuronal, alpha: float) -> RedNeuronal:
	var out := RedNeuronal.new()
	out._inicializar_buffers()
	var t := clampf(alpha, 0.0, 1.0)
	for i in range(RedNeuronal.TOTAL_PESOS_OCULTA):
		out.pesos_oculta[i] = lerpf(a.pesos_oculta[i], b.pesos_oculta[i], t)
	for j in range(RedNeuronal.NUM_OCULTA):
		out.sesgos_oculta[j] = lerpf(a.sesgos_oculta[j], b.sesgos_oculta[j], t)
	for k in range(RedNeuronal.TOTAL_PESOS_SALIDA):
		out.pesos_salida[k] = lerpf(a.pesos_salida[k], b.pesos_salida[k], t)
	for m in range(RedNeuronal.NUM_SALIDA):
		out.sesgos_salida[m] = lerpf(a.sesgos_salida[m], b.sesgos_salida[m], t)
	clamp_red_neuronal(out)
	return out


static func _distancia_l1(a: RedNeuronal, b: RedNeuronal) -> float:
	var s := 0.0
	for i in range(mini(a.pesos_oculta.size(), b.pesos_oculta.size())):
		s += absf(a.pesos_oculta[i] - b.pesos_oculta[i])
	for i in range(mini(a.sesgos_oculta.size(), b.sesgos_oculta.size())):
		s += absf(a.sesgos_oculta[i] - b.sesgos_oculta[i])
	for i in range(mini(a.pesos_salida.size(), b.pesos_salida.size())):
		s += absf(a.pesos_salida[i] - b.pesos_salida[i])
	for i in range(mini(a.sesgos_salida.size(), b.sesgos_salida.size())):
		s += absf(a.sesgos_salida[i] - b.sesgos_salida[i])
	return s


static func _son_distintas(a: RedNeuronal, b: RedNeuronal, umbral: float = DISTANCIA_MIN_NIVELES) -> bool:
	return _distancia_l1(a, b) >= umbral and EntrenadorGenetico._distancia_pesos(a, b) >= umbral


static func _perfil_escalar(val: float, clave: String) -> Dictionary:
	return {
		"id": 0,
		"clave": clave,
		"nombre": clave,
		"velocidad_maxima": val,
		"aceleracion": val,
		"frenado": val,
		"control": val,
		"agarre": val,
		"color": Color.CYAN,
		"nivel_ia": 10,
		"es_humano": false,
		"es_oficial": false,
	}


static func _perfil_desde_const(base: Dictionary, clave: String) -> Dictionary:
	var d := base.duplicate(true)
	d["id"] = 0
	d["clave"] = clave
	d["nombre"] = clave
	d["color"] = Color.CYAN
	d["nivel_ia"] = 10
	d["es_humano"] = false
	d["es_oficial"] = false
	return d


static func _simular_par_unico_canonico(
	arbol: SceneTree,
	circ: Dictionary,
	perf: Dictionary,
	red: RedNeuronal,
	max_ticks: int,
	stride: Vector2
) -> Dictionary:
	var mundo := _construir_mundo_empaquetado(arbol, [circ], 1, false, stride)
	var lote := await _simular_mundo_empaquetado(mundo, red, [perf], max_ticks)
	_destruir_mundo_empaquetado(mundo)
	await arbol.process_frame
	return lote[0] if not lote.is_empty() else {}


static func _auditar_campeon_benchmark(
	arbol: SceneTree,
	campeon: RedNeuronal,
	stride: Vector2
) -> Dictionary:
	var red_eval := campeon.clonar()
	clamp_red_neuronal(red_eval)

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var circs_of := _cargar_circuitos_oficiales([0, 1, 2])
	var c_ovalo := circs_of[0]
	var c_s := circs_of[1]
	var c_horq := circs_of[2]
	var c_ined := _crear_circuito_inedito()
	var c_2x2 := EntrenadorGenetico.crear_circuito_estrecho_2x2()
	var c_espolon_d := EntrenadorGenetico.crear_circuito_espolon_agudo()
	var c_espolon_i := EntrenadorGenetico.crear_circuito_horquilla_espolon_izq()
	var c_pen := EntrenadorGenetico.crear_circuito_lazo_peninsula()

	var p_070 := _perfil_escalar(0.70, "0.70")
	var p_050 := _perfil_escalar(0.50, "0.50")
	var p_025 := _perfil_escalar(0.25, "0.25")
	var p_tec := _perfil_desde_const(PERFIL_TECNICO, "Tecnico")
	var p_vel := _perfil_desde_const(PERFIL_VELOCISTA, "Velocista")
	var p_dri := _perfil_desde_const(PERFIL_DRIFT, "Drift")
	var p_hip := _perfil_desde_const(PERFIL_HIPER, "Hiper")
	var p_max := _perfil_desde_const(PERFIL_ALL_MAX, "all_max")

	var ro := await _simular_par_unico_canonico(arbol, c_ovalo, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rs := await _simular_par_unico_canonico(arbol, c_s, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rh := await _simular_par_unico_canonico(arbol, c_horq, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rind := await _simular_par_unico_canonico(arbol, c_ined, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var r2 := await _simular_par_unico_canonico(arbol, c_2x2, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var red_res := await _simular_par_unico_canonico(arbol, c_espolon_d, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rei := await _simular_par_unico_canonico(arbol, c_espolon_i, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rpen := await _simular_par_unico_canonico(arbol, c_pen, p_070, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rpenv := await _simular_par_unico_canonico(arbol, c_pen, p_vel, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rot := await _simular_par_unico_canonico(arbol, c_ovalo, p_tec, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rhv := await _simular_par_unico_canonico(arbol, c_horq, p_vel, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rsv := await _simular_par_unico_canonico(arbol, c_s, p_vel, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rhd := await _simular_par_unico_canonico(arbol, c_horq, p_dri, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rhh := await _simular_par_unico_canonico(arbol, c_horq, p_hip, red_eval, TICKS_BENCH_DEFECTO, stride)
	var redv := await _simular_par_unico_canonico(arbol, c_espolon_d, p_vel, red_eval, TICKS_BENCH_DEFECTO, stride)
	var ro_lento := await _simular_par_unico_canonico(arbol, c_ovalo, p_025, red_eval, TICKS_BENCH_DEFECTO, stride)
	var ro_eq := await _simular_par_unico_canonico(arbol, c_ovalo, p_050, red_eval, TICKS_BENCH_DEFECTO, stride)
	var rh_max := await _simular_par_unico_canonico(arbol, c_horq, p_max, red_eval, TICKS_BENCH_DEFECTO, stride)
	var r_esc_arr := await EntrenadorGenetico._evaluar_escape_callejon(arbol, [red_eval], c_espolon_d, 600, 0.70)
	var resc: Dictionary = r_esc_arr[0] if not r_esc_arr.is_empty() else {}

	Engine.physics_ticks_per_second = tps_orig
	Engine.time_scale = scale_orig
	Engine.max_physics_steps_per_frame = max_steps_orig

	var fallos_desc: Array[String] = []
	var fallos_pares: Array[Dictionary] = []

	if int(ro.get("vueltas", 1)) < 2 or bool(ro.get("chocado", true)):
		fallos_desc.append("Ovalo+0.70")
		fallos_pares.append({"circuito": c_ovalo, "perfil": p_070})
	if int(rs.get("vueltas", 1)) < 2 or bool(rs.get("chocado", true)):
		fallos_desc.append("S+0.70")
		fallos_pares.append({"circuito": c_s, "perfil": p_070})
	if int(rh.get("vueltas", 1)) < 2 or bool(rh.get("chocado", true)):
		fallos_desc.append("Horq+0.70")
		fallos_pares.append({"circuito": c_horq, "perfil": p_070})
	if int(rind.get("checkpoints", 0)) < 12:
		fallos_desc.append("Inedito+0.70(%dcp)" % int(rind.get("checkpoints", 0)))
		fallos_pares.append({"circuito": c_ined, "perfil": p_070})
	if int(r2.get("vueltas", 1)) < 2 or bool(r2.get("chocado", true)):
		fallos_desc.append("2x2+0.70")
		fallos_pares.append({"circuito": c_2x2, "perfil": p_070})
	if int(red_res.get("vueltas", 1)) < 2 or bool(red_res.get("chocado", true)):
		fallos_desc.append("EspD+0.70")
		fallos_pares.append({"circuito": c_espolon_d, "perfil": p_070})
	if int(rei.get("vueltas", 1)) < 2 and int(rei.get("checkpoints", 0)) < 18:
		fallos_desc.append("EspI+0.70")
		fallos_pares.append({"circuito": c_espolon_i, "perfil": p_070})
	if int(rpen.get("vueltas", 1)) < 2 or bool(rpen.get("chocado", true)):
		fallos_desc.append("Pen+0.70")
		fallos_pares.append({"circuito": c_pen, "perfil": p_070})
	if (int(rpenv.get("vueltas", 1)) < 2 and int(rpenv.get("checkpoints", 0)) < 20) or bool(rpenv.get("chocado", true)):
		fallos_desc.append("Pen+Vel")
		fallos_pares.append({"circuito": c_pen, "perfil": p_vel})
	if int(resc.get("checkpoints", 0)) < 6 or bool(resc.get("chocado", true)) or (int(resc.get("ticks_frenado", 0)) + int(resc.get("ticks_reversa", 0)) <= 0):
		fallos_desc.append("Escape(%dcp,f%d/r%d)" % [int(resc.get("checkpoints", 0)), int(resc.get("ticks_frenado", 0)), int(resc.get("ticks_reversa", 0))])
		fallos_pares.append({"circuito": c_espolon_d, "perfil": p_070})
	if int(rot.get("vueltas", 1)) < 2 or bool(rot.get("chocado", true)):
		fallos_desc.append("Ovalo+Tec")
		fallos_pares.append({"circuito": c_ovalo, "perfil": p_tec})
	if int(rhv.get("checkpoints", 0)) < 20:
		fallos_desc.append("Horq+Vel")
		fallos_pares.append({"circuito": c_horq, "perfil": p_vel})
	if int(rsv.get("vueltas", 1)) < 2 or bool(rsv.get("chocado", true)):
		fallos_desc.append("S+Vel")
		fallos_pares.append({"circuito": c_s, "perfil": p_vel})
	if int(rhd.get("vueltas", 1)) < 2 or bool(rhd.get("chocado", true)):
		fallos_desc.append("Horq+Drift")
		fallos_pares.append({"circuito": c_horq, "perfil": p_dri})
	if (int(rhh.get("vueltas", 1)) < 2 and int(rhh.get("checkpoints", 0)) < 45) or bool(rhh.get("chocado", true)) or int(rhh.get("ticks_frenado_bench", 0)) <= 0:
		fallos_desc.append("Horq+Hiper(f%d)" % int(rhh.get("ticks_frenado_bench", 0)))
		fallos_pares.append({"circuito": c_horq, "perfil": p_hip})
	if int(redv.get("vueltas", 1)) < 2 or bool(redv.get("chocado", true)) or int(redv.get("ticks_frenado_bench", 0)) <= 0:
		fallos_desc.append("EspD+Vel(f%d)" % int(redv.get("ticks_frenado_bench", 0)))
		fallos_pares.append({"circuito": c_espolon_d, "perfil": p_vel})
	if int(rhh.get("ticks_frenado_bench", 0)) <= int(ro_lento.get("ticks_frenado_bench", 0)):
		fallos_desc.append("HiperVs0.25(%d<=%d)" % [int(rhh.get("ticks_frenado_bench", 0)), int(ro_lento.get("ticks_frenado_bench", 0))])
		fallos_pares.append({"circuito": c_horq, "perfil": p_hip})
	if int(ro_eq.get("vueltas", 1)) < 2 and int(ro_eq.get("checkpoints", 0)) < 16:
		fallos_desc.append("Ovalo+0.50")
		fallos_pares.append({"circuito": c_ovalo, "perfil": p_050})
	if int(rh_max.get("vueltas", 1)) < 2 or bool(rh_max.get("chocado", true)) or int(rh_max.get("ticks_frenado", 0)) <= 0:
		fallos_desc.append("T2-F6-04(v%d,f%d)" % [int(rh_max.get("vueltas", 1)), int(rh_max.get("ticks_frenado", 0))])
		fallos_pares.append({"circuito": c_horq, "perfil": p_max})

	return {
		"ok": fallos_desc.is_empty(),
		"fallos_desc": fallos_desc,
		"fallos_pares": fallos_pares,
	}


static func _evaluar_pool_en_matriz_y_bench(
	arbol: SceneTree,
	pool: Array[RedNeuronal],
	pares_eval: Array[Dictionary],
	max_ticks: int,
	modo_rapido: bool,
	stride: Vector2,
	workers: int,
	incluir_bench_of: bool
) -> Array[Dictionary]:
	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var fichas: Array[Dictionary] = []
	if not pares_eval.is_empty():
		var eval_pool: Dictionary = {}
		var hof_sharded := false
		if workers > 1 and pool.size() >= workers * 2 and pares_eval.size() >= 4:
			Engine.physics_ticks_per_second = tps_orig
			Engine.time_scale = scale_orig
			Engine.max_physics_steps_per_frame = max_steps_orig
			var eval_w := await _evaluar_poblacion_con_workers(
				arbol, pool, pares_eval, max_ticks, modo_rapido, stride, workers, mini(pool.size(), 32)
			)
			Engine.physics_ticks_per_second = 3600
			Engine.time_scale = 60.0
			Engine.max_physics_steps_per_frame = 240
			if bool(eval_w.get("_sharding_ok", false)):
				eval_w.erase("_sharding_ok")
				eval_pool = eval_w
				hof_sharded = true
		if not hof_sharded:
			var mundo_hof := _construir_mundo_para_pares(arbol, pares_eval, modo_rapido, stride, mini(pool.size(), 32))
			eval_pool = await _evaluar_poblacion_en_pares(mundo_hof, pool, pares_eval, max_ticks)
			_destruir_mundo_empaquetado(mundo_hof)
			await arbol.process_frame

		var fits_p: PackedFloat64Array = eval_pool["fitnesses"]
		var tasas_p: PackedFloat64Array = eval_pool["tasas"]
		var cps_p: PackedInt64Array = eval_pool.get("total_cps", PackedInt64Array())
		for pi in range(pool.size()):
			var f_val := float(fits_p[pi])
			var real_cps := int(cps_p[pi]) if pi < cps_p.size() else roundi(f_val)
			fichas.append({
				"pool_idx": pi,
				"red": pool[pi],
				"fitness": f_val,
				"fit": f_val,
				"tasa": tasas_p[pi],
				"comp": roundi(tasas_p[pi] * float(pares_eval.size())),
				"cps": real_cps,
				"cp_o": 0, "v_o": 1, "ch_o": true,
				"cp_s": 0, "v_s": 1, "ch_s": true,
				"cp_h": 0, "v_h": 1, "ch_h": true,
				"cp_of_sum": 0, "comp_of": 0,
			})
	else:
		for pi in range(pool.size()):
			var f_val := float(pi)
			fichas.append({
				"pool_idx": pi,
				"red": pool[pi],
				"fitness": f_val,
				"fit": f_val,
				"tasa": 0.0,
				"comp": 0,
				"cps": pi,
				"cp_o": 0, "v_o": 1, "ch_o": true,
				"cp_s": 0, "v_s": 1, "ch_s": true,
				"cp_h": 0, "v_h": 1, "ch_h": true,
				"cp_of_sum": 0, "comp_of": 0,
			})

	if incluir_bench_of and not pool.is_empty():
		var circs_of := _cargar_circuitos_oficiales([0, 1, 2])
		var p_070 := _perfil_escalar(0.70, "0.70")
		var slots_b := mini(pool.size(), 32)
		var res_por_mapa: Array = [[], [], []]
		for mi in range(3):
			var mundo_b := _construir_mundo_empaquetado(arbol, [circs_of[mi]], slots_b, false, stride)
			var ci_ini := 0
			while ci_ini < pool.size():
				var bs := mini(slots_b, pool.size() - ci_ini)
				var asigs_b: Array[Dictionary] = []
				for si in range(slots_b):
					if si < bs:
						var rc := pool[ci_ini + si].clonar()
						clamp_red_neuronal(rc)
						asigs_b.append({"perfil": p_070, "red": rc})
					else:
						asigs_b.append({})
				var lote_b := await _simular_mundo_asignaciones(mundo_b, asigs_b, TICKS_BENCH_DEFECTO)
				for si in range(bs):
					(res_por_mapa[mi] as Array).append(lote_b[si])
				ci_ini += bs
			_destruir_mundo_empaquetado(mundo_b)
			await arbol.process_frame

		for pi in range(pool.size()):
			var ro: Dictionary = (res_por_mapa[0] as Array)[pi]
			var rs: Dictionary = (res_por_mapa[1] as Array)[pi]
			var rh: Dictionary = (res_por_mapa[2] as Array)[pi]
			var f := fichas[pi]
			f["cp_o"] = int(ro.get("checkpoints", 0))
			f["v_o"] = int(ro.get("vueltas", 1))
			f["ch_o"] = bool(ro.get("chocado", true))
			f["cp_s"] = int(rs.get("checkpoints", 0))
			f["v_s"] = int(rs.get("vueltas", 1))
			f["ch_s"] = bool(rs.get("chocado", true))
			f["cp_h"] = int(rh.get("checkpoints", 0))
			f["v_h"] = int(rh.get("vueltas", 1))
			f["ch_h"] = bool(rh.get("chocado", true))
			f["cp_of_sum"] = int(f["cp_o"]) + int(f["cp_s"]) + int(f["cp_h"])
			f["comp_of"] = (1 if bool(ro.get("completado", false)) else 0) + (1 if bool(rs.get("completado", false)) else 0) + (1 if bool(rh.get("completado", false)) else 0)

	Engine.physics_ticks_per_second = tps_orig
	Engine.time_scale = scale_orig
	Engine.max_physics_steps_per_frame = max_steps_orig
	return fichas


static func _elegir_ficha_por_criterio(
	fichas: Array[Dictionary],
	usados: Dictionary,
	elegidos: Array[Dictionary],
	filtro: Callable,
	scorer: Callable
) -> int:
	var mejor_idx := -1
	var mejor_score := -INF
	for i in range(fichas.size()):
		if usados.has(i):
			continue
		var f := fichas[i]
		if not bool(filtro.call(f)):
			continue
		var r_cand := f["red"] as RedNeuronal
		var distinto := true
		for k in range(elegidos.size()):
			if elegidos[k] != null:
				var r_k := elegidos[k].get("red", null) as RedNeuronal
				if r_k != null and not _son_distintas(r_cand, r_k):
					distinto = false
					break
		if not distinto:
			continue
		var sc := float(scorer.call(f))
		if sc > mejor_score:
			mejor_score = sc
			mejor_idx = i
	return mejor_idx


static func _seleccionar_niveles_hof(
	arbol: SceneTree,
	hof_redes: Array[RedNeuronal],
	campeon: RedNeuronal,
	red_novato: RedNeuronal,
	circuitos_preset: Array[Dictionary],
	perfiles_preset: Array[Dictionary],
	circuitos_of: Array[Dictionary],
	perfiles_of: Array[Dictionary],
	max_ticks: int,
	modo_rapido: bool,
	es_smoke_acotado: bool,
	stride: Vector2,
	rng: RandomNumberGenerator,
	workers: int = 1
) -> Array[Dictionary]:
	# Construir pool completo de candidatos; pool[0] SIEMPRE es el campeón auditado
	var pool: Array[RedNeuronal] = []
	var fits_dummy: Array[float] = []
	var champ_cl := campeon.clonar()
	clamp_red_neuronal(champ_cl)
	pool.append(champ_cl)
	fits_dummy.append(0.0)
	_registrar_en_hof(pool, fits_dummy, red_novato, 0.0)
	for r in hof_redes:
		if not es_smoke_acotado and pool.size() >= 22:
			break
		_registrar_en_hof(pool, fits_dummy, r, 0.0)

	if es_smoke_acotado:
		for alpha in [0.05, 0.12, 0.20, 0.30, 0.42, 0.55, 0.68, 0.80, 0.90]:
			var interp := _interpolar_redes(red_novato, champ_cl, alpha)
			_registrar_en_hof(pool, fits_dummy, interp, 0.0)
		var extra_idx := 0
		while pool.size() < 16:
			var pert := champ_cl.clonar()
			pert.mutar(0.25, 0.15 + 0.08 * float(extra_idx), rng)
			clamp_red_neuronal(pert)
			_registrar_en_hof(pool, fits_dummy, pert, 0.0)
			extra_idx += 1
	else:
		# Pool enriquecido para cubrir densamente N1..N9 sin truncar ms0/ms3/r_thr
		var red_adelante := RedNeuronal.new()
		red_adelante.inicializar_aleatorio(rng.randi() + 701, 0.45)
		red_adelante.pesos_salida.fill(0.0)
		red_adelante.sesgos_salida[0] = 2.2
		red_adelante.sesgos_salida[1] = 0.25
		clamp_red_neuronal(red_adelante)
		_registrar_en_hof(pool, fits_dummy, red_adelante, 0.0)

		for wi in range(4):
			var r_deb := RedNeuronal.new()
			r_deb.inicializar_aleatorio(rng.randi() + 901 + wi * 31, 0.70 + 0.15 * float(wi))
			clamp_red_neuronal(r_deb)
			_registrar_en_hof(pool, fits_dummy, r_deb, 0.0)

		var ms0 := crear_semilla_multiescala(0)
		var ms3 := crear_semilla_multiescala(3)
		for alpha_m in [0.25, 0.50, 0.75]:
			_registrar_en_hof(pool, fits_dummy, _interpolar_redes(ms0, champ_cl, alpha_m), 0.0)
		for alpha_m3 in [0.35, 0.70]:
			_registrar_en_hof(pool, fits_dummy, _interpolar_redes(ms3, champ_cl, alpha_m3), 0.0)

		var scales_thr: Array[float] = [0.90, 0.80, 0.70, 0.60]
		var shifts_thr: Array[float] = [-0.25, -0.5, -0.8, -1.1]
		for thr_i in range(4):
			var r_thr := champ_cl.clonar()
			var scale_a: float = scales_thr[thr_i]
			var shift_b: float = shifts_thr[thr_i]
			for j in range(RedNeuronal.NUM_OCULTA):
				r_thr.pesos_salida[0 * RedNeuronal.NUM_OCULTA + j] *= scale_a
			r_thr.sesgos_salida[0] += shift_b
			clamp_red_neuronal(r_thr)
			_registrar_en_hof(pool, fits_dummy, r_thr, 0.0)

		for k_step in range(1, 24):
			if pool.size() >= 72:
				break
			var alpha := float(k_step) * 0.04
			_registrar_en_hof(pool, fits_dummy, _interpolar_redes(red_novato, champ_cl, alpha), 0.0)
		for alpha_f in [0.15, 0.25, 0.35, 0.45, 0.55, 0.65, 0.75, 0.85, 0.92]:
			if pool.size() >= 72:
				break
			_registrar_en_hof(pool, fits_dummy, _interpolar_redes(red_adelante, champ_cl, alpha_f), 0.0)
		if pool.size() > 72:
			pool.resize(72)

	# Elegir subconjunto de evaluación para clasificar niveles 1..10
	var pares_eval: Array[Dictionary] = []
	if es_smoke_acotado:
		for c in circuitos_preset:
			for p in perfiles_preset:
				pares_eval.append(_crear_par(c, p))
		for co in circuitos_of:
			for po in perfiles_of:
				pares_eval.append(_crear_par(co, po))
	else:
		# Conjunto estratificado estilo T4-02 (10 mapas x 5 vehiculos + 12 oficiales = 62 pares)
		var sel_m := _seleccionar_circuitos_estratificados(circuitos_preset, 10)
		var sel_v := _seleccionar_perfiles_estratificados(perfiles_preset, 5)
		for c in sel_m:
			for p in sel_v:
				pares_eval.append(_crear_par(c, p))
		for co in circuitos_of:
			for po in perfiles_of:
				pares_eval.append(_crear_par(co, po))

	var fichas := await _evaluar_pool_en_matriz_y_bench(
		arbol, pool, pares_eval, max_ticks, modo_rapido, stride, workers, not es_smoke_acotado
	)

	if not es_smoke_acotado:
		return await _seleccionar_niveles_multigate(
			arbol, fichas, red_novato, pares_eval, max_ticks, modo_rapido, stride, rng, workers
		)

	# Ordenar fichas ascendentemente por (comp, fit, cps) para modo smoke acotado
	fichas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["comp"]) != int(b["comp"]):
			return int(a["comp"]) < int(b["comp"])
		if not is_equal_approx(float(a["fit"]), float(b["fit"])):
			return float(a["fit"]) < float(b["fit"])
		return int(a["cps"]) < int(b["cps"])
	)

	var elegidos: Array[Dictionary] = []
	elegidos.resize(10)

	# N10 = campeón explícito (pool_idx == 0)
	var idx_champ := fichas.size() - 1
	for fi in range(fichas.size()):
		if int(fichas[fi].get("pool_idx", -1)) == 0:
			idx_champ = fi
			break
	elegidos[9] = fichas[idx_champ]

	var usados := {idx_champ: true}
	var prev_comp := int(elegidos[9]["comp"])
	var prev_fit := float(elegidos[9]["fit"])
	var prev_cps := int(elegidos[9]["cps"])

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame

	# Asignar N9..N1 hacia atrás respetando orden monótono no decreciente en (comp, fit, cps) y separación >= DISTANCIA_MIN_NIVELES
	for niv_idx in range(8, -1, -1):
		var valid_indices: Array[int] = []
		for ci in range(fichas.size()):
			if usados.has(ci):
				continue
			var fc := fichas[ci]
			var fc_comp := int(fc["comp"])
			var fc_fit := float(fc["fit"])
			var fc_cps := int(fc["cps"])
			if fc_comp > prev_comp or fc_fit > prev_fit or (fc_comp == prev_comp and fc_cps > prev_cps):
				continue
			var distinto := true
			for k in range(niv_idx + 1, 10):
				if elegidos[k] != null and not _son_distintas(fc["red"] as RedNeuronal, elegidos[k]["red"] as RedNeuronal):
					distinto = false
					break
			if distinto:
				valid_indices.append(ci)

		if not valid_indices.is_empty():
			var min_pos := mini(niv_idx, valid_indices.size() - 1)
			var min_f := fichas[valid_indices[0]]
			var frac := float(niv_idx) / float(niv_idx + 1)
			var obj_comp := lerpf(float(min_f["comp"]), float(prev_comp), frac)
			var obj_fit := lerpf(float(min_f["fit"]), prev_fit, frac)
			var mejor_cand := valid_indices[min_pos]
			var mejor_dist := INF
			for pos in range(min_pos, valid_indices.size()):
				var ci := valid_indices[pos]
				var fc := fichas[ci]
				var d := absf(float(fc["comp"]) - obj_comp) * 1000000.0 + absf(float(fc["fit"]) - obj_fit)
				if d < mejor_dist:
					mejor_dist = d
					mejor_cand = ci
			usados[mejor_cand] = true
			elegidos[niv_idx] = fichas[mejor_cand]
			prev_comp = int(elegidos[niv_idx]["comp"])
			prev_fit = float(elegidos[niv_idx]["fit"])
			prev_cps = int(elegidos[niv_idx]["cps"])
		else:
			# Fallback evaluado sobre pares_eval incluyendo candidatos estacionarios / reversa ultra-débiles y verificando _son_distintas
			var fb_redes: Array[RedNeuronal] = _generar_candidatos_debiles_distintos(elegidos, rng, 8)
			var r_sup: RedNeuronal = elegidos[niv_idx + 1]["red"] as RedNeuronal
			for alpha_fb in [0.05, 0.15, 0.30, 0.50, 0.70]:
				if fb_redes.size() >= 14:
					break
				var cand_i := _interpolar_redes(red_novato, r_sup, alpha_fb)
				if _es_distinta_de_todos(cand_i, elegidos, fb_redes):
					fb_redes.append(cand_i)
			for intento in range(24):
				if fb_redes.size() >= 14:
					break
				var cand_m := RedNeuronal.new()
				if intento < 8:
					cand_m = red_novato.clonar()
					cand_m.mutar(0.35, 0.10 + 0.04 * float(intento), rng)
				elif intento < 16:
					cand_m.inicializar_aleatorio(rng.randi(), 0.25 + 0.08 * float(intento - 8))
				else:
					cand_m = r_sup.clonar()
					cand_m.mutar(0.35, 0.15 + 0.05 * float(intento - 16), rng)
				clamp_red_neuronal(cand_m)
				if _es_distinta_de_todos(cand_m, elegidos, fb_redes):
					fb_redes.append(cand_m)

			if fb_redes.is_empty():
				var cand_f := RedNeuronal.new()
				cand_f.inicializar_aleatorio(rng.randi() + niv_idx + 99, 0.5)
				clamp_red_neuronal(cand_f)
				fb_redes.append(cand_f)

			var fb_fichas: Array[Dictionary] = []
			if not pares_eval.is_empty():
				Engine.physics_ticks_per_second = 3600
				Engine.time_scale = 60.0
				Engine.max_physics_steps_per_frame = 240
				var mundo_fb := _construir_mundo_para_pares(arbol, pares_eval, modo_rapido, stride, mini(fb_redes.size(), 32))
				var eval_fb := await _evaluar_poblacion_en_pares(mundo_fb, fb_redes, pares_eval, max_ticks)
				_destruir_mundo_empaquetado(mundo_fb)
				await arbol.process_frame
				Engine.physics_ticks_per_second = tps_orig
				Engine.time_scale = scale_orig
				Engine.max_physics_steps_per_frame = max_steps_orig

				var fits_fb: PackedFloat64Array = eval_fb["fitnesses"]
				var tasas_fb: PackedFloat64Array = eval_fb["tasas"]
				var cps_fb: PackedInt64Array = eval_fb.get("total_cps", PackedInt64Array())
				for fi in range(fb_redes.size()):
					var f_fb := float(fits_fb[fi])
					var real_cps_fb := int(cps_fb[fi]) if fi < cps_fb.size() else roundi(f_fb)
					fb_fichas.append({
						"red": fb_redes[fi],
						"fitness": f_fb,
						"fit": f_fb,
						"tasa": tasas_fb[fi],
						"comp": roundi(tasas_fb[fi] * float(pares_eval.size())),
						"cps": real_cps_fb,
					})
			else:
				for fi in range(fb_redes.size()):
					var f_fb := minf(prev_fit, float(niv_idx) - float(fi + 1))
					fb_fichas.append({
						"red": fb_redes[fi],
						"fitness": f_fb,
						"fit": f_fb,
						"tasa": 0.0,
						"comp": 0,
						"cps": mini(prev_cps, roundi(f_fb)),
					})

			fb_fichas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if int(a["comp"]) != int(b["comp"]):
					return int(a["comp"]) < int(b["comp"])
				if not is_equal_approx(float(a["fit"]), float(b["fit"])):
					return float(a["fit"]) < float(b["fit"])
				return int(a["cps"]) < int(b["cps"])
			)
			var fb_valid: Array[Dictionary] = []
			for fbf in fb_fichas:
				var f_c := int(fbf["comp"])
				var f_fit := float(fbf["fit"])
				var f_cps := int(fbf["cps"])
				if f_c <= prev_comp and f_fit <= prev_fit and (f_c < prev_comp or f_cps <= prev_cps):
					fb_valid.append(fbf)

			var elegida_fb: Dictionary
			if not fb_valid.is_empty():
				elegida_fb = fb_valid[0]
				var obj_c_fb := float(prev_comp) * (float(niv_idx) / float(niv_idx + 1))
				var obj_fit_fb := prev_fit * (float(niv_idx) / float(niv_idx + 1))
				var mejor_d_fb := INF
				for fbf in fb_valid:
					var f_c := int(fbf["comp"])
					var f_fit := float(fbf["fit"])
					var d_fb := absf(float(f_c) - obj_c_fb) * 1000000.0 + absf(f_fit - obj_fit_fb)
					if d_fb < mejor_d_fb:
						mejor_d_fb = d_fb
						elegida_fb = fbf
			else:
				elegida_fb = fb_fichas[0]

			elegidos[niv_idx] = elegida_fb
			prev_comp = mini(prev_comp, int(elegida_fb["comp"]))
			prev_fit = minf(prev_fit, float(elegida_fb["fit"]))
			prev_cps = int(elegida_fb["cps"])

	# Guarda final de invariante: N10 fijo a campeón; N1..N9 ordenados ascendentemente por (comp, fit, cps) sin superar a N10
	var champ_comp := int(elegidos[9]["comp"])
	var champ_fit := float(elegidos[9]["fit"])
	var champ_cps := int(elegidos[9]["cps"])
	var necesita_reparar := false
	for k in range(9):
		var ck := int(elegidos[k]["comp"])
		var fk := float(elegidos[k]["fit"])
		var cpsk := int(elegidos[k]["cps"])
		var ck1 := int(elegidos[k + 1]["comp"])
		var fk1 := float(elegidos[k + 1]["fit"])
		var cpsk1 := int(elegidos[k + 1]["cps"])
		if ck > ck1 or fk > fk1 or (ck == ck1 and cpsk > cpsk1):
			necesita_reparar = true
			break

	if necesita_reparar:
		var indices_excedidos: Array[int] = []
		for k in range(9):
			var ck := int(elegidos[k]["comp"])
			var fk := float(elegidos[k]["fit"])
			var cpsk := int(elegidos[k]["cps"])
			if ck > champ_comp or fk > champ_fit or (ck == champ_comp and cpsk > champ_cps):
				indices_excedidos.append(k)
		if not indices_excedidos.is_empty():
			var rep_redes: Array[RedNeuronal] = _generar_candidatos_debiles_distintos(
				elegidos, rng, indices_excedidos.size() * 3 + 4
			)
			if not rep_redes.is_empty():
				var rep_fichas: Array[Dictionary] = []
				if not pares_eval.is_empty():
					Engine.physics_ticks_per_second = 3600
					Engine.time_scale = 60.0
					Engine.max_physics_steps_per_frame = 240
					var mundo_rep := _construir_mundo_para_pares(arbol, pares_eval, modo_rapido, stride, mini(rep_redes.size(), 32))
					var eval_rep := await _evaluar_poblacion_en_pares(mundo_rep, rep_redes, pares_eval, max_ticks)
					_destruir_mundo_empaquetado(mundo_rep)
					await arbol.process_frame
					Engine.physics_ticks_per_second = tps_orig
					Engine.time_scale = scale_orig
					Engine.max_physics_steps_per_frame = max_steps_orig
					var fits_r: PackedFloat64Array = eval_rep["fitnesses"]
					var tasas_r: PackedFloat64Array = eval_rep["tasas"]
					var cps_r: PackedInt64Array = eval_rep.get("total_cps", PackedInt64Array())
					for ri in range(rep_redes.size()):
						var f_r := float(fits_r[ri])
						var real_cps_r := int(cps_r[ri]) if ri < cps_r.size() else roundi(f_r)
						rep_fichas.append({
							"red": rep_redes[ri],
							"fitness": f_r,
							"fit": f_r,
							"tasa": tasas_r[ri],
							"comp": roundi(tasas_r[ri] * float(pares_eval.size())),
							"cps": real_cps_r,
						})
				else:
					for ri in range(rep_redes.size()):
						var f_r := minf(champ_fit, -float(ri + 1))
						rep_fichas.append({
							"red": rep_redes[ri],
							"fitness": f_r,
							"fit": f_r,
							"tasa": 0.0,
							"comp": 0,
							"cps": mini(champ_cps, roundi(f_r)),
						})
				rep_fichas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
					if int(a["comp"]) != int(b["comp"]):
						return int(a["comp"]) < int(b["comp"])
					if not is_equal_approx(float(a["fit"]), float(b["fit"])):
						return float(a["fit"]) < float(b["fit"])
					return int(a["cps"]) < int(b["cps"])
				)
				var r_cursor := 0
				for k_exc in indices_excedidos:
					while r_cursor < rep_fichas.size():
						var cand_rep := rep_fichas[r_cursor]
						r_cursor += 1
						var rc := int(cand_rep["comp"])
						var rf := float(cand_rep["fit"])
						var rcps := int(cand_rep["cps"])
						if (rc <= champ_comp and rf <= champ_fit and (rc < champ_comp or rcps <= champ_cps)) \
							or (rc < int(elegidos[k_exc]["comp"]) or (rc == int(elegidos[k_exc]["comp"]) and rf < float(elegidos[k_exc]["fit"]))):
							elegidos[k_exc] = cand_rep
							break

		var prefijo: Array[Dictionary] = []
		for k in range(9):
			prefijo.append(elegidos[k])
		prefijo.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["comp"]) != int(b["comp"]):
				return int(a["comp"]) < int(b["comp"])
			if not is_equal_approx(float(a["fit"]), float(b["fit"])):
				return float(a["fit"]) < float(b["fit"])
			return int(a["cps"]) < int(b["cps"])
		)
		for k in range(9):
			elegidos[k] = prefijo[k]

	return elegidos


static func _ampliar_pool_dirigido(
	arbol: SceneTree,
	fichas: Array[Dictionary],
	r_lo: RedNeuronal,
	r_hi: RedNeuronal,
	elegidos: Array[Dictionary],
	pares_eval: Array[Dictionary],
	max_ticks: int,
	modo_rapido: bool,
	stride: Vector2,
	rng: RandomNumberGenerator,
	workers: int
) -> void:
	var nuevos: Array[RedNeuronal] = []
	for alpha in [0.12, 0.22, 0.32, 0.42, 0.50, 0.58, 0.68, 0.78, 0.88]:
		var c_i := _interpolar_redes(r_lo, r_hi, alpha)
		if _es_distinta_de_todos(c_i, elegidos, nuevos):
			nuevos.append(c_i)
	for m_i in range(6):
		var c_m := _interpolar_redes(r_lo, r_hi, rng.randf_range(0.2, 0.8))
		c_m.mutar(0.20, 0.08 + 0.04 * float(m_i), rng)
		clamp_red_neuronal(c_m)
		if _es_distinta_de_todos(c_m, elegidos, nuevos):
			nuevos.append(c_m)
	if nuevos.is_empty():
		return
	var nuevas_fichas := await _evaluar_pool_en_matriz_y_bench(
		arbol, nuevos, pares_eval, max_ticks, modo_rapido, stride, workers, true
	)
	var base_idx := fichas.size()
	for ni in range(nuevas_fichas.size()):
		nuevas_fichas[ni]["pool_idx"] = base_idx + ni
		fichas.append(nuevas_fichas[ni])


static func _asignar_o_fallback_distinto(
	fichas: Array[Dictionary],
	usados: Dictionary,
	elegidos: Array[Dictionary],
	slot: int,
	idx_cand: int,
	scorer: Callable,
	fallback_filtros: Array[Callable] = []
) -> void:
	var idx := idx_cand
	if idx < 0:
		for flt in fallback_filtros:
			idx = _elegir_ficha_por_criterio(fichas, usados, elegidos, flt, scorer)
			if idx >= 0:
				break
	if idx < 0:
		idx = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(_f: Dictionary) -> bool: return true,
			scorer
		)
	if idx >= 0:
		usados[idx] = true
		elegidos[slot] = fichas[idx]
		return
	for i in range(fichas.size()):
		if usados.has(i):
			continue
		var r_cand := fichas[i].get("red", null) as RedNeuronal
		var dist_ok := true
		for k in range(elegidos.size()):
			if elegidos[k] != null:
				var r_k := elegidos[k].get("red", null) as RedNeuronal
				if r_k != null and r_cand != null and _distancia_l1(r_cand, r_k) < 0.05:
					dist_ok = false
					break
		if dist_ok:
			usados[i] = true
			elegidos[slot] = fichas[i]
			return
	for i in range(fichas.size()):
		if not usados.has(i):
			usados[i] = true
			elegidos[slot] = fichas[i]
			return


static func _seleccionar_niveles_multigate(
	arbol: SceneTree,
	fichas: Array[Dictionary],
	red_novato: RedNeuronal,
	pares_eval: Array[Dictionary],
	max_ticks: int,
	modo_rapido: bool,
	stride: Vector2,
	rng: RandomNumberGenerator,
	workers: int
) -> Array[Dictionary]:
	var elegidos: Array[Dictionary] = []
	elegidos.resize(10)

	# N10 = campeón explícito (pool_idx == 0)
	var idx_champ := 0
	for fi in range(fichas.size()):
		if int(fichas[fi].get("pool_idx", -1)) == 0:
			idx_champ = fi
			break
	elegidos[9] = fichas[idx_champ]
	var usados := {idx_champ: true}

	var f10 := elegidos[9]
	var c10 := int(f10["comp"])
	var p10 := int(f10["cps"])
	var fit10 := float(f10["fit"])
	var of10 := int(f10["cp_of_sum"])

	# 1) N1: <= 3 CPs y chocado en Óvalo (0.70, 1800t), comp < 3, comp_of < 3
	var f_n1 := func(f: Dictionary) -> bool:
		return int(f["cp_o"]) <= 3 and bool(f["ch_o"]) and int(f["comp_of"]) < 3 \
			and int(f["comp"]) < mini(3, maxi(1, c10)) and float(f["fit"]) <= fit10 and int(f["cps"]) < p10
	var s_n1 := func(f: Dictionary) -> float:
		var bonus_nov := 200.0 if int(f.get("pool_idx", -1)) == 1 else 0.0
		return bonus_nov - float(f["comp"]) * 10000.0 - float(f["cp_o"]) * 500.0 - float(f["cp_of_sum"]) * 20.0 - float(f["cps"]) * 0.01
	var idx_1 := _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n1, s_n1)
	if idx_1 < 0:
		var deb := _generar_candidatos_debiles_distintos(elegidos, rng, 6)
		if not deb.is_empty():
			var deb_f := await _evaluar_pool_en_matriz_y_bench(arbol, deb, pares_eval, max_ticks, modo_rapido, stride, workers, true)
			var base_idx_deb := fichas.size()
			for di in range(deb_f.size()):
				deb_f[di]["pool_idx"] = base_idx_deb + di
				fichas.append(deb_f[di])
			idx_1 = _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n1, s_n1)
	if idx_1 < 0:
		idx_1 = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(f: Dictionary) -> bool: return int(f["comp"]) <= c10 and float(f["fit"]) <= fit10,
			s_n1
		)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 0, idx_1, s_n1, [
		func(f: Dictionary) -> bool: return int(f["comp"]) < c10 and int(f["cps"]) < p10,
		func(f: Dictionary) -> bool: return int(f["comp"]) <= c10,
	])

	var f1 := elegidos[0]
	var c1 := int(f1["comp"])
	var p1 := int(f1["cps"])
	var fit1 := float(f1["fit"])
	var cpo1 := int(f1["cp_o"])
	var of1 := int(f1["cp_of_sum"])

	# 2) N5 (idx 4): completa/avanza >= 18 CPs en Óvalo, comp > c1, comp < c10
	var f_n5 := func(f: Dictionary) -> bool:
		return (int(f["v_o"]) >= 2 or int(f["cp_o"]) >= 18) \
			and int(f["comp"]) > c1 and int(f["comp"]) < c10 \
			and int(f["cps"]) > p1 and int(f["cps"]) < p10 \
			and float(f["fit"]) >= fit1 and float(f["fit"]) <= fit10 \
			and int(f["cp_of_sum"]) > maxi(0, of1) and int(f["cp_of_sum"]) < of10
	var obj_c5 := lerpf(float(c1), float(c10), 0.45)
	var s_n5 := func(f: Dictionary) -> float:
		return -absf(float(f["comp"]) - obj_c5) * 100.0 - absf(float(f["cp_of_sum"]) - lerpf(float(of1), float(of10), 0.45))
	var idx_5 := _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n5, s_n5)
	if idx_5 < 0:
		await _ampliar_pool_dirigido(arbol, fichas, red_novato, f10["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		idx_5 = _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n5, s_n5)
	if idx_5 < 0:
		idx_5 = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(f: Dictionary) -> bool:
				return int(f["comp"]) > c1 and int(f["comp"]) < c10 and int(f["cp_of_sum"]) > of1 and int(f["cps"]) > p1,
			func(f: Dictionary) -> float:
				return (5000.0 if (int(f["v_o"]) >= 2 or int(f["cp_o"]) >= 18) else 0.0) - absf(float(f["comp"]) - obj_c5) * 100.0
		)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 4, idx_5, s_n5, [
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) < c10 and int(f["cps"]) > p1,
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) <= c10,
	])

	var f5 := elegidos[4]
	var c5 := int(f5["comp"])
	var p5 := int(f5["cps"])
	var fit5 := float(f5["fit"])
	var of5 := int(f5["cp_of_sum"])

	# 3) N7 (idx 6): >= N5, cps[N1] < cps[N4] < cps[N7] < cps[N10], of[N5] < of[N7] < of[N10]
	var f_n7 := func(f: Dictionary) -> bool:
		return int(f["comp"]) >= c5 and int(f["comp"]) <= c10 \
			and float(f["fit"]) >= fit5 and float(f["fit"]) <= fit10 \
			and int(f["cps"]) > p5 and int(f["cps"]) < p10 \
			and int(f["cp_of_sum"]) > of5 and int(f["cp_of_sum"]) < of10 \
			and int(f["cp_of_sum"]) > 0
	var obj_c7 := lerpf(float(c5), float(c10), 0.55)
	var s_n7 := func(f: Dictionary) -> float:
		var bonus_strict := 200.0 if int(f["comp"]) < c10 else 0.0
		return bonus_strict - absf(float(f["comp"]) - obj_c7) * 100.0 - absf(float(f["cp_of_sum"]) - lerpf(float(of5), float(of10), 0.55))
	var idx_7 := _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n7, s_n7)
	if idx_7 < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f5["red"] as RedNeuronal, f10["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		idx_7 = _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n7, s_n7)
	if idx_7 < 0:
		idx_7 = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(f: Dictionary) -> bool:
				return int(f["comp"]) >= c5 and int(f["comp"]) <= c10 and int(f["cps"]) > p1 and int(f["cps"]) < p10 and int(f["cp_of_sum"]) > of1 and int(f["cp_of_sum"]) < of10,
			s_n7
		)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 6, idx_7, s_n7, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c5 and int(f["comp"]) <= c10 and int(f["cps"]) > p1 and int(f["cps"]) < p10,
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) <= c10,
	])

	var f7 := elegidos[6]
	var c7 := int(f7["comp"])
	var p7 := int(f7["cps"])
	var fit7 := float(f7["fit"])
	var of7 := int(f7["cp_of_sum"])

	# 4) N6 (idx 5): S-Enlazadas >= 12 CPs o vuelta >= 2, entre N5 y N7
	var f_n6 := func(f: Dictionary) -> bool:
		return (int(f["v_s"]) >= 2 or int(f["cp_s"]) >= 12) \
			and int(f["comp"]) >= c5 and int(f["comp"]) <= c7 \
			and float(f["fit"]) >= fit5 and float(f["fit"]) <= fit7
	var obj_c6 := lerpf(float(c5), float(c7), 0.50)
	var s_n6 := func(f: Dictionary) -> float:
		return -absf(float(f["comp"]) - obj_c6) * 100.0 + float(f["cp_s"]) * 2.0
	var idx_6 := _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n6, s_n6)
	if idx_6 < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f5["red"] as RedNeuronal, f7["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		idx_6 = _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n6, s_n6)
	if idx_6 < 0:
		idx_6 = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(f: Dictionary) -> bool: return int(f["comp"]) >= c5 and int(f["comp"]) <= c7,
			s_n6
		)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 5, idx_6, s_n6, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c5 - 2 and int(f["comp"]) <= c7 and int(f["comp"]) > c1,
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) <= c10,
	])

	# 5) N4 (idx 3): entre N1 y N5, cp_o > cp_o[N1], cps[N1] < cps[N4] < cps[N7], of[N1] < of[N4] < of[N7]
	var f_n4 := func(f: Dictionary) -> bool:
		return int(f["comp"]) >= c1 and int(f["comp"]) <= c5 \
			and float(f["fit"]) >= fit1 and float(f["fit"]) <= fit5 \
			and int(f["cps"]) > p1 and int(f["cps"]) < p7 \
			and int(f["cp_o"]) > cpo1 \
			and int(f["cp_of_sum"]) > of1 and int(f["cp_of_sum"]) < of7
	var obj_c4 := lerpf(float(c1), float(c5), 0.65)
	var s_n4 := func(f: Dictionary) -> float:
		return -absf(float(f["comp"]) - obj_c4) * 100.0 - absf(float(f["cp_of_sum"]) - lerpf(float(of1), float(of7), 0.45))
	var idx_4 := _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n4, s_n4)
	if idx_4 < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f1["red"] as RedNeuronal, f5["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		idx_4 = _elegir_ficha_por_criterio(fichas, usados, elegidos, f_n4, s_n4)
	if idx_4 < 0:
		idx_4 = _elegir_ficha_por_criterio(
			fichas, usados, elegidos,
			func(f: Dictionary) -> bool:
				return int(f["comp"]) >= c1 and int(f["comp"]) <= c5 and int(f["cps"]) > p1 and int(f["cps"]) < p7 and int(f["cp_of_sum"]) > of1 and int(f["cp_of_sum"]) < of7,
			s_n4
		)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 3, idx_4, s_n4, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c1 and int(f["comp"]) <= c7 and int(f["cps"]) > p1 and int(f["cps"]) < p7,
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c1 and int(f["comp"]) <= c7,
	])

	var f4 := elegidos[3]

	# 6) N2, N3 en [N1 .. N4] y N8, N9 en [N7 .. N10]
	var rellenar_banda := func(lo: Dictionary, hi: Dictionary, frac: float, req_of_min: int, req_of_max: int = 999999) -> Dictionary:
		var c_lo := int(lo["comp"])
		var c_hi := int(hi["comp"])
		var fit_lo := float(lo["fit"])
		var fit_hi := float(hi["fit"])
		var obj_c := lerpf(float(c_lo), float(c_hi), frac)
		var obj_fit := lerpf(fit_lo, fit_hi, frac)
		var flt := func(f: Dictionary) -> bool:
			return int(f["comp"]) >= c_lo and int(f["comp"]) <= c_hi \
				and float(f["fit"]) >= fit_lo and float(f["fit"]) <= fit_hi \
				and int(f["cp_of_sum"]) >= req_of_min and int(f["cp_of_sum"]) <= req_of_max
		var scr := func(f: Dictionary) -> float:
			return -absf(float(f["comp"]) - obj_c) * 10000.0 - absf(float(f["fit"]) - obj_fit)
		var idx_b := _elegir_ficha_por_criterio(fichas, usados, elegidos, flt, scr)
		if idx_b < 0:
			idx_b = _elegir_ficha_por_criterio(
				fichas, usados, elegidos,
				func(f: Dictionary) -> bool:
					return int(f["comp"]) >= c_lo and int(f["comp"]) <= c_hi and int(f["cp_of_sum"]) >= req_of_min and int(f["cp_of_sum"]) <= req_of_max,
				scr
			)
		return {"idx": idx_b, "scr": scr}

	# N2 (idx 1) y N3 (idx 2)
	var b2: Dictionary = rellenar_banda.call(f1, f4, 0.33, 0, 999999)
	if int(b2["idx"]) < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f1["red"] as RedNeuronal, f4["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		b2 = rellenar_banda.call(f1, f4, 0.33, 0, 999999)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 1, int(b2["idx"]), b2["scr"] as Callable, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c1 - 1 and int(f["comp"]) <= int(f4["comp"]) + 1,
		func(f: Dictionary) -> bool: return int(f["comp"]) <= c10,
	])

	var f2 := elegidos[1]
	var b3: Dictionary = rellenar_banda.call(f2, f4, 0.50, 0, 999999)
	if int(b3["idx"]) < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f2["red"] as RedNeuronal, f4["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		b3 = rellenar_banda.call(f2, f4, 0.50, 0, 999999)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 2, int(b3["idx"]), b3["scr"] as Callable, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= int(f2["comp"]) - 1 and int(f["comp"]) <= int(f4["comp"]) + 1,
		func(f: Dictionary) -> bool: return int(f["comp"]) <= c10,
	])

	# N8 (idx 7) y N9 (idx 8)
	var b8: Dictionary = rellenar_banda.call(f7, f10, 0.35, of5, of10)
	if int(b8["idx"]) < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f7["red"] as RedNeuronal, f10["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		b8 = rellenar_banda.call(f7, f10, 0.35, of5, of10)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 7, int(b8["idx"]), b8["scr"] as Callable, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= c7 - 1 and int(f["comp"]) <= c10 and int(f["cp_of_sum"]) >= of5 and int(f["cp_of_sum"]) <= of10,
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) <= c10,
	])

	var f8 := elegidos[7]
	var b9: Dictionary = rellenar_banda.call(f8, f10, 0.55, maxi(1, of5), of10)
	if int(b9["idx"]) < 0:
		await _ampliar_pool_dirigido(arbol, fichas, f8["red"] as RedNeuronal, f10["red"] as RedNeuronal, elegidos, pares_eval, max_ticks, modo_rapido, stride, rng, workers)
		b9 = rellenar_banda.call(f8, f10, 0.55, maxi(1, of5), of10)
	_asignar_o_fallback_distinto(fichas, usados, elegidos, 8, int(b9["idx"]), b9["scr"] as Callable, [
		func(f: Dictionary) -> bool: return int(f["comp"]) >= int(f8["comp"]) - 1 and int(f["comp"]) <= c10 and int(f["cp_of_sum"]) >= maxi(1, of5),
		func(f: Dictionary) -> bool: return int(f["comp"]) > c1 and int(f["comp"]) <= c10,
	])

	return elegidos


static func _verificar_progresion_multigate(elegidos: Array[Dictionary], total_pares: int) -> Dictionary:
	if elegidos.size() < 10:
		return {"ok": false, "error": "Menos de 10 niveles"}
	var comps: Array[int] = []
	var cpss: Array[int] = []
	for item in elegidos:
		comps.append(int(item.get("comp", 0)))
		cpss.append(int(item.get("cps", 0)))
	var bloques_ok: bool = (
		comps[0] < comps[4]
		and comps[4] < comps[9]
		and comps[0] <= comps[3]
		and comps[3] <= comps[6]
		and comps[6] <= comps[9]
		and cpss[0] < cpss[3]
		and cpss[3] < cpss[6]
		and cpss[6] < cpss[9]
	)
	var max_dip := maxi(1, int(round(float(total_pares) * 0.03)))
	var tendencia_ok := true
	var pico := comps[0]
	for k in range(1, 10):
		if comps[k] < comps[k - 1] - max_dip:
			tendencia_ok = false
		pico = maxi(pico, comps[k])
		if comps[k] < pico - max_dip * 2:
			tendencia_ok = false
		if k >= 4 and comps[k] <= comps[0]:
			tendencia_ok = false
	var distintos := true
	for i in range(10):
		var ri := elegidos[i].get("red", null) as RedNeuronal
		for j in range(i + 1, 10):
			var rj := elegidos[j].get("red", null) as RedNeuronal
			if ri == null or rj == null or _distancia_l1(ri, rj) < 0.05:
				distintos = false
	return {
		"ok": bloques_ok and tendencia_ok and distintos,
		"bloques_ok": bloques_ok,
		"tendencia_ok": tendencia_ok,
		"distintos": distintos,
		"comp": comps,
		"cps": cpss,
	}


static func _generar_candidatos_debiles_distintos(
	elegidos: Array[Dictionary],
	rng: RandomNumberGenerator,
	max_cands: int
) -> Array[RedNeuronal]:
	var out: Array[RedNeuronal] = []
	# 1) Estacionarias puras de salida cero (fitness = 0.0 al expirar tiempo_max_sin_checkpoint)
	for intento in range(16):
		if out.size() >= mini(max_cands, 3):
			break
		var cand := RedNeuronal.new()
		cand.inicializar_aleatorio(rng.randi(), 0.35 + 0.12 * float(intento))
		cand.pesos_salida.fill(0.0)
		cand.sesgos_salida.fill(0.0)
		clamp_red_neuronal(cand)
		if _es_distinta_de_todos(cand, elegidos, out):
			out.append(cand)

	# 2) Aceleración negativa / reversa directa y con giro (chocan rápido en ticks < 480 con fitness <= 0.0)
	var cont_neg := 0
	for intento in range(24):
		if out.size() >= max_cands or cont_neg >= 4:
			break
		var cand := RedNeuronal.new()
		cand.inicializar_aleatorio(rng.randi(), 0.35 + 0.12 * float(intento))
		cand.pesos_salida.fill(0.0)
		cand.sesgos_salida[0] = -8.0
		cand.sesgos_salida[1] = 0.0 if (intento % 2 == 0) else (4.0 if (intento % 4 == 1) else -4.0)
		clamp_red_neuronal(cand)
		if _es_distinta_de_todos(cand, elegidos, out):
			out.append(cand)
			cont_neg += 1

	# 3) Perturbaciones diminutas alrededor de cero ([-0.08, 0.08])
	for intento in range(16):
		if out.size() >= max_cands:
			break
		var cand := RedNeuronal.new()
		cand.inicializar_aleatorio(rng.randi(), 0.05 + 0.008 * float(intento))
		for k in range(cand.pesos_oculta.size()):
			cand.pesos_oculta[k] = clampf(cand.pesos_oculta[k], -0.08, 0.08)
		for k in range(cand.sesgos_oculta.size()):
			cand.sesgos_oculta[k] = clampf(cand.sesgos_oculta[k], -0.08, 0.08)
		for k in range(cand.pesos_salida.size()):
			cand.pesos_salida[k] = clampf(cand.pesos_salida[k], -0.08, 0.08)
		for k in range(cand.sesgos_salida.size()):
			cand.sesgos_salida[k] = clampf(cand.sesgos_salida[k], -0.08, 0.08)
		clamp_red_neuronal(cand)
		if _es_distinta_de_todos(cand, elegidos, out):
			out.append(cand)
	return out


static func _es_distinta_de_todos(
	cand: RedNeuronal,
	elegidos: Array[Dictionary],
	extras: Array[RedNeuronal]
) -> bool:
	for k in range(elegidos.size()):
		if elegidos[k] != null:
			var r_k := elegidos[k].get("red", null) as RedNeuronal
			if r_k != null and not _son_distintas(cand, r_k):
				return false
	for ex in extras:
		if ex != null and not _son_distintas(cand, ex):
			return false
	return true


static func _seleccionar_circuitos_estratificados(circuitos: Array[Dictionary], max_n: int) -> Array[Dictionary]:
	var sel: Array[Dictionary] = []
	var usados := {}
	for g in range(1, 8):
		for c in circuitos:
			if int(c.get("grosor_celdas", 3)) == g and not usados.has(int(c.get("id", -1))):
				sel.append(c)
				usados[int(c.get("id", -1))] = true
				break
	for c in circuitos:
		if sel.size() >= max_n:
			break
		var cid := int(c.get("id", -1))
		if not usados.has(cid):
			sel.append(c)
			usados[cid] = true
	return sel


static func _seleccionar_perfiles_estratificados(perfiles: Array[Dictionary], max_n: int) -> Array[Dictionary]:
	var sel: Array[Dictionary] = []
	var usados := {}
	for tipo: String in ["all_min", "all_max", "high_grip_low_speed", "high_speed_low_grip"]:
		for p in perfiles:
			var pid := int(p.get("id", -1))
			if usados.has(pid):
				continue
			var vel := float(p.get("velocidad_maxima", 0.0))
			var acel := float(p.get("aceleracion", 0.0))
			var fren := float(p.get("frenado", 0.0))
			var ctrl := float(p.get("control", 0.0))
			var agarre := float(p.get("agarre", 0.0))
			var match_tipo := false
			match tipo:
				"all_min":
					match_tipo = (vel <= 0.001 and acel <= 0.001 and fren <= 0.001 and ctrl <= 0.001 and agarre <= 0.001)
				"all_max":
					match_tipo = (vel >= 0.999 and acel >= 0.999 and fren >= 0.999 and ctrl >= 0.999 and agarre >= 0.999)
				"high_grip_low_speed":
					match_tipo = (agarre >= 0.85 and vel <= 0.25)
				"high_speed_low_grip":
					match_tipo = (vel >= 0.85 and agarre <= 0.25)
			if match_tipo:
				sel.append(p)
				usados[pid] = true
				break

	var criterios := [
		func(p: Dictionary) -> float: return -(float(p["velocidad_maxima"]) + float(p["aceleracion"]) + float(p["frenado"]) + float(p["control"]) + float(p["agarre"])),
		func(p: Dictionary) -> float: return float(p["velocidad_maxima"]) + float(p["aceleracion"]) + float(p["frenado"]) + float(p["control"]) + float(p["agarre"]),
		func(p: Dictionary) -> float: return float(p["agarre"]) - float(p["velocidad_maxima"]),
		func(p: Dictionary) -> float: return float(p["velocidad_maxima"]) - float(p["agarre"]),
	]
	if sel.size() < mini(4, max_n):
		for crit in criterios:
			if sel.size() >= mini(4, max_n):
				break
			var best_p: Dictionary = {}
			var best_s := -INF
			for p in perfiles:
				var pid := int(p.get("id", -1))
				if usados.has(pid):
					continue
				var s := float(crit.call(p))
				if s > best_s:
					best_s = s
					best_p = p
			if not best_p.is_empty():
				sel.append(best_p)
				usados[int(best_p.get("id", -1))] = true
	for p in perfiles:
		if sel.size() >= max_n:
			break
		var pid := int(p.get("id", -1))
		if not usados.has(pid):
			sel.append(p)
			usados[pid] = true
	return sel


static func _guardar_recurso_nivel(recurso: CerebroEntrenado, dir_salida: String, nivel: int) -> Error:
	var dir_abs := ProjectSettings.globalize_path(dir_salida) if (dir_salida.begins_with("res://") or dir_salida.begins_with("user://")) else dir_salida
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var ruta := "%s/nivel_%02d.tres" % [dir_salida.trim_suffix("/"), clampi(nivel, 1, 10)]
	return ResourceSaver.save(recurso, ruta)


class _StepperMasivo extends Node:
	signal completado

	var coches: Array[VehiculoAgente] = []
	var slot_cp_positions: Array[PackedVector2Array] = []
	var slot_cp_radii_sq: Array[PackedFloat64Array] = []
	var slot_cp_radii: Array[PackedFloat64Array] = []
	var slot_cp_rmax_sq: Array[PackedFloat64Array] = []
	var slot_pos_salida: Array[Vector2] = []
	var modo_rapido: bool = true

	var max_ticks: int = 4200
	var tick_actual: int = 0
	var terminado: bool = false
	var latched: Array[bool] = []
	var completados: Array[bool] = []
	var ticks_vivos: Array[int] = []
	var ticks_completar: Array[int] = []
	var ticks_frenado: Array[int] = []
	var ticks_frenado_bench: Array[int] = []
	var ticks_reversa: Array[int] = []
	var prev_pos: Array[Vector2] = []
	var distancias: Array[float] = []
	var prev_giro: Array[float] = []
	var suma_oscilacion: Array[float] = []
	var prev_cp_pos: Array[Vector2] = []
	var prev_cp_rot: Array[float] = []
	var prev2_cp_pos: Array[Vector2] = []
	var prev2_cp_rot: Array[float] = []
	var has_prev_cp: Array[bool] = []
	var has_prev2_cp: Array[bool] = []
	var was_ov_next: Array[bool] = []

	func configurar_geometria(
		p_coches: Array[VehiculoAgente],
		p_cp_pos: Array[PackedVector2Array],
		p_cp_rads_sq: Array[PackedFloat64Array],
		p_pos_salida: Array[Vector2],
		p_modo_rapido: bool
	) -> void:
		coches = p_coches
		slot_cp_positions = p_cp_pos
		slot_cp_radii_sq = p_cp_rads_sq
		slot_pos_salida = p_pos_salida
		modo_rapido = p_modo_rapido
		var n := coches.size()
		slot_cp_radii.resize(n)
		slot_cp_rmax_sq.resize(n)
		for i in range(n):
			var r_sq_arr: PackedFloat64Array = slot_cp_radii_sq[i]
			var m := r_sq_arr.size()
			var r_arr := PackedFloat64Array()
			r_arr.resize(m)
			var rmax_arr := PackedFloat64Array()
			rmax_arr.resize(m)
			for ci in range(m):
				var r := sqrt(r_sq_arr[ci])
				r_arr[ci] = r
				rmax_arr[ci] = (r + 4.62) * (r + 4.62)
			slot_cp_radii[i] = r_arr
			slot_cp_rmax_sq[i] = rmax_arr
		latched.resize(n)
		completados.resize(n)
		ticks_vivos.resize(n)
		ticks_completar.resize(n)
		ticks_frenado.resize(n)
		ticks_frenado_bench.resize(n)
		ticks_reversa.resize(n)
		prev_pos.resize(n)
		distancias.resize(n)
		prev_giro.resize(n)
		suma_oscilacion.resize(n)
		prev_cp_pos.resize(n)
		prev_cp_rot.resize(n)
		prev2_cp_pos.resize(n)
		prev2_cp_rot.resize(n)
		has_prev_cp.resize(n)
		has_prev2_cp.resize(n)
		was_ov_next.resize(n)

	func iniciar_oleada(activos_iniciales: Array[bool], p_max_ticks: int) -> void:
		max_ticks = maxi(1, p_max_ticks)
		tick_actual = 0
		terminado = false
		var n := coches.size()
		var alguno := false
		for i in range(n):
			var act := activos_iniciales[i] if i < activos_iniciales.size() else false
			latched[i] = not act
			completados[i] = false
			ticks_vivos[i] = 0
			ticks_completar[i] = -1
			ticks_frenado[i] = 0
			ticks_frenado_bench[i] = 0
			ticks_reversa[i] = 0
			distancias[i] = 0.0
			prev_giro[i] = 0.0
			suma_oscilacion[i] = 0.0
			prev_pos[i] = coches[i].global_position if act else Vector2.ZERO
			prev_cp_pos[i] = Vector2.ZERO
			prev_cp_rot[i] = 0.0
			prev2_cp_pos[i] = Vector2.ZERO
			prev2_cp_rot[i] = 0.0
			has_prev_cp[i] = false
			has_prev2_cp[i] = false
			was_ov_next[i] = false
			if act:
				alguno = true
		if not alguno:
			terminado = true
			completado.emit()

	static func _dist_sq_segmento(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
		var abx := bx - ax
		var aby := by - ay
		var len_sq := abx * abx + aby * aby
		var t := clampf(((px - ax) * abx + (py - ay) * aby) / len_sq, 0.0, 1.0)
		var dx := px - (ax + abx * t)
		var dy := py - (ay + aby * t)
		return dx * dx + dy * dy

	static func _hitbox_toca_cp(
		car_pos: Vector2,
		car_rot: float,
		cp_pos: Vector2,
		r_sq: float,
		rmax_sq: float
	) -> bool:
		var dx := cp_pos.x - car_pos.x
		var dy := cp_pos.y - car_pos.y
		var d_sq := dx * dx + dy * dy
		if d_sq <= r_sq:
			return true
		if d_sq > rmax_sq:
			return false
		var c := cos(-car_rot)
		var s := sin(-car_rot)
		var lx := dx * c - dy * s
		var ly := absf(dx * s + dy * c)
		if _dist_sq_segmento(lx, ly, -4.0, 2.3, 3.67, 2.0) <= r_sq:
			return true
		if _dist_sq_segmento(lx, ly, 3.67, 2.0, 4.0, 0.0) <= r_sq:
			return true
		if _dist_sq_segmento(lx, ly, -4.0, 0.0, -4.0, 2.3) <= r_sq:
			return true
		return false

	func _physics_process(_delta: float) -> void:
		if terminado:
			return
		tick_actual += 1
		var activos := 0
		for i in range(coches.size()):
			if latched[i]:
				continue
			var car := coches[i]
			if car == null or not is_instance_valid(car):
				latched[i] = true
				continue

			ticks_vivos[i] = tick_actual
			if car.esta_chocado:
				latched[i] = true
				_desactivar_coche_local(car)
				continue

			var d := car.global_position.distance_to(prev_pos[i])
			if is_finite(d):
				distancias[i] += d
			prev_pos[i] = car.global_position
			suma_oscilacion[i] += absf(car.ultimo_giro_ia - prev_giro[i])
			prev_giro[i] = car.ultimo_giro_ia

			if car.ultima_aceleracion_ia < -0.05:
				ticks_frenado[i] += 1
			if (car.ultima_aceleracion_ia < 0.15 and car.velocidad_actual > 20.0) or car.ultima_aceleracion_ia < -0.05:
				ticks_frenado_bench[i] += 1
			if car.velocidad_actual < -1.0:
				ticks_reversa[i] += 1

			if car.vuelta_actual >= 2 and not car.esta_chocado:
				completados[i] = true
				latched[i] = true
				ticks_completar[i] = tick_actual
				_desactivar_coche_local(car)
				continue

			if modo_rapido and car.total_checkpoints > 0:
				if has_prev_cp[i]:
					var next_cp := (car.ultimo_checkpoint + 1) % car.total_checkpoints
					var cps_arr := slot_cp_positions[i]
					var rads_sq := slot_cp_radii_sq[i]
					var rmaxs_sq := slot_cp_rmax_sq[i]
					if next_cp < cps_arr.size() and next_cp < rads_sq.size():
						var now_ov := _hitbox_toca_cp(prev_cp_pos[i], prev_cp_rot[i], cps_arr[next_cp], rads_sq[next_cp], rmaxs_sq[next_cp])
						if now_ov and not was_ov_next[i]:
							var prev_cp_idx := car.ultimo_checkpoint
							car.registrar_checkpoint(next_cp)
							if car.ultimo_checkpoint != prev_cp_idx:
								var new_next := (car.ultimo_checkpoint + 1) % car.total_checkpoints
								if new_next < cps_arr.size():
									if new_next > next_cp and has_prev2_cp[i]:
										was_ov_next[i] = _hitbox_toca_cp(prev2_cp_pos[i], prev2_cp_rot[i], cps_arr[new_next], rads_sq[new_next], rmaxs_sq[new_next])
									else:
										was_ov_next[i] = _hitbox_toca_cp(prev_cp_pos[i], prev_cp_rot[i], cps_arr[new_next], rads_sq[new_next], rmaxs_sq[new_next])
							else:
								was_ov_next[i] = now_ov
						else:
							was_ov_next[i] = now_ov
				prev2_cp_pos[i] = prev_cp_pos[i]
				prev2_cp_rot[i] = prev_cp_rot[i]
				has_prev2_cp[i] = has_prev_cp[i]
				prev_cp_pos[i] = car.global_position
				prev_cp_rot[i] = car.rotation
				has_prev_cp[i] = true

			activos += 1

		if activos == 0 or tick_actual >= max_ticks:
			terminado = true
			set_physics_process(false)
			completado.emit()

	func _desactivar_coche_local(car: VehiculoAgente) -> void:
		if car == null:
			return
		car.set_physics_process(false)
		car.collision_layer = 0
		car.collision_mask = 0
		if car.nodo_sensores != null:
			for hijo in car.nodo_sensores.get_children():
				if hijo is RayCast2D:
					(hijo as RayCast2D).enabled = false
