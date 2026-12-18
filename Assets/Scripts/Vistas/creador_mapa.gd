extends Control

const ESCENA_MENU := "res://Assets/Escenas/Vistas/menu_principal.tscn"
const ESCENA_CONFIGURACION := "res://Assets/Escenas/Vistas/configuracion_carrera.tscn"

@onready var lbl_estado: Label = $Layout/BarraSuperior/Margin/HBox/LblEstado
@onready var btn_deshacer: Button = $Layout/BarraSuperior/Margin/HBox/BtnDeshacer
@onready var btn_rehacer: Button = $Layout/BarraSuperior/Margin/HBox/BtnRehacer
@onready var btn_guardar_mapa: Button = $Layout/BarraSuperior/Margin/HBox/BtnGuardarMapa
@onready var btn_cargar_mapa: Button = $Layout/BarraSuperior/Margin/HBox/BtnCargarMapa
@onready var btn_ayuda: Button = $Layout/BarraSuperior/Margin/HBox/BtnAyuda
@onready var btn_volver: Button = $Layout/BarraSuperior/Margin/HBox/BtnVolver
@onready var btn_editar: Button = $Layout/BarraSuperior/Margin/HBox/BtnEditar
@onready var btn_confirmar: Button = $Layout/BarraSuperior/Margin/HBox/BtnConfirmar

@onready var panel_lateral: PanelContainer = $Layout/Cuerpo/PanelLateral

@onready var btn_pincel: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnPincel
@onready var btn_borrador: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnBorrador
@onready var btn_meta: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnMeta
@onready var opt_grosor: OptionButton = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/HBoxGrosor/OptGrosor
@onready var btn_arq_ovalo: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnArqOvalo
@onready var btn_arq_enlazadas: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnArqEnlazadas
@onready var btn_arq_horquilla: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnArqHorquilla
@onready var opt_preset_mapa: OptionButton = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/OptPresetMapa
@onready var btn_galeria_mapas: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnGaleriaMapas
@onready var btn_limpiar: Button = $Layout/Cuerpo/PanelLateral/Margin/ScrollHerramientas/VBox/BtnLimpiar

@onready var area_lienzo: Control = $Layout/Cuerpo/AreaLienzo
@onready var editor_pista: Node2D = $Layout/Cuerpo/AreaLienzo/EditorPista
@onready var center_guia_vacia: CenterContainer = $Layout/Cuerpo/AreaLienzo/CenterGuiaVacia
@onready var panel_glosario: Control = $PanelGlosario


var _en_vista_previa: bool = false
var _presets_mapas: Array[MapaPreset] = []
var _modal_galeria: PanelContainer = null
var _grid_galeria: GridContainer = null
var _opt_filtro_galeria: OptionButton = null
var _modal_archivo: PanelContainer = null
var _lbl_titulo_modal_archivo: Label = null
var _input_nombre_archivo: LineEdit = null
var _box_guardar_archivo: HBoxContainer = null
var _scroll_lista_archivos: ScrollContainer = null
var _vbox_lista_archivos: VBoxContainer = null
var _lbl_estado_modal_archivo: Label = null


func _ready() -> void:
	var grupo := ButtonGroup.new()
	btn_pincel.button_group = grupo
	btn_borrador.button_group = grupo
	btn_meta.button_group = grupo

	_configurar_selector_grosor()
	_configurar_selector_presets_mapas()

	btn_pincel.pressed.connect(func(): editor_pista.establecer_herramienta(editor_pista.Herramienta.PINCEL))
	btn_borrador.pressed.connect(func(): editor_pista.establecer_herramienta(editor_pista.Herramienta.BORRADOR))
	btn_meta.pressed.connect(func(): editor_pista.establecer_herramienta(editor_pista.Herramienta.META))
	opt_grosor.item_selected.connect(_on_grosor_seleccionado)
	btn_arq_ovalo.pressed.connect(func(): cargar_arquetipo_pista(ArquetiposPista.OVALO_CLASICO))
	btn_arq_enlazadas.pressed.connect(func(): cargar_arquetipo_pista(ArquetiposPista.S_ENLAZADAS))
	btn_arq_horquilla.pressed.connect(func(): cargar_arquetipo_pista(ArquetiposPista.HORQUILLA_TECNICA))
	opt_preset_mapa.item_selected.connect(_on_preset_mapa_seleccionado)
	btn_galeria_mapas.pressed.connect(_abrir_galeria_mapas)
	btn_limpiar.pressed.connect(_on_limpiar_pressed)
	btn_deshacer.pressed.connect(_on_deshacer_pressed)
	btn_rehacer.pressed.connect(_on_rehacer_pressed)
	btn_guardar_mapa.pressed.connect(_abrir_modal_guardar)
	btn_cargar_mapa.pressed.connect(_abrir_modal_cargar)
	if btn_ayuda != null:
		btn_ayuda.pressed.connect(func():
			if panel_glosario != null and panel_glosario.has_method("abrir"):
				panel_glosario.call("abrir", "fitness")
		)
	btn_volver.pressed.connect(_on_volver_pressed)
	btn_editar.pressed.connect(_on_editar_pressed)
	btn_confirmar.pressed.connect(_on_confirmar_pressed)

	area_lienzo.gui_input.connect(editor_pista.procesar_input_lienzo)
	area_lienzo.resized.connect(_on_area_lienzo_resized)
	editor_pista.pista_actualizada.connect(_on_pista_actualizada)
	editor_pista.historial_cambiado.connect(_on_historial_cambiado)

	_on_area_lienzo_resized()
	var validacion: Dictionary = editor_pista.obtener_validacion()
	_on_pista_actualizada(validacion["valido"], validacion["mensaje"])
	_actualizar_botones_historial()
	_actualizar_guia_lienzo_vacio()


