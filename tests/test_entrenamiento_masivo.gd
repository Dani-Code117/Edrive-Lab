extends SceneTree

## Pruebas automatizadas M3a: EntrenadorMasivo.gd
## Verifica carga segura sin efectos secundarios (T2-F8-04), semillas multiescala y clamp [-10, 10],
## API evaluar_matriz_completa y entrenar_masivo (T3-08), paridad mundo rapido vs canonico,
## aislamiento espacial de grilla, entrenamiento acotado en carpeta temporal y CLI/workers.

const RUTA_ENTRENADOR_MASIVO := "res://Assets/Scripts/Ia/EntrenadorMasivo.gd"
const EM := preload("res://Assets/Scripts/Ia/EntrenadorMasivo.gd")
const H := preload("res://tests/e2e/e2e_helpers.gd")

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


func _hashes_presets_ia() -> Array[String]:
	var hashes: Array[String] = []
	for niv in range(1, 11):
		var ruta := CerebroEntrenado.ruta_para_nivel(niv)
		hashes.append(FileAccess.get_sha256(ruta) if FileAccess.file_exists(ruta) else "")
	return hashes


func _limpiar_dir_recursivo(ruta_abs: String) -> void:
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


func _run_all() -> void:
	await physics_frame

	await _test_a_carga_segura_y_contrato()
	_test_b_semillas_multiescala_y_clamp()
	await _test_c_evaluar_matriz_completa_subconjunto()
	await _test_d_paridad_rapido_vs_canonico()
	await _test_e_entrenar_masivo_smoke_temp_dir()
	await _test_f_cli_flags_y_worker_subprocess()
	await _test_g_hof_determinismo_batching_y_limpiezas()
	await _test_h_hof_fallback_precision_y_workers_sucios()

	print("=== Resumen Entrenamiento Masivo (M3a): %d verificaciones, %d fallos ===" % [_total_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_a_carga_segura_y_contrato() -> void:
	print("--- Test A: Carga segura, _init sin efectos secundarios y contrato publico ---")
	var hashes_antes := _hashes_presets_ia()
	var tps_antes := Engine.physics_ticks_per_second
	var scale_antes := Engine.time_scale
	var steps_antes := Engine.max_physics_steps_per_frame
	var ds := root.get_node_or_null("DatosSimulacion")
	var ds_celdas_antes: Dictionary = ds.celdas_asfalto.duplicate() if ds != null else {}
	var ds_meta_antes: Vector2i = ds.celda_meta if ds != null else Vector2i(-1, -1)

	var scr := ResourceLoader.load(RUTA_ENTRENADOR_MASIVO, "", ResourceLoader.CACHE_MODE_IGNORE) as Script
	_assert_true(scr != null, "EntrenadorMasivo.gd carga sin errores de compilacion")
	if scr == null:
		return

	var inst: Variant = scr.new()
	_assert_true(inst is SceneTree, "EntrenadorMasivo hereda de SceneTree")
	var obj := inst as Object
	var tiene_metodos := (
		obj.has_method("evaluar_matriz_completa")
		and obj.has_method("entrenar_masivo")
		and obj.has_method("_ejecutar_cli")
		and scr.has_method("evaluar_matriz_en_arbol")
		and scr.has_method("entrenar_masivo_en_arbol")
		and scr.has_method("parsear_argumentos_cli")
		and scr.has_method("clamp_red_neuronal")
		and scr.has_method("crear_semilla_multiescala")
	)
	_assert_true(tiene_metodos, "EntrenadorMasivo expone todos los metodos de instancia y estaticos requeridos")

	if inst is Object and not (inst is RefCounted):
		(inst as Object).free()

	var hashes_despues := _hashes_presets_ia()
	_assert_true(hashes_despues == hashes_antes, "Cargar e instanciar EntrenadorMasivo NO modifica nivel_01..10.tres")
	_assert_true(
		Engine.physics_ticks_per_second == tps_antes
		and is_equal_approx(Engine.time_scale, scale_antes)
		and Engine.max_physics_steps_per_frame == steps_antes,
		"Reloj de Engine permanece intacto tras carga e instanciacion"
	)
	if ds != null:
		_assert_true(
			ds.celdas_asfalto == ds_celdas_antes and ds.celda_meta == ds_meta_antes,
			"DatosSimulacion permanece intacto tras carga e instanciacion"
		)


func _test_b_semillas_multiescala_y_clamp() -> void:
	print("--- Test B: Semillas multiescala (18->8->2), simetria y clamp [-10, 10] ---")
	var todas_validas := true
	var simetricas := true
	for v in range(8):
		var red: RedNeuronal = EM.crear_semilla_multiescala(v)
		if red == null:
			todas_validas = false
			continue
		var chk := H.verificar_genes_en_rango(red, -10.0, 10.0)
		if not bool(chk["ok"]):
			todas_validas = false
		var rec: CerebroEntrenado = red.exportar_a_recurso(10, "Semilla %d" % v, "Desc", 0.0)
		if rec == null or not rec.es_valido():
			todas_validas = false

		# Simetria h0/h1 y h2/h3
		if not is_equal_approx(red.sesgos_oculta[0], red.sesgos_oculta[1]):
			simetricas = false
		if not is_equal_approx(red.pesos_oculta[0 * 18 + 3], red.pesos_oculta[1 * 18 + 7]):
			simetricas = false
		if not is_equal_approx(red.pesos_salida[1 * 8 + 0], -red.pesos_salida[1 * 8 + 1]):
			simetricas = false
		if not is_equal_approx(red.pesos_oculta[2 * 18 + 15], -red.pesos_oculta[3 * 18 + 15]):
			simetricas = false

	_assert_true(todas_validas, "crear_semilla_multiescala(0..7) genera 170 genes finitos en [-10, 10] y recursos validos")
	_assert_true(simetricas, "Semillas multiescala mantienen simetria izquierda/derecha exacta en h0/h1 y h2/h3")

	var red_sucia := RedNeuronal.new()
	red_sucia.pesos_oculta[0] = 15.0
	red_sucia.pesos_oculta[1] = -25.0
	red_sucia.pesos_oculta[2] = NAN
	red_sucia.sesgos_oculta[0] = INF
	red_sucia.pesos_salida[0] = -INF
	red_sucia.sesgos_salida[1] = 12.5
	EM.clamp_red_neuronal(red_sucia)

	var chk_clamp := H.verificar_genes_en_rango(red_sucia, -10.0, 10.0)
	_assert_true(
		bool(chk_clamp["ok"])
		and is_equal_approx(red_sucia.pesos_oculta[0], 10.0)
		and is_equal_approx(red_sucia.pesos_oculta[1], -10.0)
		and is_equal_approx(red_sucia.pesos_oculta[2], 0.0)
		and is_equal_approx(red_sucia.sesgos_oculta[0], 0.0)
		and is_equal_approx(red_sucia.pesos_salida[0], 0.0)
		and is_equal_approx(red_sucia.sesgos_salida[1], 10.0),
		"clamp_red_neuronal recorta a [-10.0, 10.0] y sanea NaN/INF a 0.0"
	)


func _test_c_evaluar_matriz_completa_subconjunto() -> void:
	print("--- Test C: evaluar_matriz_completa sobre subconjunto y manejo de red nula ---")
	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var steps_orig := Engine.max_physics_steps_per_frame
	var ds := root.get_node_or_null("DatosSimulacion")
	var ds_celdas_antes: Dictionary = ds.celdas_asfalto.duplicate() if ds != null else {}

	var red_seed: RedNeuronal = EM.crear_semilla_multiescala(0)
	var res: Dictionary = await EM.evaluar_matriz_en_arbol(self, red_seed, {
		"map_ids": [1, 15, 40],
		"vehicle_ids": [1, 2, 3],
		"incluir_oficiales": true,
		"max_ticks": 4200,
		"modo_rapido": true,
	})

	_assert_true(bool(res.get("ok", false)), "evaluar_matriz_en_arbol retorna ok=true en subconjunto 3x3 + oficiales")
	_assert_true(
		int(res.get("preset_total", -1)) == 9
		and int(res.get("oficial_total", -1)) == 12
		and int(res.get("total_combos", -1)) == 21
		and res.get("fallos") is Array,
		"Esquema de diccionario de evaluar_matriz_en_arbol coincide (9 presets + 12 oficiales = 21)"
	)
	var tasa := float(res.get("tasa", -1.0))
	_assert_true(tasa >= 0.0 and tasa <= 1.0, "Tasa devuelta por evaluar_matriz_en_arbol esta en [0.0, 1.0]")

	# Verificar metodo de instancia con arbol inyectado
	var inst: Object = EM.new()
	var res_inst: Dictionary = await inst.evaluar_matriz_completa({
		"arbol": self,
		"map_ids": [1],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 120,
		"modo_rapido": true,
	}, red_seed)
	inst.free()
	_assert_true(
		bool(res_inst.get("ok", false)) and int(res_inst.get("total_combos", -1)) == 1,
		"Metodo de instancia evaluar_matriz_completa funciona correctamente"
	)

	# Manejo seguro de red == null
	var res_nula: Dictionary = await EM.evaluar_matriz_en_arbol(self, null, {
		"map_ids": [1],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 60,
	})
	_assert_true(
		not bool(res_nula.get("ok", true)) and int(res_nula.get("total_pass", -1)) == 0,
		"evaluar_matriz_en_arbol maneja red == null de forma segura sin crashear"
	)

	_assert_true(
		Engine.physics_ticks_per_second == tps_orig
		and is_equal_approx(Engine.time_scale, scale_orig)
		and Engine.max_physics_steps_per_frame == steps_orig,
		"Engine clock restaurado tras evaluar_matriz_en_arbol"
	)
	if ds != null:
		_assert_true(ds.celdas_asfalto == ds_celdas_antes, "DatosSimulacion sin mutacion tras evaluar_matriz_en_arbol")


func _test_d_paridad_rapido_vs_canonico() -> void:
	print("--- Test D: Paridad mundo rapido O(1) vs canonico CheckpointArea y aislamiento espacial ---")
	var mapas := MapaPreset.cargar_todos()
	var id_1x1 := 1
	var id_3x3 := 15
	var id_7x7 := 40
	for mp in mapas:
		if mp.grosor_celdas == 1:
			id_1x1 = mp.id
			break
	for mp in mapas:
		if mp.grosor_celdas == 3:
			id_3x3 = mp.id
			break
	for mp in mapas:
		if mp.grosor_celdas == 7:
			id_7x7 = mp.id
			break

	var red: RedNeuronal = EM.crear_semilla_multiescala(0)
	var opts_rap := {
		"map_ids": [id_1x1, id_3x3, id_7x7],
		"vehicle_ids": [1, 3],
		"incluir_oficiales": true,
		"oficial_ids": [ArquetiposPista.OVALO_CLASICO],
		"max_ticks": 4200,
		"modo_rapido": true,
	}
	var opts_can := opts_rap.duplicate(true)
	opts_can["modo_rapido"] = false

	var res_rap: Dictionary = await EM.evaluar_matriz_en_arbol(self, red, opts_rap)
	var res_can: Dictionary = await EM.evaluar_matriz_en_arbol(self, red, opts_can)

	var pass_rap := int(res_rap.get("total_pass", -1))
	var pass_can := int(res_can.get("total_pass", -2))
	_assert_true(
		bool(res_rap.get("ok", false))
		and bool(res_can.get("ok", false))
		and pass_rap == pass_can,
		"Paridad exacta de completado entre modo rapido O(1) y canonico CheckpointArea (%d/%d vs %d/%d)" % [
			pass_rap, int(res_rap.get("total_combos", 0)),
			pass_can, int(res_can.get("total_combos", 0)),
		]
	)

	# Comparacion directa contra H.evaluar_lote_en_mapa en 1x1, 3x3, 7x7 y OVALO_CLASICO
	var pv1 := ResourceLoader.load(PresetVehiculo.ruta_para_id(1)) as PresetVehiculo
	var pv3 := ResourceLoader.load(PresetVehiculo.ruta_para_id(3)) as PresetVehiculo
	var entradas_p := [
		{"red": red, "perfil": H.perfil_desde_preset_vehiculo(pv1)},
		{"red": red, "perfil": H.perfil_desde_preset_vehiculo(pv3)},
	]
	var h_pass := 0
	for mid in [id_1x1, id_3x3, id_7x7]:
		var mp := ResourceLoader.load(MapaPreset.ruta_para_id(mid)) as MapaPreset
		var r_h := await H.evaluar_lote_en_mapa(self, mp.a_diccionario_circuito(), entradas_p, 4200, true)
		for item in r_h:
			if bool(item["completado"]):
				h_pass += 1
	var entradas_of: Array = []
	for arq_name: String in DatosSimulacion.ORDEN_ARQUETIPOS:
		entradas_of.append({"red": red, "perfil": H.perfil_desde_arquetipo_oficial(arq_name)})
	var r_hof := await H.evaluar_lote_en_mapa(self, H.circuito_desde_arquetipo(ArquetiposPista.OVALO_CLASICO), entradas_of, 4200, true)
	for item in r_hof:
		if bool(item["completado"]):
			h_pass += 1

	_assert_true(
		pass_can == h_pass and pass_rap == h_pass,
		"Paridad entre EntrenadorMasivo (rapido/canonico) y H.evaluar_lote_en_mapa (%d vs %d)" % [pass_rap, h_pass]
	)

	# Aislamiento espacial: empaquetado juntos vs mapas aislados uno por uno
	var sum_aislado := 0
	for mid in [id_1x1, id_3x3, id_7x7]:
		var r_iso: Dictionary = await EM.evaluar_matriz_en_arbol(self, red, {
			"map_ids": [mid],
			"vehicle_ids": [1, 3],
			"incluir_oficiales": false,
			"max_ticks": 4200,
			"modo_rapido": true,
		})
		sum_aislado += int(r_iso.get("preset_pass", 0))
	_assert_true(
		int(res_rap.get("preset_pass", -1)) == sum_aislado,
		"Empaquetado espacial con stride 1100x800 produce resultado identico a evaluacion aislada (%d == %d)" % [
			int(res_rap.get("preset_pass", -1)), sum_aislado
		]
	)

	# Paridad extendida con cerebros limite (nivel_05/08/10 + multiescala 4/7) en mapas [1, 9, 15, 40, 46] x [1, 3, 25] + oficial
	var cerebros_ext: Array[Dictionary] = [
		{"nombre": "ms_4", "red": EM.crear_semilla_multiescala(4)},
		{"nombre": "ms_7", "red": EM.crear_semilla_multiescala(7)},
	]
	for niv in [5, 8, 10]:
		var rec_n := ResourceLoader.load(CerebroEntrenado.ruta_para_nivel(niv), "", ResourceLoader.CACHE_MODE_IGNORE) as CerebroEntrenado
		if rec_n != null and rec_n.es_valido():
			cerebros_ext.append({"nombre": "nivel_%02d" % niv, "red": RedNeuronal.new(rec_n)})

	var fp_ext := 0
	var fn_ext := 0
	var total_ext := 0
	for item_c in cerebros_ext:
		var o_ext := {
			"map_ids": [1, 9, 15, 40, 46],
			"vehicle_ids": [1, 3, 25],
			"incluir_oficiales": true,
			"oficial_ids": [ArquetiposPista.OVALO_CLASICO],
			"max_ticks": 4200,
			"modo_rapido": true,
			"workers": 4,
		}
		var o_ext_c := o_ext.duplicate(true)
		o_ext_c["modo_rapido"] = false
		var r_ext_f: Dictionary = await EM.evaluar_matriz_en_arbol(self, item_c["red"] as RedNeuronal, o_ext)
		var r_ext_c: Dictionary = await EM.evaluar_matriz_en_arbol(self, item_c["red"] as RedNeuronal, o_ext_c)
		total_ext += int(r_ext_c.get("total_combos", 0))
		var set_f := {}
		for fl in (r_ext_f.get("fallos", []) as Array):
			var d: Dictionary = fl as Dictionary
			var kf := ("of_%d_%s" % [int(d.get("oficial_idx", 0)), str(d.get("veh_nombre", ""))]) if bool(d.get("es_oficial", false)) else ("p_%d_%d" % [int(d.get("map_id", 0)), int(d.get("veh_id", 0))])
			set_f[kf] = true
		var set_c := {}
		for fl in (r_ext_c.get("fallos", []) as Array):
			var d: Dictionary = fl as Dictionary
			var kc := ("of_%d_%s" % [int(d.get("oficial_idx", 0)), str(d.get("veh_nombre", ""))]) if bool(d.get("es_oficial", false)) else ("p_%d_%d" % [int(d.get("map_id", 0)), int(d.get("veh_id", 0))])
			set_c[kc] = true
		for kf in set_f.keys():
			if not set_c.has(kf):
				fn_ext += 1
				printerr("  [PARIDAD EXT FN] %s|%s" % [str(item_c["nombre"]), str(kf)])
		for kc in set_c.keys():
			if not set_f.has(kc):
				fp_ext += 1
				printerr("  [PARIDAD EXT FP] %s|%s" % [str(item_c["nombre"]), str(kc)])

	_assert_true(
		total_ext > 0 and fp_ext == 0 and fn_ext == 0,
		"Paridad extendida en cerebros limite y mapa_09/15/40/46: 0 FP y 0 FN en %d pares" % total_ext
	)

	# Verificacion cruzada con H.evaluar_lote_en_mapa en mapa_40 (zona critica de overlap)
	var mp40 := ResourceLoader.load(MapaPreset.ruta_para_id(40)) as MapaPreset
	var pv25 := ResourceLoader.load(PresetVehiculo.ruta_para_id(25)) as PresetVehiculo
	var h40_pass := 0
	var em40_pass := 0
	var entradas_40: Array = []
	for item_c in cerebros_ext:
		var r_c := item_c["red"] as RedNeuronal
		entradas_40.append({"red": r_c, "perfil": H.perfil_desde_preset_vehiculo(pv1)})
		entradas_40.append({"red": r_c, "perfil": H.perfil_desde_preset_vehiculo(pv25)})
		var r_em40: Dictionary = await EM.evaluar_matriz_en_arbol(self, r_c, {
			"map_ids": [40],
			"vehicle_ids": [1, 25],
			"incluir_oficiales": false,
			"max_ticks": 4200,
			"modo_rapido": true,
		})
		em40_pass += int(r_em40.get("preset_pass", 0))
	var r_h40 := await H.evaluar_lote_en_mapa(self, mp40.a_diccionario_circuito(), entradas_40, 4200, true)
	for item_h in r_h40:
		if bool(item_h["completado"]):
			h40_pass += 1
	_assert_true(
		em40_pass == h40_pass,
		"Paridad en mapa_40 entre EntrenadorMasivo rapido y H.evaluar_lote_en_mapa (%d == %d)" % [em40_pass, h40_pass]
	)


func _test_e_entrenar_masivo_smoke_temp_dir() -> void:
	print("--- Test E: Smoke entrenar_masivo en carpeta temporal (sin tocar Assets/Presets_ia) ---")
	var hashes_antes := _hashes_presets_ia()
	var temp_rel := "user://test_masivo_smoke_%d" % Time.get_ticks_usec()
	var temp_abs := ProjectSettings.globalize_path(temp_rel)

	# 1) dry_run: true no escribe archivos
	var res_dry: Dictionary = await EM.entrenar_masivo_en_arbol(self, {
		"dir_salida": temp_rel,
		"guardar_en_disco": true,
		"dry_run": true,
		"map_ids": [1],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"tamano_poblacion": 4,
		"max_generaciones": 1,
		"max_ticks": 60,
		"semilla": 1111,
		"sembrar_desde_disco": false,
		"imprimir_progreso": false,
	})
	_assert_true(
		bool(res_dry.get("ok", false))
		and not bool(res_dry.get("guardado", true))
		and not FileAccess.file_exists("%s/nivel_10.tres" % temp_rel),
		"dry_run=true retorna exito sin escribir archivos en disco"
	)

	# 2) Entrenamiento acotado con escritura en carpeta temporal
	var res_ent: Dictionary = await EM.entrenar_masivo_en_arbol(self, {
		"dir_salida": temp_rel,
		"guardar_en_disco": true,
		"dry_run": false,
		"map_ids": [1, 15],
		"vehicle_ids": [1, 2],
		"incluir_oficiales": false,
		"tamano_poblacion": 6,
		"max_generaciones": 2,
		"max_ticks": 120,
		"semilla": 12345,
		"sembrar_desde_disco": false,
		"imprimir_progreso": false,
	})

	var recursos: Array = res_ent.get("recursos", [])
	var redes_ent: Array = res_ent.get("redes", [])
	var camp_ent := res_ent.get("campeon", null) as RedNeuronal
	_assert_true(bool(res_ent.get("ok", false)) and recursos.size() == 10, "entrenar_masivo genera 10 niveles validos en smoke test")
	_assert_true(
		redes_ent.size() == 10 and camp_ent != null and EM._distancia_l1(redes_ent[9] as RedNeuronal, camp_ent) < 1e-6,
		"res_ent['redes'][9] coincide exactamente con res_ent['campeon']"
	)

	var res_dir_vacio: Dictionary = await EM.entrenar_masivo_en_arbol(self, {
		"dir_salida": "   ",
		"guardar_en_disco": false,
		"dry_run": true,
		"map_ids": [1],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"tamano_poblacion": 4,
		"max_generaciones": 1,
		"max_ticks": 60,
		"semilla": 1112,
		"sembrar_desde_disco": false,
		"imprimir_progreso": false,
	})
	_assert_true(
		bool(res_dir_vacio.get("ok", false)) and str(res_dir_vacio.get("dir_salida", "")) == EM.RUTA_PRESETS_IA,
		"dir_salida vacio en entrenar_masivo hace fallback seguro a RUTA_PRESETS_IA"
	)

	var disco_ok := true
	for niv in range(1, 11):
		var ruta := "%s/nivel_%02d.tres" % [temp_rel, niv]
		if not FileAccess.file_exists(ruta):
			disco_ok = false
			break
		var rec := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE) as CerebroEntrenado
		if rec == null or not rec.es_valido() or rec.nivel != niv or rec.titulo.strip_edges().is_empty() or rec.descripcion_educativa.strip_edges().is_empty():
			disco_ok = false
			break
		var chk := H.verificar_genes_en_rango(rec, -10.0, 10.0)
		if not bool(chk["ok"]):
			disco_ok = false
			break

	_assert_true(disco_ok, "Los 10 .tres guardados en carpeta temporal recargan validos con 170 genes en [-10, 10]")

	var hashes_despues := _hashes_presets_ia()
	_assert_true(hashes_despues == hashes_antes, "Smoke test entrenar_masivo deja Assets/Presets_ia/nivel_01..10.tres intactos")

	_limpiar_dir_recursivo(temp_abs)
	_assert_true(not DirAccess.dir_exists_absolute(temp_abs), "Limpieza completa de carpeta temporal de smoke test")


func _test_f_cli_flags_y_worker_subprocess() -> void:
	print("--- Test F: Parseo CLI, modo seguro por subproceso y worker sharding ---")
	var cli_vacio: Dictionary = EM.parsear_argumentos_cli(PackedStringArray())
	_assert_true(str(cli_vacio.get("modo", "")) == "seguro", "Sin flags CLI entra en modo seguro")

	var cli_eval: Dictionary = EM.parsear_argumentos_cli(PackedStringArray([
		"--evaluar", "--canonico", "--mapas=1,15,40", "--vehiculos=1..3", "--ticks=1800", "--workers=2"
	]))
	_assert_true(
		str(cli_eval.get("modo", "")) == "evaluar"
		and not bool(cli_eval.get("modo_rapido", true))
		and cli_eval.get("map_ids") == [1, 15, 40]
		and cli_eval.get("vehicle_ids") == [1, 2, 3]
		and int(cli_eval.get("max_ticks", 0)) == 1800
		and int(cli_eval.get("workers", 0)) == 2,
		"parsear_argumentos_cli interpreta correctamente flags de evaluacion"
	)

	var cli_train: Dictionary = EM.parsear_argumentos_cli(PackedStringArray([
		"--entrenar", "--dry-run", "--gen=5", "--pop=12", "--dir-salida=user://tmp_x"
	]))
	_assert_true(
		str(cli_train.get("modo", "")) == "entrenar"
		and bool(cli_train.get("dry_run", false))
		and not bool(cli_train.get("guardar_en_disco", true))
		and int(cli_train.get("max_generaciones", 0)) == 5
		and int(cli_train.get("tamano_poblacion", 0)) == 12
		and str(cli_train.get("dir_salida", "")) == "user://tmp_x",
		"parsear_argumentos_cli interpreta correctamente flags de entrenamiento"
	)

	# Subproceso 1: invocacion segura sin flags
	var hashes_antes := _hashes_presets_ia()
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var out_safe: Array = []
	var rc_safe := OS.execute(exe, PackedStringArray([
		"--headless", "--path", proj, "--script", RUTA_ENTRENADOR_MASIVO
	]), out_safe, true)
	_assert_true(rc_safe == 0, "Subproceso sin flags sale con codigo 0 (modo seguro)")

	# Subproceso 2: --evaluar acotado (1 mapa x 1 vehiculo, 60 ticks)
	var out_eval: Array = []
	var rc_eval := OS.execute(exe, PackedStringArray([
		"--headless", "--path", proj, "--script", RUTA_ENTRENADOR_MASIVO,
		"--", "--evaluar", "--mapas=1", "--vehiculos=2", "--sin-oficiales", "--ticks=60"
	]), out_eval, true)
	_assert_true(rc_eval == 0, "Subproceso --evaluar acotado sale con codigo 0")

	var hashes_despues := _hashes_presets_ia()
	_assert_true(hashes_despues == hashes_antes, "Subprocesos CLI seguros/evaluar dejan nivel_01..10.tres intactos")

	# Sharding multiproceso (workers=2)
	var red: RedNeuronal = EM.crear_semilla_multiescala(0)
	var res_1w: Dictionary = await EM.evaluar_matriz_en_arbol(self, red, {
		"map_ids": [1, 15],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 120,
		"modo_rapido": true,
		"workers": 1,
	})
	var res_2w: Dictionary = await EM.evaluar_matriz_en_arbol(self, red, {
		"map_ids": [1, 15],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 120,
		"modo_rapido": true,
		"workers": 2,
	})
	_assert_true(
		bool(res_2w.get("ok", false))
		and int(res_2w.get("workers_usados", 0)) == 2
		and int(res_2w.get("preset_total", -1)) == 2
		and int(res_2w.get("preset_pass", -1)) == int(res_1w.get("preset_pass", -2)),
		"Evaluacion sharded con workers=2 ejecuta 2 subprocesos, coincide con workers=1 y completa sin errores"
	)

	var tmp_workers_abs := ProjectSettings.globalize_path("user://entrenador_masivo_tmp")
	var quedan_temps := false
	if DirAccess.dir_exists_absolute(tmp_workers_abs):
		var da := DirAccess.open(tmp_workers_abs)
		if da != null:
			da.list_dir_begin()
			var n := da.get_next()
			while not n.is_empty():
				if n != "." and n != "..":
					quedan_temps = true
					break
				n = da.get_next()
			da.list_dir_end()
	_assert_true(not quedan_temps, "Workers multiproceso limpian todos sus archivos temporales")


func _test_g_hof_determinismo_batching_y_limpiezas() -> void:
	print("--- Test G: HoF N10=campeon/monotonicidad, determinismo de reuso, batching y limpiezas ---")
	var mp1 := ResourceLoader.load(MapaPreset.ruta_para_id(1)) as MapaPreset
	var mp46 := ResourceLoader.load(MapaPreset.ruta_para_id(46)) as MapaPreset
	var pv1 := ResourceLoader.load(PresetVehiculo.ruta_para_id(1)) as PresetVehiculo
	var pv3 := ResourceLoader.load(PresetVehiculo.ruta_para_id(3)) as PresetVehiculo
	var circ1 := mp1.a_diccionario_circuito(); circ1["es_oficial"] = false
	var circ46 := mp46.a_diccionario_circuito(); circ46["es_oficial"] = false
	var perf1 := pv1.a_diccionario(); perf1["color"] = Color.CYAN; perf1["nivel_ia"] = 10; perf1["es_humano"] = false; perf1["es_oficial"] = false
	var perf3 := pv3.a_diccionario(); perf3["color"] = Color.CYAN; perf3["nivel_ia"] = 10; perf3["es_humano"] = false; perf3["es_oficial"] = false

	# 1) _seleccionar_niveles_hof: N10 debe fijarse a campeon aun si un candidato previo de HoF rinde mas en el subconjunto
	var r_fast_hof := EM.crear_semilla_multiescala(7)
	var r_champ := EM.crear_semilla_multiescala(0)
	var r_nov := RedNeuronal.new()
	r_nov.inicializar_aleatorio(42, 0.85)
	EM.clamp_red_neuronal(r_nov)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var sel: Array[Dictionary] = await EM._seleccionar_niveles_hof(
		self, [r_fast_hof, EM.crear_semilla_multiescala(3)], r_champ, r_nov,
		[circ1, circ46], [perf1, perf3], [], [], 2400, true, true, EM.STRIDE_EMPAQUETADO_DEFECTO, rng
	)
	var n10_es_champ := sel.size() == 10 and EM._distancia_l1(sel[9]["red"] as RedNeuronal, r_champ) < 1e-6
	var monotono := true
	var distintos := true
	for i in range(9):
		var c_a := int(sel[i]["comp"])
		var p_a := int(sel[i]["cps"])
		var c_b := int(sel[i + 1]["comp"])
		var p_b := int(sel[i + 1]["cps"])
		if c_a > c_b or (c_a == c_b and p_a > p_b):
			monotono = false
	for i in range(10):
		for j in range(i + 1, 10):
			if not EM._son_distintas(sel[i]["red"] as RedNeuronal, sel[j]["red"] as RedNeuronal):
				distintos = false
	_assert_true(n10_es_champ, "_seleccionar_niveles_hof fija N10 explicitamente a campeon sin reemplazo por HoF previo")
	_assert_true(monotono and distintos, "N1..N10 seleccionados son monotono-crecientes en (comp, cps) y distintos entre si")

	# 2) Determinismo de reuso de mundo (w1 == w5) en modo rapido y canonico
	var red0 := EM.crear_semilla_multiescala(0)
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240
	for modo_r in [true, false]:
		var mundo_r := EM._construir_mundo_empaquetado(self, [circ46], 1, modo_r, EM.STRIDE_EMPAQUETADO_DEFECTO)
		var asigs_r: Array[Dictionary] = [{"perfil": perf3, "red": red0}]
		var r1: Dictionary = (await EM._simular_mundo_asignaciones(mundo_r, asigs_r, 4200))[0]
		var exacto_w5 := true
		for _w in range(4):
			var rk: Dictionary = (await EM._simular_mundo_asignaciones(mundo_r, asigs_r, 4200))[0]
			if bool(rk["completado"]) != bool(r1["completado"]) \
				or int(rk["ticks_completar"]) != int(r1["ticks_completar"]) \
				or int(rk["checkpoints"]) != int(r1["checkpoints"]) \
				or not is_equal_approx(float(rk["distancia"]), float(r1["distancia"])):
				exacto_w5 = false
		EM._destruir_mundo_empaquetado(mundo_r)
		await process_frame
		_assert_true(
			exacto_w5 and bool(r1["completado"]),
			"Determinismo exacto w1==w5 en reuso de mundo (modo_rapido=%s, ticks=%d)" % [str(modo_r), int(r1["ticks_completar"])]
		)

	# 3) Paridad de batching multi-slot en _evaluar_poblacion_en_pares
	var pares_b: Array[Dictionary] = [EM._crear_par(circ1, perf1), EM._crear_par(circ46, perf3)]
	var pop_b: Array[RedNeuronal] = [
		EM.crear_semilla_multiescala(0),
		EM.crear_semilla_multiescala(2),
		EM.crear_semilla_multiescala(5),
		r_nov,
	]
	var m_single := EM._construir_mundo_para_pares(self, pares_b, true, EM.STRIDE_EMPAQUETADO_DEFECTO, 1)
	var e_single: Dictionary = await EM._evaluar_poblacion_en_pares(m_single, pop_b, pares_b, 4200)
	EM._destruir_mundo_empaquetado(m_single)
	await process_frame

	var m_multi := EM._construir_mundo_para_pares(self, pares_b, true, EM.STRIDE_EMPAQUETADO_DEFECTO, 4)
	var e_multi: Dictionary = await EM._evaluar_poblacion_en_pares(m_multi, pop_b, pares_b, 4200)
	EM._destruir_mundo_empaquetado(m_multi)
	await process_frame

	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8

	var fits_s: PackedFloat64Array = e_single["fitnesses"]
	var fits_m: PackedFloat64Array = e_multi["fitnesses"]
	var tasas_s: PackedFloat64Array = e_single["tasas"]
	var tasas_m: PackedFloat64Array = e_multi["tasas"]
	var batch_ok := fits_s.size() == 4 and fits_m.size() == 4
	for bi in range(4):
		if not is_equal_approx(fits_s[bi], fits_m[bi]) or not is_equal_approx(tasas_s[bi], tasas_m[bi]):
			batch_ok = false
	_assert_true(batch_ok, "Batching multi-slot en _evaluar_poblacion_en_pares coincide exactamente con evaluacion 1-slot")

	# 4) Clamp sin mutar entrada + normalizacion de enteros en fallos JSON para workers=1 vs workers=2
	var red_extrema := RedNeuronal.new()
	red_extrema._inicializar_buffers()
	red_extrema.pesos_oculta[0] = 50.0
	red_extrema.pesos_oculta[1] = -50.0
	red_extrema.pesos_oculta[2] = NAN
	red_extrema.sesgos_salida[0] = INF
	var res_ext_1: Dictionary = await EM.evaluar_matriz_en_arbol(self, red_extrema, {
		"map_ids": [1, 15],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 120,
		"modo_rapido": true,
		"workers": 1,
	})
	var res_ext_2: Dictionary = await EM.evaluar_matriz_en_arbol(self, red_extrema, {
		"map_ids": [1, 15],
		"vehicle_ids": [1],
		"incluir_oficiales": false,
		"max_ticks": 120,
		"modo_rapido": true,
		"workers": 2,
	})
	var entrada_intacta := is_equal_approx(red_extrema.pesos_oculta[0], 50.0) and is_nan(red_extrema.pesos_oculta[2])
	var fallos_w2: Array = res_ext_2.get("fallos", [])
	var tipos_int_ok := not fallos_w2.is_empty()
	for f_v in fallos_w2:
		var fd: Dictionary = f_v as Dictionary
		if typeof(fd.get("map_id")) != TYPE_INT or typeof(fd.get("veh_id")) != TYPE_INT or typeof(fd.get("checkpoints")) != TYPE_INT:
			tipos_int_ok = false
	_assert_true(
		entrada_intacta and int(res_ext_1.get("total_pass", -1)) == int(res_ext_2.get("total_pass", -2)) and tipos_int_ok,
		"evaluar_matriz_en_arbol clona/clampea sin mutar entrada y normaliza enteros en fallos JSON (w1==w2)"
	)


func _validar_seleccion_niveles(sel: Array[Dictionary], campeon: RedNeuronal) -> Dictionary:
	var n10_ok := sel.size() == 10 and EM._distancia_l1(sel[9]["red"] as RedNeuronal, campeon) < 1e-6
	var mono_cf := true
	var mono_fit := true
	var distintos := true
	for i in range(9):
		var ca := int(sel[i]["comp"])
		var fa := float(sel[i].get("fit", sel[i].get("fitness", 0.0)))
		var cb := int(sel[i + 1]["comp"])
		var fb := float(sel[i + 1].get("fit", sel[i + 1].get("fitness", 0.0)))
		if ca > cb or (ca == cb and fa > fb):
			mono_cf = false
		if fa > fb:
			mono_fit = false
	for i in range(10):
		for j in range(i + 1, 10):
			if not EM._son_distintas(sel[i]["red"] as RedNeuronal, sel[j]["red"] as RedNeuronal):
				distintos = false
	return {"n10_ok": n10_ok, "mono_cf": mono_cf, "mono_fit": mono_fit, "distintos": distintos}


func _test_h_hof_fallback_precision_y_workers_sucios() -> void:
	print("--- Test H: HoF fallback bajo campeon debil, precision float, y paridad workers con pesos sucios ---")
	var mp1 := ResourceLoader.load(MapaPreset.ruta_para_id(1)) as MapaPreset
	var mp46 := ResourceLoader.load(MapaPreset.ruta_para_id(46)) as MapaPreset
	var pv1 := ResourceLoader.load(PresetVehiculo.ruta_para_id(1)) as PresetVehiculo
	var pv3 := ResourceLoader.load(PresetVehiculo.ruta_para_id(3)) as PresetVehiculo
	var circ1 := mp1.a_diccionario_circuito(); circ1["es_oficial"] = false
	var circ46 := mp46.a_diccionario_circuito(); circ46["es_oficial"] = false
	var perf1 := pv1.a_diccionario(); perf1["color"] = Color.CYAN; perf1["nivel_ia"] = 10; perf1["es_humano"] = false; perf1["es_oficial"] = false
	var perf3 := pv3.a_diccionario(); perf3["color"] = Color.CYAN; perf3["nivel_ia"] = 10; perf3["es_humano"] = false; perf3["es_oficial"] = false

	var r_zero := RedNeuronal.new()
	r_zero._inicializar_buffers()
	var ms_0 := EM.crear_semilla_multiescala(0)
	var ms_7 := EM.crear_semilla_multiescala(7)

	# 1) CASE3: hof=[], campeon=r_zero, red_novato=ms_7, max_ticks=1200
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = 303
	var sel_c3: Array[Dictionary] = await EM._seleccionar_niveles_hof(
		self, [], r_zero, ms_7, [circ1, circ46], [perf1, perf3], [], [], 1200, true, true, EM.STRIDE_EMPAQUETADO_DEFECTO, rng3, 1
	)
	var v_c3 := _validar_seleccion_niveles(sel_c3, r_zero)
	_assert_true(
		bool(v_c3["n10_ok"]) and bool(v_c3["mono_cf"]) and bool(v_c3["mono_fit"]) and bool(v_c3["distintos"]),
		"HoF CASE3 (campeon=r_zero, novato=ms_7) mantiene N10==campeon, monotonicidad exacta y distincion"
	)

	# 2) CASE_A: hof=[], campeon=debil aleatorio (0.25), red_novato=r_zero, max_ticks=300
	var r_weak := RedNeuronal.new()
	r_weak.inicializar_aleatorio(777, 0.25)
	EM.clamp_red_neuronal(r_weak)
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 404
	var sel_ca: Array[Dictionary] = await EM._seleccionar_niveles_hof(
		self, [], r_weak, r_zero, [circ1, circ46], [perf1, perf3], [], [], 300, true, true, EM.STRIDE_EMPAQUETADO_DEFECTO, rng_a, 1
	)
	var v_ca := _validar_seleccion_niveles(sel_ca, r_weak)
	_assert_true(
		bool(v_ca["n10_ok"]) and bool(v_ca["mono_cf"]) and bool(v_ca["mono_fit"]) and bool(v_ca["distintos"]),
		"HoF CASE_A (campeon debil ticks=300, novato=r_zero) mantiene N10==campeon, monotonicidad exacta y distincion"
	)

	# 3) CASE1 / CASE4 (workers=2) & CASE2 (campeon fuerte, novato=r_zero)
	var r_rand := RedNeuronal.new()
	r_rand.inicializar_aleatorio(42, 0.85)
	EM.clamp_red_neuronal(r_rand)
	var rng_c4 := RandomNumberGenerator.new()
	rng_c4.seed = 505
	var sel_c4: Array[Dictionary] = await EM._seleccionar_niveles_hof(
		self, [ms_7], ms_0, r_rand, [circ1, circ46], [perf1, perf3], [], [], 450, true, true, EM.STRIDE_EMPAQUETADO_DEFECTO, rng_c4, 2
	)
	var v_c4 := _validar_seleccion_niveles(sel_c4, ms_0)
	_assert_true(
		bool(v_c4["n10_ok"]) and bool(v_c4["mono_cf"]) and bool(v_c4["mono_fit"]) and bool(v_c4["distintos"]),
		"HoF CASE4 (workers=2, HoF > campeon en ticks=450) mantiene N10==campeon y monotonicidad exacta"
	)

	var rng_c2 := RandomNumberGenerator.new()
	rng_c2.seed = 606
	var sel_c2: Array[Dictionary] = await EM._seleccionar_niveles_hof(
		self, [], ms_0, r_zero, [circ1, circ46], [perf1, perf3], [], [], 2400, true, true, EM.STRIDE_EMPAQUETADO_DEFECTO, rng_c2, 1
	)
	var v_c2 := _validar_seleccion_niveles(sel_c2, ms_0)
	_assert_true(
		bool(v_c2["n10_ok"]) and bool(v_c2["mono_cf"]) and bool(v_c2["mono_fit"]) and bool(v_c2["distintos"]),
		"HoF CASE2 (pool minimo con campeon fuerte ms_0) mantiene N10==campeon y monotonicidad exacta"
	)

	# 4) CASE_B_TRAIN_DRY_TICKS_120: precision sub-entera en fitness_alcanzado (sin inversion por roundi)
	var res_120: Dictionary = await EM.entrenar_masivo_en_arbol(self, {
		"map_ids": [1, 15],
		"vehicle_ids": [1, 3],
		"incluir_oficiales": false,
		"tamano_poblacion": 8,
		"max_generaciones": 2,
		"max_ticks": 120,
		"sembrar_desde_disco": false,
		"dry_run": true,
		"guardar_en_disco": false,
		"verificar_canonico": false,
		"imprimir_progreso": false,
		"workers": 1,
	})
	var recs_120: Array = res_120.get("recursos", [])
	var train_120_mono := recs_120.size() == 10
	var train_120_dist := recs_120.size() == 10
	if recs_120.size() == 10:
		for i in range(9):
			var fa := float((recs_120[i] as CerebroEntrenado).fitness_alcanzado)
			var fb := float((recs_120[i + 1] as CerebroEntrenado).fitness_alcanzado)
			if fa > fb:
				train_120_mono = false
		var redes_120: Array = res_120.get("redes", [])
		for i in range(10):
			for j in range(i + 1, 10):
				if not EM._son_distintas(redes_120[i] as RedNeuronal, redes_120[j] as RedNeuronal):
					train_120_dist = false
	var champ_120 := res_120.get("campeon", null) as RedNeuronal
	var redes_120_arr: Array = res_120.get("redes", [])
	var n10_120_ok := champ_120 != null and redes_120_arr.size() == 10 and EM._distancia_l1(redes_120_arr[9] as RedNeuronal, champ_120) < 1e-6
	_assert_true(
		bool(res_120.get("ok", false)) and train_120_mono and train_120_dist and n10_120_ok,
		"CASE_B_TRAIN_DRY_TICKS_120 exporta fitness_alcanzado monotono sin inversion por roundi y N10==campeon"
	)

	# 5) Paridad directa _evaluar_poblacion_en_pares vs _evaluar_poblacion_con_workers con pesos sucios (NaN/INF/50/-50)
	var dirty_1 := RedNeuronal.new()
	dirty_1._inicializar_buffers()
	dirty_1.pesos_oculta[0] = 50.0
	dirty_1.pesos_oculta[1] = -50.0
	dirty_1.pesos_oculta[2] = NAN
	dirty_1.sesgos_salida[0] = INF
	dirty_1.sesgos_salida[1] = -INF

	var dirty_2 := ms_0.clonar()
	dirty_2.pesos_salida[0] = NAN
	dirty_2.sesgos_oculta[0] = 99.0

	var pop_dirty: Array[RedNeuronal] = [dirty_1, dirty_2, ms_7.clonar(), r_zero.clonar()]
	var pares_d: Array[Dictionary] = [
		EM._crear_par(circ1, perf1),
		EM._crear_par(circ46, perf3),
		EM._crear_par(circ1, perf3),
		EM._crear_par(circ46, perf1),
	]

	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240
	var mundo_d := EM._construir_mundo_para_pares(self, pares_d, true, EM.STRIDE_EMPAQUETADO_DEFECTO, 4)
	var eval_single: Dictionary = await EM._evaluar_poblacion_en_pares(mundo_d, pop_dirty, pares_d, 120)
	EM._destruir_mundo_empaquetado(mundo_d)
	await process_frame
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8

	var eval_workers: Dictionary = await EM._evaluar_poblacion_con_workers(
		self, pop_dirty, pares_d, 120, true, EM.STRIDE_EMPAQUETADO_DEFECTO, 2, 4
	)

	var no_mut_dirty := (
		is_equal_approx(dirty_1.pesos_oculta[0], 50.0)
		and is_equal_approx(dirty_1.pesos_oculta[1], -50.0)
		and is_nan(dirty_1.pesos_oculta[2])
		and dirty_1.sesgos_salida[0] == INF
		and dirty_1.sesgos_salida[1] == -INF
		and is_nan(dirty_2.pesos_salida[0])
		and is_equal_approx(dirty_2.sesgos_oculta[0], 99.0)
	)
	var parity_dirty := bool(eval_workers.get("_sharding_ok", false))
	if parity_dirty:
		var fs: PackedFloat64Array = eval_single["fitnesses"]
		var fw: PackedFloat64Array = eval_workers["fitnesses"]
		var ts: PackedFloat64Array = eval_single["tasas"]
		var tw: PackedFloat64Array = eval_workers["tasas"]
		if fs.size() != 4 or fw.size() != 4:
			parity_dirty = false
		else:
			for di in range(4):
				if not is_equal_approx(fs[di], fw[di]) or not is_equal_approx(ts[di], tw[di]):
					parity_dirty = false
	_assert_true(
		no_mut_dirty and parity_dirty,
		"_evaluar_poblacion_en_pares y _evaluar_poblacion_con_workers clonan/clampean sin mutar y coinciden en pesos sucios"
	)
