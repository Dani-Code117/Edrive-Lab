extends RefCounted

## Tier 2 — Boundary, Corner, Negative & Tamper Cases (42 tests across F1..F8).

const H := preload("res://tests/e2e/e2e_helpers.gd")


func run(tree: SceneTree, tracker: RefCounted, feature_filter: Array[String] = []) -> void:
	if feature_filter.is_empty() or ("F1" in feature_filter):
		_run_f1(tracker)
	if feature_filter.is_empty() or ("F2" in feature_filter):
		await _run_f2(tree, tracker)
	if feature_filter.is_empty() or ("F3" in feature_filter):
		_run_f3(tracker)
	if feature_filter.is_empty() or ("F4" in feature_filter):
		await _run_f4(tree, tracker)
	if feature_filter.is_empty() or ("F5" in feature_filter):
		await _run_f5(tree, tracker)
	if feature_filter.is_empty() or ("F6" in feature_filter):
		await _run_f6(tree, tracker)
	if feature_filter.is_empty() or ("F7" in feature_filter):
		await _run_f7(tree, tracker)
	if feature_filter.is_empty() or ("F8" in feature_filter):
		_run_f8(tree, tracker)


func _crear_mapa_sintetico(scr: GDScript) -> Resource:
	var lazo := H.crear_celdas_lazo_sintetico(8, 6, 34, 20, 3)
	var m := scr.new() as Resource
	m.set("id", 1)
	m.set("clave", "neg_test")
	m.set("nombre", "Neg Test")
	m.set("categoria", "test")
	m.set("descripcion", "test")
	m.set("grosor_celdas", 3)
	m.set("tam_celda", 16)
	m.set("ancho_pista", 48.0)
	m.set("celda_meta", lazo["celda_meta"])
	m.set("celdas_asfalto", lazo["celdas_array"])
	m.set("etiquetas", PackedStringArray(["test"]))
	return m


func _run_f1(tracker: RefCounted) -> void:
	var scr := H.cargar_script_dinamico(H.RUTA_MAPA_PRESET)
	if scr == null:
		for tid in ["T2-F1-01", "T2-F1-02", "T2-F1-03", "T2-F1-04", "T2-F1-05", "T2-F1-06"]:
			tracker.record(tid, false, "Falta script %s" % H.RUTA_MAPA_PRESET)
		return

	# T2-F1-01: Out-of-bounds cell rejection
	var oob_ok := true
	for bad_cell: Vector2i in [Vector2i(0, 5), Vector2i(44, 5), Vector2i(5, 0), Vector2i(5, 26)]:
		var m := _crear_mapa_sintetico(scr)
		var arr: Array[Vector2i] = (m.get("celdas_asfalto") as Array[Vector2i]).duplicate()
		arr.append(bad_cell)
		m.set("celdas_asfalto", arr)
		if bool(m.call("es_valido")):
			oob_ok = false
	tracker.record("T2-F1-01", oob_ok, "MapaPreset rechaza celdas fuera de [1..43, 1..25]")

	# T2-F1-02: Disconnected diagonal 1x1 cells
	var m_diag := _crear_mapa_sintetico(scr)
	var diag_dict: Dictionary = {}
	for x in range(10, 21):
		diag_dict[Vector2i(x, 8)] = true
		diag_dict[Vector2i(x, 16)] = true
	for y in range(8, 17):
		diag_dict[Vector2i(10, y)] = true
		diag_dict[Vector2i(20, y)] = true
	# Remove corner (20, 8) so (19, 8) and (20, 9) only touch diagonally (and break 4-connectivity if another diagonal gap)
	diag_dict.erase(Vector2i(20, 8))
	diag_dict.erase(Vector2i(10, 16))
	var diag_arr: Array[Vector2i] = []
	for c_key in diag_dict.keys():
		diag_arr.append(c_key as Vector2i)
	m_diag.set("grosor_celdas", 1)
	m_diag.set("ancho_pista", 16.0)
	m_diag.set("celda_meta", Vector2i(14, 8))
	m_diag.set("celdas_asfalto", diag_arr)
	var v_diag: Dictionary = m_diag.call("validar")
	tracker.record("T2-F1-02", (not bool(v_diag.get("valido", true))) and (not bool(m_diag.call("es_valido"))), "MapaPreset rechaza circuito 1x1 con ruptura diagonal")

	# T2-F1-03: Finish cell on dead-end spur / outside asphalt
	var m_spur := _crear_mapa_sintetico(scr)
	var spur_arr: Array[Vector2i] = (m_spur.get("celdas_asfalto") as Array[Vector2i]).duplicate()
	for sx in range(35, 42):
		for dy in range(-1, 2):
			spur_arr.append(Vector2i(sx, 6 + dy))
	m_spur.set("celdas_asfalto", spur_arr)
	m_spur.set("celda_meta", Vector2i(40, 6))
	var rej_spur := (not bool((m_spur.call("validar") as Dictionary).get("valido", true))) and (not bool(m_spur.call("es_valido")))
	var m_out := _crear_mapa_sintetico(scr)
	m_out.set("celda_meta", Vector2i(2, 2)) # pasto exterior
	var rej_out := (not bool((m_out.call("validar") as Dictionary).get("valido", true))) and (not bool(m_out.call("es_valido")))
	tracker.record("T2-F1-03", rej_spur and rej_out, "MapaPreset rechaza celda_meta en espolon muerto y en pasto exterior")

	# T2-F1-04: Invalid grosor_celdas
	var gros_ok := true
	for bad_g in [0, -1, 8]:
		var mg := _crear_mapa_sintetico(scr)
		mg.set("grosor_celdas", bad_g)
		if bool(mg.call("es_valido")):
			gros_ok = false
	tracker.record("T2-F1-04", gros_ok, "MapaPreset rechaza grosor_celdas fuera de 1..7 (0, -1, 8)")

	# T2-F1-05: Wrong tam_celda != 16
	var tam_ok := true
	for bad_t in [8, 32]:
		var mt := _crear_mapa_sintetico(scr)
		mt.set("tam_celda", bad_t)
		if bool(mt.call("es_valido")):
			tam_ok = false
	tracker.record("T2-F1-05", tam_ok, "MapaPreset rechaza tam_celda != 16 (8, 32)")

	# T2-F1-06: Invalid ID, empty metadata, < 9 cells, or solid block (no interior hole)
	var neg_ok := true
	for bad_id in [0, 51]:
		var mi := _crear_mapa_sintetico(scr)
		mi.set("id", bad_id)
		if bool(mi.call("es_valido")):
			neg_ok = false
	var mc := _crear_mapa_sintetico(scr)
	mc.set("clave", "")
	if bool(mc.call("es_valido")):
		neg_ok = false
	var mn := _crear_mapa_sintetico(scr)
	mn.set("nombre", "   ")
	if bool(mn.call("es_valido")):
		neg_ok = false
	var m_small := _crear_mapa_sintetico(scr)
	var small_arr: Array[Vector2i] = [Vector2i(10, 10), Vector2i(11, 10), Vector2i(12, 10), Vector2i(13, 10)]
	m_small.set("celdas_asfalto", small_arr)
	m_small.set("celda_meta", Vector2i(10, 10))
	if bool(m_small.call("es_valido")):
		neg_ok = false
	var m_solid := _crear_mapa_sintetico(scr)
	var solid_arr: Array[Vector2i] = []
	for x in range(10, 15):
		for y in range(10, 15):
			solid_arr.append(Vector2i(x, y))
	m_solid.set("celdas_asfalto", solid_arr)
	m_solid.set("celda_meta", Vector2i(12, 12))
	if bool(m_solid.call("es_valido")):
		neg_ok = false
	tracker.record("T2-F1-06", neg_ok, "MapaPreset rechaza id invalido, metadata vacia, <9 celdas y bloque solido sin hueco")