func _actualizar_guia_lienzo_vacio() -> void:
	if center_guia_vacia != null and editor_pista != null:
		center_guia_vacia.visible = (not _en_vista_previa) and editor_pista.celdas_asfalto.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var foco := get_viewport().gui_get_focus_owner()
		if foco is LineEdit or foco is TextEdit:
			return
		var kev := event as InputEventKey
		if kev.ctrl_pressed or kev.meta_pressed:
			if kev.keycode == KEY_Z:
				if kev.shift_pressed:
					_on_rehacer_pressed()
				else:
					_on_deshacer_pressed()
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_Y:
				_on_rehacer_pressed()
				get_viewport().set_input_as_handled()


func _on_area_lienzo_resized() -> void:
	editor_pista.ajustar_a_contenedor(area_lienzo.size)


func _configurar_selector_grosor() -> void:
	opt_grosor.clear()
	opt_grosor.add_item("1x1 (Fino)", 1)
	opt_grosor.add_item("2x2", 2)
	opt_grosor.add_item("3x3 (Estándar)", 3)
	opt_grosor.add_item("4x4", 4)
	opt_grosor.add_item("5x5 (Ancho)", 5)
	opt_grosor.add_item("6x6", 6)
	opt_grosor.add_item("7x7 (Muy Ancho)", 7)
	opt_grosor.select(2) # 3x3 por defecto


func _configurar_selector_presets_mapas() -> void:
	_presets_mapas = MapaPreset.cargar_todos()
	opt_preset_mapa.clear()
	opt_preset_mapa.add_item("50 circuitos rápidos...", 0)
	for preset: MapaPreset in _presets_mapas:
		opt_preset_mapa.add_item("#%02d %s (%dx%d)" % [preset.id, preset.nombre, preset.grosor_celdas, preset.grosor_celdas], preset.id)
	opt_preset_mapa.select(0)


func _on_grosor_seleccionado(index: int) -> void:
	var grosor := opt_grosor.get_item_id(index)
	editor_pista.establecer_grosor(grosor)


func _seleccionar_grosor_ui(grosor: int) -> void:
	for i in range(opt_grosor.item_count):
		if opt_grosor.get_item_id(i) == grosor:
			opt_grosor.select(i)
			return


func _salir_vista_previa_si_activa() -> void:
	if _en_vista_previa:
		_en_vista_previa = false
		btn_editar.visible = false
		panel_lateral.visible = true
		btn_confirmar.text = "Confirmar Pista"
		_actualizar_guia_lienzo_vacio()


func cargar_arquetipo_pista(indice_o_clave: Variant) -> void:
	var arq := ArquetiposPista.obtener_arquetipo(indice_o_clave, DatosSimulacion.TAMANIO_CELDA)
	_salir_vista_previa_si_activa()

	var grosor := int(arq.get("grosor_sugerido", 3))
	_seleccionar_grosor_ui(grosor)
	editor_pista.cargar_arquetipo(
		arq.get("celdas", {}),
		arq.get("celda_meta", Vector2i(-1, -1)),
		grosor
	)
	_actualizar_botones_historial()


