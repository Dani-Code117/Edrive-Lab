class_name VistaCarreraUI
extends Control

## Vista 4: Carrera en vivo, reconstrucción de pista y colisiones Layer 1,
## checkpoints horarios invisibles, ciclo de carrera/podio, audio procedural,
## HUD de telemetría con dirty-check y VisorRedNeuronal.

const ESCENA_CONFIGURACION := "res://Assets/Escenas/Vistas/configuracion_carrera.tscn"
const ESCENA_CREADOR := "res://Assets/Escenas/Vistas/creador_mapa.tscn"
const ESCENA_LAB_ML := "res://Assets/Escenas/Vistas/laboratorio_ml.tscn"
const ESCENA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const ESCENA_CHECKPOINT := "res://Assets/Escenas/Componentes/checkpoint.tscn"
const NIVELES_RUIDO: Array[float] = [0.0, 0.10, 0.25, 0.40]
const RUTA_BANDERA_META := "res://Assets/Sprites/bandera_meta.png"
const RUTA_SPRITE_COCHE := "res://Assets/Sprites/coche_base.png"
const FACTOR_ZOOM_INSPECCION: float = 3.0
const FACTOR_ZOOM_CARRERA_HUMANA: float = 2.2
const LOOK_AHEAD_BASE: float = 22.0
const LOOK_AHEAD_VELOCIDAD: float = 28.0
const VEL_SUAVIZADO_CAMARA: float = 10.0
const VEL_SUAVIZADO_ROTACION_CAMARA: float = 8.0

@onready var btn_vel_1x: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/ControlesVelocidad/BtnVel1x
@onready var btn_vel_2x: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/ControlesVelocidad/BtnVel2x
@onready var btn_vel_4x: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/ControlesVelocidad/BtnVel4x
@onready var btn_reiniciar: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnReiniciar
@onready var btn_volver_config: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnVolverConfig
@onready var btn_editar_mapa: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnEditarMapa
@onready var btn_pausa: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnPausa
@onready var btn_paso: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnPaso
@onready var btn_audio: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnAudio
@onready var btn_lab_ml: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnLabML
@onready var btn_ayuda: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBox/BtnAyuda

@onready var btn_rayos: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/BtnRayos
@onready var btn_estela: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/BtnEstela
@onready var opt_meta_vueltas: OptionButton = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/OptMetaVueltas
@onready var btn_modo_estela: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/BtnModoEstela
@onready var btn_ruido: Button = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/BtnRuido
@onready var lbl_estado_carrera: Label = $Layout/BarraSuperior/Margin/VBoxBarra/HBoxSecundaria/LblEstadoCarrera

@onready var area_pista: Control = $Layout/Cuerpo/AreaPista
@onready var viewport_pista: SubViewportContainer = $Layout/Cuerpo/AreaPista/ViewportPista
@onready var sub_viewport_pista: SubViewport = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista
@onready var camara_pista: Camera2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/CamaraPista
@onready var escenario: Node2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario
@onready var tile_map_pista: TileMapLayer = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/TileMapPista
@onready var pista_visual: Node2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/PistaVisual
@onready var linea_meta: Node2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/LineaMeta
@onready var bandera_meta: Sprite2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/BanderaMeta
@onready var nodo_checkpoints: Node2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/Checkpoints
@onready var nodo_vehiculos: Node2D = $Layout/Cuerpo/AreaPista/ViewportPista/SubViewportPista/Escenario/Vehiculos

@onready var contenedor_tarjetas: VBoxContainer = $Layout/Cuerpo/PanelHUD/MarginHUD/ScrollHUD/VBoxHUD/TarjetasTelemetria
@onready var lbl_seccion_visor: Label = $Layout/Cuerpo/PanelHUD/MarginHUD/ScrollHUD/VBoxHUD/LblSeccionVisor
@onready var visor_red: VisorRedNeuronal = $Layout/Cuerpo/PanelHUD/MarginHUD/ScrollHUD/VBoxHUD/VisorRed

@onready var panel_podio: PanelContainer = $PanelPodio
@onready var lbl_titulo_podio: Label = $PanelPodio/VBoxPodio/LblTituloPodio
@onready var lbl_subtitulo_podio: Label = $PanelPodio/VBoxPodio/LblSubtituloPodio
@onready var filas_podio: VBoxContainer = $PanelPodio/VBoxPodio/FilasPodio
@onready var btn_podio_reiniciar: Button = $PanelPodio/VBoxPodio/BotonesPodio/BtnPodioReiniciar
@onready var btn_podio_config: Button = $PanelPodio/VBoxPodio/BotonesPodio/BtnPodioConfig
@onready var btn_podio_cerrar: Button = $PanelPodio/VBoxPodio/BotonesPodio/BtnPodioCerrar
@onready var panel_glosario: Control = $PanelGlosario

var _celdas_activas: Dictionary = {}
var _meta_activa: Vector2i = Vector2i(-1, -1)
var _checkpoints_activos: Array[Vector2i] = []
var _eje_activo: Array[Vector2i] = []
var _radios_activos: Array[float] = []
var _ancho_activo: float = 48.0
var _pos_salida_activa: Vector2 = Vector2.ZERO
var _rot_salida_activa: float = 0.0
var _usando_circuito_fallback: bool = false

var _vehiculos: Array[VehiculoAgente] = []
var _checkpoints: Array[CheckpointArea] = []
var _tarjetas_ui: Array[Dictionary] = []
var _metricas_carrera: Array[Dictionary] = []
var _posiciones_carrera: Array[int] = []
var _indice_inspeccionado: int = -1
var _mostrar_sensores_activo: bool = false
var _mostrar_estela_activo: bool = false
var _carrera_pausada: bool = false
var _pasando_un_tick: bool = false
var _carrera_finalizada: bool = false
var _meta_vueltas_activa: int = 3
var _idx_ruido: int = 0
var _modo_estela_activo: int = EstelaTelemetrica.ModoColor.ACCION
var _cam_pos_completa: Vector2 = Vector2.ZERO
var _cam_zoom_completo: float = 1.0
var _estilo_tarjeta_normal: StyleBoxFlat = null
var _estilo_tarjeta_activa: StyleBoxFlat = null


func _ready() -> void:
	_restaurar_reloj_motor()
	if sub_viewport_pista != null:
		sub_viewport_pista.world_2d = World2D.new()
		sub_viewport_pista.transparent_bg = true
		sub_viewport_pista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if camara_pista != null:
		camara_pista.enabled = true
		camara_pista.ignore_rotation = false
		camara_pista.make_current()
	if escenario != null:
		escenario.position = Vector2.ZERO
		escenario.scale = Vector2.ONE

	_preparar_estilos_tarjetas()
	_conectar_controles_barra()
	_configurar_meta_vueltas_ui()
	_sincronizar_boton_audio()

	area_pista.resized.connect(_ajustar_escenario)
	if viewport_pista != null:
		viewport_pista.resized.connect(_ajustar_escenario)
	linea_meta.draw.connect(_on_linea_meta_draw)

	_cargar_datos_circuito()
	_reconstruir_pista()
	_instanciar_checkpoints()
	_configurar_meta_visual()
	DatosSimulacion.sanitizar_config_vehiculos()
	_instanciar_vehiculos()
	_reiniciar_metricas_carrera()
	_configurar_tarjetas_hud()
	_seleccionar_vehiculo_inspeccion(-1)
	_establecer_velocidad(1.0)
	_actualizar_boton_rayos()
	_actualizar_boton_estela()
	_actualizar_estado_barra()

	_ajustar_escenario()
	call_deferred("_ajustar_escenario")