func _run_f2(tree: SceneTree, tracker: RefCounted) -> void:
	var carga := H.cargar_mapa_presets_seguro()
	if not bool(carga["ok"]):
		for tid in ["T2-F2-01", "T2-F2-02", "T2-F2-03", "T2-F2-04", "T2-F2-05"]:
			tracker.record(tid, false, str(carga["error"]))
		return

	var scr: GDScript = carga["script"]
	var presets: Array = carga["presets"]

	# T2-F2-01: Strict [1..43, 1..25] border margin
	var border_ok := true
	var err_b := ""
	for i in range(presets.size()):
		var m := presets[i] as Resource
		var arr: Variant = m.get("celdas_asfalto")
		if not (arr is Array):
			border_ok = false
			break
		for c_var in arr:
			var c := c_var as Vector2i
			if c.x < 1 or c.x > 43 or c.y < 1 or c.y > 25:
				border_ok = false
				err_b = "mapa_%02d celda=%s" % [i + 1, str(c)]
				break
		if not border_ok:
			break
	tracker.record("T2-F2-01", border_ok, "50/50 mapas respetan margen de pasto [1..43, 1..25]", err_b)

	# T2-F2-02: 7x7 checkpoint corridor coverage
	var m7_cnt := 0
	var m7_ok := true
	var err_7 := ""
	for p_var in presets:
		var p := p_var as Resource
		if int(p.get("grosor_celdas")) == 7:
			m7_cnt += 1
			var circ := H.circuito_desde_mapa_preset(p)
			var val: Dictionary = circ["validacion"]
			var radios: Array = val.get("radios_eje", [])
			var cps: Array = val.get("checkpoints", [])
			var max_r := 0.0
			for r in radios:
				max_r = maxf(max_r, float(r))
			if not bool(val.get("valido", false)) or cps.size() < 3 or max_r < 40.0:
				m7_ok = false
				err_7 = "mapa_%02d max_r=%.1f cps=%d" % [int(p.get("id")), max_r, cps.size()]
				break
	tracker.record("T2-F2-02", m7_cnt >= 1 and m7_ok, "Mapas 7x7 cubren radio >= 40 px y cadena de checkpoints cerrada", err_7)

	# T2-F2-03: 1x1 sharp-corner corridor clearance (physics circle probe r=3.2 px along eje_central)
	var m1_cnt := 0
	var m1_ok := true
	var err_1 := ""
	for p_var in presets:
		var p := p_var as Resource
		if int(p.get("grosor_celdas")) == 1:
			m1_cnt += 1
			var circ := H.circuito_desde_mapa_preset(p)
			var val: Dictionary = circ["validacion"]
			var eje: Array = val.get("eje_central", [])
			var mundo := Node2D.new()
			tree.root.add_child(mundo)
			ConstructorPista.construir_pista_suave(mundo, circ["celdas"], true)
			await tree.physics_frame
			await tree.physics_frame

			var space := mundo.get_world_2d().direct_space_state
			var shape := CircleShape2D.new()
			shape.radius = 3.2
			var q := PhysicsShapeQueryParameters2D.new()
			q.shape = shape
			q.collision_mask = 1
			q.collide_with_bodies = true
			q.collide_with_areas = false

			for k in range(eje.size()):
				var p0 := Vector2(eje[k] as Vector2i) * 16.0 + Vector2(8.0, 8.0)
				var p1 := Vector2(eje[(k + 1) % eje.size()] as Vector2i) * 16.0 + Vector2(8.0, 8.0)
				for pt: Vector2 in [p0, (p0 + p1) * 0.5]:
					q.transform = Transform2D(0.0, pt)
					var hits := space.intersect_shape(q, 1)
					if not hits.is_empty():
						m1_ok = false
						err_1 = "mapa_%02d bloqueado en %s" % [int(p.get("id")), str(pt)]
						break
				if not m1_ok:
					break
			mundo.queue_free()
			await tree.process_frame
			if not m1_ok:
				break
	tracker.record("T2-F2-03", m1_cnt >= 1 and m1_ok, "Mapas 1x1 conservan holgura fisica transitable (>= 6.4 px) en eje_central", err_1)

	# T2-F2-04: Spawn clearance & initial forward ray > 0.05 across all 50 maps
	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var spawn_ok := true
	var err_sp := ""
	for p_var in presets:
		var p := p_var as Resource
		var circ := H.circuito_desde_mapa_preset(p)
		var val: Dictionary = circ["validacion"]
		var cps: Array = val.get("checkpoints", [])
		var pos_salida := Vector2(circ["celda_meta"] as Vector2i) * 16.0 + Vector2(8.0, 8.0)
		var rot_salida := float(val.get("rotacion_salida", 0.0))
		if not cps.is_empty():
			var pos_cp0 := Vector2(cps[0] as Vector2i) * 16.0 + Vector2(8.0, 8.0)
			rot_salida = (pos_cp0 - pos_salida).angle()

		var mundo := Node2D.new()
		tree.root.add_child(mundo)
		ConstructorPista.construir_pista_suave(mundo, circ["celdas"], true)
		var car := ps_car.instantiate() as VehiculoAgente
		car.mostrar_sensores = false
		car.mostrar_estela = false
		car.set_physics_process(false)
		mundo.add_child(car)
		car.reiniciar_estado(pos_salida, rot_salida, cps.size())

		await tree.physics_frame
		await tree.physics_frame

		var space := mundo.get_world_2d().direct_space_state
		var shape := CircleShape2D.new()
		shape.radius = 2.2
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = shape
		q.collision_mask = 1
		q.transform = Transform2D(0.0, pos_salida)
		var overlap := not space.intersect_shape(q, 1).is_empty()

		car.call("_actualizar_sensores")
		var ray_frente := float(car.lecturas_sensores[5])
		if overlap or ray_frente <= 0.05:
			spawn_ok = false
			err_sp = "mapa_%02d overlap=%s ray5=%.3f" % [int(p.get("id")), str(overlap), ray_frente]
		mundo.queue_free()
		await tree.process_frame
		if not spawn_ok:
			break
	tracker.record("T2-F2-04", spawn_ok, "50/50 mapas tienen spawn libre de muro y rayo frontal > 0.05", err_sp)

	# T2-F2-05: Out-of-range ruta_para_id(0 / 51) safety
	var r0 := str(scr.call("ruta_para_id", 0))
	var r51 := str(scr.call("ruta_para_id", 51))
	var out_safe := (not ResourceLoader.exists("res://Assets/Presets_mapas/mapa_00.tres")) and (not ResourceLoader.exists("res://Assets/Presets_mapas/mapa_51.tres")) and (not r0.is_empty()) and (not r51.is_empty())
	tracker.record("T2-F2-05", out_safe, "ruta_para_id(0/51) es seguro y no existen mapa_00/mapa_51")


