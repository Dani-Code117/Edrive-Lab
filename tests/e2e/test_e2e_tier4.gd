extends RefCounted

## Tier 4 — Real-World Application Scenarios (6 full-system workloads).

const H := preload("res://tests/e2e/e2e_helpers.gd")


func run(tree: SceneTree, tracker: RefCounted) -> void:
	await _t4_01_matriz_completa_2500_mas_12(tree, tracker)
	await _t4_02_progresion_curricular_creciente(tree, tracker)
	await _t4_03_carrera_heterogenea_vista4(tree, tracker)
	await _t4_04_flujo_navegacion_completo(tree, tracker)
	await _t4_05_auditoria_repositorio_invariantes(tree, tracker)
	_t4_06_higiene_estado_y_coexistencia(tree, tracker)


func _t4_01_matriz_completa_2500_mas_12(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	var c10 := H.cargar_nivel_ia_disco(10)
	if not bool(cm["ok"]) or not bool(cv["ok"]) or not bool(c10["ok"]):
		var err := str(cm.get("error", "")) if not bool(cm["ok"]) else (str(cv.get("error", "")) if not bool(cv["ok"]) else str(c10.get("error", "")))
		tracker.record("T4-01", false, "Prerrequisito faltante para matriz 2500+12: %s" % err)
		return

	var mapas: Array = cm["presets"]
	var vehs: Array = cv["presets"]
	var red10 := c10["red"] as RedNeuronal

	var perfiles_50: Array = []
	for pv_var in vehs:
		perfiles_50.append({"red": red10, "perfil": H.perfil_desde_preset_vehiculo(pv_var as Resource)})

	var preset_pass := 0
	var preset_total := mapas.size() * vehs.size()
	var fallos_muestra: Array[String] = []

	for mp_var in mapas:
		var mp := mp_var as Resource
		var circ := H.circuito_desde_mapa_preset(mp)
		var res_m := await H.evaluar_lote_en_mapa(tree, circ, perfiles_50, H.TICKS_EVAL_COMPLETA, true)
		for vi in range(res_m.size()):
			var r: Dictionary = res_m[vi]
			if bool(r["completado"]):
				preset_pass += 1
			elif fallos_muestra.size() < 20 or tracker.verbose:
				fallos_muestra.append("m%02d/v%02d(v=%d,cp=%d,%s)" % [
					int(mp.get("id")),
					int((vehs[vi] as Resource).get("id")),
					int(r["vueltas"]),
					int(r["checkpoints"]),
					str(r["motivo"]),
				])

	var of_pass := 0
	var of_total := 12
	var entradas_of: Array = []
	for arq_name: String in DatosSimulacion.ORDEN_ARQUETIPOS:
		entradas_of.append({"red": red10, "perfil": H.perfil_desde_arquetipo_oficial(arq_name)})
	for arq_idx in [ArquetiposPista.OVALO_CLASICO, ArquetiposPista.S_ENLAZADAS, ArquetiposPista.HORQUILLA_TECNICA]:
		var circ_of := H.circuito_desde_arquetipo(arq_idx)
		var res_of := await H.evaluar_lote_en_mapa(tree, circ_of, entradas_of, H.TICKS_EVAL_COMPLETA, true)
		for oi in range(res_of.size()):
			var ro: Dictionary = res_of[oi]
			if bool(ro["completado"]):
				of_pass += 1
			elif fallos_muestra.size() < 25 or tracker.verbose:
				fallos_muestra.append("of_%s/%s(v=%d,cp=%d,%s)" % [
					str(circ_of["clave"]),
					DatosSimulacion.ORDEN_ARQUETIPOS[oi],
					int(ro["vueltas"]),
					int(ro["checkpoints"]),
					str(ro["motivo"]),
				])

	var ok := (preset_pass == preset_total and preset_total == 2500 and of_pass == of_total)
	tracker.record(
		"T4-01",
		ok,
		"Generalizacion 100%% nivel_10.tres: %d/%d presets + %d/%d oficiales" % [preset_pass, preset_total, of_pass, of_total],
		"fallos=%s" % str(fallos_muestra) if not fallos_muestra.is_empty() else ""
	)


func _t4_02_progresion_curricular_creciente(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	if not bool(cm["ok"]) or not bool(cv["ok"]):
		tracker.record("T4-02", false, str(cm.get("error", "")) if not bool(cm["ok"]) else str(cv.get("error", "")))
		return

	var redes: Array[RedNeuronal] = []
	for niv in range(1, 11):
		var cn := H.cargar_nivel_ia_disco(niv)
		if not bool(cn["ok"]):
			tracker.record("T4-02", false, str(cn["error"]))
			return
		redes.append(cn["red"] as RedNeuronal)

	var mapas: Array = cm["presets"]
	var vehs: Array = cv["presets"]

	# Seleccion estratificada: 10 mapas variados (1..7 + curvas + peninsula) x 5 vehiculos extremos/intermedios = 50 + 12 oficiales = 62 por nivel
	var sel_mapas: Array[Resource] = []
	var usados_m := {}
	for g in range(1, 8):
		var mg := H.buscar_mapa_por_grosor(mapas, g)
		if mg != null and not usados_m.has(int(mg.get("id"))):
			sel_mapas.append(mg)
			usados_m[int(mg.get("id"))] = true
	for mp_var in mapas:
		if sel_mapas.size() >= 10:
			break
		var mp := mp_var as Resource
		var mid := int(mp.get("id"))
		if not usados_m.has(mid):
			sel_mapas.append(mp)
			usados_m[mid] = true

	var sel_vehs: Array[Resource] = []
	var usados_v := {}
	for tipo: String in ["all_min", "all_max", "high_grip_low_speed", "high_speed_low_grip"]:
		var pv := H.buscar_preset_vehiculo_extremo(vehs, tipo)
		if pv != null and not usados_v.has(int(pv.get("id"))):
			sel_vehs.append(pv)
			usados_v[int(pv.get("id"))] = true
	for pv_var in vehs:
		if sel_vehs.size() >= 5:
			break
		var pv := pv_var as Resource
		if not usados_v.has(int(pv.get("id"))):
			sel_vehs.append(pv)
			usados_v[int(pv.get("id"))] = true

	var comp_por_nivel := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var cps_por_nivel := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var total_combos_por_nivel := sel_mapas.size() * sel_vehs.size() + 12

	# 1) 10 mapas x (5 vehiculos x 10 niveles = 50 coches por mapa)
	var perfiles_sel: Array[Dictionary] = []
	for pv in sel_vehs:
		perfiles_sel.append(H.perfil_desde_preset_vehiculo(pv))
	for mp in sel_mapas:
		var entradas: Array = []
		for pf in perfiles_sel:
			for niv_i in range(10):
				entradas.append({"red": redes[niv_i], "perfil": pf})
		var res_m := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_mapa_preset(mp), entradas, H.TICKS_EVAL_COMPLETA, true)
		for idx_e in range(res_m.size()):
			var niv_i := idx_e % 10
			var r: Dictionary = res_m[idx_e]
			if bool(r["completado"]):
				comp_por_nivel[niv_i] += 1
			cps_por_nivel[niv_i] += int(r["checkpoints"])

	# 2) 3 mapas oficiales x (4 arquetipos x 10 niveles = 40 coches por mapa)
	var perfiles_of: Array[Dictionary] = []
	for arq_name: String in DatosSimulacion.ORDEN_ARQUETIPOS:
		perfiles_of.append(H.perfil_desde_arquetipo_oficial(arq_name))
	for arq_idx in [ArquetiposPista.OVALO_CLASICO, ArquetiposPista.S_ENLAZADAS, ArquetiposPista.HORQUILLA_TECNICA]:
		var entradas_of: Array = []
		for pf in perfiles_of:
			for niv_i in range(10):
				entradas_of.append({"red": redes[niv_i], "perfil": pf})
		var res_o := await H.evaluar_lote_en_mapa(tree, H.circuito_desde_arquetipo(arq_idx), entradas_of, H.TICKS_EVAL_COMPLETA, true)
		for idx_e in range(res_o.size()):
			var niv_i := idx_e % 10
			var r: Dictionary = res_o[idx_e]
			if bool(r["completado"]):
				comp_por_nivel[niv_i] += 1
			cps_por_nivel[niv_i] += int(r["checkpoints"])

	var distintos := true
	for i in range(10):
		for j in range(i + 1, 10):
			if H.distancia_l1_redes(redes[i], redes[j]) < 0.05:
				distintos = false

	var prog := _validar_progresion_r2(comp_por_nivel, cps_por_nivel, total_combos_por_nivel)
	var bloques_ok := bool(prog["bloques_ok"])
	var tendencia_creciente := bool(prog["tendencia_creciente"])

	tracker.record(
		"T4-02",
		distintos and bool(prog["ok"]),
		"Progresion curricular creciente y medible N1..N10 sobre %d combos/nivel (N10=100%%, sin exigir monotonia estricta por par)" % total_combos_por_nivel,
		"comp=%s cps=%s distintos=%s bloques=%s tendencia=%s max_dip=%d" % [str(comp_por_nivel), str(cps_por_nivel), str(distintos), str(bloques_ok), str(tendencia_creciente), int(prog["max_dip"])]
	)


static func _validar_progresion_r2(comp_por_nivel: Array, cps_por_nivel: Array, total_combos_por_nivel: int) -> Dictionary:
	if comp_por_nivel.size() < 10 or cps_por_nivel.size() < 10:
		return {"ok": false, "bloques_ok": false, "tendencia_creciente": false, "max_dip": 0}
	var bloques_ok: bool = (
		int(comp_por_nivel[0]) < int(comp_por_nivel[4])
		and int(comp_por_nivel[4]) < int(comp_por_nivel[9])
		and int(comp_por_nivel[9]) == total_combos_por_nivel
		and int(comp_por_nivel[0]) <= int(comp_por_nivel[3])
		and int(comp_por_nivel[3]) <= int(comp_por_nivel[6])
		and int(comp_por_nivel[6]) <= int(comp_por_nivel[9])
		and int(cps_por_nivel[0]) < int(cps_por_nivel[3])
		and int(cps_por_nivel[3]) < int(cps_por_nivel[6])
		and int(cps_por_nivel[6]) < int(cps_por_nivel[9])
	)
	var max_dip := maxi(1, int(round(float(total_combos_por_nivel) * 0.03)))
	var tendencia_creciente := true
	var pico := int(comp_por_nivel[0])
	for k in range(1, 10):
		var c_k := int(comp_por_nivel[k])
		var c_prev := int(comp_por_nivel[k - 1])
		if c_k < c_prev - max_dip:
			tendencia_creciente = false
		pico = maxi(pico, c_k)
		if c_k < pico - max_dip * 2:
			tendencia_creciente = false
		if k >= 4 and c_k <= int(comp_por_nivel[0]):
			tendencia_creciente = false
	return {
		"ok": bloques_ok and tendencia_creciente,
		"bloques_ok": bloques_ok,
		"tendencia_creciente": tendencia_creciente,
		"max_dip": max_dip,
	}


func _t4_03_carrera_heterogenea_vista4(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cm["ok"]) or not bool(cv["ok"]) or ds == null:
		tracker.record("T4-03", false, "Faltan M1/M2 o DatosSimulacion")
		return

	var mp := H.buscar_mapa_por_grosor(cm["presets"], 3)
	if mp == null:
		mp = cm["presets"][0] as Resource
	var vehs: Array = cv["presets"]
	var p_max := H.buscar_preset_vehiculo_extremo(vehs, "all_max")
	var p_grip := H.buscar_preset_vehiculo_extremo(vehs, "high_grip_low_speed")
	var p_min := H.buscar_preset_vehiculo_extremo(vehs, "all_min")
	if p_max == null or p_grip == null or p_min == null:
		tracker.record("T4-03", false, "Faltan presets extremos para carrera heterogenea")
		return

	H.cargar_pista_en_datos_simulacion(ds, H.circuito_desde_mapa_preset(mp))
	var cfgs: Array[Dictionary] = [
		H.perfil_desde_preset_vehiculo(p_max),
		H.perfil_desde_preset_vehiculo(p_grip),
		H.perfil_desde_preset_vehiculo(p_min),
	]
	cfgs[0]["nivel_ia"] = 10
	cfgs[1]["nivel_ia"] = 6
	cfgs[2]["nivel_ia"] = 3
	ds.config_vehiculos = cfgs

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var vista := (ResourceLoader.load(H.RUTA_CARRERA_ESCENA) as PackedScene).instantiate() as Control
	vp.add_child(vista)
	for _f in range(3):
		await tree.process_frame
	for _t in range(25):
		await tree.physics_frame
	await tree.process_frame

	var coches: Array = vista.call("obtener_vehiculos")
	var tarjetas: VBoxContainer = vista.get("contenedor_tarjetas")
	var visor: Control = vista.get("visor_red")
	var btn_rayos: Button = vista.get("btn_rayos")
	var btn_estela: Button = vista.get("btn_estela")
	var btn_vel_1x: Button = vista.get("btn_vel_1x")
	var btn_vel_4x: Button = vista.get("btn_vel_4x")
	var btn_reiniciar: Button = vista.get("btn_reiniciar")
	var bandera: Sprite2D = vista.get("bandera_meta")

	btn_rayos.button_pressed = true
	btn_estela.button_pressed = true
	await tree.process_frame
	var vis_ok := true
	for c_var in coches:
		var c := c_var as VehiculoAgente
		if not c.mostrar_sensores or not c.mostrar_estela:
			vis_ok = false

	var insp_ok := true
	for i in range(3):
		var btn_insp := tarjetas.get_child(i).get_node("VBox/Margin/Col/MidRow/BtnInspeccionar") as Button
		btn_insp.pressed.emit()
		await tree.process_frame
		var snap: Dictionary = visor.call("obtener_instantanea_segura")
		if visor.get("vehiculo_objetivo") != coches[i] or not bool(snap.get("tiene_red", false)):
			insp_ok = false

	btn_vel_4x.pressed.emit()
	var vel4_ok := is_equal_approx(Engine.time_scale, 4.0) and Engine.physics_ticks_per_second == 240

	btn_vel_1x.pressed.emit()
	btn_reiniciar.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	var reset_ok := true
	for c_var in coches:
		var c := c_var as VehiculoAgente
		if c.position.distance_to(bandera.position) >= 1.0 or c.vuelta_actual != 1 or c.checkpoints_cruzados != 0 or c.esta_chocado:
			reset_ok = false

	vp.queue_free()
	await tree.process_frame
	await tree.process_frame
	var clock_ok := is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 60
	H.restaurar_estado_global(ds)
	tracker.record(
		"T4-03",
		vis_ok and insp_ok and vel4_ok and reset_ok and clock_ok,
		"Carrera heterogenea VistaCarreraUI (rayos/estela, inspeccion 3 coches, 4x, reinicio y limpieza)"
	)


func _t4_04_flujo_navegacion_completo(tree: SceneTree, tracker: RefCounted) -> void:
	var cm := H.cargar_mapa_presets_seguro()
	var cv := H.cargar_vehiculo_presets_seguro()
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	if not bool(cm["ok"]) or not bool(cv["ok"]) or ds == null:
		tracker.record("T4-04", false, "Faltan M1/M2 o DatosSimulacion")
		return

	var mp := H.buscar_mapa_por_grosor(cm["presets"], 3)
	if mp == null:
		mp = cm["presets"][0] as Resource
	var pv0 := cv["presets"][0] as Resource
	var circ := H.circuito_desde_mapa_preset(mp)

	# 1. Vista 1: Menu Principal
	tree.change_scene_to_file(H.RUTA_MENU_ESCENA)
	for _f in range(4):
		await tree.process_frame
	var ok_v1 := tree.current_scene != null and tree.current_scene.scene_file_path == H.RUTA_MENU_ESCENA

	# 2. Vista 1 -> Vista 2: Creador Mapa
	(tree.current_scene.get("btn_iniciar") as Button).pressed.emit()
	for _f in range(4):
		await tree.process_frame
	var ok_v2 := tree.current_scene != null and tree.current_scene.scene_file_path == H.RUTA_CREADOR_ESCENA

	# Inyectar MapaPreset en EditorPista -> Confirmar (preview) -> Continuar a Vista 3
	var ok_v3 := false
	var ok_minimap := false
	if ok_v2:
		var editor: Node = tree.current_scene.get("editor_pista")
		editor.call("cargar_arquetipo", circ["celdas"], circ["celda_meta"], int(circ["grosor_celdas"]))
		(tree.current_scene.get("btn_confirmar") as Button).pressed.emit()
		await tree.process_frame
		await tree.process_frame
		(tree.current_scene.get("btn_confirmar") as Button).pressed.emit()
		for _f in range(4):
			await tree.process_frame
		ok_v3 = tree.current_scene != null and tree.current_scene.scene_file_path == H.RUTA_CONFIG_ESCENA
		if ok_v3:
			var res_mm: Dictionary = tree.current_scene.call("obtener_resumen_minimapa")
			ok_minimap = (not bool(res_mm.get("vacio", true))) and int(res_mm.get("celdas", 0)) == (circ["celdas"] as Dictionary).size()
			var ctrls: Array = tree.current_scene.get("_controles_tarjetas")
			var sliders0: Dictionary = (ctrls[0] as Dictionary)["sliders"]
			for attr: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
				(sliders0[attr] as HSlider).value = float(pv0.get(attr))
			await tree.process_frame

	# 3. Vista 3 -> Vista 4: Vista Carrera -> 4x -> Volver a Configuracion
	var ok_v4 := false
	var ok_back := false
	if ok_v3:
		(tree.current_scene.get("btn_iniciar") as Button).pressed.emit()
		for _f in range(4):
			await tree.process_frame
		ok_v4 = tree.current_scene != null and tree.current_scene.scene_file_path == H.RUTA_CARRERA_ESCENA
		if ok_v4:
			(tree.current_scene.get("btn_vel_4x") as Button).pressed.emit()
			for _t in range(10):
				await tree.physics_frame
			(tree.current_scene.get("btn_volver_config") as Button).pressed.emit()
			for _f in range(4):
				await tree.process_frame
			ok_back = (
				tree.current_scene != null
				and tree.current_scene.scene_file_path == H.RUTA_CONFIG_ESCENA
				and is_equal_approx(Engine.time_scale, 1.0)
				and Engine.physics_ticks_per_second == 60
			)

	if tree.current_scene != null:
		tree.current_scene.queue_free()
		await tree.process_frame
		await tree.process_frame
	H.restaurar_estado_global(ds)
	tracker.record(
		"T4-04",
		ok_v1 and ok_v2 and ok_v3 and ok_minimap and ok_v4 and ok_back,
		"Flujo E2E Vista 1 -> Vista 2 -> Vista 3 -> Vista 4 (4x) -> Regreso limpio",
		"v1=%s v2=%s v3=%s mm=%s v4=%s back=%s" % [str(ok_v1), str(ok_v2), str(ok_v3), str(ok_minimap), str(ok_v4), str(ok_back)]
	)


func _t4_05_auditoria_repositorio_invariantes(tree: SceneTree, tracker: RefCounted) -> void:
	var archivos := H.listar_archivos_recursivo("res://", [".godot", ".git"])
	var bad_ext: Array[String] = []
	for f: String in archivos:
		var low := f.to_lower()
		if low.ends_with(".cs") or low.ends_with(".csproj") or low.ends_with(".sln") or low.ends_with(".dll") or low.ends_with(".gdextension"):
			bad_ext.append(f)

	var mcp_ok := FileAccess.file_exists(H.RUTA_MCP_JSON) and FileAccess.file_exists(H.RUTA_MCP_PLUGIN_CFG) and FileAccess.file_exists(H.RUTA_MCP_RUNTIME)
	var v2_ok := ArquetiposPista.obtener_lista().size() == 3
	var v3_ok := DatosSimulacion.ARQUETIPOS_VEHICULO.size() == 4
	var poll_ok := not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://.agents/teamwork"))

	# Behavioral pure-neural check
	var ps_car := ResourceLoader.load(H.RUTA_VEHICULO_ESCENA) as PackedScene
	var mundo := Node2D.new()
	tree.root.add_child(mundo)
	var car := ps_car.instantiate() as VehiculoAgente
	car.mostrar_sensores = false
	car.mostrar_estela = false
	mundo.add_child(car)
	car.configurar({"es_humano": false})
	car.cerebro = null
	car.reiniciar_estado(Vector2.ZERO, 0.0, 0)
	for _t in range(5):
		await tree.physics_frame
	var pure_ok := car.global_position.length() < 0.01
	mundo.queue_free()
	await tree.process_frame

	tracker.record(
		"T4-05",
		bad_ext.is_empty() and mcp_ok and v2_ok and v3_ok and poll_ok and pure_ok,
		"Auditoria completa R4: 100%% GDScript, MCP protegido, arquetipos intactos, agente puro y sin .agents/teamwork",
		"bad_ext=%s mcp=%s v2=%s v3=%s poll=%s pure=%s" % [str(bad_ext), str(mcp_ok), str(v2_ok), str(v3_ok), str(poll_ok), str(pure_ok)]
	)


func _t4_06_higiene_estado_y_coexistencia(tree: SceneTree, tracker: RefCounted) -> void:
	var ds := tree.root.get_node_or_null("DatosSimulacion")
	H.restaurar_estado_global(ds)

	var state_ok: bool = (
		ds != null
		and (ds.celdas_asfalto as Dictionary).is_empty()
		and not bool(ds.tiene_meta)
		and is_equal_approx(Engine.time_scale, 1.0)
		and Engine.physics_ticks_per_second == 60
		and Engine.max_physics_steps_per_frame == 8
	)

	var baseline_scripts := [
		"res://tests/test_fase1_agente.gd",
		"res://tests/test_fase2_ia.gd",
		"res://tests/test_fase3_vista3.gd",
		"res://tests/test_fase4_carrera.gd",
		"res://tests/benchmark_presets_ia.gd",
		"res://tests/test_presets_mapas.gd",
		"res://tests/test_presets_vehiculos.gd",
	]
	var base_ok := true
	for r: String in baseline_scripts:
		var scr := H.cargar_script_dinamico(r)
		if scr == null:
			base_ok = false
			break

	tracker.record(
		"T4-06",
		state_ok and base_ok,
		"Higiene post-suite (DatosSimulacion y reloj limpios) y los 7 scripts baseline intactos"
	)