func _exit_tree() -> void:
	_guardar_resumen_si_activo()
	_detener_audio_motor()
	_carrera_pausada = false
	_pasando_un_tick = false
	_restaurar_reloj_motor()


func _restaurar_reloj_motor() -> void:
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8


func _physics_process(delta: float) -> void:
	if _carrera_pausada or _carrera_finalizada:
		return
	for i in range(mini(_vehiculos.size(), _metricas_carrera.size())):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var met: Dictionary = _metricas_carrera[i]
		if coche.esta_chocado or bool(met.get("finalizado", false)):
			continue
		met["tiempo_total"] = float(met.get("tiempo_total", 0.0)) + delta
		met["tiempo_vuelta_actual"] = float(met.get("tiempo_vuelta_actual", 0.0)) + delta
		met["tiempo_supervivencia"] = float(met.get("tiempo_supervivencia", 0.0)) + delta
		met["suma_velocidad"] = float(met.get("suma_velocidad", 0.0)) + absf(coche.velocidad_actual)
		met["ticks_activos"] = int(met.get("ticks_activos", 0)) + 1
		if coche.ultima_aceleracion_ia < -0.05:
			met["ticks_frenado"] = int(met.get("ticks_frenado", 0)) + 1


func _process(delta: float) -> void:
	_actualizar_telemetria_hud()
	_actualizar_camara(delta)
	_actualizar_audio_motor()


func obtener_vehiculos() -> Array[VehiculoAgente]:
	return _vehiculos


func obtener_checkpoints() -> Array[CheckpointArea]:
	return _checkpoints


func obtener_indice_inspeccionado() -> int:
	return _indice_inspeccionado


func usando_circuito_fallback() -> bool:
	return _usando_circuito_fallback


func esta_pausada() -> bool:
	return _carrera_pausada


func ha_finalizado() -> bool:
	return _carrera_finalizada


func _preparar_estilos_tarjetas() -> void:
	_estilo_tarjeta_normal = StyleBoxFlat.new()
	_estilo_tarjeta_normal.bg_color = Color(0.071, 0.094, 0.133, 0.92)
	_estilo_tarjeta_normal.border_color = Color(0.165, 0.212, 0.282, 1.0)
	_estilo_tarjeta_normal.set_border_width_all(2)
	_estilo_tarjeta_normal.set_corner_radius_all(6)
	_estilo_tarjeta_normal.set_content_margin_all(1.0)

	_estilo_tarjeta_activa = _estilo_tarjeta_normal.duplicate() as StyleBoxFlat
	_estilo_tarjeta_activa.bg_color = Color(0.082, 0.125, 0.185, 0.96)
	_estilo_tarjeta_activa.border_color = Color(0.0, 0.898, 1.0, 1.0)


func _conectar_controles_barra() -> void:
	for btn: Button in [
		btn_vel_1x,
		btn_vel_2x,
		btn_vel_4x,
		btn_rayos,
		btn_estela,
		btn_reiniciar,
		btn_volver_config,
		btn_editar_mapa,
		btn_pausa,
		btn_paso,
		opt_meta_vueltas,
		btn_modo_estela,
		btn_ruido,
		btn_audio,
		btn_lab_ml,
		btn_ayuda,
		btn_podio_reiniciar,
		btn_podio_config,
		btn_podio_cerrar,
	]:
		if btn != null:
			btn.focus_mode = Control.FOCUS_NONE

	btn_vel_1x.pressed.connect(func(): _establecer_velocidad(1.0))
	btn_vel_2x.pressed.connect(func(): _establecer_velocidad(2.0))
	btn_vel_4x.pressed.connect(func(): _establecer_velocidad(4.0))
	btn_rayos.toggled.connect(_on_rayos_toggled)
	if btn_estela != null:
		btn_estela.toggled.connect(_on_estela_toggled)
	btn_reiniciar.pressed.connect(_on_reiniciar_pressed)
	btn_volver_config.pressed.connect(_on_volver_config_pressed)
	btn_editar_mapa.pressed.connect(_on_editar_mapa_pressed)
	if btn_pausa != null:
		btn_pausa.toggled.connect(_on_pausa_toggled)
	if btn_paso != null:
		btn_paso.pressed.connect(_on_paso_pressed)
	if btn_modo_estela != null:
		btn_modo_estela.pressed.connect(_on_ciclar_modo_estela_pressed)
	if btn_ruido != null:
		btn_ruido.pressed.connect(_on_ciclar_ruido_pressed)
	if btn_audio != null:
		btn_audio.toggled.connect(_on_audio_toggled)
	if btn_lab_ml != null:
		btn_lab_ml.pressed.connect(_on_lab_ml_pressed)
	if btn_ayuda != null:
		btn_ayuda.pressed.connect(_on_ayuda_pressed)
	if btn_podio_reiniciar != null:
		btn_podio_reiniciar.pressed.connect(_on_reiniciar_pressed)
	if btn_podio_config != null:
		btn_podio_config.pressed.connect(_on_volver_config_pressed)
	if btn_podio_cerrar != null:
		btn_podio_cerrar.pressed.connect(func():
			if panel_podio != null:
				panel_podio.visible = false
		)


func _configurar_meta_vueltas_ui() -> void:
	_meta_vueltas_activa = DatosSimulacion.sanitizar_meta_vueltas(DatosSimulacion.meta_vueltas, 3)
	DatosSimulacion.meta_vueltas = _meta_vueltas_activa
	if opt_meta_vueltas == null:
		return
	opt_meta_vueltas.clear()
	var opciones := [
		{"id": 0, "texto": "Modo Libre (∞)"},
		{"id": 1, "texto": "Meta: 1 Vuelta"},
		{"id": 2, "texto": "Meta: 2 Vueltas"},
		{"id": 3, "texto": "Meta: 3 Vueltas"},
		{"id": 5, "texto": "Meta: 5 Vueltas"},
		{"id": 10, "texto": "Meta: 10 Vueltas"},
	]
	var idx_sel := -1
	for i in range(opciones.size()):
		var op: Dictionary = opciones[i]
		opt_meta_vueltas.add_item(str(op["texto"]), int(op["id"]))
		if int(op["id"]) == _meta_vueltas_activa:
			idx_sel = i
	if idx_sel < 0:
		opt_meta_vueltas.add_item("Meta: %d Vueltas" % _meta_vueltas_activa, _meta_vueltas_activa)
		idx_sel = opt_meta_vueltas.item_count - 1
	opt_meta_vueltas.select(idx_sel)
	opt_meta_vueltas.item_selected.connect(_on_meta_vueltas_seleccionada)


func _on_meta_vueltas_seleccionada(idx: int) -> void:
	if opt_meta_vueltas == null:
		return
	_meta_vueltas_activa = DatosSimulacion.sanitizar_meta_vueltas(opt_meta_vueltas.get_item_id(idx), 3)
	DatosSimulacion.meta_vueltas = _meta_vueltas_activa
	if DatosSimulacion.has_method("guardar_preferencias"):
		DatosSimulacion.guardar_preferencias()
	_actualizar_estado_barra()
	_verificar_fin_carrera()
	_actualizar_telemetria_hud()


