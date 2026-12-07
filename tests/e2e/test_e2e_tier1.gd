extends RefCounted

## Tier 1 — Feature Coverage (43 isolated happy-path tests across F1..F8).

const H := preload("res://tests/e2e/e2e_helpers.gd")


func run(tree: SceneTree, tracker: RefCounted, feature_filter: Array[String] = []) -> void:
	if feature_filter.is_empty() or ("F1" in feature_filter):
		_run_f1(tracker)
	if feature_filter.is_empty() or ("F2" in feature_filter):
		await _run_f2(tree, tracker)
	if feature_filter.is_empty() or ("F3" in feature_filter):
		_run_f3(tracker)
	if feature_filter.is_empty() or ("F4" in feature_filter):
		_run_f4(tracker)
	if feature_filter.is_empty() or ("F5" in feature_filter):
		await _run_f5(tree, tracker)
	if feature_filter.is_empty() or ("F6" in feature_filter):
		await _run_f6(tree, tracker)
	if feature_filter.is_empty() or ("F7" in feature_filter):
		await _run_f7(tree, tracker)
	if feature_filter.is_empty() or ("F8" in feature_filter):
		_run_f8(tracker)


func _run_f1(tracker: RefCounted) -> void:
	var scr := H.cargar_script_dinamico(H.RUTA_MAPA_PRESET)
	if scr == null:
		for tid in ["T1-F1-01", "T1-F1-02", "T1-F1-03", "T1-F1-04", "T1-F1-05", "T1-F1-06"]:
			tracker.record(tid, false, "Falta script %s" % H.RUTA_MAPA_PRESET)
		return

	# T1-F1-01: Script & API surface contract
	var inst := scr.new() as Resource
	var props_ok := inst != null
	var missing_props: Array[String] = []
	if inst != null:
		for p: String in H.PROPIEDADES_MAPA_PRESET:
			if not (p in inst):
				props_ok = false
				missing_props.append(p)
	var methods_ok := inst != null
	var missing_methods: Array[String] = []
	if inst != null:
		for m: String in H.METODOS_MAPA_PRESET:
			if not inst.has_method(m) and not scr.has_method(m):
				methods_ok = false
				missing_methods.append(m)
	tracker.record(
		"T1-F1-01",
		props_ok and methods_ok,
		"MapaPreset expone las 11 propiedades y 6 metodos del contrato",
		"missing_props=%s missing_methods=%s" % [str(missing_props), str(missing_methods)]
	)

	# T1-F1-02: ruta_para_id formatting
	var rutas_ok := scr.has_method("ruta_para_id")
	var detalle_rutas := ""
	if rutas_ok:
		var esperados := {
			1: "res://Assets/Presets_mapas/mapa_01.tres",
			9: "res://Assets/Presets_mapas/mapa_09.tres",
			10: "res://Assets/Presets_mapas/mapa_10.tres",
			50: "res://Assets/Presets_mapas/mapa_50.tres",
		}
		for k: int in esperados.keys():
			var got := str(scr.call("ruta_para_id", k))
			if got != str(esperados[k]):
				rutas_ok = false
				detalle_rutas += "id=%d got=%s exp=%s; " % [k, got, str(esperados[k])]
	tracker.record("T1-F1-02", rutas_ok, "MapaPreset.ruta_para_id(1,9,10,50) formatea rutas exactas", detalle_rutas)

	# T1-F1-03: Synthetic valid MapaPreset validation
	var lazo := H.crear_celdas_lazo_sintetico(8, 6, 34, 20, 3)
	var syn := scr.new() as Resource
	syn.set("id", 1)
	syn.set("clave", "sintetico_t1")
	syn.set("nombre", "Lazo Sintetico T1")
	syn.set("categoria", "prueba")
	syn.set("descripcion", "Lazo cerrado 3x3")
	syn.set("grosor_celdas", 3)
	syn.set("tam_celda", 16)
	syn.set("ancho_pista", 48.0)
	syn.set("celda_meta", lazo["celda_meta"])
	syn.set("celdas_asfalto", lazo["celdas_array"])
	syn.set("etiquetas", PackedStringArray(["test", "3x3"]))
	var es_val := bool(syn.call("es_valido")) if syn.has_method("es_valido") else false
	var val_dict: Variant = syn.call("validar") if syn.has_method("validar") else {}
	var val_ok := val_dict is Dictionary and bool((val_dict as Dictionary).get("valido", false))
	var cps_cnt := ((val_dict as Dictionary).get("checkpoints", []) as Array).size() if val_dict is Dictionary else 0
	tracker.record(
		"T1-F1-03",
		es_val and val_ok and cps_cnt >= 3,
		"MapaPreset sintetico valido pasa es_valido() y validar() (>= 3 checkpoints)",
		"es_valido=%s val_ok=%s cps=%d" % [str(es_val), str(val_ok), cps_cnt]
	)

	# T1-F1-04: obtener_diccionario_celdas() conversion
	var dict_celdas: Variant = syn.call("obtener_diccionario_celdas") if syn.has_method("obtener_diccionario_celdas") else {}
	var dict_ok := dict_celdas is Dictionary and (dict_celdas as Dictionary).size() == (lazo["celdas"] as Dictionary).size()
	if dict_ok:
		for k in (lazo["celdas"] as Dictionary).keys():
			if not (dict_celdas as Dictionary).has(k) or (dict_celdas as Dictionary)[k] != true:
				dict_ok = false
				break
	tracker.record(
		"T1-F1-04",
		dict_ok,
		"obtener_diccionario_celdas() retorna Dictionary exacto {Vector2i: true}",
		"size=%d/%d" % [(dict_celdas as Dictionary).size() if dict_celdas is Dictionary else -1, (lazo["celdas"] as Dictionary).size()]
	)

	# T1-F1-05: a_diccionario_circuito() contract
	var circ: Variant = syn.call("a_diccionario_circuito") if syn.has_method("a_diccionario_circuito") else {}
	var keys_req := ["id", "clave", "nombre", "categoria", "grosor_celdas", "celdas", "celda_meta", "tam_celda", "ancho_pista", "validacion"]
	var circ_ok := circ is Dictionary
	var missing_k: Array[String] = []
	if circ_ok:
		var cd := circ as Dictionary
		for kr: String in keys_req:
			if not cd.has(kr):
				circ_ok = false
				missing_k.append(kr)
		if circ_ok:
			var vd: Variant = cd.get("validacion", {})
			if not (vd is Dictionary) or not bool((vd as Dictionary).get("valido", false)):
				circ_ok = false
	tracker.record("T1-F1-05", circ_ok, "a_diccionario_circuito() expone las 10 claves y validacion.valido=true", "missing=%s" % str(missing_k))

	# T1-F1-06: cargar_todos() batch loader
	var todos: Variant = scr.call("cargar_todos") if scr.has_method("cargar_todos") else []
	var todos_ok := todos is Array and (todos as Array).size() == H.TOTAL_MAPAS_ESPERADOS
	var err_todos := ""
	if todos_ok:
		var arr := todos as Array
		for i in range(arr.size()):
			var m := arr[i] as Resource
			if m == null or int(m.get("id")) != i + 1 or not bool(m.call("es_valido")):
				todos_ok = false
				err_todos = "fallo en idx=%d id=%s" % [i, str(m.get("id") if m != null else "null")]
				break
	else:
		err_todos = "count=%d" % ((todos as Array).size() if todos is Array else -1)
	tracker.record("T1-F1-06", todos_ok, "MapaPreset.cargar_todos() carga 50 mapas ordenados (1..50) y validos", err_todos)