func _run_f3(tracker: RefCounted) -> void:
	var scr := H.cargar_script_dinamico(H.RUTA_PRESET_VEHICULO)
	if scr == null:
		for tid in ["T2-F3-01", "T2-F3-02", "T2-F3-03", "T2-F3-04", "T2-F3-05", "T2-F3-06"]:
			tracker.record(tid, false, "Falta script %s" % H.RUTA_PRESET_VEHICULO)
		return

	var make_valid := func() -> Resource:
		var v := scr.new() as Resource
		v.set("id", 1)
		v.set("clave", "val_v")
		v.set("nombre", "Valid Veh")
		v.set("categoria", "test")
		v.set("descripcion", "test")
		for k: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
			v.set(k, 0.50)
		return v

	# T2-F3-01: Negative attribute < 0.0
	var neg_ok := true
	for k: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		var v: Resource = make_valid.call()
		v.set(k, -0.01)
		if bool(v.call("es_valido")):
			neg_ok = false
	tracker.record("T2-F3-01", neg_ok, "PresetVehiculo rechaza -0.01 en cada uno de los 5 atributos")

	# T2-F3-02: Oversized attribute > 1.0
	var over_ok := true
	for k: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		var v: Resource = make_valid.call()
		v.set(k, 1.01)
		if bool(v.call("es_valido")):
			over_ok = false
	tracker.record("T2-F3-02", over_ok, "PresetVehiculo rechaza 1.01 en cada uno de los 5 atributos")

	# T2-F3-03: Non-finite attributes (NAN / INF / -INF)
	var inf_ok := true
	for pair in [["velocidad_maxima", NAN], ["aceleracion", INF], ["agarre", -INF]]:
		var v: Resource = make_valid.call()
		v.set(str(pair[0]), float(pair[1]))
		if bool(v.call("es_valido")):
			inf_ok = false
	tracker.record("T2-F3-03", inf_ok, "PresetVehiculo rechaza NAN, INF y -INF")

	# T2-F3-04: Unquantized float rejection
	var q_ok := true
	for pair in [["velocidad_maxima", 0.123], ["control", 0.505]]:
		var v: Resource = make_valid.call()
		v.set(str(pair[0]), float(pair[1]))
		if bool(v.call("es_valido")):
			q_ok = false
	tracker.record("T2-F3-04", q_ok, "PresetVehiculo rechaza floats sin cuantizacion 0.01 (0.123, 0.505)")

	# T2-F3-05: Empty clave or nombre
	var meta_ok := true
	for pair in [["clave", ""], ["clave", "  "], ["nombre", ""]]:
		var v: Resource = make_valid.call()
		v.set(str(pair[0]), str(pair[1]))
		if bool(v.call("es_valido")):
			meta_ok = false
	tracker.record("T2-F3-05", meta_ok, "PresetVehiculo rechaza clave o nombre vacio")

	# T2-F3-06: Out-of-range id (0, -5, 51)
	var id_ok := true
	for bad_id in [0, -5, 51]:
		var v: Resource = make_valid.call()
		v.set("id", bad_id)
		if bool(v.call("es_valido")):
			id_ok = false
	tracker.record("T2-F3-06", id_ok, "PresetVehiculo rechaza id fuera de 1..50 (0, -5, 51)")


