extends RefCounted

## Tier 3 — Pairwise Cross-Feature Integration Tests (10 tests).

const H := preload("res://tests/e2e/e2e_helpers.gd")


func run(tree: SceneTree, tracker: RefCounted) -> void:
	await _t3_01_mapa_generador_constructor(tree, tracker)
	await _t3_02_mapa_datos_vista_carrera(tree, tracker)
	_t3_03_vehiculo_datos_agente(tree, tracker)
	await _t3_04_vehiculo_vista3_datos(tree, tracker)
	await _t3_05_cerebro_red_agente_visor(tree, tracker)
	await _t3_06_matriz_ortogonal_5x5(tree, tracker)
	await _t3_07_carrera_heterogenea_capa2(tree, tracker)
	_t3_08_entrenador_masivo_contrato(tracker)
	await _t3_09_sanitizacion_corrupta_vista4(tree, tracker)
	await _t3_10_escala_velocidad_vista4(tree, tracker)


func _t3_01_mapa_generador_constructor(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	if not bool(cm["ok"]):
		tracker.record("T3-01", false, str(cm["error"]))
		return
	var mapas: Array = cm["presets"]
	var ok := true
	var det := ""
	for g in [1, 2, 3, 5, 7]:
		var mp := H.buscar_mapa_por_grosor(mapas, g)
		if mp == null:
			ok = false
			det += "falta g%d; " % g
			continue
		var circ := H.circuito_desde_mapa_preset(mp)
		var val: Dictionary = circ["validacion"]
		var cps: Array = val.get("checkpoints", [])
		var eje: Array = val.get("eje_central", [])
		var radios: Array = val.get("radios_eje", [])
		var mundo := Node2D.new()
		tree.root.add_child(mundo)
		ConstructorPista.construir_pista_suave(mundo, circ["celdas"], true)
		var muros := mundo.get_node_or_null("MurosPasto") as StaticBody2D
		var cp_ok := bool(val.get("valido", false)) and cps.size() >= 3 and eje.size() >= 8 and radios.size() == eje.size()
		var ancho := float(circ.get("ancho_pista", 48.0))
		for cp_c in cps:
			var idx := eje.find(cp_c)
			var r_loc := float(radios[idx]) if idx >= 0 and idx < radios.size() else 0.0
			var r_cp := clampf(maxf(r_loc, ancho * 0.5) + 2.0, 16.0, 48.0)
			if r_cp < 16.0 or r_cp > 48.0:
				cp_ok = false
		if muros == null or muros.collision_layer != 1 or not cp_ok:
			ok = false
			det += "g%d fallo; " % g
		mundo.queue_free()
	await tree.process_frame
	tracker.record("T3-01", ok, "MapaPreset x GeneradorCheckpoints x ConstructorPista en grosores 1,2,3,5,7", det)


func _t3_02_mapa_datos_vista_carrera(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cm["ok"]) or ds == null:
		tracker.record("T3-02", false, str(cm.get("error", "Falta DatosSimulacion")))
		return
	var mp := H.buscar_mapa_por_grosor(cm["presets"], 3)
	if mp == null:
		mp = cm["presets"][0] as Resource
	var circ := H.circuito_desde_mapa_preset(mp)
	H.cargar_pista_en_datos_simulacion(ds, circ)
	ds.restaurar_config_vehiculos_defecto()

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	var coches: Array = vista.call("obtener_vehiculos")
	for c in coches:
		(c as Node).set_physics_process(false)
	for _f in range(3):
		await tree.process_frame

	var pista_vis: Node2D = vista.get("pista_visual")
	var muros := pista_vis.get_node_or_null("MurosPasto") as StaticBody2D if pista_vis != null else null
	var bandera: Sprite2D = vista.get("bandera_meta")
	var cps: Array = vista.call("obtener_checkpoints")
	var pos_cp0: Vector2 = Vector2((ds.ruta_checkpoints[0] as Vector2i)) * 16.0 + Vector2(8.0, 8.0)
	var dir_cp0: Vector2 = (pos_cp0 - (ds.posicion_salida as Vector2)).normalized()
	var rot_ok := coches.size() == 3
	for c_var in coches:
		var c := c_var as VehiculoAgente
		if Vector2.RIGHT.rotated(c.rotation).dot(dir_cp0) < 0.99:
			rot_ok = false
	var ok: bool = (
		not bool(vista.call("usando_circuito_fallback"))
		and muros != null and muros.collision_layer == 1
		and bandera != null and bandera.position.distance_to(ds.posicion_salida as Vector2) < 1.0
		and cps.size() == ds.ruta_checkpoints.size()
		and rot_ok
	)
	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record("T3-02", ok, "MapaPreset x DatosSimulacion x VistaCarreraUI construye pista, bandera y 3 coches hacia CP0")


func _t3_03_vehiculo_datos_agente(tree: SceneTree, tracker: RefCounted) -> void:
	var cv := H.cargar_vehiculo_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cv["ok"]) or ds == null:
		tracker.record("T3-03", false, str(cv.get("error", "Falta DatosSimulacion")))
		return
	var vehs: Array = cv["presets"]
	var p_min := H.buscar_preset_vehiculo_extremo(vehs, "all_min")
	var p_max := H.buscar_preset_vehiculo_extremo(vehs, "all_max")
	var p_mid := vehs[mini(24, vehs.size() - 1)] as Resource
	if p_min == null or p_max == null:
		tracker.record("T3-03", false, "Faltan extremos all_min/all_max en PresetVehiculo")
		return

	var orig: Array[Dictionary] = ds.config_vehiculos.duplicate(true)
	var nuevos: Array[Dictionary] = [
		H.perfil_desde_preset_vehiculo(p_min),
		H.perfil_desde_preset_vehiculo(p_max),
		H.perfil_desde_preset_vehiculo(p_mid),
	]
	ds.config_vehiculos = nuevos
	ds.sanitizar_config_vehiculos()

	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var c_min := ps_car.instantiate() as VehiculoAgente
	var c_max := ps_car.instantiate() as VehiculoAgente
	c_min.configurar(ds.config_vehiculos[0])
	c_max.configurar(ds.config_vehiculos[1])

	var ok := (
		str(ds.config_vehiculos[0]["arquetipo"]) == DatosSimulacion.ARQUETIPO_PERSONALIZADO
		and str(ds.config_vehiculos[1]["arquetipo"]) == DatosSimulacion.ARQUETIPO_PERSONALIZADO
		and is_equal_approx(c_min.vel_max, 65.0)
		and is_equal_approx(c_min.factor_agarre, 2.0)
		and is_equal_approx(c_max.vel_max, 180.0)
		and is_equal_approx(c_max.vel_rotacion, 5.2)
	)
	c_min.free()
	c_max.free()
	ds.config_vehiculos = orig
	tracker.record("T3-03", ok, "PresetVehiculo x DatosSimulacion x VehiculoAgente mapea extremos y Personalizado")