func _run_f2(tree: SceneTree, tracker: RefCounted) -> void:
	var carga := H.cargar_mapa_presets_seguro()
	if not bool(carga["ok"]):
		for tid in ["T1-F2-01", "T1-F2-02", "T1-F2-03", "T1-F2-04", "T1-F2-05", "T1-F2-06"]:
			tracker.record(tid, false, str(carga["error"]))
		return

	var presets: Array = carga["presets"]

	# T1-F2-01: Existence, IDs & metadata uniqueness
	var claves := {}
	var nombres := {}
	var meta_ok := presets.size() == 50
	var err_meta := ""
	for i in range(presets.size()):
		var m := presets[i] as Resource
		var mid := int(m.get("id"))
		var clave := str(m.get("clave")).strip_edges()
		var nombre := str(m.get("nombre")).strip_edges()
		var cat := str(m.get("categoria")).strip_edges()
		var tags: Variant = m.get("etiquetas")
		if mid != i + 1 or clave.is_empty() or nombre.is_empty() or cat.is_empty() or claves.has(clave) or nombres.has(nombre) or not bool(m.call("es_valido")):
			meta_ok = false
			err_meta = "mapa %d (id=%d, clave=%s)" % [i + 1, mid, clave]
			break
		if not (tags is PackedStringArray or tags is Array) or (tags as Array).is_empty():
			meta_ok = false
			err_meta = "etiquetas vacias en mapa %d" % (i + 1)
			break
		claves[clave] = true
		nombres[nombre] = true
	tracker.record("T1-F2-01", meta_ok, "50 mapas existen, id=1..50, claves/nombres unicos, categoria y etiquetas validas", err_meta)

	# T1-F2-02: Checkpoint & clockwise validation via GeneradorCheckpoints
	var cp_ok := true
	var err_cp := ""
	var validaciones: Array[Dictionary] = []
	for i in range(presets.size()):
		var m := presets[i] as Resource
		var celdas := H.diccionario_celdas_desde_preset(m)
		var meta: Vector2i = m.get("celda_meta")
		var val := GeneradorCheckpoints.validar_y_generar(celdas, meta, true, 16)
		validaciones.append(val)
		var eje: Array = val.get("eje_central", [])
		var cps: Array = val.get("checkpoints", [])
		var suma_cruz := 0.0
		if eje.size() >= 3:
			var cent := Vector2.ZERO
			for p in eje:
				cent += Vector2(p as Vector2i)
			cent /= float(eje.size())
			for idx_e in range(eje.size()):
				var p1 := Vector2(eje[idx_e] as Vector2i) - cent
				var p2 := Vector2(eje[(idx_e + 1) % eje.size()] as Vector2i) - cent
				suma_cruz += p1.x * p2.y - p1.y * p2.x
		if not bool(val.get("valido", false)) or cps.size() < 3 or eje.size() < 8 or suma_cruz <= 0.0:
			cp_ok = false
			err_cp = "mapa_%02d valido=%s cps=%d eje=%d cruz=%.2f" % [i + 1, str(val.get("valido", false)), cps.size(), eje.size(), suma_cruz]
			break
	tracker.record("T1-F2-02", cp_ok, "50/50 mapas pasan GeneradorCheckpoints.validar_y_generar en sentido horario", err_cp)

	# T1-F2-03: Width coverage 1x1..7x7
	var conteo_grosor := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0}
	var ancho_coherente := true
	var err_ancho := ""
	for i in range(presets.size()):
		var m := presets[i] as Resource
		var g := int(m.get("grosor_celdas"))
		var ancho := float(m.get("ancho_pista"))
		if conteo_grosor.has(g):
			conteo_grosor[g] = int(conteo_grosor[g]) + 1
		else:
			ancho_coherente = false
			err_ancho = "grosor invalido %d en mapa_%02d" % [g, i + 1]
			break
		if ancho < float(g) * 16.0 - 0.1:
			ancho_coherente = false
			err_ancho = "ancho_pista=%.1f < %d*16 en mapa_%02d" % [ancho, g, i + 1]
			break
	var todos_grosores := ancho_coherente
	for g in range(1, 8):
		if int(conteo_grosor[g]) < 1:
			todos_grosores = false
	tracker.record(
		"T1-F2-03",
		todos_grosores,
		"Cobertura completa de grosores 1x1..7x7 y ancho_pista coherente",
		"conteos=%s %s" % [str(conteo_grosor), err_ancho]
	)

	# T1-F2-04: Geometric & topological diversity (sharp curves, normal curves, peninsular/variable)
	var tiene_curva_cerrada := false
	var tiene_curva_normal := false
	var tiene_peninsula := false
	var categorias := {}
	for i in range(presets.size()):
		var m := presets[i] as Resource
		var cat := str(m.get("categoria")).to_lower()
		categorias[cat] = true
		var tags_txt := cat + " " + " ".join(m.get("etiquetas")).to_lower() + " " + str(m.get("descripcion")).to_lower()
		if tags_txt.contains("penins") or tags_txt.contains("espolon") or tags_txt.contains("lazo") or tags_txt.contains("chicane") or tags_txt.contains("horquilla"):
			tiene_peninsula = true
		var eje: Array = validaciones[i].get("eje_central", [])
		var min_cos := H.estimar_curva_min_cos(eje)
		if min_cos < 0.5:
			tiene_curva_cerrada = true
		if min_cos >= 0.5 or cat.contains("normal") or cat.contains("ovalo") or cat.contains("fluido"):
			tiene_curva_normal = true
	tracker.record(
		"T1-F2-04",
		tiene_curva_cerrada and tiene_curva_normal and tiene_peninsula and categorias.size() >= 3,
		"Diversidad topologica: curvas cerradas, curvas normales y lazos peninsulares",
		"cerrada=%s normal=%s penins=%s cats=%d" % [str(tiene_curva_cerrada), str(tiene_curva_normal), str(tiene_peninsula), categorias.size()]
	)

	# T1-F2-05: Pairwise layout distinctness (1225 pairs)
	var celdas_list: Array[Dictionary] = []
	var metas_list: Array[Vector2i] = []
	for m_var in presets:
		var m := m_var as Resource
		celdas_list.append(H.diccionario_celdas_desde_preset(m))
		metas_list.append(m.get("celda_meta") as Vector2i)
	var dup_pair := ""
	for i in range(presets.size()):
		for j in range(i + 1, presets.size()):
			if metas_list[i] == metas_list[j] and celdas_list[i].size() == celdas_list[j].size():
				var iguales := true
				for k in celdas_list[i].keys():
					if not celdas_list[j].has(k):
						iguales = false
						break
				if iguales:
					dup_pair = "(%d, %d)" % [i + 1, j + 1]
					break
		if not dup_pair.is_empty():
			break
	tracker.record("T1-F2-05", dup_pair.is_empty(), "50 mapas son geometricamente distintos por pares (1225 pares)", dup_pair)

	# T1-F2-06: Smooth ConstructorPista geometry & MurosPasto L1
	var geom_ok := true
	var err_geom := ""
	for i in range(presets.size()):
		var cont := Node2D.new()
		tree.root.add_child(cont)
		ConstructorPista.construir_pista_suave(cont, celdas_list[i], true)
		var muros := cont.get_node_or_null("MurosPasto") as StaticBody2D
		var tiene_ext := false
		var tiene_int := false
		var col_polys := 0
		for h in cont.get_children():
			if h is Polygon2D:
				if h.name.begins_with("AsfaltoExterior_"):
					tiene_ext = true
				elif h.name.begins_with("HuecoInterior_"):
					tiene_int = true
		if muros != null:
			for ch in muros.get_children():
				if ch is CollisionPolygon2D:
					col_polys += 1
		if muros == null or muros.collision_layer != 1 or not tiene_ext or not tiene_int or col_polys < 2:
			geom_ok = false
			err_geom = "mapa_%02d muros=%s ext=%s int=%s cols=%d" % [i + 1, str(muros != null), str(tiene_ext), str(tiene_int), col_polys]
		cont.queue_free()
		if not geom_ok:
			break
	await tree.process_frame
	tracker.record("T1-F2-06", geom_ok, "50/50 mapas construyen MurosPasto (Layer 1) + contornos exterior e interior", err_geom)