func _run_f4(tree: SceneTree, tracker: RefCounted) -> void:
	var cv := H.cargar_vehiculo_presets_seguro()
	if not bool(cv["ok"]):
		for tid in ["T2-F4-01", "T2-F4-02", "T2-F4-03", "T2-F4-04", "T2-F4-05"]:
			tracker.record(tid, false, str(cv["error"]))
		return

	var vehs: Array = cv["presets"]
	var p_min := H.buscar_preset_vehiculo_extremo(vehs, "all_min")
	var p_max := H.buscar_preset_vehiculo_extremo(vehs, "all_max")
	var p_spd_nb := H.buscar_preset_vehiculo_extremo(vehs, "high_speed_low_grip_zero_brake")
	if p_spd_nb == null:
		p_spd_nb = H.buscar_preset_vehiculo_extremo(vehs, "high_speed_low_grip")

	# T2-F4-04: Exact 0.00 / 1.00 .tres round-trip
	var rt_ok := p_min != null and p_max != null
	if rt_ok:
		for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
			if not is_equal_approx(float(p_min.get(attr)), 0.0) or not is_equal_approx(float(p_max.get(attr)), 1.0):
				rt_ok = false
	tracker.record("T2-F4-04", rt_ok, "Round-trip .tres exacto para all-min (0.00) y all-max (1.00)")

	# T2-F4-05: DatosSimulacion sanitization of dirty preset dict
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	var san_ok := ds != null and p_max != null
	if san_ok:
		var orig_cfg: Array[Dictionary] = ds.config_vehiculos.duplicate(true)
		var dirty: Dictionary = H.perfil_desde_preset_vehiculo(p_max)
		dirty["velocidad_maxima"] = NAN
		dirty["aceleracion"] = 1.5
		dirty["frenado"] = -0.3
		ds.config_vehiculos[0] = dirty
		ds.sanitizar_config_vehiculos()
		for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
			var val := float(ds.config_vehiculos[0].get(attr, -1.0))
			if not is_finite(val) or val < 0.0 or val > 1.0:
				san_ok = false
		ds.config_vehiculos = orig_cfg
	tracker.record("T2-F4-05", san_ok, "DatosSimulacion.sanitizar_config_vehiculos() limpia NAN/1.5/-0.3 en diccionario de PresetVehiculo")

	# T2-F4-01..03 require M1 maps + nivel_10.tres
	var cm := H.cargar_mapa_presets_seguro()
	var c10 := H.cargar_nivel_ia_disco(10)
	if not bool(cm["ok"]) or not bool(c10["ok"]):
		var err_sim := str(cm.get("error", "")) if not bool(cm["ok"]) else str(c10.get("error", ""))
		for tid in ["T2-F4-01", "T2-F4-02", "T2-F4-03"]:
			tracker.record(tid, false, err_sim)
		return

	var mapas: Array = cm["presets"]
	var red10 := c10["red"] as RedNeuronal

	# Longest map (max axis length) & tightest 1x1 / sharp curve map
	var longest_mp: Resource = mapas[0] as Resource
	var max_eje_len := -1
	var sharp_mp: Resource = mapas[0] as Resource
	var min_cos_best := 2.0
	for mp_var in mapas:
		var mp := mp_var as Resource
		var circ := H.circuito_desde_mapa_preset(mp)
		var eje: Array = (circ["validacion"] as Dictionary).get("eje_central", [])
		if eje.size() > max_eje_len:
			max_eje_len = eje.size()
			longest_mp = mp
		var mc := H.estimar_curva_min_cos(eje)
		if int(mp.get("grosor_celdas")) == 1 or mc < min_cos_best:
			if int(mp.get("grosor_celdas")) == 1 and int(sharp_mp.get("grosor_celdas")) != 1:
				sharp_mp = mp
				min_cos_best = mc
			elif (int(mp.get("grosor_celdas")) == 1) == (int(sharp_mp.get("grosor_celdas")) == 1) and mc < min_cos_best:
				sharp_mp = mp
				min_cos_best = mc

	# T2-F4-01: all-min tick budget >= 4200 on longest map
	if p_min == null:
		tracker.record("T2-F4-01", false, "Falta preset all-min")
	else:
		var r1 := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(longest_mp), [{"red": red10, "perfil": H.perfil_desde_preset_vehiculo(p_min)}], H.TICKS_EVAL_COMPLETA)
		var d1: Dictionary = r1[0]
		tracker.record(
			"T2-F4-01",
			bool(d1["completado"]),
			"all-min (0.00x5) completa pista mas larga dentro de 4200 ticks sin atascarse",
			"mapa_%02d eje=%d v=%d cp=%d motivo=%s" % [int(longest_mp.get("id")), max_eje_len, int(d1["vueltas"]), int(d1["checkpoints"]), str(d1["motivo"])]
		)

	# T2-F4-02: all-max high-speed cornering on 1x1 / sharp curve map
	if p_max == null:
		tracker.record("T2-F4-02", false, "Falta preset all-max")
	else:
		var r2 := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(sharp_mp), [{"red": red10, "perfil": H.perfil_desde_preset_vehiculo(p_max)}], H.TICKS_EVAL_COMPLETA)
		var d2: Dictionary = r2[0]
		tracker.record(
			"T2-F4-02",
			bool(d2["completado"]),
			"all-max (1.00x5) completa pista estrecha/cerrada sin chocar ni tunelar muros",
			"mapa_%02d g=%d v=%d cp=%d motivo=%s" % [int(sharp_mp.get("id")), int(sharp_mp.get("grosor_celdas")), int(d2["vueltas"]), int(d2["checkpoints"]), str(d2["motivo"])]
		)

	# T2-F4-03: high-speed / low-grip / zero-brake stability
	if p_spd_nb == null:
		tracker.record("T2-F4-03", false, "Falta preset alta velocidad / bajo agarre")
	else:
		var perfil_nb := H.perfil_desde_preset_vehiculo(p_spd_nb)
		var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
		var car_t := ps_car.instantiate() as VehiculoAgente
		car_t.configurar(perfil_nb)
		var fren_esperado := lerpf(75.0, 310.0, clampf(float(perfil_nb.get("frenado", 0.0)), 0.0, 1.0))
		var fren_ok: bool = (
			is_finite(car_t.tasa_frenado)
			and is_equal_approx(car_t.tasa_frenado, fren_esperado)
			and float(perfil_nb.get("velocidad_maxima", 0.0)) >= 0.90
			and float(perfil_nb.get("agarre", 1.0)) <= 0.15
			and float(perfil_nb.get("frenado", 1.0)) <= 0.10
		)
		car_t.free()
		var mp_ref := H.buscar_mapa_por_grosor(mapas, 3)
		if mp_ref == null:
			mp_ref = mapas[0] as Resource
		var r3 := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp_ref), [{"red": red10, "perfil": perfil_nb}], H.TICKS_EVAL_COMPLETA)
		var d3: Dictionary = r3[0]
		tracker.record(
			"T2-F4-03",
			fren_ok and bool(d3["completado"]),
			"Vehiculo alta vel/bajo agarre/bajo freno mantiene estabilidad y completa vuelta",
			"veh=%02d mapa=%02d v=%d cp=%d motivo=%s" % [int(p_spd_nb.get("id")), int(mp_ref.get("id")), int(d3["vueltas"]), int(d3["checkpoints"]), str(d3["motivo"])]
		)