func _t3_04_vehiculo_vista3_datos(tree: SceneTree, tracker: RefCounted) -> void:
	var cv := H.cargar_vehiculo_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cv["ok"]) or ds == null:
		tracker.record("T3-04", false, str(cv.get("error", "Falta DatosSimulacion")))
		return
	var p_grip := H.buscar_preset_vehiculo_extremo(cv["presets"], "high_grip_low_speed")
	if p_grip == null:
		p_grip = cv["presets"][0] as Resource

	var orig_vel_arq := float(DatosSimulacion.ARQUETIPOS_VEHICULO["Velocista"]["velocidad_maxima"])
	ds.restaurar_config_vehiculos_defecto()

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	tree.root.add_child(vp)
	var cfg_ui := (ResourceLoader.load(H.RUTA_CONFIG_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(cfg_ui)
	for _f in range(3):
		await tree.process_frame

	cfg_ui.call("aplicar_arquetipo", 0, "Velocista")
	var ctrls: Array = cfg_ui.get("_controles_tarjetas")
	var sliders0: Dictionary = (ctrls[0] as Dictionary)["sliders"]
	for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		(sliders0[attr] as HSlider).value = float(p_grip.get(attr))
	await tree.process_frame

	var ok := is_equal_approx(float(DatosSimulacion.ARQUETIPOS_VEHICULO["Velocista"]["velocidad_maxima"]), orig_vel_arq)
	for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		if not is_equal_approx(float(ds.config_vehiculos[0][attr]), float(p_grip.get(attr))):
			ok = false
	if str(ds.config_vehiculos[0]["arquetipo"]) != DatosSimulacion.ARQUETIPO_PERSONALIZADO:
		ok = false

	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record("T3-04", ok, "PresetVehiculo x ConfiguracionCarreraUI x DatosSimulacion actualiza sliders sin mutar ARQUETIPOS_VEHICULO")


func _t3_05_cerebro_red_agente_visor(tree: SceneTree, tracker: RefCounted) -> void:
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if ds == null:
		tracker.record("T3-05", false, "Falta DatosSimulacion")
		return
	for niv in [1, 5, 10]:
		var chk := H.cargar_nivel_ia_disco(niv)
		if not bool(chk["ok"]):
			tracker.record("T3-05", false, str(chk["error"]))
			return

	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_arquetipo(ArquetiposPista.OVALO_CLASICO))
	ds.restaurar_config_vehiculos_defecto()
	ds.config_vehiculos[0]["nivel_ia"] = 1
	ds.config_vehiculos[1]["nivel_ia"] = 5
	ds.config_vehiculos[2]["nivel_ia"] = 10
	for i in range(3):
		ds.config_vehiculos[i]["es_humano"] = false

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	for _f in range(3):
		await tree.process_frame
	for _t in range(30):
		await tree.physics_frame
	await tree.process_frame

	var coches: Array = vista.call("obtener_vehiculos")
	var tarjetas: VBoxContainer = vista.get("contenedor_tarjetas")
	var visor: Control = vista.get("visor_red")
	var ok := coches.size() == 3 and visor != null
	for i in range(3):
		var btn_insp := tarjetas.get_child(i).get_node("VBox/Margin/Col/MidRow/BtnInspeccionar") as Button
		btn_insp.pressed.emit()
		await tree.process_frame
		var snap: Dictionary = visor.call("obtener_instantanea_segura")
		var ent: PackedFloat64Array = snap.get("entradas", PackedFloat64Array())
		var ocu: PackedFloat64Array = snap.get("ocultas", PackedFloat64Array())
		var sal: PackedFloat64Array = snap.get("salidas", PackedFloat64Array())
		if not bool(snap.get("tiene_vehiculo", false)) or not bool(snap.get("tiene_red", false)) or ent.size() != 18 or ocu.size() != 8 or sal.size() != 2:
			ok = false
		for x in ent:
			if not is_finite(x):
				ok = false
		for x in ocu:
			if not is_finite(x):
				ok = false
		for x in sal:
			if not is_finite(x):
				ok = false

	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record("T3-05", ok, "CerebroEntrenado(N1,N5,N10) x RedNeuronal x VehiculoAgente x VisorRedNeuronal en vivo")


func _t3_06_matriz_ortogonal_5x5(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	var c10 := H.cargar_nivel_ia_disco(10)
	if not bool(cm["ok"]) or not bool(cv["ok"]) or not bool(c10["ok"]):
		var err := str(cm.get("error", "")) if not bool(cm["ok"]) else (str(cv.get("error", "")) if not bool(cv["ok"]) else str(c10.get("error", "")))
		tracker.record("T3-06", false, err)
		return

	var mapas: Array = cm["presets"]
	var vehs: Array = cv["presets"]
	var red10 := c10["red"] as RedNeuronal

	var sel_mapas: Array[Resource] = []
	for g in [1, 2, 3, 5, 7]:
		var mp := H.buscar_mapa_por_grosor(mapas, g)
		if mp != null:
			sel_mapas.append(mp)
	var sel_vehs: Array[Resource] = []
	for tipo: String in ["all_min", "all_max", "high_grip_low_speed", "high_speed_low_grip"]:
		var pv := H.buscar_preset_vehiculo_extremo(vehs, tipo)
		if pv != null:
			sel_vehs.append(pv)
	sel_vehs.append(vehs[mini(24, vehs.size() - 1)] as Resource)

	if sel_mapas.size() < 5 or sel_vehs.size() < 5:
		tracker.record("T3-06", false, "Faltan muestras para matriz 5x5 (mapas=%d, vehs=%d)" % [sel_mapas.size(), sel_vehs.size()])
		return

	var passed := 0
	var failed_list: Array[String] = []
	for mp in sel_mapas:
		var entradas: Array = []
		for pv in sel_vehs:
			entradas.append({"red": red10, "perfil": H.perfil_desde_preset_vehiculo(pv)})
		var res_m := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp), entradas, H.TICKS_EVAL_COMPLETA)
		for vi in range(sel_vehs.size()):
			var r: Dictionary = res_m[vi]
			if bool(r["completado"]):
				passed += 1
			else:
				failed_list.append("m%02d/v%02d(v=%d,cp=%d,%s)" % [int(mp.get("id")), int(sel_vehs[vi].get("id")), int(r["vueltas"]), int(r["checkpoints"]), str(r["motivo"])])

	tracker.record("T3-06", passed == 25, "Matriz ortogonal 5x5 (MapaPreset x PresetVehiculo x N10): %d/25 completados" % passed, str(failed_list.slice(0, 6)))