func _run_f3(tracker: RefCounted) -> void:
	var scr := H.cargar_script_dinamico(H.RUTA_PRESET_VEHICULO)
	if scr == null:
		for tid in ["T1-F3-01", "T1-F3-02", "T1-F3-03", "T1-F3-04", "T1-F3-05"]:
			tracker.record(tid, false, "Falta script %s" % H.RUTA_PRESET_VEHICULO)
		return

	# T1-F3-01: Script & API surface contract
	var inst := scr.new() as Resource
	var props_ok := inst != null
	var missing_p: Array[String] = []
	if inst != null:
		for p: String in H.PROPIEDADES_PRESET_VEHICULO:
			if not (p in inst):
				props_ok = false
				missing_p.append(p)
	var methods_ok := inst != null
	var missing_m: Array[String] = []
	if inst != null:
		for m: String in H.METODOS_PRESET_VEHICULO:
			if not inst.has_method(m) and not scr.has_method(m):
				methods_ok = false
				missing_m.append(m)
	tracker.record(
		"T1-F3-01",
		props_ok and methods_ok,
		"PresetVehiculo expone las 10 propiedades y 4 metodos del contrato",
		"missing_p=%s missing_m=%s" % [str(missing_p), str(missing_m)]
	)

	# T1-F3-02: ruta_para_id formatting
	var rutas_ok := scr.has_method("ruta_para_id")
	var det_rutas := ""
	if rutas_ok:
		var exp_map := {
			1: "res://Assets/Presets_vehiculos/vehiculo_01.tres",
			9: "res://Assets/Presets_vehiculos/vehiculo_09.tres",
			10: "res://Assets/Presets_vehiculos/vehiculo_10.tres",
			50: "res://Assets/Presets_vehiculos/vehiculo_50.tres",
		}
		for k: int in exp_map.keys():
			var got := str(scr.call("ruta_para_id", k))
			if got != str(exp_map[k]):
				rutas_ok = false
				det_rutas += "id=%d got=%s; " % [k, got]
	tracker.record("T1-F3-02", rutas_ok, "PresetVehiculo.ruta_para_id(1,9,10,50) formatea rutas exactas", det_rutas)

	# T1-F3-03: Synthetic valid PresetVehiculo
	var syn := scr.new() as Resource
	syn.set("id", 1)
	syn.set("clave", "test_v")
	syn.set("nombre", "Test Veh")
	syn.set("categoria", "prueba")
	syn.set("descripcion", "Vehiculo sintetico")
	for clave: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		syn.set(clave, 0.50)
	var syn_val := bool(syn.call("es_valido")) if syn.has_method("es_valido") else false
	tracker.record("T1-F3-03", syn_val, "PresetVehiculo sintetico valido retorna es_valido() == true")

	# T1-F3-04: a_diccionario() & VehiculoAgente compatibility
	syn.set("velocidad_maxima", 0.80)
	syn.set("aceleracion", 0.60)
	syn.set("frenado", 0.40)
	syn.set("control", 0.90)
	syn.set("agarre", 0.70)
	var dict_v: Variant = syn.call("a_diccionario") if syn.has_method("a_diccionario") else {}
	var keys_v := ["id", "clave", "nombre", "categoria", "velocidad_maxima", "aceleracion", "frenado", "control", "agarre", "arquetipo"]
	var d_ok := dict_v is Dictionary
	if d_ok:
		var dd := dict_v as Dictionary
		for kv: String in keys_v:
			if not dd.has(kv):
				d_ok = false
		if d_ok and str(dd.get("arquetipo", "")) != DatosSimulacion.ARQUETIPO_PERSONALIZADO:
			d_ok = false
	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var car := ps_car.instantiate() as VehiculoAgente
	if d_ok:
		car.configurar(dict_v as Dictionary)
	var car_ok := d_ok and is_equal_approx(car.attr_velocidad_maxima, 0.80) and is_equal_approx(car.attr_aceleracion, 0.60) and is_equal_approx(car.attr_frenado, 0.40) and is_equal_approx(car.attr_control, 0.90) and is_equal_approx(car.attr_agarre, 0.70)
	car.free()
	tracker.record("T1-F3-04", car_ok, "a_diccionario() compatible con VehiculoAgente.configurar()")

	# T1-F3-05: cargar_todos() batch loader
	var todos: Variant = scr.call("cargar_todos") if scr.has_method("cargar_todos") else []
	var todos_ok := todos is Array and (todos as Array).size() == H.TOTAL_VEHICULOS_ESPERADOS
	var err_todos := ""
	if todos_ok:
		var arr := todos as Array
		for i in range(arr.size()):
			var v := arr[i] as Resource
			if v == null or int(v.get("id")) != i + 1 or not bool(v.call("es_valido")):
				todos_ok = false
				err_todos = "idx=%d" % i
				break
	else:
		err_todos = "count=%d" % ((todos as Array).size() if todos is Array else -1)
	tracker.record("T1-F3-05", todos_ok, "PresetVehiculo.cargar_todos() carga 50 vehiculos ordenados (1..50) y validos", err_todos)