func _run_f5(tree: SceneTree, tracker: RefCounted) -> void:
	# T2-F5-01: Extreme finite inputs (+-1e6)
	var red := RedNeuronal.new()
	red.inicializar_aleatorio(777, 1.5)
	var e_neg := PackedFloat64Array()
	var e_pos := PackedFloat64Array()
	e_neg.resize(18)
	e_pos.resize(18)
	e_neg.fill(-1e6)
	e_pos.fill(1e6)
	var s_neg := red.evaluar(e_neg)
	var s_pos := red.evaluar(e_pos)
	var ext_ok := s_neg.size() == 2 and s_pos.size() == 2
	for v in [s_neg[0], s_neg[1], s_pos[0], s_pos[1]]:
		if not is_finite(v) or v < -1.0 or v > 1.0:
			ext_ok = false
	tracker.record("T2-F5-01", ext_ok, "RedNeuronal.evaluar() mantiene salidas finitas en [-1, 1] ante entradas +-1e6")

	# T2-F5-02: NAN/INF/wrong-length inputs
	var nan_arr := PackedFloat64Array()
	nan_arr.resize(18)
	for i in range(18):
		nan_arr[i] = NAN if (i % 3 == 0) else (INF if (i % 3 == 1) else -INF)
	var long_arr := PackedFloat64Array()
	long_arr.resize(30)
	long_arr.fill(0.5)
	var bad_ok := true
	for inp: PackedFloat64Array in [nan_arr, PackedFloat64Array(), long_arr]:
		var out := red.evaluar(inp)
		if out.size() != 2 or not is_finite(out[0]) or not is_finite(out[1]) or out[0] < -1.0 or out[0] > 1.0 or out[1] < -1.0 or out[1] > 1.0:
			bad_ok = false
	tracker.record("T2-F5-02", bad_ok, "RedNeuronal.evaluar() sanitiza NAN, INF, array vacio y longitud 30")

	# T2-F5-03: Boundary weights +-10.0 & mutation clamp
	var red_b := RedNeuronal.new()
	red_b.pesos_oculta.fill(10.0)
	red_b.sesgos_oculta.fill(-10.0)
	red_b.pesos_salida.fill(10.0)
	red_b.sesgos_salida.fill(-10.0)
	var out_b := red_b.evaluar(long_arr.slice(0, 18))
	var rng_m := RandomNumberGenerator.new()
	rng_m.seed = 999
	red_b.mutar(1.0, 5.0, rng_m)
	var rg := H.verificar_genes_en_rango(red_b, -10.0, 10.0)
	tracker.record(
		"T2-F5-03",
		is_finite(out_b[0]) and is_finite(out_b[1]) and bool(rg["ok"]),
		"Pesos extremos +-10.0 evaluan sin overflow y mutar(1.0, 5.0) recorta en [-10, 10]",
		str(rg.get("error", ""))
	)

	# T2-F5-04: Pure-neural tamper check (behavioral)
	var mundo := Node2D.new()
	mundo.name = "T2F5Tamper"
	tree.root.add_child(mundo)
	var muro := StaticBody2D.new()
	muro.collision_layer = 1
	muro.collision_mask = 0
	var col_s := CollisionShape2D.new()
	var rect_s := RectangleShape2D.new()
	rect_s.size = Vector2(20.0, 200.0)
	col_s.shape = rect_s
	muro.position = Vector2(30.0, 0.0)
	muro.add_child(col_s)
	mundo.add_child(muro)

	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var car := ps_car.instantiate() as VehiculoAgente
	car.mostrar_sensores = false
	car.mostrar_estela = false
	mundo.add_child(car)
	car.configurar({"nombre": "Tamper", "es_humano": false, "velocidad_maxima": 1.0, "aceleracion": 1.0})
	car.cerebro = null
	car.reiniciar_estado(Vector2.ZERO, 0.0, 0)

	for _t in range(20):
		await tree.physics_frame
	var motionless_ok := car.global_position.length() < 0.01 and is_zero_approx(car.ultima_aceleracion_ia) and is_zero_approx(car.ultimo_giro_ia) and not car.esta_chocado

	car.cerebro = H.crear_mock_cerebro_constante(1.0, 0.0)
	for _t in range(60):
		await tree.physics_frame
		if car.esta_chocado:
			break
	var crash_ok := car.esta_chocado and car.motivo_choque == "Chocado"
	mundo.queue_free()
	await tree.process_frame
	tracker.record(
		"T2-F5-04",
		motionless_ok and crash_ok,
		"Sin hacks en VehiculoAgente: cerebro=null no mueve y MockCerebro(1,0) choca directo contra muro",
		"motionless=%s crash=%s" % [str(motionless_ok), str(crash_ok)]
	)

	# T2-F5-05: Pure-neural source integrity check
	var src_txt := FileAccess.get_file_as_string(H.RUTA_VEHICULO_SCRIPT)
	var cmd_body := _extraer_funcion_gd(src_txt, "func _obtener_comandos")
	var phys_body := _extraer_funcion_gd(src_txt, "func _physics_process")
	var src_ok := (
		not cmd_body.is_empty()
		and not phys_body.is_empty()
		and cmd_body.contains("cerebro.evaluar(")
		and not cmd_body.contains("lecturas_sensores")
		and not cmd_body.contains("_rayos")
		and not cmd_body.contains("rayo")
		and not cmd_body.contains("ultimas_entradas_ia")
		and not cmd_body.contains("entradas_ia[")
		and not cmd_body.contains("entradas_eval[")
		and not phys_body.contains("lecturas_sensores")
		and not phys_body.contains("rayo")
	)
	tracker.record("T2-F5-05", src_ok, "vehiculo_agente.gd delega conduccion 100% a cerebro.evaluar() sin logica hardcodeada")