func _sincronizar_boton_audio() -> void:
	if btn_audio == null:
		return
	var silenciado := DatosSimulacion.audio_silenciado
	var audio := _obtener_gestor_audio()
	if audio != null:
		silenciado = audio.esta_silenciado()
	btn_audio.set_pressed_no_signal(silenciado)
	btn_audio.text = "Audio: OFF" if silenciado else "Audio: ON"


func _on_audio_toggled(silenciar: bool) -> void:
	var audio := _obtener_gestor_audio()
	if DatosSimulacion.has_method("establecer_audio_silenciado"):
		DatosSimulacion.establecer_audio_silenciado(silenciar)
	else:
		DatosSimulacion.audio_silenciado = silenciar
		if audio != null:
			audio.establecer_silenciado(silenciar)
	if btn_audio != null:
		btn_audio.set_pressed_no_signal(silenciar)
		btn_audio.text = "Audio: OFF" if silenciar else "Audio: ON"


func _obtener_gestor_audio() -> Node:
	if DatosSimulacion.has_method("obtener_audio"):
		return DatosSimulacion.obtener_audio()
	return null


func _detener_audio_motor() -> void:
	var audio := _obtener_gestor_audio()
	if audio != null:
		audio.actualizar_motor(0.0, false)


func _actualizar_audio_motor() -> void:
	var audio := _obtener_gestor_audio()
	if audio == null:
		return
	if _carrera_pausada or _carrera_finalizada:
		audio.actualizar_motor(0.0, false)
		return
	var idx_objetivo := _indice_inspeccionado
	if idx_objetivo < 0 or idx_objetivo >= _vehiculos.size():
		idx_objetivo = _obtener_indice_vehiculo_humano()
	if idx_objetivo < 0 and not _vehiculos.is_empty():
		for i in range(_vehiculos.size()):
			var c := _vehiculos[i]
			if c != null and is_instance_valid(c) and not c.esta_chocado:
				idx_objetivo = i
				break
	if idx_objetivo >= 0 and idx_objetivo < _vehiculos.size():
		var coche := _vehiculos[idx_objetivo]
		if coche != null and is_instance_valid(coche) and not coche.esta_chocado:
			var ratio := absf(coche.velocidad_actual) / maxf(coche.vel_max, 1.0)
			audio.actualizar_motor(ratio, true)
			return
	audio.actualizar_motor(0.0, false)


func _cargar_datos_circuito() -> void:
	var tiene_datos := (
		not DatosSimulacion.celdas_asfalto.is_empty()
		and DatosSimulacion.tiene_meta
		and DatosSimulacion.celdas_asfalto.has(DatosSimulacion.celda_meta)
		and not DatosSimulacion.ruta_checkpoints.is_empty()
	)

	var tam := float(DatosSimulacion.TAMANIO_CELDA)
	if tiene_datos:
		_usando_circuito_fallback = false
		_celdas_activas = DatosSimulacion.celdas_asfalto.duplicate()
		_meta_activa = DatosSimulacion.celda_meta
		_checkpoints_activos = DatosSimulacion.ruta_checkpoints.duplicate()
		_eje_activo = DatosSimulacion.eje_central.duplicate()
		_radios_activos = DatosSimulacion.radios_eje.duplicate()
		_ancho_activo = DatosSimulacion.ancho_pista if DatosSimulacion.ancho_pista > 0.0 else 48.0
		_pos_salida_activa = (
			DatosSimulacion.posicion_salida
			if DatosSimulacion.posicion_salida != Vector2.ZERO
			else Vector2(_meta_activa) * tam + Vector2.ONE * (tam * 0.5)
		)
		_rot_salida_activa = DatosSimulacion.rotacion_salida
	else:
		# Circuito local determinista 45x27 cuando se abre Vista 4 aislada, sin mutar DatosSimulacion
		_usando_circuito_fallback = true
		var fb_celdas: Dictionary = {}
		for x in range(8, 37):
			for dy in range(-1, 2):
				fb_celdas[Vector2i(x, 6 + dy)] = true
				fb_celdas[Vector2i(x, 20 + dy)] = true
		for y in range(6, 21):
			for dx in range(-1, 2):
				fb_celdas[Vector2i(8 + dx, y)] = true
				fb_celdas[Vector2i(36 + dx, y)] = true

		var fb_meta := Vector2i(22, 6)
		var val := GeneradorCheckpoints.validar_y_generar(fb_celdas, fb_meta, true, DatosSimulacion.TAMANIO_CELDA)
		_celdas_activas = fb_celdas
		_meta_activa = fb_meta
		_checkpoints_activos = val.get("checkpoints", [] as Array[Vector2i])
		_eje_activo = val.get("eje_central", [] as Array[Vector2i])
		_radios_activos = val.get("radios_eje", [] as Array[float])
		_ancho_activo = 48.0
		_pos_salida_activa = Vector2(_meta_activa) * tam + Vector2.ONE * (tam * 0.5)
		_rot_salida_activa = float(val.get("rotacion_salida", 0.0))

	if not _checkpoints_activos.is_empty():
		var pos_cp0 := Vector2(_checkpoints_activos[0]) * tam + Vector2.ONE * (tam * 0.5)
		_rot_salida_activa = (pos_cp0 - _pos_salida_activa).angle()


func _reconstruir_pista() -> void:
	for hijo in pista_visual.get_children():
		pista_visual.remove_child(hijo)
		hijo.queue_free()

	ConstructorPista.construir_en_tilemap(tile_map_pista, _celdas_activas)
	tile_map_pista.visible = false
	ConstructorPista.construir_pista_suave(pista_visual, _celdas_activas, true)


func _instanciar_checkpoints() -> void:
	for hijo in nodo_checkpoints.get_children():
		nodo_checkpoints.remove_child(hijo)
		hijo.queue_free()
	_checkpoints.clear()

	if not ResourceLoader.exists(ESCENA_CHECKPOINT):
		return

	var ps_cp := load(ESCENA_CHECKPOINT) as PackedScene
	if ps_cp == null:
		return

	var tam := float(DatosSimulacion.TAMANIO_CELDA)
	for i in range(_checkpoints_activos.size()):
		var cp_celda := _checkpoints_activos[i]
		var cp := ps_cp.instantiate() as CheckpointArea
		if cp == null:
			continue
		cp.name = "Checkpoint_%d" % i
		cp.id_checkpoint = i
		cp.visible = false
		cp.position = Vector2(cp_celda) * tam + Vector2.ONE * (tam * 0.5)

		var idx_eje := _eje_activo.find(cp_celda)
		var radio_local := float(_radios_activos[idx_eje]) if idx_eje >= 0 and idx_eje < _radios_activos.size() else 0.0
		var radio_cp := clampf(maxf(radio_local, _ancho_activo * 0.5) + 2.0, 16.0, 56.0)

		var col_shape := cp.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col_shape != null:
			var forma := CircleShape2D.new()
			forma.radius = radio_cp
			col_shape.shape = forma

		nodo_checkpoints.add_child(cp)
		_checkpoints.append(cp)


func _configurar_meta_visual() -> void:
	if bandera_meta != null:
		if ResourceLoader.exists(RUTA_BANDERA_META):
			bandera_meta.texture = load(RUTA_BANDERA_META)
		bandera_meta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bandera_meta.scale = Vector2(0.55, 0.55)
		bandera_meta.position = _pos_salida_activa
		bandera_meta.offset = Vector2(0.0, -8.0)
	if linea_meta != null:
		linea_meta.queue_redraw()