func _run_f4(tracker: RefCounted) -> void:
	var carga := H.cargar_vehiculo_presets_seguro()
	if not bool(carga["ok"]):
		for tid in ["T1-F4-01", "T1-F4-02", "T1-F4-03", "T1-F4-04", "T1-F4-05", "T1-F4-06"]:
			tracker.record(tid, false, str(carga["error"]))
		return

	var presets: Array = carga["presets"]

	# T1-F4-01: Existence, IDs & metadata uniqueness
	var claves := {}
	var nombres := {}
	var meta_ok := presets.size() == 50
	var err_m := ""
	for i in range(presets.size()):
		var v := presets[i] as Resource
		var vid := int(v.get("id"))
		var cl := str(v.get("clave")).strip_edges()
		var nm := str(v.get("nombre")).strip_edges()
		if vid != i + 1 or cl.is_empty() or nm.is_empty() or claves.has(cl) or nombres.has(nm) or not bool(v.call("es_valido")):
			meta_ok = false
			err_m = "vehiculo %d" % (i + 1)
			break
		claves[cl] = true
		nombres[nm] = true
	tracker.record("T1-F4-01", meta_ok, "50 vehiculos existen, id=1..50, claves/nombres unicos y es_valido()==true", err_m)

	# T1-F4-02: Vista 3 range [0.00, 1.00] & 0.01 quantization
	var quant_ok := true
	var err_q := ""
	for i in range(presets.size()):
		var v := presets[i] as Resource
		for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
			var f := float(v.get(attr))
			if not H.es_cuantizado_centecimal(f):
				quant_ok = false
				err_q = "vehiculo_%02d.%s=%s" % [i + 1, attr, str(f)]
				break
		if not quant_ok:
			break
	tracker.record("T1-F4-02", quant_ok, "Todos los atributos de los 50 vehiculos estan en [0.00, 1.00] paso 0.01", err_q)

	# T1-F4-03: Required extreme configurations
	var p_min := H.buscar_preset_vehiculo_extremo(presets, "all_min")
	var p_max := H.buscar_preset_vehiculo_extremo(presets, "all_max")
	var p_grip := H.buscar_preset_vehiculo_extremo(presets, "high_grip_low_speed")
	var p_spd := H.buscar_preset_vehiculo_extremo(presets, "high_speed_low_grip")
	tracker.record(
		"T1-F4-03",
		p_min != null and p_max != null and p_grip != null and p_spd != null,
		"Incluye extremos: all-min, all-max, alto agarre/baja vel y alta vel/bajo agarre",
		"min=%s max=%s grip=%s spd=%s" % [str(p_min != null), str(p_max != null), str(p_grip != null), str(p_spd != null)]
	)

	# T1-F4-04: Stratified coverage across all 5 axes
	var strat_ok := true
	var err_s := ""
	for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		var has_low := false
		var has_mid := false
		var has_high := false
		for p_var in presets:
			var val := float((p_var as Resource).get(attr))
			if val <= 0.25:
				has_low = true
			if val >= 0.35 and val <= 0.65:
				has_mid = true
			if val >= 0.75:
				has_high = true
		if not (has_low and has_mid and has_high):
			strat_ok = false
			err_s = "eje %s (low=%s mid=%s high=%s)" % [attr, str(has_low), str(has_mid), str(has_high)]
			break
	tracker.record("T1-F4-04", strat_ok, "Cada uno de los 5 ejes cubre bandas baja (<=0.25), media (0.35..0.65) y alta (>=0.75)", err_s)

	# T1-F4-05: Pairwise distinctness of 50 presets
	var vecs: Array[Array] = []
	for p_var in presets:
		vecs.append(H.vector_atributos_vehiculo(p_var))
	var dup_v := ""
	for i in range(vecs.size()):
		for j in range(i + 1, vecs.size()):
			if H.distancia_l1_atributos(vecs[i], vecs[j]) < 0.009:
				dup_v = "par (%d, %d) vec=%s" % [i + 1, j + 1, str(vecs[i])]
				break
		if not dup_v.is_empty():
			break
	tracker.record("T1-F4-05", dup_v.is_empty(), "50 presets son distintos por pares en el espacio 5D (1225 pares)", dup_v)

	# T1-F4-06: Distinctness from 4 official archetypes
	var dup_arq := ""
	for i in range(vecs.size()):
		for arq_name: String in DatosSimulacion.ORDEN_ARQUETIPOS:
			var arq_vec := H.vector_atributos_vehiculo(DatosSimulacion.ARQUETIPOS_VEHICULO[arq_name])
			if H.distancia_l1_atributos(vecs[i], arq_vec) < 0.009:
				dup_arq = "vehiculo_%02d igual a %s" % [i + 1, arq_name]
				break
		if not dup_arq.is_empty():
			break
	tracker.record("T1-F4-06", dup_arq.is_empty(), "Todos los 50 presets son distintos a los 4 arquetipos oficiales de Vista 3", dup_arq)