func _extraer_funcion_gd(src: String, firma: String) -> String:
	var firma_con_paren := firma + "("
	var idx_inicio := -1
	if src.begins_with(firma_con_paren):
		idx_inicio = 0
	else:
		var idx := src.find("\n" + firma_con_paren)
		if idx != -1:
			idx_inicio = idx + 1
	if idx_inicio < 0:
		return ""
	var buscar_desde := idx_inicio + firma_con_paren.length()
	var idx_func := src.find("\nfunc ", buscar_desde)
	var idx_static := src.find("\nstatic func ", buscar_desde)
	var idx_fin := src.length()
	if idx_func >= 0:
		idx_fin = mini(idx_fin, idx_func)
	if idx_static >= 0:
		idx_fin = mini(idx_fin, idx_static)
	return src.substr(idx_inicio, idx_fin - idx_inicio)


func _run_f6(tree: SceneTree, tracker: RefCounted) -> void:
	var c10 := H.cargar_nivel_ia_disco(10)
	if not bool(c10["ok"]):
		for tid in ["T2-F6-01", "T2-F6-02", "T2-F6-03", "T2-F6-04", "T2-F6-05"]:
			tracker.record(tid, false, str(c10["error"]))
		return
	var red10 := c10["red"] as RedNeuronal

	# T2-F6-03: Peninsular / dead-end spur avoidance (verified EntrenadorGenetico circuits)
	var p_vel := H.perfil_desde_arquetipo_oficial("Velocista")
	var pen_ok := true
	var det_pen := ""
	for circ in [
		EntrenadorGenetico.crear_circuito_espolon_agudo(),
		EntrenadorGenetico.crear_circuito_lazo_peninsula(),
		EntrenadorGenetico.crear_circuito_horquilla_espolon_izq(),
	]:
		var res_p := await H.evaluar_lote_en_mapa(tree, circ, [{"red": red10, "perfil": p_vel}], H.TICKS_EVAL_COMPLETA)
		var rp: Dictionary = res_p[0]
		if not bool(rp["completado"]):
			pen_ok = false
			det_pen += "%s(v=%d cp=%d %s); " % [str(circ["clave"]), int(rp["vueltas"]), int(rp["checkpoints"]), str(rp["motivo"])]
	tracker.record("T2-F6-03", pen_ok, "nivel_10.tres + Velocista evita espolones/peninsulas y completa las 3 pistas trampa", det_pen)

	# T2-F6-04: Horquilla Tecnica + all-max active braking
	var p_all_max := {"velocidad_maxima": 1.0, "aceleracion": 1.0, "frenado": 1.0, "control": 1.0, "agarre": 1.0, "nivel_ia": 10, "es_humano": false}
	var c_horq := H.circuito_desde_arquetipo(ArquetiposPista.HORQUILLA_TECNICA)
	var r_horq := await H.evaluar_lote_en_mapa(tree, c_horq, [{"red": red10, "perfil": p_all_max}], H.TICKS_EVAL_BENCH)
	var dh: Dictionary = r_horq[0]
	tracker.record(
		"T2-F6-04",
		bool(dh["completado"]) and int(dh["ticks_frenado"]) > 0,
		"nivel_10.tres + all-max frena activamente y completa Horquilla Tecnica sin chocar",
		"v=%d cp=%d frenado=%d motivo=%s" % [int(dh["vueltas"]), int(dh["checkpoints"]), int(dh["ticks_frenado"]), str(dh["motivo"])]
	)

	# T2-F6-01, T2-F6-02, T2-F6-05 need M1 & M2
	var cm := H.cargar_mapa_presets_seguro()
	if not bool(cm["ok"]):
		tracker.record("T2-F6-01", false, str(cm["error"]))
		tracker.record("T2-F6-02", false, str(cm["error"]))
		tracker.record("T2-F6-05", false, str(cm["error"]))
		return
	var mapas: Array = cm["presets"]

	# T2-F6-01: 1x1 sharp curve + Velocista
	var mp1 := H.buscar_mapa_por_grosor(mapas, 1)
	if mp1 == null:
		tracker.record("T2-F6-01", false, "Falta MapaPreset 1x1")
	else:
		var best1 := mp1
		var min_c := 2.0
		for mv in mapas:
			var m := mv as Resource
			if int(m.get("grosor_celdas")) == 1:
				var c_d := H.circuito_desde_mapa_preset(m)
				var mc := H.estimar_curva_min_cos((c_d["validacion"] as Dictionary).get("eje_central", []))
				if mc < min_c:
					min_c = mc
					best1 = m
		var res1 := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(best1), [{"red": red10, "perfil": p_vel}], H.TICKS_EVAL_COMPLETA)
		var d1: Dictionary = res1[0]
		tracker.record("T2-F6-01", bool(d1["completado"]), "nivel_10.tres + Velocista completa MapaPreset 1x1 cerrado", "mapa_%02d v=%d cp=%d %s" % [int(best1.get("id")), int(d1["vueltas"]), int(d1["checkpoints"]), str(d1["motivo"])])

	# T2-F6-02: 7x7 wide track + all-min
	var mp7 := H.buscar_mapa_por_grosor(mapas, 7)
	var cv := H.cargar_vehiculo_presets_seguro()
	var p_min_res := H.buscar_preset_vehiculo_extremo(cv["presets"], "all_min") if bool(cv["ok"]) else null
	if mp7 == null or p_min_res == null:
		tracker.record("T2-F6-02", false, "Falta MapaPreset 7x7 o PresetVehiculo all-min")
	else:
		var res7 := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp7), [{"red": red10, "perfil": H.perfil_desde_preset_vehiculo(p_min_res)}], H.TICKS_EVAL_COMPLETA)
		var d7: Dictionary = res7[0]
		tracker.record("T2-F6-02", bool(d7["completado"]), "nivel_10.tres + all-min completa MapaPreset 7x7", "mapa_%02d v=%d cp=%d %s" % [int(mp7.get("id")), int(d7["vueltas"]), int(d7["checkpoints"]), str(d7["motivo"])])

	# T2-F6-05: Viewport resolution invariance on MapaPreset (1280x720 vs 1920x1080, 60 ticks)
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	var mp3 := H.buscar_mapa_por_grosor(mapas, 3)
	if mp3 == null:
		mp3 = mapas[0] as Resource
	if ds == null:
		tracker.record("T2-F6-05", false, "Falta DatosSimulacion")
		return
	var cfg_orig: Array[Dictionary] = ds.config_vehiculos.duplicate(true)
	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_mapa_preset(mp3))
	ds.restaurar_config_vehiculos_defecto()
	ds.config_vehiculos[0]["nivel_ia"] = 10
	ds.config_vehiculos[0]["es_humano"] = false

	var snaps := {}
	for res_vp: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var vp := SubViewport.new()
		vp.size = res_vp
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		tree.root.add_child(vp)
		var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
		vp.add_child(vista)
		var coches: Array = vista.call("obtener_vehiculos")
		for cv_i in coches:
			(cv_i as Node).set_physics_process(false)
		for _f in range(4):
			await tree.process_frame
		await tree.physics_frame
		await tree.physics_frame
		var c0 := coches[0] as VehiculoAgente
		c0.set_physics_process(true)
		for _t in range(60):
			await tree.physics_frame
		c0.set_physics_process(false)
		snaps[res_vp] = {"pos": c0.position, "sens": c0.lecturas_sensores.duplicate()}
		vp.queue_free()
		await tree.process_frame
		await tree.process_frame

	ds.limpiar_pista()
	ds.config_vehiculos = cfg_orig
	var s_720: Dictionary = snaps[Vector2i(1280, 720)]
	var s_1080: Dictionary = snaps[Vector2i(1920, 1080)]
	var diff_pos := (s_720["pos"] as Vector2).distance_to(s_1080["pos"] as Vector2)
	var max_sens_d := 0.0
	for k in range(14):
		max_sens_d = maxf(max_sens_d, absf(float((s_720["sens"] as PackedFloat64Array)[k]) - float((s_1080["sens"] as PackedFloat64Array)[k])))
	tracker.record("T2-F6-05", diff_pos < 0.01 and max_sens_d < 0.01, "Invarianza de SubViewport 1280x720 vs 1920x1080 sobre MapaPreset (60 ticks)", "diff_pos=%.5f diff_sens=%.5f" % [diff_pos, max_sens_d])