func _t3_07_carrera_heterogenea_capa2(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cm["ok"]) or not bool(cv["ok"]) or ds == null:
		tracker.record("T3-07", false, "Faltan M1/M2 o DatosSimulacion")
		return

	var mp := H.buscar_mapa_por_grosor(cm["presets"], 3)
	if mp == null:
		mp = cm["presets"][0] as Resource
	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_mapa_preset(mp))

	var vehs: Array = cv["presets"]
	var cfgs: Array[Dictionary] = [
		H.perfil_desde_preset_vehiculo(vehs[0] as Resource),
		H.perfil_desde_preset_vehiculo(vehs[mini(24, vehs.size() - 1)] as Resource),
		H.perfil_desde_preset_vehiculo(vehs[vehs.size() - 1] as Resource),
	]
	cfgs[0]["nivel_ia"] = 1
	cfgs[1]["nivel_ia"] = 5
	cfgs[2]["nivel_ia"] = 10
	ds.config_vehiculos = cfgs

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	for _f in range(3):
		await tree.process_frame
	for _t in range(120):
		await tree.physics_frame
	await tree.process_frame

	var coches: Array = vista.call("obtener_vehiculos")
	var tarjetas: VBoxContainer = vista.get("contenedor_tarjetas")
	var layers_ok := coches.size() == 3
	var moved_ok := false
	for i in range(coches.size()):
		var c := coches[i] as VehiculoAgente
		if c.collision_layer != 2 or c.collision_mask != 1:
			layers_ok = false
		if c.position.distance_to(ds.posicion_salida) > 2.0:
			moved_ok = true
	var lbl_niv0 := (tarjetas.get_child(0).get_node("VBox/Margin/Col/MidRow/LblNivelIA") as Label).text
	var lbl_niv2 := (tarjetas.get_child(2).get_node("VBox/Margin/Col/MidRow/LblNivelIA") as Label).text
	var hud_ok := lbl_niv0.begins_with("Nivel 1") and lbl_niv2.begins_with("Nivel 10")

	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record("T3-07", layers_ok and moved_ok and hud_ok, "Carrera heterogenea en VistaCarreraUI (Layer 2 sin colision entre coches y HUD independiente)")