func _run_f5(tree: SceneTree, tracker: RefCounted) -> void:
	# T1-F5-01: Topology & gene count
	var red := RedNeuronal.new()
	var topo_ok := (
		RedNeuronal.NUM_ENTRADAS == 18
		and RedNeuronal.NUM_OCULTA == 8
		and RedNeuronal.NUM_SALIDA == 2
		and red.pesos_oculta.size() == 144
		and red.sesgos_oculta.size() == 8
		and red.pesos_salida.size() == 16
		and red.sesgos_salida.size() == 2
		and is_equal_approx(RedNeuronal.LIMITE_PESO, 10.0)
	)
	tracker.record("T1-F5-01", topo_ok, "RedNeuronal mantiene topologia fija 18->8->2 (170 genes, LIMITE_PESO=10.0)")

	# T1-F5-02: tanh output bounds & snapshots
	red.inicializar_aleatorio(4242, 2.0)
	var ent := PackedFloat64Array()
	ent.resize(18)
	for i in range(18):
		ent[i] = float(i) / 17.0
	var sal := red.evaluar(ent)
	var bounds_ok := sal.size() == 2 and red.ultimas_ocultas.size() == 8 and red.ultimas_salidas.size() == 2
	if bounds_ok:
		for v in sal:
			if not is_finite(v) or v < -1.0 or v > 1.0:
				bounds_ok = false
		for h in red.ultimas_ocultas:
			if not is_finite(h) or h < -1.0 or h > 1.0:
				bounds_ok = false
		if not is_equal_approx(sal[0], red.ultimas_salidas[0]) or not is_equal_approx(sal[1], red.ultimas_salidas[1]):
			bounds_ok = false
	tracker.record("T1-F5-02", bounds_ok, "RedNeuronal.evaluar() produce salidas e instantaneas ocultas finitas en [-1, 1]")

	# T1-F5-03 & T1-F5-04: Live 18-input construction & pure neural command pass-through
	var arq := H.circuito_desde_arquetipo(ArquetiposPista.OVALO_CLASICO)
	var val: Dictionary = arq["validacion"]
	var cps: Array = val["checkpoints"]
	var mundo := Node2D.new()
	mundo.name = "T1F5World"
	tree.root.add_child(mundo)
	var pista := Node2D.new()
	mundo.add_child(pista)
	ConstructorPista.construir_pista_suave(pista, arq["celdas"], true)

	var pos_cps := PackedVector2Array()
	for c in cps:
		pos_cps.append(Vector2(c as Vector2i) * 16.0 + Vector2(8.0, 8.0))
	var pos_salida := Vector2(arq["celda_meta"] as Vector2i) * 16.0 + Vector2(8.0, 8.0)
	var rot_salida := (pos_cps[0] - pos_salida).angle()

	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var car := ps_car.instantiate() as VehiculoAgente
	car.mostrar_sensores = false
	car.mostrar_estela = false
	mundo.add_child(car)
	car.configurar({"nombre": "T1F5", "es_humano": false, "nivel_ia": 5})
	car.posiciones_checkpoints = pos_cps
	car.cerebro = red
	car.reiniciar_estado(pos_salida, rot_salida, cps.size())

	for _t in range(10):
		await tree.physics_frame

	var ent_live := car.ultimas_entradas_ia
	var ent_ok := ent_live.size() == 18
	if ent_ok:
		for x in ent_live:
			if not is_finite(x) or x < 0.0 or x > 1.0:
				ent_ok = false
				break
	tracker.record("T1-F5-03", ent_ok, "VehiculoAgente construye 18 entradas IA finitas en [0.0, 1.0] durante simulacion")

	var pass_ok := (
		is_equal_approx(car.ultima_aceleracion_ia, red.ultimas_salidas[0])
		and is_equal_approx(car.ultimo_giro_ia, red.ultimas_salidas[1])
	)
	tracker.record("T1-F5-04", pass_ok, "VehiculoAgente aplica directamente salidas de RedNeuronal sin alteracion")

	mundo.queue_free()
	await tree.process_frame

	# T1-F5-05: Physics parameter interpolation (all-min vs all-max)
	var car_p := ps_car.instantiate() as VehiculoAgente
	car_p.configurar({"velocidad_maxima": 0.0, "aceleracion": 0.0, "frenado": 0.0, "control": 0.0, "agarre": 0.0})
	var min_ok := (
		is_equal_approx(car_p.vel_max, 65.0)
		and is_equal_approx(car_p.tasa_aceleracion, 60.0)
		and is_equal_approx(car_p.tasa_frenado, 75.0)
		and is_equal_approx(car_p.vel_rotacion, 2.0)
		and is_equal_approx(car_p.factor_agarre, 2.0)
	)
	car_p.configurar({"velocidad_maxima": 1.0, "aceleracion": 1.0, "frenado": 1.0, "control": 1.0, "agarre": 1.0})
	var max_ok := (
		is_equal_approx(car_p.vel_max, 180.0)
		and is_equal_approx(car_p.tasa_aceleracion, 240.0)
		and is_equal_approx(car_p.tasa_frenado, 310.0)
		and is_equal_approx(car_p.vel_rotacion, 5.2)
		and is_equal_approx(car_p.factor_agarre, 12.0)
	)
	car_p.free()
	tracker.record("T1-F5-05", min_ok and max_ok, "Interpolacion fisica exacta entre all-min (0.0) y all-max (1.0)")