func _run_f7(tree: SceneTree, tracker: RefCounted) -> void:
	var recursos: Array[CerebroEntrenado] = []
	var redes: Array[RedNeuronal] = []
	var carga_ok := true
	var err_c := ""
	for niv in range(1, 11):
		var c := H.cargar_nivel_ia_disco(niv)
		if not bool(c["ok"]):
			carga_ok = false
			err_c = str(c["error"])
			break
		recursos.append(c["recurso"] as CerebroEntrenado)
		redes.append(c["red"] as RedNeuronal)

	# T2-F7-01: Strict gene range [-10.0, 10.0] across all 1,700 values
	var rg_ok := carga_ok
	var err_rg := err_c
	if rg_ok:
		for i in range(10):
			var rg := H.verificar_genes_en_rango(recursos[i], -10.0, 10.0)
			if not bool(rg["ok"]):
				rg_ok = false
				err_rg = "nivel_%02d: %s" % [i + 1, str(rg["error"])]
				break
	tracker.record("T2-F7-01", rg_ok, "100% de los 1,700 genes en nivel_01..10.tres estan en [-10.0, 10.0]", err_rg)

	# T2-F7-02: CerebroEntrenado.es_valido() negative checks
	var neg_cer_ok := true
	var c_bad0 := CerebroEntrenado.new()
	c_bad0.nivel = 0
	if c_bad0.es_valido():
		neg_cer_ok = false
	var c_bad11 := CerebroEntrenado.new()
	c_bad11.nivel = 11
	if c_bad11.es_valido():
		neg_cer_ok = false
	var c_bad_in := CerebroEntrenado.new()
	c_bad_in.num_entradas = 17
	if c_bad_in.es_valido():
		neg_cer_ok = false
	var c_bad_sz := CerebroEntrenado.new()
	c_bad_sz.pesos_oculta.resize(143)
	if c_bad_sz.es_valido():
		neg_cer_ok = false
	var c_bad_nan := CerebroEntrenado.new()
	c_bad_nan.sesgos_salida[0] = NAN
	if c_bad_nan.es_valido():
		neg_cer_ok = false
	var c_bad_inf := CerebroEntrenado.new()
	c_bad_inf.sesgos_salida[1] = INF
	if c_bad_inf.es_valido():
		neg_cer_ok = false
	tracker.record("T2-F7-02", neg_cer_ok, "CerebroEntrenado.es_valido() rechaza nivel=0/11, entrada!=18, tam!=144 y NAN/INF")

	if not carga_ok:
		for tid in ["T2-F7-03", "T2-F7-04", "T2-F7-05"]:
			tracker.record(tid, false, err_c)
		return

	# T2-F7-04: No adjacent level clones
	var adj_ok := true
	var err_adj := ""
	for k in range(9):
		var d := H.distancia_l1_redes(redes[k], redes[k + 1])
		if d < 0.05:
			adj_ok = false
			err_adj = "nivel_%02d vs %02d L1=%.4f" % [k + 1, k + 2, d]
			break
	tracker.record("T2-F7-04", adj_ok, "Ningun par adyacente nivel_k / nivel_{k+1} es clon (L1 >= 0.05)", err_adj)

	# T2-F7-03 & T2-F7-05: Evaluate N1, N3, N5, N7, N9, N10 on official + sampled benchmark tracks
	var perfil_070 := {"velocidad_maxima": 0.70, "aceleracion": 0.70, "frenado": 0.70, "control": 0.70, "agarre": 0.70, "es_humano": false}
	var pistas_eval: Array[Dictionary] = [
		H.circuito_desde_arquetipo(ArquetiposPista.OVALO_CLASICO),
		H.circuito_desde_arquetipo(ArquetiposPista.S_ENLAZADAS),
		H.circuito_desde_arquetipo(ArquetiposPista.HORQUILLA_TECNICA),
	]
	var eval_idx := [0, 2, 4, 6, 8, 9] # N1, N3, N5, N7, N9, N10
	var comp_cnt: Array[int] = [0, 0, 0, 0, 0, 0]
	var cps_cnt: Array[int] = [0, 0, 0, 0, 0, 0]
	for p_circ in pistas_eval:
		var entradas: Array = []
		for idx_n in eval_idx:
			entradas.append({"red": redes[idx_n], "perfil": perfil_070})
		var res_e := await H.evaluar_lote_en_mapa(tree, p_circ, entradas, H.TICKS_EVAL_BENCH)
		for k in range(eval_idx.size()):
			if bool(res_e[k]["completado"]):
				comp_cnt[k] += 1
			cps_cnt[k] += int(res_e[k]["checkpoints"])

	tracker.record(
		"T2-F7-03",
		comp_cnt[0] < pistas_eval.size() and (comp_cnt[0] < comp_cnt[2] or cps_cnt[0] < cps_cnt[2]),
		"Nivel 1 es genuinamente novato (< Nivel 5 y < 100%% de completitud)",
		"N1(comp=%d,cp=%d) N5(comp=%d,cp=%d)" % [comp_cnt[0], cps_cnt[0], comp_cnt[2], cps_cnt[2]]
	)

	var no_collapse: bool = cps_cnt[2] > 0 and cps_cnt[3] > 0 and cps_cnt[4] > 0 and cps_cnt[5] > 0
	var trajectory_ok: bool = cps_cnt[0] < cps_cnt[2] and cps_cnt[2] <= cps_cnt[4] and cps_cnt[3] <= cps_cnt[5] and comp_cnt[5] == pistas_eval.size()
	tracker.record(
		"T2-F7-05",
		no_collapse and trajectory_ok,
		"Niveles intermedios (N5..N9) no colapsan y progresan hacia N10",
		"cps[N1,N3,N5,N7,N9,N10]=%s comp=%s" % [str(cps_cnt), str(comp_cnt)]
	)