func _t3_08_entrenador_masivo_contrato(tracker: RefCounted) -> void:
	var scr := H.cargar_script_dinamico(H.RUTA_ENTRENADOR_MASIVO)
	if scr == null:
		tracker.record("T3-08", false, "Falta script %s" % H.RUTA_ENTRENADOR_MASIVO)
		return
	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var car := ps_car.instantiate() as VehiculoAgente
	car.reiniciar_estado(Vector2.ZERO, 0.0, 3)
	car.registrar_checkpoint(0)
	car.registrar_checkpoint(1)
	car.registrar_checkpoint(2)
	var before_lap := car.vuelta_actual
	car.registrar_checkpoint(0)
	var after_lap := car.vuelta_actual
	car.free()
	var inst: Variant = scr.new()
	var inst_obj := inst as Object if inst is Object else null
	var has_eval_mat := scr.has_method("evaluar_matriz_completa") or (inst_obj != null and inst_obj.has_method("evaluar_matriz_completa"))
	var has_entrenar := scr.has_method("entrenar_masivo") or (inst_obj != null and inst_obj.has_method("entrenar_masivo"))
	var has_cli := scr.has_method("_ejecutar_cli") or (inst_obj != null and inst_obj.has_method("_ejecutar_cli"))
	var has_eval := has_eval_mat and has_entrenar and has_cli
	if inst_obj != null and not (inst is RefCounted):
		inst_obj.free()
	tracker.record(
		"T3-08",
		before_lap == 1 and after_lap == 2 and has_eval,
		"EntrenadorMasivo.gd carga seguro, expone los 3 metodos de contrato y regla de vuelta (vuelta_actual >= 2) coincide con VehiculoAgente",
		"has_eval=%s (eval=%s train=%s cli=%s) lap=%d->%d" % [str(has_eval), str(has_eval_mat), str(has_entrenar), str(has_cli), before_lap, after_lap]
	)