func _run_f6(tree: SceneTree, tracker: RefCounted) -> void:
	var c10 := H.cargar_nivel_ia_disco(10)
	var n10_ok := bool(c10["ok"])
	var rango_res := H.verificar_genes_en_rango(c10["recurso"], -10.0, 10.0) if n10_ok else {"ok": false, "error": str(c10["error"])}
	var rec10 := c10["recurso"] as CerebroEntrenado
	tracker.record(
		"T1-F6-01",
		n10_ok and rec10 != null and rec10.nivel == 10 and bool(rango_res["ok"]),
		"nivel_10.tres valido con 170 genes finitos en [-10.0, 10.0]",
		str(rango_res.get("error", ""))
	)
	if not n10_ok:
		for tid in ["T1-F6-02", "T1-F6-03", "T1-F6-04", "T1-F6-05"]:
			tracker.record(tid, false, str(c10["error"]))
		return

	var red10 := c10["red"] as RedNeuronal
	var perfil_070 := {"velocidad_maxima": 0.70, "aceleracion": 0.70, "frenado": 0.70, "control": 0.70, "agarre": 0.70, "nivel_ia": 10, "es_humano": false}

	# T1-F6-02: Lap completion on 3 official maps
	var of_ok := true
	var det_of := ""
	for idx in [ArquetiposPista.OVALO_CLASICO, ArquetiposPista.S_ENLAZADAS, ArquetiposPista.HORQUILLA_TECNICA]:
		var circ := H.circuito_desde_arquetipo(idx)
		var res := await H.evaluar_lote_en_mapa(tree, circ, [{"red": red10, "perfil": perfil_070}], H.TICKS_EVAL_COMPLETA)
		var r0: Dictionary = res[0]
		if not bool(r0["completado"]):
			of_ok = false
			det_of += "%s(v=%d,cp=%d,ch=%s); " % [str(circ["clave"]), int(r0["vueltas"]), int(r0["checkpoints"]), str(r0["chocado"])]
	tracker.record("T1-F6-02", of_ok, "nivel_10.tres completa vuelta en los 3 arquetipos oficiales", det_of)

	# T1-F6-03..05 need M1 & M2
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	if not bool(cm["ok"]):
		tracker.record("T1-F6-03", false, str(cm["error"]))
		tracker.record("T1-F6-04", false, str(cm["error"]))
		tracker.record("T1-F6-05", false, str(cm["error"]))
		return

	var mapas: Array = cm["presets"]

	# T1-F6-03: Lap completion across width tiers 1x1, 3x3, 5x5, 7x7
	var grosores_ok := true
	var det_g := ""
	for g in [1, 3, 5, 7]:
		var mp := H.buscar_mapa_por_grosor(mapas, g)
		if mp == null:
			grosores_ok = false
			det_g += "falta grosor %d; " % g
			continue
		var circ := H.circuito_desde_mapa_preset(mp)
		var res := await H.evaluar_lote_en_mapa(tree, circ, [{"red": red10, "perfil": perfil_070}], H.TICKS_EVAL_COMPLETA)
		var r0: Dictionary = res[0]
		if not bool(r0["completado"]):
			grosores_ok = false
			det_g += "g%d(mapa_%02d v=%d cp=%d %s); " % [g, int(mp.get("id")), int(r0["vueltas"]), int(r0["checkpoints"]), str(r0["motivo"])]
	tracker.record("T1-F6-03", grosores_ok, "nivel_10.tres completa vuelta en mapas representativos 1x1, 3x3, 5x5, 7x7", det_g)

	# T1-F6-04: Lap completion across vehicle extremes
	if not bool(cv["ok"]):
		tracker.record("T1-F6-04", false, str(cv["error"]))
	else:
		var vehs: Array = cv["presets"]
		var ext_tipos := ["all_min", "all_max", "high_grip_low_speed", "high_speed_low_grip"]
		var entradas_ext: Array = []
		var nombres_ext: Array[String] = []
		for t: String in ext_tipos:
			var pv := H.buscar_preset_vehiculo_extremo(vehs, t)
			if pv != null:
				entradas_ext.append({"red": red10, "perfil": H.perfil_desde_preset_vehiculo(pv)})
				nombres_ext.append(t)
		var mp3 := H.buscar_mapa_por_grosor(mapas, 3)
		if mp3 == null:
			mp3 = mapas[0] as Resource
		var ext_ok := entradas_ext.size() == 4
		var det_ext := ""
		if ext_ok:
			var res_ext := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp3), entradas_ext, H.TICKS_EVAL_COMPLETA)
			for i in range(res_ext.size()):
				var ri: Dictionary = res_ext[i]
				if not bool(ri["completado"]):
					ext_ok = false
					det_ext += "%s(v=%d cp=%d %s); " % [nombres_ext[i], int(ri["vueltas"]), int(ri["checkpoints"]), str(ri["motivo"])]
		else:
			det_ext = "faltan extremos (%d/4)" % entradas_ext.size()
		tracker.record("T1-F6-04", ext_ok, "nivel_10.tres completa vuelta con los 4 extremos de PresetVehiculo", det_ext)

	# T1-F6-05: Sharp-curve & peninsular loop completion
	var m_sharp: Resource = null
	var m_pen: Resource = null
	for mp_var in mapas:
		var mp := mp_var as Resource
		var circ := H.circuito_desde_mapa_preset(mp)
		var eje: Array = (circ["validacion"] as Dictionary).get("eje_central", [])
		var txt := (str(mp.get("categoria")) + " " + " ".join(mp.get("etiquetas")) + " " + str(mp.get("descripcion"))).to_lower()
		if m_sharp == null and H.estimar_curva_min_cos(eje) < 0.5:
			m_sharp = mp
		if m_pen == null and (txt.contains("penins") or txt.contains("espolon") or txt.contains("lazo")):
			m_pen = mp
	var sp_ok := m_sharp != null and m_pen != null
	var det_sp := ""
	if sp_ok:
		for mp_sel in [m_sharp, m_pen]:
			var res_sp := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp_sel), [{"red": red10, "perfil": perfil_070}], H.TICKS_EVAL_COMPLETA)
			var r0: Dictionary = res_sp[0]
			if not bool(r0["completado"]):
				sp_ok = false
				det_sp += "mapa_%02d(v=%d cp=%d %s); " % [int(mp_sel.get("id")), int(r0["vueltas"]), int(r0["checkpoints"]), str(r0["motivo"])]
	else:
		det_sp = "sharp=%s pen=%s" % [str(m_sharp != null), str(m_pen != null)]
	tracker.record("T1-F6-05", sp_ok, "nivel_10.tres completa vuelta en mapas de curva cerrada y lazo peninsular", det_sp)