func _run_f8(tree: SceneTree, tracker: RefCounted) -> void:
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	# T2-F8-01: Vista 2 official archetypes exact waypoint constants untouched
	var lista := ArquetiposPista.obtener_lista()
	var w_ok := (
		lista.size() == 3
		and ArquetiposPista.WAYPOINTS_OVALO.size() == 13
		and ArquetiposPista.WAYPOINTS_S_ENLAZADAS.size() == 17
		and ArquetiposPista.WAYPOINTS_HORQUILLA.size() == 13
	)
	tracker.record("T2-F8-01", w_ok, "ArquetiposPista oficiales mantienen los 3 arquetipos y waypoints exactos")

	# T2-F8-02: Vista 3 official archetypes exact dictionary untouched
	var a_ok: bool = ds != null and (
		(ds.ORDEN_ARQUETIPOS as Array).size() == 4
		and is_equal_approx(float(ds.ARQUETIPOS_VEHICULO["Equilibrado"]["velocidad_maxima"]), 0.50)
		and is_equal_approx(float(ds.ARQUETIPOS_VEHICULO["Velocista"]["velocidad_maxima"]), 0.95)
		and is_equal_approx(float(ds.ARQUETIPOS_VEHICULO["Drift"]["agarre"]), 0.25)
		and is_equal_approx(float(ds.ARQUETIPOS_VEHICULO["Técnico"]["frenado"]), 0.90)
	)
	tracker.record("T2-F8-02", a_ok, "DatosSimulacion.ARQUETIPOS_VEHICULO mantiene intactos los 4 perfiles oficiales")

	# T2-F8-03: DatosSimulacion clamping boundaries
	var clamp_ok: bool = ds != null and (
		is_equal_approx(float(ds.call("sanitizar_normalizado", -5.0)), 0.0)
		and is_equal_approx(float(ds.call("sanitizar_normalizado", 5.0)), 1.0)
		and is_equal_approx(float(ds.call("sanitizar_normalizado", NAN, 0.5)), 0.5)
		and int(ds.call("sanitizar_nivel_ia", 0)) == 1
		and int(ds.call("sanitizar_nivel_ia", 11)) == 10
		and int(ds.call("sanitizar_nivel_ia", NAN, 5)) == 5
	)
	tracker.record("T2-F8-03", clamp_ok, "DatosSimulacion sanitiza limites extremos (-5, 5, NAN, nivel 0/11)")

	# T2-F8-04: Safe script loading (no auto-train side effect on .tres hashes)
	var hashes_antes: Array[String] = []
	for niv in range(1, 11):
		var ruta_n := CerebroEntrenado.ruta_para_nivel(niv)
		hashes_antes.append(FileAccess.get_sha256(ruta_n) if FileAccess.file_exists(ruta_n) else "")
	var scr_gen := H.cargar_script_dinamico(H.RUTA_ENTRENADOR_GENETICO)
	var scr_mas := H.cargar_script_dinamico(H.RUTA_ENTRENADOR_MASIVO)
	if scr_gen != null:
		var inst_g: Variant = scr_gen.new()
		if inst_g is Object and not (inst_g is RefCounted):
			(inst_g as Object).free()
	var mas_ok := scr_mas != null
	if mas_ok:
		var inst_m: Variant = scr_mas.new()
		if inst_m is Object and not (inst_m is RefCounted):
			(inst_m as Object).free()
	var hashes_ok := true
	for niv in range(1, 11):
		var ruta_n := CerebroEntrenado.ruta_para_nivel(niv)
		var h_desp := FileAccess.get_sha256(ruta_n) if FileAccess.file_exists(ruta_n) else ""
		if h_desp != hashes_antes[niv - 1]:
			hashes_ok = false
	tracker.record(
		"T2-F8-04",
		scr_gen != null and mas_ok and hashes_ok,
		"Cargar EntrenadorGenetico.gd y EntrenadorMasivo.gd no dispara entrenamiento ni altera .tres",
		"EntrenadorMasivo=%s hashes_intactos=%s" % [str(mas_ok), str(hashes_ok)]
	)

	# T2-F8-05: No .agents/teamwork/ pollution in project working dir
	var poll_exists := DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://.agents/teamwork"))
	tracker.record("T2-F8-05", not poll_exists, "No existe contaminacion .agents/teamwork dentro del repositorio")
