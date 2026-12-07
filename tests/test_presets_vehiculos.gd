extends SceneTree

## Pruebas automatizadas Milestone M2:
## Recurso PresetVehiculo, 50 presets diversos (.tres), unicidad, invariantes de
## arquetipos oficiales, cuantización 0.01 e integración con VehiculoAgente.

const RUTA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const CLAVES_ATRIBUTOS: Array[String] = [
	"velocidad_maxima",
	"aceleracion",
	"frenado",
	"control",
	"agarre",
]

var _total_checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _assert_true(cond: bool, msg: String) -> void:
	_total_checks += 1
	if cond:
		print("[PASS] %s" % msg)
	else:
		_failures += 1
		printerr("[FAIL] %s" % msg)


func _run_all() -> void:
	await physics_frame

	_test_a_esquema_validacion_y_roundtrip_temp()
	_test_b_cargar_todos_50_presets_validos()
	_test_c_unicidad_y_preservacion_arquetipos_oficiales()
	_test_d_matriz_diversidad_y_bandas()
	await _test_e_diccionario_sanitizacion_y_vehiculo_agente()

	print("=== Resumen Presets Vehiculos (M2): %d verificaciones, %d fallos ===" % [_total_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _cuant_tuple_key(valores: Array[float]) -> String:
	var partes: PackedStringArray = PackedStringArray()
	for v in valores:
		partes.append(str(roundi(v * 100.0)))
	return "_".join(partes)


func _extraer_atributos(p: PresetVehiculo) -> Array[float]:
	return [p.velocidad_maxima, p.aceleracion, p.frenado, p.control, p.agarre]


func _crear_preset_valido(p_id: int = 10, p_clave: String = "test_valido", p_nombre: String = "Test Válido") -> PresetVehiculo:
	var p := PresetVehiculo.new()
	p.id = p_id
	p.clave = p_clave
	p.nombre = p_nombre
	p.categoria = "Pruebas"
	p.descripcion = "Preset temporal de prueba."
	p.velocidad_maxima = 0.25
	p.aceleracion = 0.50
	p.frenado = 0.75
	p.control = 0.00
	p.agarre = 1.00
	return p


func _test_a_esquema_validacion_y_roundtrip_temp() -> void:
	print("--- Test (a): PresetVehiculo esquema, PROPERTY_USAGE_STORAGE, es_valido() y round-trip temp ---")
	var p_def := PresetVehiculo.new()
	_assert_true(
		p_def.id == 1
		and p_def.clave == ""
		and p_def.nombre == ""
		and p_def.categoria == ""
		and p_def.descripcion == ""
		and is_equal_approx(p_def.velocidad_maxima, 0.50)
		and is_equal_approx(p_def.aceleracion, 0.50)
		and is_equal_approx(p_def.frenado, 0.50)
		and is_equal_approx(p_def.control, 0.50)
		and is_equal_approx(p_def.agarre, 0.50),
		"PresetVehiculo.new() inicializa valores por defecto esperados"
	)
	_assert_true(not p_def.es_valido(), "PresetVehiculo.new() vacio es invalido (clave/nombre vacios)")

	var props_esperadas := [
		"id", "clave", "nombre", "categoria", "descripcion",
		"velocidad_maxima", "aceleracion", "frenado", "control", "agarre",
	]
	var props_storage: Dictionary = {}
	for prop in p_def.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) != 0:
			props_storage[prop["name"]] = true
	var todas_storage := true
	for nombre_prop in props_esperadas:
		if not props_storage.has(nombre_prop):
			todas_storage = false
			break
	_assert_true(todas_storage, "Todas las propiedades @export de PresetVehiculo tienen PROPERTY_USAGE_STORAGE")

	_assert_true(
		PresetVehiculo.ruta_para_id(1) == "res://Assets/Presets_vehiculos/vehiculo_01.tres"
		and PresetVehiculo.ruta_para_id(50) == "res://Assets/Presets_vehiculos/vehiculo_50.tres"
		and not ResourceLoader.exists(PresetVehiculo.ruta_para_id(0))
		and not ResourceLoader.exists(PresetVehiculo.ruta_para_id(51)),
		"ruta_para_id(1..50) formatea correctamente y 0/51 no existen"
	)

	var p_ok := _crear_preset_valido()
	_assert_true(p_ok.es_valido(), "PresetVehiculo valido pasa es_valido()")

	# Casos negativos de es_valido()
	var p_id_0 := _crear_preset_valido(0)
	var p_id_neg := _crear_preset_valido(-3)
	var p_id_51 := _crear_preset_valido(51)
	var p_clave_vacia := _crear_preset_valido(1, "", "Nombre")
	var p_clave_esp := _crear_preset_valido(1, "   \t ", "Nombre")
	var p_nombre_vacio := _crear_preset_valido(1, "clave", "")
	var p_nombre_esp := _crear_preset_valido(1, "clave", "  \n ")
	_assert_true(
		not p_id_0.es_valido()
		and not p_id_neg.es_valido()
		and not p_id_51.es_valido()
		and not p_clave_vacia.es_valido()
		and not p_clave_esp.es_valido()
		and not p_nombre_vacio.es_valido()
		and not p_nombre_esp.es_valido(),
		"es_valido() rechaza id<=0, id>=51 y clave/nombre vacios o espacios"
	)

	var p_nan := _crear_preset_valido()
	p_nan.velocidad_maxima = NAN
	var p_inf := _crear_preset_valido()
	p_inf.aceleracion = INF
	var p_ninf := _crear_preset_valido()
	p_ninf.frenado = -INF
	var p_bajo := _crear_preset_valido()
	p_bajo.control = -0.01
	var p_alto := _crear_preset_valido()
	p_alto.agarre = 1.01
	var p_bajo_eps := _crear_preset_valido()
	p_bajo_eps.velocidad_maxima = -0.0001
	var p_alto_eps := _crear_preset_valido()
	p_alto_eps.agarre = 1.0001
	var p_no_cuant_1 := _crear_preset_valido()
	p_no_cuant_1.velocidad_maxima = 0.505
	var p_no_cuant_2 := _crear_preset_valido()
	p_no_cuant_2.frenado = 0.123
	var p_no_cuant_3 := _crear_preset_valido()
	p_no_cuant_3.control = 0.5001
	_assert_true(
		not p_nan.es_valido()
		and not p_inf.es_valido()
		and not p_ninf.es_valido()
		and not p_bajo.es_valido()
		and not p_alto.es_valido()
		and not p_bajo_eps.es_valido()
		and not p_alto_eps.es_valido()
		and not p_no_cuant_1.es_valido()
		and not p_no_cuant_2.es_valido()
		and not p_no_cuant_3.es_valido(),
		"es_valido() rechaza NAN, INF, -INF, fuera de [0,1] y floats no cuantizados a 0.01"
	)

	# Round-trip .tres en OS.get_temp_dir() con limpieza inmediata
	var temp_dir := OS.get_temp_dir().path_join("edrive_test_m2_%d" % Time.get_ticks_usec())
	var err_mkdir := DirAccess.make_dir_recursive_absolute(temp_dir)
	var ruta_temp := temp_dir.path_join("preset_vehiculo_roundtrip.tres")

	var orig := _crear_preset_valido(42, "rt_test", "Prueba Roundtrip")
	orig.categoria = "Temp"
	orig.descripcion = "Línea 1\nLínea 2"
	orig.velocidad_maxima = 0.29
	orig.aceleracion = 0.83
	orig.frenado = 0.00
	orig.control = 0.14
	orig.agarre = 1.00

	var err_save := ResourceSaver.save(orig, ruta_temp)
	var recargado := ResourceLoader.load(ruta_temp, "", ResourceLoader.CACHE_MODE_IGNORE) as PresetVehiculo
	var rt_ok := (
		err_mkdir == OK
		and err_save == OK
		and recargado != null
		and recargado.es_valido()
		and recargado.id == 42
		and recargado.clave == orig.clave
		and recargado.nombre == orig.nombre
		and recargado.categoria == orig.categoria
		and recargado.descripcion == orig.descripcion
		and is_equal_approx(recargado.velocidad_maxima, 0.29)
		and is_equal_approx(recargado.aceleracion, 0.83)
		and is_equal_approx(recargado.frenado, 0.00)
		and is_equal_approx(recargado.control, 0.14)
		and is_equal_approx(recargado.agarre, 1.00)
	)
	_assert_true(rt_ok, "Round-trip .tres en OS.get_temp_dir() preserva esquema, strings y cuantizacion 0.01")

	if FileAccess.file_exists(ruta_temp):
		DirAccess.remove_absolute(ruta_temp)
	if DirAccess.dir_exists_absolute(temp_dir):
		DirAccess.remove_absolute(temp_dir)
	_assert_true(
		not FileAccess.file_exists(ruta_temp) and not DirAccess.dir_exists_absolute(temp_dir),
		"Archivo .tres y directorio temporal eliminados tras round-trip"
	)


func _test_b_cargar_todos_50_presets_validos() -> void:
	print("--- Test (b): PresetVehiculo.cargar_todos() carga 50 presets validos en orden 1..50 ---")
	var lista := PresetVehiculo.cargar_todos()
	_assert_true(lista.size() == 50, "cargar_todos() retorna exactamente 50 presets")

	var orden_ok := lista.size() == 50
	var todos_validos := lista.size() == 50
	var claves: Dictionary = {}
	var nombres: Dictionary = {}
	var metadata_ok := lista.size() == 50

	for i in range(lista.size()):
		var p := lista[i]
		if p == null:
			orden_ok = false
			todos_validos = false
			metadata_ok = false
			continue
		if p.id != i + 1:
			orden_ok = false
		if not p.es_valido():
			todos_validos = false
		if p.clave.strip_edges().is_empty() or p.nombre.strip_edges().is_empty():
			metadata_ok = false
		if p.categoria.strip_edges().is_empty() or p.descripcion.strip_edges().is_empty():
			metadata_ok = false
		claves[p.clave] = true
		nombres[p.nombre] = true

	_assert_true(orden_ok, "Los 50 presets tienen id == 1..50 en orden estricto")
	_assert_true(todos_validos, "Todos los 50 presets pasan es_valido()")
	_assert_true(
		metadata_ok and claves.size() == 50 and nombres.size() == 50,
		"Las 50 claves y nombres son unicos y categoria/descripcion no estan vacias"
	)

	var vacia := PresetVehiculo.cargar_todos("res://Assets/Presets_vehiculos_inexistente/")
	_assert_true(vacia.is_empty(), "cargar_todos() en carpeta inexistente retorna arreglo vacio")


func _test_c_unicidad_y_preservacion_arquetipos_oficiales() -> void:
	print("--- Test (c): Unicidad 50 tuplas y preservacion de ARQUETIPOS_VEHICULO y slots por defecto ---")
	var ds: Node = root.get_node_or_null("DatosSimulacion")
	_assert_true(ds != null, "Autoload DatosSimulacion disponible")
	if ds == null:
		return

	# Verificar que los 4 arquetipos oficiales permanecen intactos
	var orden_oficial: Array = ds.ORDEN_ARQUETIPOS
	var arqs: Dictionary = ds.ARQUETIPOS_VEHICULO
	var arquetipos_esperados: Dictionary = {
		"Equilibrado": [0.50, 0.50, 0.50, 0.50, 0.50],
		"Velocista": [0.95, 0.85, 0.55, 0.40, 0.40],
		"Drift": [0.75, 0.85, 0.55, 0.85, 0.25],
		"Técnico": [0.60, 0.70, 0.90, 0.90, 0.90],
	}
	var oficiales_intactos := orden_oficial == ["Equilibrado", "Velocista", "Drift", "Técnico"] and arqs.size() == 4
	var excluidos: Dictionary = {}
	for nombre_arq: String in arquetipos_esperados.keys():
		if not arqs.has(nombre_arq):
			oficiales_intactos = false
			continue
		var d: Dictionary = arqs[nombre_arq]
		var esp: Array = arquetipos_esperados[nombre_arq]
		var vals: Array[float] = []
		for idx in range(CLAVES_ATRIBUTOS.size()):
			var v := float(d.get(CLAVES_ATRIBUTOS[idx], -1.0))
			vals.append(v)
			if not is_equal_approx(v, float(esp[idx])):
				oficiales_intactos = false
		excluidos[_cuant_tuple_key(vals)] = nombre_arq
	_assert_true(oficiales_intactos, "Los 4 DatosSimulacion.ARQUETIPOS_VEHICULO oficiales estan intactos")

	# Excluir tambien los 3 slots por defecto de carrera
	var slots_def: Array[Dictionary] = ds._crear_config_vehiculos_defecto()
	_assert_true(slots_def.size() == 3, "DatosSimulacion._crear_config_vehiculos_defecto() retorna 3 slots")
	for slot_cfg: Dictionary in slots_def:
		var vals_slot: Array[float] = []
		for clave_attr in CLAVES_ATRIBUTOS:
			vals_slot.append(float(slot_cfg.get(clave_attr, -1.0)))
		excluidos[_cuant_tuple_key(vals_slot)] = str(slot_cfg.get("nombre", "Slot"))

	var lista := PresetVehiculo.cargar_todos()
	var tuplas: Dictionary = {}
	var colisiones_oficiales := 0
	for p in lista:
		var k := _cuant_tuple_key(_extraer_atributos(p))
		tuplas[k] = true
		if excluidos.has(k):
			colisiones_oficiales += 1

	_assert_true(tuplas.size() == 50, "Las 50 tuplas de 5 atributos son distintas dos a dos")
	_assert_true(
		colisiones_oficiales == 0,
		"Cero colisiones con los 4 arquetipos oficiales y los 3 slots por defecto"
	)


func _test_d_matriz_diversidad_y_bandas() -> void:
	print("--- Test (d): Cobertura de extremos, alto agarre/lento, alta velocidad/deriva y quintiles ---")
	var lista := PresetVehiculo.cargar_todos()
	var tiene_all_min := false
	var tiene_all_max := false
	var tiene_cohete_cero_freno := false
	var tiene_tortuga_max_resto := false
	var cant_alto_agarre_lento := 0
	var cant_alta_vel_bajo_agarre := 0

	# [attr_idx][band_idx] -> count
	var bandas: Array = []
	var min_por_eje: Array[int] = [999, 999, 999, 999, 999]
	var max_por_eje: Array[int] = [-1, -1, -1, -1, -1]
	for _a in range(5):
		bandas.append([0, 0, 0, 0, 0])

	for p in lista:
		var q: Array[int] = []
		for v in _extraer_atributos(p):
			q.append(roundi(v * 100.0))

		if q == [0, 0, 0, 0, 0]:
			tiene_all_min = true
		if q == [100, 100, 100, 100, 100]:
			tiene_all_max = true
		if q == [100, 100, 0, 0, 0]:
			tiene_cohete_cero_freno = true
		if q == [0, 100, 100, 100, 100]:
			tiene_tortuga_max_resto = true

		if p.velocidad_maxima <= 0.35 + 1e-6 and p.agarre >= 0.80 - 1e-6:
			cant_alto_agarre_lento += 1
		if p.velocidad_maxima >= 0.75 - 1e-6 and p.agarre <= 0.35 + 1e-6:
			cant_alta_vel_bajo_agarre += 1

		for a_idx in range(5):
			var qv := q[a_idx]
			if qv < min_por_eje[a_idx]:
				min_por_eje[a_idx] = qv
			if qv > max_por_eje[a_idx]:
				max_por_eje[a_idx] = qv
			var banda := mini(4, qv / 20)
			bandas[a_idx][banda] += 1

	_assert_true(tiene_all_min, "Existe preset todo al minimo (0.00, 0.00, 0.00, 0.00, 0.00)")
	_assert_true(tiene_all_max, "Existe preset todo al maximo (1.00, 1.00, 1.00, 1.00, 1.00)")
	_assert_true(tiene_cohete_cero_freno, "Existe preset velocidad/acel max con freno/control/agarre en 0 (1,1,0,0,0)")
	_assert_true(tiene_tortuga_max_resto, "Existe preset velocidad minima con resto al maximo (0,1,1,1,1)")
	_assert_true(
		cant_alto_agarre_lento >= 6,
		"Al menos 6 presets alto agarre / baja velocidad (vel<=0.35, agarre>=0.80): encontrados=%d" % cant_alto_agarre_lento
	)
	_assert_true(
		cant_alta_vel_bajo_agarre >= 6,
		"Al menos 6 presets alta velocidad / bajo agarre (vel>=0.75, agarre<=0.35): encontrados=%d" % cant_alta_vel_bajo_agarre
	)

	var extremos_ejes_ok := true
	var quintiles_ok := true
	for a_idx in range(5):
		if min_por_eje[a_idx] != 0 or max_por_eje[a_idx] != 100:
			extremos_ejes_ok = false
		for b_idx in range(5):
			if int(bandas[a_idx][b_idx]) <= 0:
				quintiles_ok = false
	_assert_true(extremos_ejes_ok, "Todos los 5 ejes alcanzan exactamente 0.00 y 1.00")
	_assert_true(quintiles_ok, "Todos los 5 ejes cubren los 5 quintiles ([0..19]..[80..100])")


func _test_e_diccionario_sanitizacion_y_vehiculo_agente() -> void:
	print("--- Test (e): a_diccionario(), sanitizar_normalizado() y VehiculoAgente.configurar() ---")
	var ds: Node = root.get_node_or_null("DatosSimulacion")
	var escena := load(RUTA_VEHICULO) as PackedScene
	_assert_true(ds != null and escena != null, "DatosSimulacion y vehiculo_agente.tscn cargados")
	if ds == null or escena == null:
		return

	var agente := escena.instantiate() as VehiculoAgente
	root.add_child(agente)
	await physics_frame

	var lista := PresetVehiculo.cargar_todos()
	var dict_ok := lista.size() == 50
	var sanitizar_ok := lista.size() == 50
	var configurar_ok := lista.size() == 50

	for p in lista:
		var cfg := p.a_diccionario()
		if (
			int(cfg.get("id", -1)) != p.id
			or str(cfg.get("clave", "")) != p.clave
			or str(cfg.get("nombre", "")) != p.nombre
			or str(cfg.get("categoria", "")) != p.categoria
			or str(cfg.get("arquetipo", "")) != ds.ARQUETIPO_PERSONALIZADO
		):
			dict_ok = false

		for clave_attr in CLAVES_ATRIBUTOS:
			var orig_v := float(cfg.get(clave_attr, -1.0))
			var san_v: float = ds.sanitizar_normalizado(orig_v)
			if not is_equal_approx(san_v, orig_v) or roundi(san_v * 100.0) != roundi(orig_v * 100.0):
				sanitizar_ok = false

		agente.configurar(cfg)
		if (
			agente.nombre_vehiculo != p.nombre
			or not is_equal_approx(agente.attr_velocidad_maxima, p.velocidad_maxima)
			or not is_equal_approx(agente.attr_aceleracion, p.aceleracion)
			or not is_equal_approx(agente.attr_frenado, p.frenado)
			or not is_equal_approx(agente.attr_control, p.control)
			or not is_equal_approx(agente.attr_agarre, p.agarre)
			or not is_equal_approx(agente.vel_max, lerpf(65.0, 180.0, p.velocidad_maxima))
			or not is_equal_approx(agente.tasa_aceleracion, lerpf(60.0, 240.0, p.aceleracion))
			or not is_equal_approx(agente.tasa_frenado, lerpf(75.0, 310.0, p.frenado))
			or not is_equal_approx(agente.vel_rotacion, lerpf(2.0, 5.2, p.control))
			or not is_equal_approx(agente.factor_agarre, lerpf(2.0, 12.0, p.agarre))
		):
			configurar_ok = false

	agente.queue_free()
	await process_frame

	_assert_true(dict_ok, "a_diccionario() retorna metadatos y arquetipo == ARQUETIPO_PERSONALIZADO en los 50 presets")
	_assert_true(sanitizar_ok, "DatosSimulacion.sanitizar_normalizado() preserva valores exactos en los 50 presets")
	_assert_true(configurar_ok, "VehiculoAgente.configurar() aplica atributos y fisicas derivadas exactas en los 50 presets")