func _on_linea_meta_draw() -> void:
	if _meta_activa == Vector2i(-1, -1):
		return
	var tam := float(DatosSimulacion.TAMANIO_CELDA)
	var pm := Vector2(_meta_activa) * tam
	var cuadros := 4
	var sub := tam / float(cuadros)
	for ix in range(cuadros):
		for iy in range(cuadros):
			var es_blanco := (ix + iy) % 2 == 0
			var col := Color(0.95, 0.95, 0.95, 0.72) if es_blanco else Color(0.10, 0.10, 0.12, 0.72)
			linea_meta.draw_rect(Rect2(pm + Vector2(ix * sub, iy * sub), Vector2(sub, sub)), col, true)


func _instanciar_vehiculos() -> void:
	for hijo in nodo_vehiculos.get_children():
		nodo_vehiculos.remove_child(hijo)
		hijo.queue_free()
	_vehiculos.clear()

	if not ResourceLoader.exists(ESCENA_VEHICULO):
		return
	var ps_coche := load(ESCENA_VEHICULO) as PackedScene
	if ps_coche == null:
		return

	var cant_cps := _checkpoints_activos.size()
	var pos_cps := PackedVector2Array()
	for cp_node in _checkpoints:
		pos_cps.append(cp_node.global_position)
	var pos_global := escenario.to_global(_pos_salida_activa)
	for i in range(mini(3, DatosSimulacion.config_vehiculos.size())):
		var cfg: Dictionary = DatosSimulacion.config_vehiculos[i]
		var coche := ps_coche.instantiate() as VehiculoAgente
		if coche == null:
			continue
		coche.name = "Vehiculo_%d" % i
		nodo_vehiculos.add_child(coche)
		coche.configurar(cfg)
		coche.posiciones_checkpoints = pos_cps
		if coche.es_humano or coche.control_manual:
			coche.cerebro = null
		else:
			var cerebro_custom: Variant = cfg.get("cerebro_custom", null)
			if cerebro_custom is CerebroEntrenado and (cerebro_custom as CerebroEntrenado).es_valido():
				coche.cerebro = RedNeuronal.new(cerebro_custom as CerebroEntrenado)
			else:
				coche.cerebro = RedNeuronal.cargar_nivel_o_fallback(coche.nivel_ia)
		coche.mostrar_sensores = _mostrar_sensores_activo
		coche.mostrar_estela = _mostrar_estela_activo
		coche.ruido_sensores = NIVELES_RUIDO[_idx_ruido]
		if coche.estela_telemetrica != null and is_instance_valid(coche.estela_telemetrica):
			coche.estela_telemetrica.establecer_modo_color(_modo_estela_activo as EstelaTelemetrica.ModoColor)
		coche.reiniciar_estado(pos_global, _rot_salida_activa, cant_cps)
		coche.position = _pos_salida_activa
		coche.chocado.connect(_on_vehiculo_chocado)
		coche.checkpoint_alcanzado.connect(_on_vehiculo_checkpoint)
		_vehiculos.append(coche)


func _reiniciar_metricas_carrera() -> void:
	_metricas_carrera.clear()
	_posiciones_carrera.clear()
	for i in range(_vehiculos.size()):
		_metricas_carrera.append({
			"estado": "Corriendo",
			"finalizado": false,
			"tiempo_total": 0.0,
			"tiempo_vuelta_actual": 0.0,
			"mejor_vuelta": -1.0,
			"tiempo_fin": -1.0,
			"tiempo_supervivencia": 0.0,
			"suma_velocidad": 0.0,
			"ticks_activos": 0,
			"ticks_frenado": 0,
			"posicion": i + 1,
		})
		_posiciones_carrera.append(i + 1)
	_carrera_finalizada = false
	if panel_podio != null:
		panel_podio.visible = false


func _configurar_tarjetas_hud() -> void:
	_tarjetas_ui.clear()
	var textura_coche: Texture2D = load(RUTA_SPRITE_COCHE) if ResourceLoader.exists(RUTA_SPRITE_COCHE) else null
	var tarjetas := contenedor_tarjetas.get_children()

	for i in range(tarjetas.size()):
		var tarjeta := tarjetas[i] as PanelContainer
		if tarjeta == null:
			continue
		if i >= _vehiculos.size():
			tarjeta.visible = false
			continue

		tarjeta.visible = true
		var coche := _vehiculos[i]
		var franja: ColorRect = tarjeta.get_node("VBox/FranjaColor")
		var icono: TextureRect = tarjeta.get_node("VBox/Margin/Col/TopRow/IconoCoche")
		var lbl_nombre: Label = tarjeta.get_node("VBox/Margin/Col/TopRow/LblNombre")
		var lbl_pos: Label = tarjeta.get_node("VBox/Margin/Col/TopRow/LblPos")
		var lbl_estado: Label = tarjeta.get_node("VBox/Margin/Col/TopRow/LblEstado")
		var lbl_nivel: Label = tarjeta.get_node("VBox/Margin/Col/MidRow/LblNivelIA")
		var btn_insp: Button = tarjeta.get_node("VBox/Margin/Col/MidRow/BtnInspeccionar")
		if btn_insp != null:
			btn_insp.focus_mode = Control.FOCUS_NONE
		var lbl_vuelta: Label = tarjeta.get_node("VBox/Margin/Col/StatsRow/LblVuelta")
		var lbl_cps: Label = tarjeta.get_node("VBox/Margin/Col/StatsRow/LblCheckpoints")
		var lbl_vel: Label = tarjeta.get_node("VBox/Margin/Col/MetricsRow/LblVel")
		var lbl_tiempos: Label = tarjeta.get_node("VBox/Margin/Col/MetricsRow/LblTiempos")

		franja.color = coche.color_vehiculo
		if textura_coche != null:
			icono.texture = textura_coche
		icono.modulate = coche.color_vehiculo

		lbl_nombre.text = coche.nombre_vehiculo
		lbl_nombre.add_theme_color_override("font_color", coche.color_vehiculo.lightened(0.28))

		var cfg: Dictionary = DatosSimulacion.config_vehiculos[i] if i < DatosSimulacion.config_vehiculos.size() else {}
		if coche.es_humano or coche.control_manual:
			lbl_nivel.text = "Piloto Humano"
			lbl_nivel.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0))
		elif cfg.get("cerebro_custom") is CerebroEntrenado and (cfg["cerebro_custom"] as CerebroEntrenado).es_valido():
			var nom_c := str(cfg.get("nombre_cerebro_custom", (cfg["cerebro_custom"] as CerebroEntrenado).titulo)).strip_edges()
			if nom_c.is_empty():
				nom_c = "Cerebro Lab"
			lbl_nivel.text = "Lab — %s" % nom_c
			lbl_nivel.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0))
		else:
			var titulo_ia := _obtener_titulo_nivel(coche.nivel_ia)
			lbl_nivel.text = "Nivel %d — %s" % [coche.nivel_ia, titulo_ia]
			lbl_nivel.add_theme_color_override("font_color", Color(0.7, 0.78, 0.88, 1.0))

		var idx_local := i
		for con in btn_insp.pressed.get_connections():
			btn_insp.pressed.disconnect(con["callable"])
		btn_insp.pressed.connect(func(): _alternar_inspeccion(idx_local))

		_tarjetas_ui.append({
			"panel": tarjeta,
			"lbl_pos": lbl_pos,
			"lbl_estado": lbl_estado,
			"lbl_vuelta": lbl_vuelta,
			"lbl_cps": lbl_cps,
			"lbl_vel": lbl_vel,
			"lbl_tiempos": lbl_tiempos,
			"btn_insp": btn_insp,
			"ultimo_pos_txt": "",
			"ultimo_pos_num": -1,
			"ultimo_estado_tipo": "",
			"ultimo_estado_texto": "",
			"ultima_vuelta_txt": "",
			"ultimos_cps_txt": "",
			"ultima_vel_txt": "",
			"ultimos_tiempos_txt": "",
		})

	_actualizar_telemetria_hud()