func _run_f7(tree: SceneTree, tracker: RefCounted) -> void:
	var recursos: Array[CerebroEntrenado] = []
	var redes: Array[RedNeuronal] = []
	var all_ok := true
	var err_all := ""
	for niv in range(1, 11):
		var c := H.cargar_nivel_ia_disco(niv)
		if not bool(c["ok"]):
			all_ok = false
			err_all = str(c["error"])
			break
		var rec := c["recurso"] as CerebroEntrenado
		if rec.nivel != niv:
			all_ok = false
			err_all = "nivel_%02d tiene rec.nivel=%d" % [niv, rec.nivel]
			break
		recursos.append(rec)
		redes.append(c["red"] as RedNeuronal)
	tracker.record("T1-F7-01", all_ok and recursos.size() == 10, "nivel_01..nivel_10.tres cargan y pasan es_valido() con nivel=1..10", err_all)

	if not all_ok:
		for tid in ["T1-F7-02", "T1-F7-03", "T1-F7-04", "T1-F7-05"]:
			tracker.record(tid, false, err_all)
		return

	# T1-F7-02: Weight bounds & pairwise distinctness (45 pairs)
	var dist_ok := true
	var det_dist := ""
	for niv_idx in range(10):
		var rg := H.verificar_genes_en_rango(recursos[niv_idx], -10.0, 10.0)
		if not bool(rg["ok"]):
			dist_ok = false
			det_dist = "nivel_%02d: %s" % [niv_idx + 1, str(rg["error"])]
			break
	if dist_ok:
		for i in range(10):
			for j in range(i + 1, 10):
				var d := H.distancia_l1_redes(redes[i], redes[j])
				if d < 0.05:
					dist_ok = false
					det_dist = "par (%d,%d) dist=%.4f" % [i + 1, j + 1, d]
					break
			if not dist_ok:
				break
	tracker.record("T1-F7-02", dist_ok, "Todos los 10 niveles en [-10, 10] y distintos por pares (L1 >= 0.05)", det_dist)

	# T1-F7-03: Educational metadata consistency
	var meta_ed_ok := true
	var err_ed := ""
	for i in range(10):
		var rec := recursos[i]
		var info: Dictionary = DatosSimulacion.NIVELES_IA[i]
		var tit_esp := str(info.get("titulo", ""))
		var tit_rec := rec.titulo.strip_edges()
		var desc_rec := rec.descripcion_educativa.strip_edges()
		if tit_rec.is_empty() or desc_rec.is_empty() or (not tit_rec.contains(tit_esp) and tit_rec != tit_esp):
			meta_ed_ok = false
			err_ed = "nivel_%02d titulo='%s' esperado '%s'" % [i + 1, tit_rec, tit_esp]
			break
	tracker.record("T1-F7-03", meta_ed_ok, "Metadatos educativos de nivel_01..10.tres coinciden con DatosSimulacion.NIVELES_IA", err_ed)

	# T1-F7-04: Milestone progression on official tracks (N1 < N4 < N7 < N10)
	var perfil_070 := {"velocidad_maxima": 0.70, "aceleracion": 0.70, "frenado": 0.70, "control": 0.70, "agarre": 0.70, "es_humano": false}
	var cps_sum: Array[int] = [0, 0, 0, 0] # N1, N4, N7, N10
	var idx_niveles := [0, 3, 6, 9]
	for arq_idx in [ArquetiposPista.OVALO_CLASICO, ArquetiposPista.S_ENLAZADAS, ArquetiposPista.HORQUILLA_TECNICA]:
		var circ := H.circuito_desde_arquetipo(arq_idx)
		var entradas: Array = []
		for k in idx_niveles:
			entradas.append({"red": redes[k], "perfil": perfil_070})
		var res_p := await H.evaluar_lote_en_mapa(tree, circ, entradas, H.TICKS_EVAL_BENCH)
		for m_i in range(4):
			cps_sum[m_i] += int(res_p[m_i]["checkpoints"])
	var prog_ok: bool = cps_sum[0] < cps_sum[1] and cps_sum[1] < cps_sum[2] and cps_sum[2] < cps_sum[3]
	tracker.record(
		"T1-F7-04",
		prog_ok,
		"Progresion medible en pistas oficiales: N1 < N4 < N7 < N10",
		"N1=%d N4=%d N7=%d N10=%d" % [cps_sum[0], cps_sum[1], cps_sum[2], cps_sum[3]]
	)

	# T1-F7-05: cargar_nivel_o_fallback loads disk .tres
	var fb_ok := true
	var err_fb := ""
	for niv in range(1, 11):
		var red_fb := RedNeuronal.cargar_nivel_o_fallback(niv)
		var d_fb := H.distancia_l1_redes(red_fb, redes[niv - 1])
		if d_fb > 1e-6:
			fb_ok = false
			err_fb = "nivel_%02d diff=%.6f" % [niv, d_fb]
			break
	tracker.record("T1-F7-05", fb_ok, "RedNeuronal.cargar_nivel_o_fallback(1..10) carga los pesos exactos de disco", err_fb)