func cargar_preset_mapa(preset: MapaPreset) -> void:
	if preset == null:
		return
	_salir_vista_previa_si_activa()
	var grosor := clampi(preset.grosor_celdas, 1, 7)
	_seleccionar_grosor_ui(grosor)
	editor_pista.cargar_arquetipo(
		preset.obtener_diccionario_celdas(),
		preset.celda_meta,
		grosor
	)
	_actualizar_botones_historial()
	lbl_estado.text = "Preset #%02d '%s' cargado (edítalo o confirma)." % [preset.id, preset.nombre]
	lbl_estado.modulate = Color(0.45, 0.90, 0.98)


func _on_preset_mapa_seleccionado(index: int) -> void:
	var pid := opt_preset_mapa.get_item_id(index)
	if pid <= 0:
		return
	for preset: MapaPreset in _presets_mapas:
		if preset.id == pid:
			cargar_preset_mapa(preset)
			return


func guardar_circuito_usuario(nombre: String) -> Dictionary:
	var res: Dictionary = editor_pista.guardar_circuito_usuario(nombre)
	lbl_estado.text = str(res.get("mensaje", ""))
	lbl_estado.modulate = Color(0.45, 0.95, 0.55) if bool(res.get("ok", false)) else Color(0.95, 0.5, 0.4)
	return res


func cargar_circuito_usuario(nombre_o_ruta: String) -> Dictionary:
	_salir_vista_previa_si_activa()
	var res: Dictionary = editor_pista.cargar_circuito_usuario(nombre_o_ruta)
	if bool(res.get("ok", false)):
		_seleccionar_grosor_ui(int(res.get("grosor", editor_pista.grosor_pincel)))
		_actualizar_botones_historial()
		lbl_estado.text = str(res.get("mensaje", "Circuito cargado."))
		lbl_estado.modulate = Color(0.45, 0.95, 0.55)
	else:
		lbl_estado.text = str(res.get("mensaje", "Error al cargar circuito."))
		lbl_estado.modulate = Color(0.95, 0.5, 0.4)
	return res


func _on_deshacer_pressed() -> void:
	if editor_pista.deshacer():
		_seleccionar_grosor_ui(editor_pista.grosor_pincel)
	_actualizar_botones_historial()


func _on_rehacer_pressed() -> void:
	if editor_pista.rehacer():
		_seleccionar_grosor_ui(editor_pista.grosor_pincel)
	_actualizar_botones_historial()


func _on_historial_cambiado(_puede_des: bool, _puede_reh: bool) -> void:
	_actualizar_botones_historial()


func _actualizar_botones_historial() -> void:
	if btn_deshacer != null:
		btn_deshacer.disabled = not editor_pista.puede_deshacer()
	if btn_rehacer != null:
		btn_rehacer.disabled = not editor_pista.puede_rehacer()


func _on_pista_actualizada(es_valida: bool, mensaje: String) -> void:
	btn_confirmar.disabled = not es_valida
	lbl_estado.text = mensaje
	lbl_estado.modulate = Color(0.45, 0.95, 0.55) if es_valida else Color(0.95, 0.78, 0.4)
	_actualizar_guia_lienzo_vacio()


func _on_limpiar_pressed() -> void:
	editor_pista.limpiar_todo()
	_actualizar_botones_historial()


func _on_volver_pressed() -> void:
	get_tree().change_scene_to_file(ESCENA_MENU)


func _on_editar_pressed() -> void:
	_en_vista_previa = false
	btn_editar.visible = false
	panel_lateral.visible = true
	btn_confirmar.text = "Confirmar Pista"
	editor_pista.volver_a_edicion()
	var validacion: Dictionary = editor_pista.obtener_validacion()
	_on_pista_actualizada(validacion["valido"], validacion["mensaje"])
	_actualizar_botones_historial()
	_actualizar_guia_lienzo_vacio()