func _obtener_titulo_nivel(nivel: int) -> String:
	var idx := clampi(nivel - 1, 0, DatosSimulacion.NIVELES_IA.size() - 1)
	if idx >= 0 and idx < DatosSimulacion.NIVELES_IA.size():
		return str(DatosSimulacion.NIVELES_IA[idx].get("titulo", "IA"))
	return "IA"


func _alternar_inspeccion(indice: int) -> void:
	if indice == _indice_inspeccionado:
		_seleccionar_vehiculo_inspeccion(-1)
	else:
		_seleccionar_vehiculo_inspeccion(indice)


func _seleccionar_vehiculo_inspeccion(indice: int) -> void:
	if _vehiculos.is_empty() or indice < 0 or indice >= _vehiculos.size():
		_indice_inspeccionado = -1
		if visor_red != null:
			visor_red.establecer_vehiculo(null)
	else:
		_indice_inspeccionado = indice
		var coche_sel := _vehiculos[_indice_inspeccionado]
		if coche_sel == null or not is_instance_valid(coche_sel):
			coche_sel = null
			_indice_inspeccionado = -1
		if visor_red != null:
			visor_red.establecer_vehiculo(coche_sel)

	for i in range(_tarjetas_ui.size()):
		var ui: Dictionary = _tarjetas_ui[i]
		var panel: PanelContainer = ui["panel"]
		var btn: Button = ui["btn_insp"]
		var activo := (i == _indice_inspeccionado)
		if panel != null:
			panel.add_theme_stylebox_override("panel", _estilo_tarjeta_activa if activo else _estilo_tarjeta_normal)
		if btn != null:
			btn.text = "Inspeccionando" if activo else "Inspeccionar"

	_actualizar_titulo_visor()
	_actualizar_estado_barra()


func _actualizar_titulo_visor() -> void:
	if lbl_seccion_visor == null:
		return
	var obj: VehiculoAgente = visor_red.vehiculo_objetivo if visor_red != null else null
	var es_hum := obj != null and is_instance_valid(obj) and (obj.es_humano or obj.control_manual)
	var texto_objetivo := "CONTROL MANUAL EN VIVO" if es_hum else "RED NEURONAL EN VIVO (18 → 8 → 2)"
	if lbl_seccion_visor.text != texto_objetivo:
		lbl_seccion_visor.text = texto_objetivo


func _calcular_posiciones() -> void:
	var n := mini(_vehiculos.size(), _metricas_carrera.size())
	if n <= 0:
		return
	var indices: Array[int] = []
	for i in range(n):
		indices.append(i)

	var tam := float(DatosSimulacion.TAMANIO_CELDA)
	var cant_cps := _checkpoints_activos.size()

	indices.sort_custom(func(a: int, b: int) -> bool:
		var ca := _vehiculos[a]
		var cb := _vehiculos[b]
		var ma: Dictionary = _metricas_carrera[a]
		var mb: Dictionary = _metricas_carrera[b]

		var tier_a := 0 if bool(ma.get("finalizado", false)) else (2 if (ca == null or not is_instance_valid(ca) or ca.esta_chocado) else 1)
		var tier_b := 0 if bool(mb.get("finalizado", false)) else (2 if (cb == null or not is_instance_valid(cb) or cb.esta_chocado) else 1)
		if tier_a != tier_b:
			return tier_a < tier_b

		if tier_a == 0:
			var tf_a := float(ma.get("tiempo_fin", 999999.0))
			var tf_b := float(mb.get("tiempo_fin", 999999.0))
			if not is_equal_approx(tf_a, tf_b):
				return tf_a < tf_b
			return a < b

		if ca.vuelta_actual != cb.vuelta_actual:
			return ca.vuelta_actual > cb.vuelta_actual
		if ca.checkpoints_cruzados != cb.checkpoints_cruzados:
			return ca.checkpoints_cruzados > cb.checkpoints_cruzados

		if tier_a == 1 and cant_cps > 0:
			var idx_a := (ca.ultimo_checkpoint + 1) % cant_cps
			var idx_b := (cb.ultimo_checkpoint + 1) % cant_cps
			var pos_cp_a := Vector2(_checkpoints_activos[idx_a]) * tam + Vector2.ONE * (tam * 0.5)
			var pos_cp_b := Vector2(_checkpoints_activos[idx_b]) * tam + Vector2.ONE * (tam * 0.5)
			var da := ca.position.distance_squared_to(pos_cp_a)
			var db := cb.position.distance_squared_to(pos_cp_b)
			if not is_equal_approx(da, db):
				return da < db
		elif tier_a == 2:
			var sa := float(ma.get("tiempo_supervivencia", 0.0))
			var sb := float(mb.get("tiempo_supervivencia", 0.0))
			if not is_equal_approx(sa, sb):
				return sa > sb

		return a < b
	)

	_posiciones_carrera.resize(n)
	for rango in range(n):
		var idx_v: int = indices[rango]
		_posiciones_carrera[idx_v] = rango + 1
		_metricas_carrera[idx_v]["posicion"] = rango + 1