func _run_f8(tracker: RefCounted) -> void:
	# T1-F8-01: Vista 2 official archetypes intact
	var lista := ArquetiposPista.obtener_lista()
	var claves_v2 := []
	var val_v2 := true
	for i in range(lista.size()):
		claves_v2.append(str(lista[i].get("clave", "")))
		var arq := ArquetiposPista.obtener_arquetipo(i, 16)
		if not bool((arq.get("validacion", {}) as Dictionary).get("valido", false)):
			val_v2 = false
	var v2_ok := lista.size() == 3 and claves_v2 == ["ovalo_clasico", "s_enlazadas", "horquilla_tecnica"] and val_v2
	tracker.record("T1-F8-01", v2_ok, "3 arquetipos oficiales de Vista 2 intactos y validos")

	# T1-F8-02: Vista 3 official archetypes intact
	var esp_v3 := {
		"Equilibrado": [0.50, 0.50, 0.50, 0.50, 0.50],
		"Velocista": [0.95, 0.85, 0.55, 0.40, 0.40],
		"Drift": [0.75, 0.85, 0.55, 0.85, 0.25],
		"Técnico": [0.60, 0.70, 0.90, 0.90, 0.90],
	}
	var v3_ok := DatosSimulacion.ORDEN_ARQUETIPOS == ["Equilibrado", "Velocista", "Drift", "Técnico"] and DatosSimulacion.ARQUETIPOS_VEHICULO.size() == 4
	if v3_ok:
		for nom: String in esp_v3.keys():
			if not DatosSimulacion.ARQUETIPOS_VEHICULO.has(nom):
				v3_ok = false
				break
			var vec := H.vector_atributos_vehiculo(DatosSimulacion.ARQUETIPOS_VEHICULO[nom])
			var exp_vec: Array = esp_v3[nom]
			for k in range(5):
				if not is_equal_approx(vec[k], float(exp_vec[k])):
					v3_ok = false
	tracker.record("T1-F8-02", v3_ok, "4 arquetipos oficiales de Vista 3 intactos con valores exactos")

	# T1-F8-03: Protected MCP files present & valid
	var mcp_ok := FileAccess.file_exists(H.RUTA_MCP_JSON) and FileAccess.file_exists(H.RUTA_MCP_PLUGIN_CFG) and FileAccess.file_exists(H.RUTA_MCP_RUNTIME)
	if mcp_ok:
		var txt := FileAccess.get_file_as_string(H.RUTA_MCP_JSON)
		var json := JSON.new()
		if json.parse(txt) != OK or not (json.data is Dictionary):
			mcp_ok = false
	tracker.record("T1-F8-03", mcp_ok, "Archivos protegidos .mcp.json y addons/godot_mcp_toolkit/ existen y son validos")

	# T1-F8-04: project.godot layers & autoloads intact
	var l1 := str(ProjectSettings.get_setting("layer_names/2d_physics/layer_1", ""))
	var l2 := str(ProjectSettings.get_setting("layer_names/2d_physics/layer_2", ""))
	var l3 := str(ProjectSettings.get_setting("layer_names/2d_physics/layer_3", ""))
	var a1 := str(ProjectSettings.get_setting("autoload/DatosSimulacion", ""))
	var a2 := str(ProjectSettings.get_setting("autoload/MCPRuntimeServer", ""))
	var proj_ok := (
		l1 == "Muros_Pasto" and l2 == "Vehiculos" and l3 == "Checkpoints"
		and not a1.is_empty() and not a2.is_empty()
	)
	tracker.record("T1-F8-04", proj_ok, "Capas 2D (1..3) y autoloads en project.godot intactos")

	# T1-F8-05: 100% GDScript, 0 C#, 0 external deps
	var archivos := H.listar_archivos_recursivo("res://", [".godot", ".git"])
	var bad_files: Array[String] = []
	for f: String in archivos:
		var low := f.to_lower()
		if low.ends_with(".cs") or low.ends_with(".csproj") or low.ends_with(".sln") or low.ends_with(".dll") or low.ends_with(".gdextension"):
			bad_files.append(f)
	tracker.record("T1-F8-05", bad_files.is_empty(), "Proyecto 100% GDScript: 0 archivos C#, DLL o GDExtension", str(bad_files))