func _t3_09_sanitizacion_corrupta_vista4(tree: SceneTree, tracker: RefCounted) -> void:
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if ds == null:
		tracker.record("T3-09", false, "Falta DatosSimulacion")
		return
	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_arquetipo(ArquetiposPista.OVALO_CLASICO))
	ds.restaurar_config_vehiculos_defecto()
	ds.config_vehiculos[0]["es_humano"] = true
	ds.config_vehiculos[1]["es_humano"] = true
	ds.config_vehiculos[0]["nivel_ia"] = 99
	ds.config_vehiculos[0]["velocidad_maxima"] = NAN
	ds.sanitizar_config_vehiculos()

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	for _f in range(3):
		await tree.process_frame

	var coches: Array = vista.call("obtener_vehiculos")
	var c0 := coches[0] as VehiculoAgente
	var c1 := coches[1] as VehiculoAgente
	var ok: bool = (
		coches.size() == 3
		and c0.es_humano and c0.cerebro == null
		and not c1.es_humano and c1.cerebro != null
		and int(ds.config_vehiculos[0]["nivel_ia"]) == 10
		and is_finite(c0.vel_max)
	)
	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record("T3-09", ok, "Sanitizacion de config corrupta en VistaCarreraUI mantiene modo humano exclusivo y limites seguros")


func _t3_10_escala_velocidad_vista4(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cm["ok"]) or ds == null:
		tracker.record("T3-10", false, str(cm.get("error", "Falta DatosSimulacion")))
		return
	var mp := H.buscar_mapa_por_grosor(cm["presets"], 3)
	if mp == null:
		mp = cm["presets"][0] as Resource
	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_mapa_preset(mp))
	ds.restaurar_config_vehiculos_defecto()
	ds.config_vehiculos[0]["nivel_ia"] = 10

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	for _f in range(3):
		await tree.process_frame

	(vista.get("btn_vel_2x") as Button).pressed.emit()
	var ok_2 := is_equal_approx(Engine.time_scale, 2.0) and Engine.physics_ticks_per_second == 120
	(vista.get("btn_vel_4x") as Button).pressed.emit()
	var ok_4 := is_equal_approx(Engine.time_scale, 4.0) and Engine.physics_ticks_per_second == 240
	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	var ok_reset := is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 60
	H.restaurar_estado_global(ds)
	tracker.record("T3-10", ok_2 and ok_4 and ok_reset, "Escala 1x/2x/4x sobre MapaPreset + _exit_tree() restaura reloj a 60 Hz / 1.0x")