func _actualizar_telemetria_hud() -> void:
	_calcular_posiciones()
	var cant_cps := _checkpoints_activos.size()
	for i in range(mini(_vehiculos.size(), _tarjetas_ui.size())):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var ui: Dictionary = _tarjetas_ui[i]
		var met: Dictionary = _metricas_carrera[i] if i < _metricas_carrera.size() else {}
		var lbl_pos: Label = ui["lbl_pos"]
		var lbl_estado: Label = ui["lbl_estado"]
		var lbl_vuelta: Label = ui["lbl_vuelta"]
		var lbl_cps: Label = ui["lbl_cps"]
		var lbl_vel: Label = ui["lbl_vel"]
		var lbl_tiempos: Label = ui["lbl_tiempos"]

		var pos_num: int = int(met.get("posicion", i + 1))
		var pos_txt := "%d.º" % pos_num
		if ui.get("ultimo_pos_txt", "") != pos_txt or int(ui.get("ultimo_pos_num", -1)) != pos_num:
			lbl_pos.text = pos_txt
			var col_pos := Color(1.0, 0.84, 0.25, 1.0) if pos_num == 1 else (Color(0.78, 0.86, 0.96, 1.0) if pos_num == 2 else Color(0.80, 0.58, 0.40, 1.0))
			lbl_pos.add_theme_color_override("font_color", col_pos)
			ui["ultimo_pos_txt"] = pos_txt
			ui["ultimo_pos_num"] = pos_num

		var es_fin := bool(met.get("finalizado", false))
		var estado_tipo := "fin" if es_fin else ("chocado" if coche.esta_chocado else "corriendo")
		var estado_texto: String
		if es_fin:
			estado_texto = "Finalizado"
		elif coche.esta_chocado:
			estado_texto = coche.motivo_choque if not coche.motivo_choque.is_empty() else "Chocado"
		else:
			estado_texto = "Corriendo"

		if ui.get("ultimo_estado_tipo", "") != estado_tipo or ui.get("ultimo_estado_texto", "") != estado_texto:
			lbl_estado.text = estado_texto
			if es_fin:
				lbl_estado.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0))
			elif coche.esta_chocado:
				lbl_estado.add_theme_color_override("font_color", Color(0.98, 0.36, 0.36, 1.0))
			else:
				lbl_estado.add_theme_color_override("font_color", Color(0.32, 0.92, 0.56, 1.0))
			ui["ultimo_estado_tipo"] = estado_tipo
			ui["ultimo_estado_texto"] = estado_texto

		var v_mostrada := mini(coche.vuelta_actual, _meta_vueltas_activa) if (es_fin and _meta_vueltas_activa > 0) else coche.vuelta_actual
		var vuelta_txt := (
			"Vuelta: %d/%d" % [v_mostrada, _meta_vueltas_activa]
			if _meta_vueltas_activa > 0
			else "Vuelta: %d (∞)" % v_mostrada
		)
		if ui.get("ultima_vuelta_txt", "") != vuelta_txt:
			lbl_vuelta.text = vuelta_txt
			ui["ultima_vuelta_txt"] = vuelta_txt

		var cps_txt := "Checkpoints: %d (%d/vta)" % [coche.checkpoints_cruzados, cant_cps]
		if ui.get("ultimos_cps_txt", "") != cps_txt:
			lbl_cps.text = cps_txt
			ui["ultimos_cps_txt"] = cps_txt

		var vel_txt := "%d px/s" % int(roundf(absf(coche.velocidad_actual)))
		if ui.get("ultima_vel_txt", "") != vel_txt:
			lbl_vel.text = vel_txt
			ui["ultima_vel_txt"] = vel_txt

		var t_vuelta := float(met.get("tiempo_vuelta_actual", 0.0))
		var mejor_v := float(met.get("mejor_vuelta", -1.0))
		var mejor_txt := "%.1fs" % mejor_v if mejor_v > 0.0 else "--"
		var tiempos_txt := "V: %.1fs | M: %s" % [t_vuelta, mejor_txt]
		if ui.get("ultimos_tiempos_txt", "") != tiempos_txt:
			lbl_tiempos.text = tiempos_txt
			ui["ultimos_tiempos_txt"] = tiempos_txt

	_actualizar_titulo_visor()
	_actualizar_estado_barra()


func _buscar_indice_vehiculo(vehiculo: VehiculoAgente) -> int:
	for i in range(_vehiculos.size()):
		if _vehiculos[i] == vehiculo:
			return i
	return -1


func _on_vehiculo_chocado(vehiculo: VehiculoAgente, motivo: String) -> void:
	var idx := _buscar_indice_vehiculo(vehiculo)
	if idx >= 0 and idx < _metricas_carrera.size():
		_metricas_carrera[idx]["estado"] = motivo if not motivo.is_empty() else "Chocado"
	var audio := _obtener_gestor_audio()
	if audio != null:
		audio.reproducir_choque()
	_verificar_fin_carrera()
	_actualizar_telemetria_hud()


func _on_vehiculo_checkpoint(vehiculo: VehiculoAgente, id_cp: int, vuelta: int) -> void:
	var idx := _buscar_indice_vehiculo(vehiculo)
	var audio := _obtener_gestor_audio()
	if idx >= 0 and idx < _metricas_carrera.size():
		var met: Dictionary = _metricas_carrera[idx]
		if id_cp == 0 and vuelta > 1:
			var t_lap := float(met.get("tiempo_vuelta_actual", 0.0))
			var mejor := float(met.get("mejor_vuelta", -1.0))
			if t_lap > 0.05 and (mejor < 0.0 or t_lap < mejor):
				met["mejor_vuelta"] = t_lap
			met["tiempo_vuelta_actual"] = 0.0
			if audio != null:
				audio.reproducir_meta()
			if _meta_vueltas_activa > 0 and vuelta > _meta_vueltas_activa and not _carrera_finalizada:
				met["finalizado"] = true
				met["estado"] = "Finalizado"
				met["tiempo_fin"] = float(met.get("tiempo_total", 0.0))
		else:
			if audio != null:
				audio.reproducir_checkpoint()
	_verificar_fin_carrera()
	_actualizar_telemetria_hud()


func _verificar_fin_carrera() -> void:
	if _carrera_finalizada or _vehiculos.is_empty():
		return

	var ganador_idx := -1
	var todos_inactivos := true
	for i in range(mini(_vehiculos.size(), _metricas_carrera.size())):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var met: Dictionary = _metricas_carrera[i]
		if _meta_vueltas_activa > 0 and coche.vuelta_actual > _meta_vueltas_activa and not coche.esta_chocado:
			met["finalizado"] = true
			met["estado"] = "Finalizado"
			if float(met.get("tiempo_fin", -1.0)) < 0.0:
				met["tiempo_fin"] = float(met.get("tiempo_total", 0.0))
			if ganador_idx < 0:
				ganador_idx = i
		if not coche.esta_chocado and not bool(met.get("finalizado", false)):
			todos_inactivos = false

	if ganador_idx >= 0:
		_finalizar_carrera("¡%s gana la carrera!" % _vehiculos[ganador_idx].nombre_vehiculo)
	elif todos_inactivos:
		_finalizar_carrera("Todos los vehículos fueron eliminados")


func _finalizar_carrera(subtitulo: String) -> void:
	if _carrera_finalizada:
		return
	_carrera_finalizada = true
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.set_physics_process(false)
	_detener_audio_motor()
	_actualizar_telemetria_hud()
	_guardar_resumen_carrera()
	_mostrar_panel_podio(subtitulo)
	_actualizar_estado_barra()


func _guardar_resumen_si_activo() -> void:
	for met: Dictionary in _metricas_carrera:
		if int(met.get("ticks_activos", 0)) > 0:
			_guardar_resumen_carrera()
			return


func _guardar_resumen_carrera() -> void:
	_calcular_posiciones()
	var resumen: Array[Dictionary] = []
	for i in range(mini(_vehiculos.size(), _metricas_carrera.size())):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var met: Dictionary = _metricas_carrera[i]
		var ticks := maxi(int(met.get("ticks_activos", 0)), 1)
		var vel_prom := float(met.get("suma_velocidad", 0.0)) / float(ticks)
		var pct_frenado := 100.0 * float(met.get("ticks_frenado", 0)) / float(ticks)
		var finalizado := bool(met.get("finalizado", false))
		var vueltas_comp := _meta_vueltas_activa if (finalizado and _meta_vueltas_activa > 0) else maxi(coche.vuelta_actual - 1, 0)
		resumen.append({
			"nombre": coche.nombre_vehiculo,
			"es_humano": coche.es_humano or coche.control_manual,
			"nivel_ia": coche.nivel_ia,
			"posicion": int(met.get("posicion", i + 1)),
			"estado": str(met.get("estado", "Corriendo")),
			"vueltas_completadas": vueltas_comp,
			"checkpoints": coche.checkpoints_cruzados,
			"tiempo_total": float(met.get("tiempo_total", 0.0)),
			"mejor_vuelta": float(met.get("mejor_vuelta", -1.0)),
			"velocidad_promedio": vel_prom,
			"porcentaje_frenado": pct_frenado,
		})
	resumen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["posicion"]) < int(b["posicion"])
	)
	DatosSimulacion.ultimo_resumen_carrera = resumen