func _on_confirmar_pressed() -> void:
	var validacion: Dictionary = editor_pista.obtener_validacion()
	if not validacion.get("valido", false):
		return

	if not _en_vista_previa:
		var eje: Array[Vector2i] = validacion.get("eje_central", [] as Array[Vector2i])
		var radios: Array[float] = validacion.get("radios_eje", [] as Array[float])
		var ancho := maxf(float(editor_pista.grosor_pincel * DatosSimulacion.TAMANIO_CELDA), 32.0)
		DatosSimulacion.guardar_pista(
			editor_pista.celdas_asfalto,
			editor_pista.celda_meta,
			validacion["checkpoints"],
			validacion["rotacion_salida"],
			eje,
			radios,
			ancho
		)
		_en_vista_previa = true
		panel_lateral.visible = false
		btn_editar.visible = true
		btn_confirmar.text = "Continuar a Vehículos →"
		editor_pista.mostrar_vista_previa_tilemap()
		lbl_estado.text = "¡Pista suavizada lista! (%d checkpoints)" % validacion["checkpoints"].size()
		lbl_estado.modulate = Color(0.45, 0.95, 0.55)
		_actualizar_botones_historial()
		_actualizar_guia_lienzo_vacio()
		return

	if ResourceLoader.exists(ESCENA_CONFIGURACION):
		get_tree().change_scene_to_file(ESCENA_CONFIGURACION)
	else:
		lbl_estado.text = "Pista guardada (%d checkpoints). Vista 3 (Configuración) pendiente." % validacion["checkpoints"].size()
		lbl_estado.modulate = Color(0.45, 0.85, 1.0)


func _crear_estilo_modal() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.065, 0.088, 0.128, 0.98)
	st.border_color = Color(0.0, 0.898, 1.0, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(14)
	return st


func _asegurar_modal_galeria() -> void:
	if _modal_galeria != null:
		return
	_modal_galeria = PanelContainer.new()
	_modal_galeria.name = "ModalGaleriaMapas"
	_modal_galeria.visible = false
	_modal_galeria.z_index = 20
	_modal_galeria.add_theme_stylebox_override("panel", _crear_estilo_modal())
	_modal_galeria.set_anchors_preset(Control.PRESET_CENTER)
	_modal_galeria.custom_minimum_size = Vector2(760, 480)
	_modal_galeria.offset_left = -380
	_modal_galeria.offset_top = -240
	_modal_galeria.offset_right = 380
	_modal_galeria.offset_bottom = 240
	add_child(_modal_galeria)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_modal_galeria.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var lbl := Label.new()
	lbl.text = "Galería de 50 Presets de Circuitos"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 18)
	top.add_child(lbl)

	_opt_filtro_galeria = OptionButton.new()
	_opt_filtro_galeria.custom_minimum_size = Vector2(180, 32)
	_opt_filtro_galeria.add_item("Todas las categorías", 0)
	var cats: Dictionary = {}
	for preset: MapaPreset in _presets_mapas:
		var c := preset.categoria.strip_edges()
		if not c.is_empty() and not cats.has(c):
			cats[c] = true
			_opt_filtro_galeria.add_item(c)
	_opt_filtro_galeria.item_selected.connect(func(_idx: int): _poblar_galeria_mapas())
	top.add_child(_opt_filtro_galeria)

	var btn_cerrar := BotonAnimado.new()
	btn_cerrar.text = "Cerrar"
	btn_cerrar.custom_minimum_size = Vector2(90, 32)
	btn_cerrar.pressed.connect(func(): _modal_galeria.visible = false)
	top.add_child(btn_cerrar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_grid_galeria = GridContainer.new()
	_grid_galeria.columns = 3
	_grid_galeria.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_galeria.add_theme_constant_override("h_separation", 8)
	_grid_galeria.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid_galeria)


