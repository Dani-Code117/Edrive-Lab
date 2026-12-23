extends SceneTree

## Suite de regresión y aceptación para las nuevas funcionalidades (R1, R2, R3 y R4).
## Verifica en modo headless:
## - R1: MCP opcional, exención/giro humano, radio 56px, brochas 1x1..7x7, cámara real-time,
##       dirty-check HUD y documentación RedNeuronal.
## - R2: 50 presets de mapas/vehículos, OptCerebroCustom, Undo/Redo y user://circuitos/*.json,
##       validación de pista faltante, ciclo de carrera/pausa/podio y GestorAudio headless-safe.
## - R3: export_presets.cfg (exclude_filter + metadatos Windows) y preservación de archivos.
## - R4 (M5 + M6a): ablación XAI en RedNeuronal/VisorRedNeuronal, ruido sensorial,
##       4 modos de EstelaTelemetrica, paso +1 tick, GraficaFitness, HistogramaGenes,
##       PanelGlosario, EvaluadorGeneralizacion y RetosGuiados.

const RUTA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const RUTA_CREADOR := "res://Assets/Escenas/Vistas/creador_mapa.tscn"
const RUTA_CONFIG := "res://Assets/Escenas/Vistas/configuracion_carrera.tscn"
const RUTA_CARRERA := "res://Assets/Escenas/Vistas/vista_carrera.tscn"
const RUTA_GLOSARIO := "res://Assets/Escenas/Componentes/panel_glosario.tscn"
const RUTA_MENU := "res://Assets/Escenas/Vistas/menu_principal.tscn"
const RUTA_LAB_ML := "res://Assets/Escenas/Vistas/laboratorio_ml.tscn"
const RUTA_EDITOR_PISTA := "res://Assets/Scripts/Pistas/EditorPista.gd"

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