func _mostrar_panel_podio(subtitulo: String) -> void:
	if panel_podio == null or filas_podio == null:
		return
	for ch in filas_podio.get_children():
		ch.queue_free()

	if lbl_titulo_podio != null:
		lbl_titulo_podio.text = "PODIO DE CARRERA"
	if lbl_subtitulo_podio != null:
		lbl_subtitulo_podio.text = subtitulo

	for row: Dictionary in DatosSimulacion.ultimo_resumen_carrera:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		var mejor := float(row["mejor_vuelta"])
		var mejor_str := "%.2fs" % mejor if mejor > 0.0 else "--"
		var rol := "Humano" if bool(row["es_humano"]) else ("IA N%d" % int(row["nivel_ia"]))
		lbl.text = "%d.º %s (%s) — %s | Vtas: %d | Mejor: %s | V.Prom: %.0f px/s | Freno: %.0f%%" % [
			int(row["posicion"]),
			str(row["nombre"]),
			rol,
			str(row["estado"]),
			int(row["vueltas_completadas"]),
			mejor_str,
			float(row["velocidad_promedio"]),
			float(row["porcentaje_frenado"]),
		]
		hbox.add_child(lbl)
		filas_podio.add_child(hbox)

	panel_podio.visible = true


func _on_pausa_toggled(pausar: bool) -> void:
	_establecer_pausa(pausar)


func _on_paso_pressed() -> void:
	if _carrera_finalizada or _pasando_un_tick:
		return
	if not _carrera_pausada:
		_establecer_pausa(true)
	_pasando_un_tick = true
	if btn_paso != null:
		btn_paso.disabled = true

	for i in range(_vehiculos.size()):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var finalizado := i < _metricas_carrera.size() and bool(_metricas_carrera[i].get("finalizado", false))
		if not coche.esta_chocado and not finalizado:
			coche.set_physics_process(true)

	var delta_tick := Engine.time_scale / float(maxi(Engine.physics_ticks_per_second, 1))
	for i in range(mini(_vehiculos.size(), _metricas_carrera.size())):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var met: Dictionary = _metricas_carrera[i]
		if coche.esta_chocado or bool(met.get("finalizado", false)):
			continue
		met["tiempo_total"] = float(met.get("tiempo_total", 0.0)) + delta_tick
		met["tiempo_vuelta_actual"] = float(met.get("tiempo_vuelta_actual", 0.0)) + delta_tick
		met["tiempo_supervivencia"] = float(met.get("tiempo_supervivencia", 0.0)) + delta_tick
		met["suma_velocidad"] = float(met.get("suma_velocidad", 0.0)) + absf(coche.velocidad_actual)
		met["ticks_activos"] = int(met.get("ticks_activos", 0)) + 1
		if coche.ultima_aceleracion_ia < -0.05:
			met["ticks_frenado"] = int(met.get("ticks_frenado", 0)) + 1

	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return

	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.set_physics_process(false)

	_pasando_un_tick = false
	if btn_paso != null:
		btn_paso.disabled = false
	_actualizar_telemetria_hud()
	_actualizar_camara(0.0, false)
	if visor_red != null:
		visor_red.actualizar_visor()


func _on_ciclar_modo_estela_pressed() -> void:
	_modo_estela_activo = (_modo_estela_activo + 1) % 4
	var modo := _modo_estela_activo as EstelaTelemetrica.ModoColor
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche) and coche.estela_telemetrica != null and is_instance_valid(coche.estela_telemetrica):
			coche.estela_telemetrica.establecer_modo_color(modo)
	var nombres := ["Acción", "Velocidad", "Muros", "Giro"]
	if btn_modo_estela != null:
		btn_modo_estela.text = "Estela: %s" % nombres[_modo_estela_activo]
	if not _mostrar_estela_activo:
		_on_estela_toggled(true)


func _on_ciclar_ruido_pressed() -> void:
	_idx_ruido = (_idx_ruido + 1) % NIVELES_RUIDO.size()
	var nivel_r := NIVELES_RUIDO[_idx_ruido]
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.ruido_sensores = nivel_r
	if btn_ruido != null:
		btn_ruido.text = "Ruido: %d%%" % int(roundf(nivel_r * 100.0))


func _on_lab_ml_pressed() -> void:
	_guardar_resumen_si_activo()
	_detener_audio_motor()
	_carrera_pausada = false
	_pasando_un_tick = false
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_LAB_ML):
		get_tree().change_scene_to_file(ESCENA_LAB_ML)


func _on_ayuda_pressed() -> void:
	_establecer_pausa(true)
	if panel_glosario != null and panel_glosario.has_method("abrir"):
		panel_glosario.call("abrir", "ag")


func _establecer_pausa(pausar: bool) -> void:
	if _carrera_finalizada and pausar:
		if btn_pausa != null:
			btn_pausa.set_pressed_no_signal(false)
		return
	_carrera_pausada = pausar
	for i in range(_vehiculos.size()):
		var coche := _vehiculos[i]
		if coche == null or not is_instance_valid(coche):
			continue
		var finalizado := i < _metricas_carrera.size() and bool(_metricas_carrera[i].get("finalizado", false))
		if coche.esta_chocado or finalizado or _carrera_finalizada:
			coche.set_physics_process(false)
		else:
			coche.set_physics_process(not pausar)

	if btn_pausa != null:
		btn_pausa.set_pressed_no_signal(pausar)
		btn_pausa.text = "Reanudar" if pausar else "Pausa"
	if pausar:
		_detener_audio_motor()
		_guardar_resumen_si_activo()
	_actualizar_estado_barra()


func _actualizar_estado_barra() -> void:
	if lbl_estado_carrera == null:
		return
	if _carrera_finalizada:
		lbl_estado_carrera.text = "Carrera finalizada"
	elif _carrera_pausada:
		lbl_estado_carrera.text = "Pausada — usa +1 Tick o clic en nodos del visor"
	elif _indice_inspeccionado < 0:
		lbl_estado_carrera.text = "Pulsa «Inspeccionar» en un coche para ver su red 18→8→2"
	elif _meta_vueltas_activa > 0:
		lbl_estado_carrera.text = "Meta: %d vueltas" % _meta_vueltas_activa
	else:
		lbl_estado_carrera.text = "Modo Libre (sin límite de vueltas)"


func _establecer_velocidad(escala: float) -> void:
	var escala_segura := clampf(escala, 1.0, 4.0)
	Engine.physics_ticks_per_second = int(round(60.0 * escala_segura))
	Engine.time_scale = escala_segura
	Engine.max_physics_steps_per_frame = maxi(8, int(ceil(escala_segura * 4.0)))
	if btn_vel_1x != null:
		btn_vel_1x.set_pressed_no_signal(is_equal_approx(escala_segura, 1.0))
	if btn_vel_2x != null:
		btn_vel_2x.set_pressed_no_signal(is_equal_approx(escala_segura, 2.0))
	if btn_vel_4x != null:
		btn_vel_4x.set_pressed_no_signal(is_equal_approx(escala_segura, 4.0))


func _on_rayos_toggled(activo: bool) -> void:
	_mostrar_sensores_activo = activo
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.mostrar_sensores = activo
			if coche.dibujo_sensores != null:
				coche.dibujo_sensores.visible = activo
				coche.dibujo_sensores.queue_redraw()
	_actualizar_boton_rayos()


func _actualizar_boton_rayos() -> void:
	if btn_rayos != null:
		btn_rayos.set_pressed_no_signal(_mostrar_sensores_activo)
		btn_rayos.text = "Rayos: ON" if _mostrar_sensores_activo else "Rayos: OFF"