func _poblar_galeria_mapas() -> void:
	if _grid_galeria == null:
		return
	for ch in _grid_galeria.get_children():
		ch.queue_free()
	var filtro := ""
	if _opt_filtro_galeria != null and _opt_filtro_galeria.selected > 0:
		filtro = _opt_filtro_galeria.get_item_text(_opt_filtro_galeria.selected)
	for preset: MapaPreset in _presets_mapas:
		if not filtro.is_empty() and preset.categoria.strip_edges() != filtro:
			continue
		var btn := BotonAnimado.new()
		btn.custom_minimum_size = Vector2(220, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "#%02d %s\n[%dx%d | %s]" % [preset.id, preset.nombre, preset.grosor_celdas, preset.grosor_celdas, preset.categoria]
		btn.tooltip_text = preset.descripcion
		btn.add_theme_font_size_override("font_size", 12)
		var p_ref := preset
		btn.pressed.connect(func():
			_modal_galeria.visible = false
			cargar_preset_mapa(p_ref)
		)
		_grid_galeria.add_child(btn)


func _abrir_galeria_mapas() -> void:
	_asegurar_modal_galeria()
	_poblar_galeria_mapas()
	_modal_galeria.visible = true


func _asegurar_modal_archivo() -> void:
	if _modal_archivo != null:
		return
	_modal_archivo = PanelContainer.new()
	_modal_archivo.name = "ModalArchivoCircuito"
	_modal_archivo.visible = false
	_modal_archivo.z_index = 20
	_modal_archivo.add_theme_stylebox_override("panel", _crear_estilo_modal())
	_modal_archivo.set_anchors_preset(Control.PRESET_CENTER)
	_modal_archivo.custom_minimum_size = Vector2(460, 320)
	_modal_archivo.offset_left = -230
	_modal_archivo.offset_top = -160
	_modal_archivo.offset_right = 230
	_modal_archivo.offset_bottom = 160
	add_child(_modal_archivo)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_modal_archivo.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	_lbl_titulo_modal_archivo = Label.new()
	_lbl_titulo_modal_archivo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_titulo_modal_archivo.add_theme_font_size_override("font_size", 17)
	top.add_child(_lbl_titulo_modal_archivo)

	var btn_cerrar := BotonAnimado.new()
	btn_cerrar.text = "Cerrar"
	btn_cerrar.custom_minimum_size = Vector2(80, 30)
	btn_cerrar.pressed.connect(func(): _modal_archivo.visible = false)
	top.add_child(btn_cerrar)

	_box_guardar_archivo = HBoxContainer.new()
	_box_guardar_archivo.add_theme_constant_override("separation", 8)
	vbox.add_child(_box_guardar_archivo)

	_input_nombre_archivo = LineEdit.new()
	_input_nombre_archivo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_nombre_archivo.placeholder_text = "Nombre del circuito (ej. mi_pista_01)"
	_box_guardar_archivo.add_child(_input_nombre_archivo)

	var btn_ok_guardar := BotonAnimado.new()
	btn_ok_guardar.text = "Guardar JSON"
	btn_ok_guardar.custom_minimum_size = Vector2(115, 34)
	btn_ok_guardar.pressed.connect(func():
		var res := guardar_circuito_usuario(_input_nombre_archivo.text)
		_lbl_estado_modal_archivo.text = str(res.get("mensaje", ""))
		if bool(res.get("ok", false)):
			_modal_archivo.visible = false
	)
	_box_guardar_archivo.add_child(btn_ok_guardar)

	_scroll_lista_archivos = ScrollContainer.new()
	_scroll_lista_archivos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_lista_archivos.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll_lista_archivos)

	_vbox_lista_archivos = VBoxContainer.new()
	_vbox_lista_archivos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vbox_lista_archivos.add_theme_constant_override("separation", 6)
	_scroll_lista_archivos.add_child(_vbox_lista_archivos)

	_lbl_estado_modal_archivo = Label.new()
	_lbl_estado_modal_archivo.add_theme_font_size_override("font_size", 12)
	_lbl_estado_modal_archivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_estado_modal_archivo)


func _abrir_modal_guardar() -> void:
	_asegurar_modal_archivo()
	_lbl_titulo_modal_archivo.text = "Guardar Circuito Propio (user://circuitos/)"
	_box_guardar_archivo.visible = true
	_scroll_lista_archivos.visible = false
	_lbl_estado_modal_archivo.text = ""
	if _input_nombre_archivo.text.strip_edges().is_empty():
		_input_nombre_archivo.text = "mi_circuito"
	_modal_archivo.visible = true
	_input_nombre_archivo.grab_focus()


func _abrir_modal_cargar() -> void:
	_asegurar_modal_archivo()
	_lbl_titulo_modal_archivo.text = "Cargar Circuito Guardado"
	_box_guardar_archivo.visible = false
	_scroll_lista_archivos.visible = true
	_lbl_estado_modal_archivo.text = ""

	for ch in _vbox_lista_archivos.get_children():
		ch.queue_free()

	var archivos: Array[Dictionary] = editor_pista.listar_circuitos_usuario()
	if archivos.is_empty():
		_lbl_estado_modal_archivo.text = "No hay circuitos guardados aún en user://circuitos/."
	else:
		for item: Dictionary in archivos:
			var btn := BotonAnimado.new()
			btn.text = "%s (%s)" % [str(item["nombre"]), str(item["archivo"])]
			btn.custom_minimum_size = Vector2(0, 34)
			var ruta := str(item["ruta"])
			btn.pressed.connect(func():
				var res := cargar_circuito_usuario(ruta)
				if bool(res.get("ok", false)):
					_modal_archivo.visible = false
				else:
					_lbl_estado_modal_archivo.text = str(res.get("mensaje", "Error al cargar."))
			)
			_vbox_lista_archivos.add_child(btn)

	_modal_archivo.visible = true