func _esperar_fisicas(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _esperar_procesos(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _simular_tecla(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _liberar_teclas() -> void:
	for kc: Key in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_simular_tecla(kc, false)
	Input.flush_buffered_events()


func _restaurar_entorno() -> void:
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8
	_liberar_teclas()
	var datos := root.get_node_or_null("DatosSimulacion")
	if datos != null:
		datos.limpiar_pista()
		datos.restaurar_config_vehiculos_defecto()
		datos.meta_vueltas = 3
		datos.ultimo_resumen_carrera.clear()
		datos.cerebros_sesion.clear()


func _cargar_arquetipo_en_datos(clave: Variant = ArquetiposPista.OVALO_CLASICO) -> void:
	var datos := root.get_node("DatosSimulacion")
	var arq := ArquetiposPista.obtener_arquetipo(clave, datos.TAMANIO_CELDA)
	var val := GeneradorCheckpoints.validar_y_generar(
		arq["celdas"], arq["celda_meta"], true, datos.TAMANIO_CELDA
	)
	datos.guardar_pista(
		arq["celdas"],
		arq["celda_meta"],
		val["checkpoints"],
		float(val["rotacion_salida"]),
		val.get("eje_central", [] as Array[Vector2i]),
		val.get("radios_eje", [] as Array[float]),
		float(arq.get("grosor_sugerido", 3)) * float(datos.TAMANIO_CELDA)
	)


func _run_all() -> void:
	await physics_frame
	_restaurar_entorno()

	await _test_r1_correcciones()
	_restaurar_entorno()

	await _test_r2_editor_y_presets()
	_restaurar_entorno()

	await _test_r2_vista3_validacion_y_cerebros()
	_restaurar_entorno()

	await _test_r2_carrera_ciclo_y_audio()
	_restaurar_entorno()

	_test_r3_export_y_archivos()
	_restaurar_entorno()

	await _test_r4_m5_xai_ruido_estela_paso()
	_restaurar_entorno()

	await _test_r4_m6a_educacion_ml()
	_restaurar_entorno()

	await _test_r4_m6b_laboratorio_y_navegacion()
	_restaurar_entorno()

	print("=== Resumen Nuevas Funcionalidades: %d verificaciones, %d fallos ===" % [_total_checks, _failures])
	quit(0 if _failures == 0 else 1)


# ==============================================================================
# R1: 8 correcciones de errores
# ==============================================================================
func _test_r1_correcciones() -> void:
	print("--- Test R1: 8 correcciones de errores ---")

	# R1.1: MCP opcional
	var ruta_mcp_opt := "res://Assets/Scripts/mcp_runtime_opcional.gd"
	var src_mcp := FileAccess.get_file_as_string(ruta_mcp_opt)
	var setting_mcp := str(ProjectSettings.get_setting("autoload/MCPRuntimeServer", ""))
	_assert_true(
		setting_mcp.contains("mcp_runtime_opcional.gd")
		and src_mcp.contains("OS.has_feature(\"editor\")")
		and src_mcp.contains("\"res://addons/\" +"),
		"R1.1: MCPRuntimeServer apunta a mcp_runtime_opcional.gd con guarda editor y ruta dinámica"
	)
	var scr_mcp := load(ruta_mcp_opt) as GDScript
	var nodo_mcp := scr_mcp.new() as Node
	root.add_child(nodo_mcp)
	await _esperar_procesos(1)
	_assert_true(is_instance_valid(nodo_mcp), "R1.1: mcp_runtime_opcional.gd instancia y entra al árbol sin errores")
	nodo_mcp.queue_free()
	await _esperar_procesos(1)

	# R1.2 & R1.5: Humano exento de Atascado y sin giro en parado
	var mundo := Node2D.new()
	root.add_child(mundo)
	var car := (load(RUTA_VEHICULO) as PackedScene).instantiate() as VehiculoAgente
	mundo.add_child(car)
	car.configurar({"es_humano": true, "control": 1.0, "velocidad_maxima": 1.0, "aceleracion": 1.0})
	car.reiniciar_estado(Vector2.ZERO, 0.0, 2)
	car.tiempo_max_sin_checkpoint = 4.0
	for _i in range(260):
		car._physics_process(1.0 / 60.0)
	_assert_true(not car.esta_chocado and car.motivo_choque == "", "R1.2: Humano no se elimina como Atascado tras >4.0s")

	car.reiniciar_estado(Vector2.ZERO, 0.0, 0)
	_simular_tecla(KEY_D, true)
	await _esperar_fisicas(6)
	_liberar_teclas()
	_assert_true(is_equal_approx(car.rotation, 0.0), "R1.5: Humano parado (vel=0) no rota al girar")
	mundo.queue_free()
	await _esperar_fisicas(1)

	# R1.3: Radio de checkpoints hasta 56px en pistas 6x6 y 7x7
	var datos := root.get_node("DatosSimulacion")
	var p7 := ResourceLoader.load(MapaPreset.ruta_para_id(40)) as MapaPreset
	if p7 != null:
		var val7 := p7.validar()
		datos.guardar_pista(
			p7.obtener_diccionario_celdas(),
			p7.celda_meta,
			val7["checkpoints"],
			float(val7["rotacion_salida"]),
			val7.get("eje_central", [] as Array[Vector2i]),
			val7.get("radios_eje", [] as Array[float]),
			112.0
		)
	else:
		_cargar_arquetipo_en_datos()
		datos.ancho_pista = 112.0

	var carrera: Control = (load(RUTA_CARRERA) as PackedScene).instantiate() as Control
	root.add_child(carrera)
	await _esperar_procesos(2)
	var max_rad := 0.0
	for cp: CheckpointArea in carrera.obtener_checkpoints():
		var sh := cp.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if sh != null and sh.shape is CircleShape2D:
			max_rad = maxf(max_rad, (sh.shape as CircleShape2D).radius)
	_assert_true(max_rad >= 54.0 and max_rad <= 56.0, "R1.3: Pista 7x7 alcanza radio_cp=%.1fpx (hasta 56px)" % max_rad)

	# R1.6: Suavizado de cámara invariante ante Engine.time_scale (1x, 2x, 4x)
	var cam: Camera2D = carrera.camara_pista
	var desplazamientos: Array[float] = []
	for escala: float in [1.0, 2.0, 4.0]:
		carrera._establecer_velocidad(escala)
		carrera._seleccionar_vehiculo_inspeccion(0)
		cam.position = Vector2.ZERO
		cam.zoom = Vector2.ONE
		cam.rotation = 0.0
		var dt: float = 0.016 * escala
		carrera._actualizar_camara(dt, false)
		desplazamientos.append(cam.position.length())
	_assert_true(
		is_equal_approx(desplazamientos[0], desplazamientos[1])
		and is_equal_approx(desplazamientos[0], desplazamientos[2])
		and desplazamientos[0] > 0.1,
		"R1.6: Suavizado de cámara invariante en 1x/2x/4x (%.3f, %.3f, %.3f)" % [desplazamientos[0], desplazamientos[1], desplazamientos[2]]
	)

	# R1.7: Dirty-check HUD evita reasignar textos cuando el estado no cambia
	carrera._establecer_velocidad(1.0)
	carrera._actualizar_telemetria_hud()
	var lbl_vel: Label = carrera._tarjetas_ui[0]["lbl_vel"]
	var txt_real := lbl_vel.text
	lbl_vel.text = "__CENTINELA__"
	carrera._actualizar_telemetria_hud()
	var sin_cambio_preserva := (lbl_vel.text == "__CENTINELA__")
	carrera._vehiculos[0].velocidad_actual = 123.0
	carrera._actualizar_telemetria_hud()
	var con_cambio_actualiza := (lbl_vel.text == "123 px/s" and lbl_vel.text != txt_real)
	_assert_true(
		sin_cambio_preserva and con_cambio_actualiza,
		"R1.7: Dirty-check HUD omite escrituras sin cambio y actualiza al cambiar velocidad"
	)

	carrera.queue_free()
	await _esperar_procesos(2)

	# R1.8: Comentarios de RedNeuronal.gd
	var src_red := FileAccess.get_file_as_string("res://Assets/Scripts/Ia/RedNeuronal.gd")
	_assert_true(
		src_red.contains("18 -> 8 -> 2")
		and src_red.contains("8 neuronas")
		and src_red.contains("clampf(tanh(raw_0), -1.0, 1.0)"),
		"R1.8: RedNeuronal.gd documenta topología 18 -> 8 -> 2, 8 neuronas y salida [-1.0, 1.0]"
	)


# ==============================================================================
# R1.4 + R2.1 + R2.3: Editor de Mapas (brochas 1..7, 50 presets, Undo/Redo, user://)
# ==============================================================================
func _test_r2_editor_y_presets() -> void:
	print("--- Test R1.4 / R2.1 / R2.3: Editor de Mapas ---")

	var creador := (load(RUTA_CREADOR) as PackedScene).instantiate()
	root.add_child(creador)
	await _esperar_procesos(2)

	var opt_grosor: OptionButton = creador.opt_grosor
	var ids_grosor: Array[int] = []
	for i in range(opt_grosor.item_count):
		ids_grosor.append(opt_grosor.get_item_id(i))
	_assert_true(
		ids_grosor == [1, 2, 3, 4, 5, 6, 7],
		"R1.4: OptGrosor expone grosores 1x1..7x7 (%s)" % str(ids_grosor)
	)

	var ep: Node2D = creador.editor_pista
	ep.establecer_grosor(6)
	var g6_ok: bool = ep.grosor_pincel == 6
	ep.establecer_grosor(7)
	var g7_ok: bool = ep.grosor_pincel == 7
	ep.cargar_arquetipo({Vector2i(10, 10): true}, Vector2i(10, 10), 7)
	var arq7_ok: bool = ep.grosor_pincel == 7
	_assert_true(g6_ok and g7_ok and arq7_ok, "R1.4: EditorPista soporta grosor 6x6 y 7x7 en establecer_grosor y cargar_arquetipo")

	# R2.1: 50 MapaPreset expuestos
	var opt_preset: OptionButton = creador.opt_preset_mapa
	_assert_true(opt_preset.item_count == 51, "R2.1: CreadorMapa expone los 50 presets de mapas (items=%d)" % opt_preset.item_count)
	var p12 := ResourceLoader.load(MapaPreset.ruta_para_id(12)) as MapaPreset
	creador.cargar_preset_mapa(p12)
	_assert_true(
		ep.celdas_asfalto.size() == p12.celdas_asfalto.size() and ep.tiene_meta and ep.celda_meta == p12.celda_meta,
		"R2.1: Cargar MapaPreset #12 en CreadorMapa sincroniza celdas, meta y grosor"
	)

	# R2.3: Undo / Redo a nivel de trazo y acciones
	ep.limpiar_todo()
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = ep.position + Vector2(10.5, 10.5) * 16.0 * ep.scale
	ep.procesar_input_lienzo(mb_down)

	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = mb_down.position
	ep.procesar_input_lienzo(mb_up)

	var cant_tras_trazo: int = ep.celdas_asfalto.size()
	var puede_des_1: bool = ep.puede_deshacer()
	var undo_ok: bool = ep.deshacer() and ep.celdas_asfalto.is_empty() and ep.puede_rehacer()
	var redo_ok: bool = ep.rehacer() and ep.celdas_asfalto.size() == cant_tras_trazo
	_assert_true(
		cant_tras_trazo > 0 and puede_des_1 and undo_ok and redo_ok,
		"R2.3: Deshacer/Rehacer a nivel de trazo revierte y restaura celdas correctamente"
	)

	# R2.3: Guardar / cargar circuitos propios en user://
	creador.cargar_arquetipo_pista(ArquetiposPista.OVALO_CLASICO)
	var celdas_orig: Dictionary = ep.celdas_asfalto.duplicate()
	var meta_orig: Vector2i = ep.celda_meta
	var res_guard: Dictionary = creador.guardar_circuito_usuario("_test_r2_circuito")
	var listado: Array[Dictionary] = ep.listar_circuitos_usuario()
	var aparece_listado := false
	for item: Dictionary in listado:
		if str(item.get("nombre", "")) == "_test_r2_circuito":
			aparece_listado = true
			break
	ep.limpiar_todo()
	var res_carga: Dictionary = creador.cargar_circuito_usuario("_test_r2_circuito")
	var roundtrip_ok: bool = (
		bool(res_guard.get("ok", false))
		and aparece_listado
		and bool(res_carga.get("ok", false))
		and ep.celdas_asfalto.size() == celdas_orig.size()
		and ep.celda_meta == meta_orig
	)
	var res_inexistente: Dictionary = creador.cargar_circuito_usuario("__no_existe_xyz__")
	_assert_true(
		roundtrip_ok and not bool(res_inexistente.get("ok", true)),
		"R2.3: Guardado/carga de circuitos en user://circuitos/*.json funciona y rechaza inexistentes"
	)

	# Regresión: JSON malformado (celdas/meta con null o tipos no numéricos) se rechaza sin crash
	var ruta_mal := "user://circuitos/_test_r2_malformado.json"
	DirAccess.make_dir_recursive_absolute("user://circuitos")
	var f_mal := FileAccess.open(ruta_mal, FileAccess.WRITE)
	if f_mal != null:
		f_mal.store_string("{\"version\": 1, \"grosor\": 3, \"tiene_meta\": true, \"celda_meta\": [10, 10], \"celdas\": [[null, 5]]}")
		f_mal.close()
	var res_mal: Dictionary = creador.cargar_circuito_usuario(ruta_mal)
	if FileAccess.file_exists(ruta_mal):
		DirAccess.remove_absolute(ruta_mal)
	_assert_true(
		not bool(res_mal.get("ok", true)),
		"R2.3 Regresión: JSON malformado con [null, 5] en celdas se rechaza limpiamente sin fallo de ejecución"
	)

	# Limpieza archivo temporal
	var ruta_tmp := str(res_guard.get("ruta", ""))
	if not ruta_tmp.is_empty() and FileAccess.file_exists(ruta_tmp):
		DirAccess.remove_absolute(ruta_tmp)

	creador.queue_free()
	await _esperar_procesos(2)


# ==============================================================================
# R2.1 + R2.4: Vista 3 (50 presets vehículos/mapas, OptCerebroCustom, validación)
# ==============================================================================
func _test_r2_vista3_validacion_y_cerebros() -> void:
	print("--- Test R2.1 / R2.4: Vista 3 Presets, Cerebro Custom y Validación ---")
	var datos := root.get_node("DatosSimulacion")
	datos.limpiar_pista()

	# Registrar un cerebro custom en sesión
	var red_custom := RedNeuronal.new()
	red_custom.inicializar_aleatorio(1234, 0.5)
	var rec_custom := red_custom.exportar_a_recurso(8, "Campeon Test Lab", "Desc", 999.0)
	datos.cerebros_sesion.append({"nombre": "Campeon Test Lab", "recurso": rec_custom, "ruta": ""})

	var cfg_ui: Control = (load(RUTA_CONFIG) as PackedScene).instantiate() as Control
	root.add_child(cfg_ui)
	await _esperar_procesos(2)

	# Validación sin pista cargada (R2.4)
	cfg_ui._on_iniciar_pressed()
	_assert_true(
		cfg_ui.lbl_aviso.visible and is_instance_valid(cfg_ui) and cfg_ui.is_inside_tree(),
		"R2.4: Vista 3 valida falta de pista en _on_iniciar_pressed() mostrando lbl_aviso sin cambiar de escena"
	)

	# 50 mapas y 50 vehículos + OptNivelIA == 10 + OptCerebroCustom
	var t0: Dictionary = cfg_ui._controles_tarjetas[0]
	var opt_ia: OptionButton = t0["opt_ia"]
	var opt_pres_veh: OptionButton = t0["opt_preset_veh"]
	var opt_cer_custom: OptionButton = t0["opt_cerebro_custom"]
	_assert_true(
		cfg_ui.opt_preset_mapa.item_count == 51
		and opt_pres_veh.item_count == 51
		and opt_ia.item_count == 10
		and opt_cer_custom.item_count >= 2,
		"R2.1: Vista 3 expone 50 mapas (%d), 50 vehículos (%d), 10 niveles IA (%d) y cerebros custom (%d)" % [
			cfg_ui.opt_preset_mapa.item_count,
			opt_pres_veh.item_count,
			opt_ia.item_count,
			opt_cer_custom.item_count,
		]
	)

	# Aplicar preset vehículo #5 y cerebro custom
	cfg_ui.aplicar_preset_vehiculo(0, 5)
	var p5 := ResourceLoader.load(PresetVehiculo.ruta_para_id(5)) as PresetVehiculo
	var preset_veh_ok: bool = is_equal_approx(float(datos.config_vehiculos[0]["velocidad_maxima"]), p5.velocidad_maxima)

	opt_cer_custom.select(1)
	opt_cer_custom.item_selected.emit(1)
	cfg_ui._guardar_configuraciones()
	var cerebro_custom_ok: bool = datos.config_vehiculos[0].get("cerebro_custom") == rec_custom

	# Seleccionar mapa preset #3 desde PanelMinimapa y validar
	cfg_ui.opt_preset_mapa.select(3)
	cfg_ui.opt_preset_mapa.item_selected.emit(3)
	var mapa_vista3_ok: bool = not datos.celdas_asfalto.is_empty() and datos.tiene_meta and not datos.ruta_checkpoints.is_empty()

	_assert_true(
		preset_veh_ok and cerebro_custom_ok and mapa_vista3_ok,
		"R2.1: PresetVehiculo, OptCerebroCustom y MapaPreset desde Vista 3 actualizan DatosSimulacion"
	)

	cfg_ui.queue_free()
	await _esperar_procesos(2)


# ==============================================================================
# R2.2 + R2.4 Audio: Vista 4 ciclo de carrera, pausa, podio y GestorAudio
# ==============================================================================
func _test_r2_carrera_ciclo_y_audio() -> void:
	print("--- Test R2.2 / R2.4 Audio: Vista 4 y GestorAudio ---")
	var datos := root.get_node("DatosSimulacion")
	var audio := datos.obtener_audio() as GestorAudio
	_assert_true(audio != null, "R2.4: DatosSimulacion inicializa GestorAudio")
	if audio != null:
		audio.reproducir_clic()
		audio.reproducir_checkpoint()
		audio.reproducir_meta()
		audio.reproducir_choque()
		audio.actualizar_motor(0.6, true)
		audio.establecer_silenciado(true)
		var sil_ok: bool = audio.esta_silenciado() and datos.audio_silenciado
		audio.establecer_silenciado(false)
		_assert_true(sil_ok and not audio.esta_silenciado(), "R2.4: GestorAudio es seguro en headless y sincroniza silencio")

	# Persistencia de preferencias (audio_silenciado + meta_vueltas)
	var orig_sil: bool = datos.audio_silenciado
	var orig_vueltas: int = datos.meta_vueltas
	var ruta_prefs := "user://_test_prefs.cfg"
	datos.audio_silenciado = true
	datos.meta_vueltas = 7
	var err_save: Error = datos.guardar_preferencias(ruta_prefs)
	datos.audio_silenciado = false
	datos.meta_vueltas = 2
	datos.cargar_preferencias(ruta_prefs)
	_assert_true(
		err_save == OK and datos.audio_silenciado == true and datos.meta_vueltas == 7,
		"R2.4: DatosSimulacion persiste y restaura preferencias en user://"
	)
	datos.audio_silenciado = orig_sil
	datos.meta_vueltas = orig_vueltas
	if audio != null:
		audio.set("_silenciado", orig_sil)
	if FileAccess.file_exists(ruta_prefs):
		DirAccess.remove_absolute(ruta_prefs)

	_cargar_arquetipo_en_datos(ArquetiposPista.OVALO_CLASICO)
	datos.meta_vueltas = 1
	var carrera: Control = (load(RUTA_CARRERA) as PackedScene).instantiate() as Control
	root.add_child(carrera)
	await _esperar_procesos(2)

	# Pausa / Reanudar (vista-local, sin get_tree().paused)
	carrera._establecer_pausa(true)
	var pausada_ok: bool = (
		carrera.esta_pausada()
		and not paused
		and not carrera.obtener_vehiculos()[0].is_physics_processing()
		and carrera.btn_pausa.text == "Reanudar"
	)
	carrera._establecer_pausa(false)
	var reanudada_ok: bool = (
		not carrera.esta_pausada()
		and carrera.obtener_vehiculos()[0].is_physics_processing()
		and carrera.btn_pausa.text == "Pausa"
	)
	_assert_true(pausada_ok and reanudada_ok, "R2.2: Pausa y Reanudar en Vista 4 son locales a la vista y controlan física")

	# Tarjetas muestran Posición, Velocidad y Tiempos
	var ui0: Dictionary = carrera._tarjetas_ui[0]
	var metricas_ui_ok: bool = (
		(ui0["lbl_pos"] as Label).text.ends_with(".º")
		and (ui0["lbl_vel"] as Label).text.ends_with("px/s")
		and (ui0["lbl_tiempos"] as Label).text.contains("V:")
	)
	_assert_true(metricas_ui_ok, "R2.2: Tarjetas de Vista 4 muestran posición, velocidad y tiempos de vuelta")

	# Fin de carrera por meta de vueltas -> PanelPodio + ultimo_resumen_carrera
	var coches: Array[VehiculoAgente] = carrera.obtener_vehiculos()
	coches[0].vuelta_actual = 2
	carrera._on_vehiculo_checkpoint(coches[0], 0, 2)
	var fin_vueltas_ok: bool = (
		carrera.ha_finalizado()
		and carrera.panel_podio.visible
		and datos.ultimo_resumen_carrera.size() == 3
		and str(datos.ultimo_resumen_carrera[0]["estado"]) == "Finalizado"
		and not coches[1].is_physics_processing()
	)
	_assert_true(fin_vueltas_ok, "R2.2: Cruzar meta de vueltas declara ganador, congela coches, abre PanelPodio y guarda resumen")

	# Modo Libre: eliminación total abre PanelPodio
	carrera.opt_meta_vueltas.select(0)
	carrera.opt_meta_vueltas.item_selected.emit(0)
	carrera._on_reiniciar_pressed()
	for c: VehiculoAgente in carrera.obtener_vehiculos():
		c._marcar_chocado("Chocado")
	_assert_true(
		carrera.ha_finalizado() and carrera.panel_podio.visible,
		"R2.2: En Modo Libre (meta=0), eliminación total abre PanelPodio"
	)

	carrera.queue_free()
	await _esperar_procesos(2)


# ==============================================================================
# R3: export_presets.cfg y preservación de archivos en disco
# ==============================================================================
func _test_r3_export_y_archivos() -> void:
	print("--- Test R3: export_presets.cfg y preservación de archivos ---")
	var cfg := ConfigFile.new()
	var err := cfg.load("res://export_presets.cfg")
	var excl := str(cfg.get_value("preset.0", "exclude_filter", ""))
	var exp_path := str(cfg.get_value("preset.0", "export_path", ""))
	var prod := str(cfg.get_value("preset.0.options", "application/product_name", ""))
	var fver := str(cfg.get_value("preset.0.options", "application/file_version", ""))
	var pver := str(cfg.get_value("preset.0.options", "application/product_version", ""))
	var comp := str(cfg.get_value("preset.0.options", "application/company_name", ""))
	var copy := str(cfg.get_value("preset.0.options", "application/copyright", ""))
	_assert_true(
		err == OK
		and excl.contains("tests/*")
		and excl.contains("Temporales/*")
		and excl.contains("addons/*")
		and exp_path == "Build/Edrive-Lab.exe"
		and not prod.is_empty()
		and not fver.is_empty()
		and not pver.is_empty()
		and not comp.is_empty()
		and not copy.is_empty(),
		"R3.2: export_presets.cfg excluye tests/*, Temporales/*, addons/*, define export_path y metadatos Windows"
	)

	_assert_true(
		not DirAccess.dir_exists_absolute("res://Edrive-Lab")
		and not DirAccess.dir_exists_absolute("res://Temporales")
		and not FileAccess.file_exists("res://Assets/Temas/tema_edrive.tres"),
		"R3.1: Residuos Edrive-Lab/, Temporales/ y Assets/Temas/tema_edrive.tres eliminados"
	)


# ==============================================================================
# R4 (M5): Ablación XAI, Ruido sensorial, Estela 4 modos y Paso +1 tick
# ==============================================================================
func _test_r4_m5_xai_ruido_estela_paso() -> void:
	print("--- Test R4 (M5): XAI VisorRedNeuronal, Ruido, Estela 4 Modos y Paso +1 Tick ---")

	# 1. RedNeuronal máscaras de ablación + restauración bit-exacta
	var red := RedNeuronal.cargar_nivel_o_fallback(10)
	var ent := PackedFloat64Array()
	ent.resize(18)
	ent.fill(0.75)
	var base := red.evaluar(ent)
	red.establecer_ablacion_entrada(5, true)
	red.establecer_ablacion_oculta(2, true)
	var abl := red.evaluar(ent)
	var cambio_abl := not is_equal_approx(base[0], abl[0]) or not is_equal_approx(base[1], abl[1])
	red.limpiar_ablacion()
	var rest := red.evaluar(ent)
	var restaurada_ok := (
		not red.tiene_ablacion_activa()
		and is_equal_approx(base[0], rest[0])
		and is_equal_approx(base[1], rest[1])
	)
	_assert_true(cambio_abl and restaurada_ok, "R4.2: Máscaras de ablación en RedNeuronal alteran salidas y restauran exactitud")

	# 2. EstelaTelemetrica 4 modos de coloración
	var estela := EstelaTelemetrica.new()
	root.add_child(estela)
	estela.registrar_punto(Vector2(0, 0), 1.0, 175.0, 180.0, 0.05, 0.95)
	estela.registrar_punto(Vector2(20, 0), 1.0, 175.0, 180.0, 0.05, 0.95)
	var colores_por_modo: Array[Color] = []
	for m in [
		EstelaTelemetrica.ModoColor.ACCION,
		EstelaTelemetrica.ModoColor.VELOCIDAD,
		EstelaTelemetrica.ModoColor.PROXIMIDAD_MURO,
		EstelaTelemetrica.ModoColor.INTENSIDAD_GIRO,
	]:
		estela.establecer_modo_color(m)
		var cols := estela.obtener_colores()
		if not cols.is_empty():
			colores_por_modo.append(cols[0])
	_assert_true(
		colores_por_modo.size() == 4
		and not colores_por_modo[0].is_equal_approx(colores_por_modo[1])
		and not colores_por_modo[1].is_equal_approx(colores_por_modo[3]),
		"R4.4: EstelaTelemetrica distingue los 4 ModoColor (Acción, Velocidad, Muros, Giro)"
	)

	# Regresión: recorte de EstelaTelemetrica mantiene paridad exacta entre puntos y los 4 arreglos de color
	estela.limpiar()
	estela.longitud_maxima_estela = 30
	for i in range(55):
		estela.registrar_punto(Vector2(float(i) * 5.0, 0.0), 1.0, 150.0, 180.0, 0.2, 0.5)
	var recorte_modos_ok := true
	for m in [
		EstelaTelemetrica.ModoColor.ACCION,
		EstelaTelemetrica.ModoColor.VELOCIDAD,
		EstelaTelemetrica.ModoColor.PROXIMIDAD_MURO,
		EstelaTelemetrica.ModoColor.INTENSIDAD_GIRO,
	]:
		estela.establecer_modo_color(m)
		if estela.obtener_puntos().size() != 30 or estela.obtener_colores().size() != 30:
			recorte_modos_ok = false
	_assert_true(
		recorte_modos_ok,
		"R4.4 Regresión: EstelaTelemetrica recorta exactamente a 30 puntos y 30 colores en todos los ModoColor"
	)
	estela.queue_free()

	# 3. VehiculoAgente ruido_sensores clamp [0, 0.5] y perturbación
	var mundo := Node2D.new()
	root.add_child(mundo)
	var car := (load(RUTA_VEHICULO) as PackedScene).instantiate() as VehiculoAgente
	mundo.add_child(car)
	car.ruido_sensores = 2.0
	var clamp_ruido_ok := is_equal_approx(car.ruido_sensores, 0.5)
	car.ruido_sensores = 0.0
	car._actualizar_sensores()
	var limpio := car.lecturas_sensores.duplicate()
	car.ruido_sensores = 0.4
	car._actualizar_sensores()
	var ruidoso := car.lecturas_sensores.duplicate()
	var difiere := false
	for i in range(limpio.size()):
		if not is_equal_approx(limpio[i], ruidoso[i]):
			difiere = true
			break
	_assert_true(clamp_ruido_ok and difiere, "R4.2: VehiculoAgente.ruido_sensores clampa a [0, 0.5] y perturba lecturas")

	# 4. VisorRedNeuronal: instantánea con sesgos/ablación, click-to-ablate en pausa y guarda humano
	var visor := VisorRedNeuronal.new()
	visor.size = Vector2(340, 240)
	root.add_child(visor)
	car.es_humano = false
	car.cerebro = RedNeuronal.cargar_nivel_o_fallback(10)
	car.ultimas_entradas_ia = ent
	car.cerebro.evaluar(ent)
	car.set_physics_process(false)
	visor.establecer_vehiculo(car)
	var snap := visor.obtener_instantanea_segura()
	var snap_ok: bool = (
		(snap.get("sesgos_oculta", PackedFloat64Array()) as PackedFloat64Array).size() == 8
		and (snap.get("sesgos_salida", PackedFloat64Array()) as PackedFloat64Array).size() == 2
		and (snap.get("ablacion_entradas", PackedByteArray()) as PackedByteArray).size() == 18
		and (snap.get("ablacion_ocultas", PackedByteArray()) as PackedByteArray).size() == 8
	)

	var sal_antes: PackedFloat64Array = (car.cerebro as RedNeuronal).ultimas_salidas.duplicate()
	visor._manejar_clic_nodo("in", 5)
	var reeval_pausa_ok: bool = (
		car.cerebro.mascara_entradas[5] == 0
		and (not is_equal_approx(sal_antes[0], car.cerebro.ultimas_salidas[0]) or not is_equal_approx(sal_antes[1], car.cerebro.ultimas_salidas[1]))
	)
	visor.limpiar_ablacion()
	var reset_ok: bool = not car.cerebro.tiene_ablacion_activa()

	car.es_humano = true
	visor._manejar_clic_nodo("in", 5)
	var guarda_hum_ok: bool = visor._aviso_temporal.contains("manual")
	_assert_true(
		snap_ok and reeval_pausa_ok and reset_ok and guarda_hum_ok,
		"R4.2: VisorRedNeuronal expone sesgos/ablación, re-evalúa contrafactual en pausa y protege modo humano"
	)

	visor.queue_free()
	mundo.queue_free()
	await _esperar_procesos(1)

	# 5. VistaCarreraUI: +1 Tick paso a paso
	_cargar_arquetipo_en_datos(ArquetiposPista.OVALO_CLASICO)
	var carrera: Control = (load(RUTA_CARRERA) as PackedScene).instantiate() as Control
	root.add_child(carrera)
	await _esperar_procesos(2)
	carrera._establecer_pausa(true)
	await _esperar_fisicas(1)
	var coche0: VehiculoAgente = carrera.obtener_vehiculos()[0]
	var ticks_antes: int = int(carrera._metricas_carrera[0]["ticks_activos"])
	var vel_antes: float = coche0.velocidad_actual
	var pos_inicial: Vector2 = coche0.position
	await carrera._on_paso_pressed()
	var ticks_despues: int = int(carrera._metricas_carrera[0]["ticks_activos"])
	var pos_tras_paso: Vector2 = coche0.position
	var avanzo_algo: bool = (pos_tras_paso != pos_inicial) or not is_equal_approx(coche0.velocidad_actual, vel_antes)
	await _esperar_fisicas(4)
	var sigue_congelado: bool = (coche0.position == pos_tras_paso)
	var paso_ok: bool = (
		carrera.esta_pausada()
		and not coche0.is_physics_processing()
		and ticks_despues == ticks_antes + 1
		and avanzo_algo
		and sigue_congelado
	)
	_assert_true(paso_ok, "R4.2: Botón Paso a Paso (+1 Tick) avanza exactamente un frame físico y mantiene pausa")
	carrera.queue_free()
	await _esperar_procesos(2)


# ==============================================================================
# R4 (M6a): Módulos educativos ML
# ==============================================================================
func _test_r4_m6a_educacion_ml() -> void:
	print("--- Test R4 (M6a): Módulos Educativos ML ---")

	# 1. GraficaFitness
	var gf := GraficaFitness.new()
	gf.size = Vector2(400, 220)
	root.add_child(gf)
	gf.agregar_generacion(100.0, 60.0, 20.0)
	gf.agregar_generacion(220.0, 140.0, 50.0)
	var gf_ok := gf.obtener_cantidad_generaciones() == 2
	gf.limpiar()
	_assert_true(gf_ok and gf.obtener_cantidad_generaciones() == 0, "R4.1: GraficaFitness registra y limpia historial de generaciones")
	gf.queue_free()

	# 2. HistogramaGenes (170 genes)
	var n1 := ResourceLoader.load(CerebroEntrenado.ruta_para_nivel(1)) as CerebroEntrenado
	var n10 := ResourceLoader.load(CerebroEntrenado.ruta_para_nivel(10)) as CerebroEntrenado
	var genes_10 := HistogramaGenes.extraer_170_genes(n10)
	var stats_10 := HistogramaGenes.calcular_estadisticas(genes_10)
	var suma_bins := 0
	for b: int in (stats_10["bins"] as PackedInt32Array):
		suma_bins += b
	var hg := HistogramaGenes.new()
	hg.size = Vector2(440, 220)
	root.add_child(hg)
	hg.establecer_cerebros(n1, "Nivel 1", n10, "Nivel 10")
	var resumen_hg := hg.obtener_resumen()
	_assert_true(
		genes_10.size() == 170
		and (stats_10["bins"] as PackedInt32Array).size() == 20
		and suma_bins == 170
		and int(resumen_hg["a"]["count"]) == 170
		and int(resumen_hg["b"]["count"]) == 170,
		"R4.4: HistogramaGenes extrae y agrupa exactamente 170 genes en 20 bins"
	)
	hg.queue_free()

	# 3. PanelGlosario
	var glosario := (load(RUTA_GLOSARIO) as PackedScene).instantiate() as PanelGlosario
	root.add_child(glosario)
	await _esperar_procesos(1)
	var inicio_oculto := not glosario.visible
	var tarjetas := glosario.obtener_tarjetas()
	var cerrado_emitted := {"ok": false}
	glosario.cerrado.connect(func(): cerrado_emitted["ok"] = true)
	glosario.abrir("tanh")
	var abierto_ok := glosario.visible
	glosario.cerrar()
	_assert_true(
		inicio_oculto and tarjetas.size() == 8 and abierto_ok and not glosario.visible and cerrado_emitted["ok"],
		"R4.5: PanelGlosario expone 8 tarjetas educativas y gestiona apertura/cierre con señal"
	)
	glosario.queue_free()

	# 4. EvaluadorGeneralizacion (Matriz 5x4 y Demo Overfitting)
	var eval := EvaluadorGeneralizacion.new()
	root.add_child(eval)
	var mapas_m := EvaluadorGeneralizacion.obtener_mapas_matriz()
	var res_mat := await eval.ejecutar_matriz_generalizacion(10, 60)
	var res_over := await eval.ejecutar_demo_overfitting({
		"tamano_poblacion": 8,
		"generaciones": 3,
		"max_ticks": 120,
		"semilla": 77,
	})
	_assert_true(
		mapas_m.size() == 5
		and res_mat.size() == 20
		and res_over.has("train_score")
		and res_over.has("test_score")
		and res_over.has("brecha")
		and res_over.get("campeon") is CerebroEntrenado
		and Engine.physics_ticks_per_second == 60
		and is_equal_approx(Engine.time_scale, 1.0),
		"R4.3: EvaluadorGeneralizacion completa matriz 5x4 (20 celdas), demo overfitting y restaura reloj"
	)
	eval.queue_free()

	# 5. RetosGuiados
	var retos := RetosGuiados.new()
	root.add_child(retos)
	await _esperar_procesos(1)
	var defs := RetosGuiados.obtener_definiciones_retos()
	var r1 := await retos.evaluar_reto_1_ablacion([4, 5, 6], 80)
	var r2_vacio := await retos.evaluar_reto_2_circuito_adversario({}, 80)
	var ovalo := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
	ovalo["ancho_pista"] = 48.0
	var r2_valido := await retos.evaluar_reto_2_circuito_adversario(ovalo, 100)
	var r3 := await retos.evaluar_reto_3_ingenieria_fisica({}, {}, ovalo, 100)
	_assert_true(
		defs.size() == 3
		and bool(r1.get("valido", false))
		and (r1.get("ranking", []) as Array).size() == 18
		and not bool(r2_vacio.get("valido", true))
		and bool(r2_valido.get("valido", false))
		and bool(r3.get("valido", false))
		and Engine.physics_ticks_per_second == 60,
		"R4.5: RetosGuiados valida retos 1, 2 y 3 limpiamente y restaura reloj del motor"
	)
	retos.queue_free()
	await _esperar_procesos(1)


# ==============================================================================
# R4 (M6b): Laboratorio ML e integración de navegación en vistas
# ==============================================================================
func _test_r4_m6b_laboratorio_y_navegacion() -> void:
	print("--- Test R4 (M6b): Laboratorio ML y Navegación ---")
	var datos := root.get_node("DatosSimulacion")
	datos.limpiar_pista()

	# 1. LaboratorioML fallback a Óvalo Clásico sin mutar DatosSimulacion + 15-30 coches
	var lab: Control = (load(RUTA_LAB_ML) as PackedScene).instantiate() as Control
	root.add_child(lab)
	await _esperar_procesos(2)

	var fallback_ok: bool = (
		datos.celdas_asfalto.is_empty()
		and str(lab._circuito_activo.get("clave", "")) == "ovalo_clasico"
	)
	var cant_coches: int = lab._coches_lab.size()
	var tiene_semitransparente := false
	var tiene_lider_opaco := false
	for c: VehiculoAgente in lab._coches_lab:
		if c.z_index == 5 and is_equal_approx(c.modulate.a, 1.0):
			tiene_lider_opaco = true
		elif c.modulate.a < 0.9:
			tiene_semitransparente = true
	_assert_true(
		fallback_ok and cant_coches >= 15 and cant_coches <= 30 and tiene_semitransparente and tiene_lider_opaco,
		"R4.1: LaboratorioML usa Óvalo Clásico sin mutar DatosSimulacion e instancia %d coches con líder opaco" % cant_coches
	)

	# Slider población + evolución de generación + GraficaFitness
	lab.slider_poblacion.value = 22
	lab._reiniciar_poblacion_lab()
	var pob22_ok: bool = lab._coches_lab.size() == 22
	lab._cerrar_y_evolucionar_generacion()
	var gen1_ok: bool = (
		lab._generacion_actual == 1
		and lab.grafica_fitness.obtener_cantidad_generaciones() == 1
	)
	_assert_true(pob22_ok and gen1_ok, "R4.1: LaboratorioML ajusta población (22) y avanza generación actualizando GraficaFitness")

	# Exportar .tres a user://cerebros/ y registrar en cerebros_sesion
	lab.input_nombre_cerebro.text = "_test_m6b_brain"
	lab._on_guardar_cerebro_pressed()
	var ruta_brain := "user://cerebros/_test_m6b_brain.tres"
	var en_sesion := false
	for entry: Dictionary in datos.cerebros_sesion:
		if str(entry.get("nombre", "")) == "_test_m6b_brain":
			en_sesion = true
			break
	_assert_true(
		FileAccess.file_exists(ruta_brain) and en_sesion,
		"R4.1: LaboratorioML exporta cerebro .tres a user://cerebros/ y lo registra en cerebros_sesion"
	)
	if FileAccess.file_exists(ruta_brain):
		DirAccess.remove_absolute(ruta_brain)

	# Exportación de datos educativos (Fitness CSV/JSON y Matriz CSV/JSON)
	var botones_exp_ok: bool = (
		lab.btn_export_fitness_csv is BotonAnimado
		and lab.btn_export_fitness_json is BotonAnimado
		and lab.btn_export_matriz_csv is BotonAnimado
		and lab.btn_export_matriz_json is BotonAnimado
	)
	var ruta_fit_csv: String = lab.exportar_fitness_datos("csv")
	var ruta_fit_json: String = lab.exportar_fitness_datos("json")
	var fit_csv_txt := FileAccess.get_file_as_string(ruta_fit_csv) if not ruta_fit_csv.is_empty() else ""
	var fit_json_var: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta_fit_json)) if not ruta_fit_json.is_empty() else null
	_assert_true(
		botones_exp_ok
		and fit_csv_txt.begins_with("generacion,mejor,promedio,peor")
		and fit_json_var is Dictionary
		and int((fit_json_var as Dictionary).get("generaciones", 0)) >= 1,
		"R4.1: LaboratorioML exporta evolución de fitness a CSV y JSON válidos"
	)
	for r_tmp: String in [ruta_fit_csv, ruta_fit_json]:
		if not r_tmp.is_empty() and FileAccess.file_exists(r_tmp):
			DirAccess.remove_absolute(r_tmp)

	var mock_matriz: Array[Dictionary] = [{
		"mapa_nombre": "Óvalo Clásico",
		"vehiculo_nombre": "Equilibrado",
		"estado": "Completado",
		"checkpoints": 10,
		"total_checkpoints": 10,
		"vueltas_completadas": 1,
		"velocidad_promedio": 102.5,
		"fitness": 1200.0,
		"chocado": false,
		"motivo": "",
	}]
	lab._on_matriz_completada(mock_matriz)
	var ruta_mat_csv: String = lab.exportar_matriz_datos("csv")
	var ruta_mat_json: String = lab.exportar_matriz_datos("json")
	var mat_csv_txt := FileAccess.get_file_as_string(ruta_mat_csv) if not ruta_mat_csv.is_empty() else ""
	var mat_json_var: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta_mat_json)) if not ruta_mat_json.is_empty() else null
	_assert_true(
		not lab.btn_export_matriz_csv.disabled
		and mat_csv_txt.begins_with("mapa,perfil,estado,")
		and mat_json_var is Dictionary
		and int((mat_json_var as Dictionary).get("completados", 0)) == 1,
		"R4.3: LaboratorioML exporta resultados de matriz 5x4 a CSV y JSON válidos"
	)
	for r_tmp: String in [ruta_mat_csv, ruta_mat_json]:
		if not r_tmp.is_empty() and FileAccess.file_exists(r_tmp):
			DirAccess.remove_absolute(r_tmp)

	# Tabs 2, 3 y 4 + restauración de reloj en _exit_tree()
	lab._seleccionar_tab(1)
	var tab2_ok: bool = lab.tab_generalizacion.visible and lab.grid_matriz.get_child_count() > 0
	lab._seleccionar_tab(2)
	var res_hg: Dictionary = lab.histograma_genes.obtener_resumen()
	var tab3_ok: bool = lab.tab_telemetria.visible and int(res_hg.get("a", {}).get("count", 0)) == 170
	lab._seleccionar_tab(3)
	var tab4_ok: bool = lab.tab_retos.visible and lab.opt_s1.item_count == 18 and lab._slider_fisica_r3.size() == 5
	_assert_true(tab2_ok and tab3_ok and tab4_ok, "R4.3/R4.4/R4.5: Tabs 2, 3 y 4 de LaboratorioML cableados y funcionales")

	# Regresión Tab 4: iniciar Reto 1, cambiar a Tab 1 cancela evaluación, limpia MundoEvaluacionEducativa,
	# re-habilita botones de reto y restaura reloj del motor.
	lab._on_verificar_reto_1()
	await _esperar_fisicas(2)
	lab._seleccionar_tab(0)
	await _esperar_procesos(2)
	_assert_true(
		not lab._retos.esta_ejecutando()
		and root.get_node_or_null("MundoEvaluacionEducativa") == null
		and not lab.btn_reto_1.disabled
		and not lab.btn_reto_2.disabled
		and not lab.btn_reto_3.disabled
		and Engine.physics_ticks_per_second == 60
		and is_equal_approx(Engine.time_scale, 1.0)
		and Engine.max_physics_steps_per_frame == 8,
		"R4.5 Regresión: Cambiar de Tab 4 a Tab 1 cancela Reto activo, libera mundo, reactiva botones y restaura reloj"
	)

	lab._seleccionar_tab(0)
	lab._escala_vel_lab = 4.0
	lab._on_entrenar_pausar_pressed()
	var acelerado_ok: bool = is_equal_approx(Engine.time_scale, 4.0)
	lab.queue_free()
	await _esperar_procesos(2)
	_assert_true(
		acelerado_ok
		and Engine.physics_ticks_per_second == 60
		and is_equal_approx(Engine.time_scale, 1.0)
		and Engine.max_physics_steps_per_frame == 8,
		"R4.1: LaboratorioML._exit_tree() restaura reloj de Engine (60, 1.0, 8)"
	)

	# 2. Navegación en MenuPrincipal, CreadorMapa, ConfiguracionCarrera y VistaCarrera
	var menu: Control = (load(RUTA_MENU) as PackedScene).instantiate() as Control
	root.add_child(menu)
	await _esperar_procesos(1)
	var btn_menu_lab := menu.get_node_or_null("MarginContainer/CenterContainer/PanelCard/CardMargin/VBoxPrincipal/Botones/BtnLabML")
	_assert_true(btn_menu_lab is BotonAnimado, "R4: MenuPrincipal expone BtnLabML como BotonAnimado")
	menu.queue_free()
	await _esperar_procesos(1)

	var creador: Control = (load(RUTA_CREADOR) as PackedScene).instantiate() as Control
	root.add_child(creador)
	await _esperar_procesos(1)
	var btn_ayuda_c: Button = creador.btn_ayuda
	btn_ayuda_c.pressed.emit()
	_assert_true(btn_ayuda_c is BotonAnimado and creador.panel_glosario.visible, "R4.5: CreadorMapa BtnAyuda (?) abre PanelGlosario")
	creador.queue_free()
	await _esperar_procesos(1)

	var cfg: Control = (load(RUTA_CONFIG) as PackedScene).instantiate() as Control
	root.add_child(cfg)
	await _esperar_procesos(1)
	var btn_ayuda_v3: Button = cfg.btn_ayuda
	btn_ayuda_v3.pressed.emit()
	_assert_true(btn_ayuda_v3 is BotonAnimado and cfg.panel_glosario.visible, "R4.5: ConfiguracionCarrera BtnAyuda (?) abre PanelGlosario")
	cfg.queue_free()
	await _esperar_procesos(1)

	_cargar_arquetipo_en_datos(ArquetiposPista.OVALO_CLASICO)
	var carrera: Control = (load(RUTA_CARRERA) as PackedScene).instantiate() as Control
	root.add_child(carrera)
	await _esperar_procesos(2)
	var btn_lab_v4 := carrera.btn_lab_ml as Button
	var btn_ayuda_v4 := carrera.btn_ayuda as Button
	carrera._on_ayuda_pressed()
	var v4_ok: bool = (
		btn_lab_v4 is BotonAnimado
		and btn_ayuda_v4 is BotonAnimado
		and carrera.esta_pausada()
		and carrera.panel_glosario.visible
	)
	_assert_true(v4_ok, "R4.5: VistaCarrera expone BtnLabML y BtnAyuda (?) que pausa la carrera y abre PanelGlosario")
	carrera.queue_free()
	await _esperar_procesos(2)