func _on_estela_toggled(activo: bool) -> void:
	_mostrar_estela_activo = activo
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.mostrar_estela = activo
	_actualizar_boton_estela()


func _actualizar_boton_estela() -> void:
	if btn_estela != null:
		btn_estela.set_pressed_no_signal(_mostrar_estela_activo)
		btn_estela.text = "Estela: ON" if _mostrar_estela_activo else "Estela: OFF"
	if btn_modo_estela != null:
		btn_modo_estela.modulate.a = 1.0 if _mostrar_estela_activo else 0.60


func _on_reiniciar_pressed() -> void:
	_carrera_finalizada = false
	_carrera_pausada = false
	_pasando_un_tick = false
	if btn_paso != null:
		btn_paso.disabled = false
	if panel_podio != null:
		panel_podio.visible = false
	var cant_cps := _checkpoints_activos.size()
	var pos_global := escenario.to_global(_pos_salida_activa)
	for coche in _vehiculos:
		if coche != null and is_instance_valid(coche):
			coche.reiniciar_estado(pos_global, _rot_salida_activa, cant_cps)
			coche.position = _pos_salida_activa
			coche.mostrar_sensores = _mostrar_sensores_activo
			coche.mostrar_estela = _mostrar_estela_activo
			coche.set_physics_process(true)
			if coche.cerebro is RedNeuronal:
				(coche.cerebro as RedNeuronal)._reiniciar_instantaneas()
	_reiniciar_metricas_carrera()
	if btn_pausa != null:
		btn_pausa.set_pressed_no_signal(false)
		btn_pausa.text = "Pausa"
	_actualizar_estado_barra()
	_actualizar_telemetria_hud()
	_actualizar_camara(0.0, true)
	if visor_red != null:
		visor_red.actualizar_visor()


func _on_volver_config_pressed() -> void:
	_guardar_resumen_si_activo()
	_detener_audio_motor()
	_carrera_pausada = false
	_pasando_un_tick = false
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_CONFIGURACION):
		get_tree().change_scene_to_file(ESCENA_CONFIGURACION)


func _on_editar_mapa_pressed() -> void:
	_guardar_resumen_si_activo()
	_detener_audio_motor()
	_carrera_pausada = false
	_pasando_un_tick = false
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_CREADOR):
		get_tree().change_scene_to_file(ESCENA_CREADOR)


func _ajustar_escenario() -> void:
	if area_pista == null or escenario == null:
		return
	escenario.position = Vector2.ZERO
	escenario.scale = Vector2.ONE

	var tam_contenedor := area_pista.size
	if viewport_pista != null and viewport_pista.size.x > 0.0 and viewport_pista.size.y > 0.0:
		tam_contenedor = viewport_pista.size
	var ancho_mapa := float(DatosSimulacion.ANCHO_GRID * DatosSimulacion.TAMANIO_CELDA)
	var alto_mapa := float(DatosSimulacion.ALTO_GRID * DatosSimulacion.TAMANIO_CELDA)
	if ancho_mapa <= 0.0 or alto_mapa <= 0.0 or tam_contenedor.x <= 0.0 or tam_contenedor.y <= 0.0:
		return

	if sub_viewport_pista != null and (viewport_pista == null or not viewport_pista.stretch):
		var tam_vp := Vector2i(maxi(int(round(tam_contenedor.x)), 1), maxi(int(round(tam_contenedor.y)), 1))
		if sub_viewport_pista.size != tam_vp:
			sub_viewport_pista.size = tam_vp

	var escala := minf(tam_contenedor.x / ancho_mapa, tam_contenedor.y / alto_mapa)
	if escala <= 0.01:
		return

	_cam_pos_completa = Vector2(ancho_mapa * 0.5, alto_mapa * 0.5)
	_cam_zoom_completo = escala
	_actualizar_camara(0.0, true)


func _obtener_indice_vehiculo_humano() -> int:
	for i in range(_vehiculos.size()):
		var coche := _vehiculos[i]
		if coche != null and is_instance_valid(coche) and (coche.es_humano or coche.control_manual):
			return i
	return -1


func esta_en_camara_carreras() -> bool:
	if _indice_inspeccionado >= 0:
		if _indice_inspeccionado < _vehiculos.size():
			var coche_sel := _vehiculos[_indice_inspeccionado]
			return coche_sel != null and is_instance_valid(coche_sel) and (coche_sel.es_humano or coche_sel.control_manual)
		return false
	return _obtener_indice_vehiculo_humano() >= 0


func _calcular_objetivo_camara_carreras(coche: VehiculoAgente) -> Dictionary:
	var dir_frente := Vector2.RIGHT.rotated(coche.rotation)
	var factor_vel := clampf(coche.velocidad_actual / maxf(coche.vel_max, 1.0), 0.0, 1.0)
	var look_ahead := LOOK_AHEAD_BASE + LOOK_AHEAD_VELOCIDAD * factor_vel
	var zoom_carr := _cam_zoom_completo * FACTOR_ZOOM_CARRERA_HUMANA
	return {
		"pos": coche.position + dir_frente * look_ahead,
		"zoom": Vector2(zoom_carr, zoom_carr),
		"rot": coche.rotation + PI * 0.5,
	}


func _actualizar_camara(delta: float, inmediato: bool = false) -> void:
	if camara_pista == null:
		return
	camara_pista.enabled = true
	camara_pista.ignore_rotation = false

	var objetivo_pos := _cam_pos_completa
	var objetivo_zoom := Vector2(_cam_zoom_completo, _cam_zoom_completo)
	var objetivo_rot := 0.0

	if _indice_inspeccionado >= 0:
		if _indice_inspeccionado < _vehiculos.size() and is_instance_valid(_vehiculos[_indice_inspeccionado]):
			var coche_insp := _vehiculos[_indice_inspeccionado]
			if coche_insp.es_humano or coche_insp.control_manual:
				var obj_carr := _calcular_objetivo_camara_carreras(coche_insp)
				objetivo_pos = obj_carr["pos"]
				objetivo_zoom = obj_carr["zoom"]
				objetivo_rot = obj_carr["rot"]
			else:
				objetivo_pos = coche_insp.position
				var zoom_insp := _cam_zoom_completo * FACTOR_ZOOM_INSPECCION
				objetivo_zoom = Vector2(zoom_insp, zoom_insp)
				objetivo_rot = 0.0
		else:
			_seleccionar_vehiculo_inspeccion(-1)
	else:
		var idx_humano := _obtener_indice_vehiculo_humano()
		if idx_humano >= 0:
			var obj_carr := _calcular_objetivo_camara_carreras(_vehiculos[idx_humano])
			objetivo_pos = obj_carr["pos"]
			objetivo_zoom = obj_carr["zoom"]
			objetivo_rot = obj_carr["rot"]

	if inmediato:
		camara_pista.position = objetivo_pos
		camara_pista.zoom = objetivo_zoom
		camara_pista.rotation = objetivo_rot
	else:
		var delta_real := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
		var t := clampf(delta_real * VEL_SUAVIZADO_CAMARA, 0.0, 1.0)
		var t_rot := clampf(delta_real * VEL_SUAVIZADO_ROTACION_CAMARA, 0.0, 1.0)
		camara_pista.position = camara_pista.position.lerp(objetivo_pos, t)
		camara_pista.zoom = camara_pista.zoom.lerp(objetivo_zoom, t)
		camara_pista.rotation = lerp_angle(camara_pista.rotation, objetivo_rot, t_rot)
