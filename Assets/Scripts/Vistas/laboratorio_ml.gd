class_name LaboratorioMLUI
extends Control

## Estudio Educativo de Machine Learning (R4.1, R4.3, R4.4, R4.5):
## Tab 1: Entrenamiento en vivo (15-30 coches simultáneos + líder + gráfica + exportación .tres)
## Tab 2: Generalización (matriz 5x4) y demostración guiada de Overfitting
## Tab 3: Histograma de 170 genes + comparación Humano vs IA
## Tab 4: Prácticas / Retos guiados 1-3 + Glosario contextual (?)

const ESCENA_MENU := "res://Assets/Escenas/Vistas/menu_principal.tscn"
const ESCENA_CARRERA := "res://Assets/Escenas/Vistas/vista_carrera.tscn"
const ESCENA_CONFIG := "res://Assets/Escenas/Vistas/configuracion_carrera.tscn"
const ESCENA_CREADOR := "res://Assets/Escenas/Vistas/creador_mapa.tscn"
const ESCENA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const ESCENA_CHECKPOINT := "res://Assets/Escenas/Componentes/checkpoint.tscn"
const DIR_CEREBROS_USUARIO := "user://cerebros"
const DIR_REPORTES_ML := "user://reportes_ml"

const EvaluadorScript := preload("res://Assets/Scripts/Educacion/evaluador_generalizacion.gd")
const RetosScript := preload("res://Assets/Scripts/Educacion/retos_guiados.gd")
const GraficaFitnessScript := preload("res://Assets/Scripts/Educacion/grafica_fitness.gd")
const HistogramaGenesScript := preload("res://Assets/Scripts/Educacion/histograma_genes.gd")

const MAX_TICKS_GEN: int = 900
const VELOCIDADES_LAB: Array[float] = [1.0, 2.0, 4.0, 8.0]

@onready var btn_tab_1: Button = $Layout/BarraSuperior/Margin/HBox/TabsNav/BtnTab1
@onready var btn_tab_2: Button = $Layout/BarraSuperior/Margin/HBox/TabsNav/BtnTab2
@onready var btn_tab_3: Button = $Layout/BarraSuperior/Margin/HBox/TabsNav/BtnTab3
@onready var btn_tab_4: Button = $Layout/BarraSuperior/Margin/HBox/TabsNav/BtnTab4
@onready var btn_glosario: Button = $Layout/BarraSuperior/Margin/HBox/BtnGlosario
@onready var btn_ir_carrera: Button = $Layout/BarraSuperior/Margin/HBox/BtnIrCarrera
@onready var btn_volver_menu: Button = $Layout/BarraSuperior/Margin/HBox/BtnVolverMenu

@onready var tab_entrenamiento: Control = $Layout/Cuerpo/TabStack/TabEntrenamiento
@onready var tab_generalizacion: Control = $Layout/Cuerpo/TabStack/TabGeneralizacion
@onready var tab_telemetria: Control = $Layout/Cuerpo/TabStack/TabTelemetria
@onready var tab_retos: Control = $Layout/Cuerpo/TabStack/TabRetos

# Tab 1: Entrenamiento en Vivo
@onready var opt_circuito_lab: OptionButton = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/OptCircuitoLab
@onready var lbl_poblacion: Label = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/LblPoblacion
@onready var slider_poblacion: HSlider = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/SliderPoblacion
@onready var lbl_tasa_mut: Label = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/LblTasaMut
@onready var slider_tasa_mut: HSlider = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/SliderTasaMut
@onready var lbl_sigma: Label = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/LblSigma
@onready var slider_sigma: HSlider = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/SliderSigma
@onready var lbl_elitismo: Label = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/LblElitismo
@onready var slider_elitismo: HSlider = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/SliderElitismo
@onready var opt_vel_lab: OptionButton = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/OptVelLab
@onready var btn_entrenar_pausar: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesRun/BtnEntrenarPausar
@onready var btn_siguiente_gen: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesRun/BtnSiguienteGen
@onready var btn_reiniciar_lab: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesAccion/BtnReiniciarLab
@onready var btn_rayos_lider: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesAccion/BtnRayosLider
@onready var input_nombre_cerebro: LineEdit = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/InputNombreCerebro
@onready var btn_guardar_cerebro: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesExport/BtnGuardarCerebro
@onready var btn_probar_carrera: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesExport/BtnProbarCarrera
@onready var btn_export_fitness_csv: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesExportDatos/BtnExportFitnessCSV
@onready var btn_export_fitness_json: Button = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/BotonesExportDatos/BtnExportFitnessJSON
@onready var lbl_estado_lab: Label = $Layout/Cuerpo/TabStack/TabEntrenamiento/PanelControles/Margin/Scroll/VBox/PanelEstadoLab/LblEstadoLab

@onready var area_sim_lab: Control = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab
@onready var vp_container_lab: SubViewportContainer = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab
@onready var sub_vp_lab: SubViewport = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab
@onready var camara_lab: Camera2D = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab/CamaraLab
@onready var escenario_lab: Node2D = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab/EscenarioLab
@onready var pista_lab: Node2D = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab/EscenarioLab/PistaLab
@onready var checkpoints_lab: Node2D = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab/EscenarioLab/CheckpointsLab
@onready var vehiculos_lab: Node2D = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/PanelViewport/AreaSimLab/ViewportLab/SubViewportLab/EscenarioLab/VehiculosLab
@onready var grafica_fitness: Control = $Layout/Cuerpo/TabStack/TabEntrenamiento/VBoxVisual/GraficaFitness

# Tab 2: Generalización y Overfitting
@onready var opt_cerebro_gen: OptionButton = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/ControlesMatriz/OptCerebroGen
@onready var btn_ejecutar_matriz: Button = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/ControlesMatriz/BtnEjecutarMatriz
@onready var btn_cancelar_eval: Button = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/ControlesMatriz/BtnCancelarEval
@onready var opt_gen_overfitting: OptionButton = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelOverfitting/Margin/VBox/ControlesOverfitting/OptGenOverfitting
@onready var btn_demo_overfitting: Button = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelOverfitting/Margin/VBox/ControlesOverfitting/BtnDemoOverfitting
@onready var lbl_progreso_matriz: Label = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/LblProgresoMatriz
@onready var btn_export_matriz_csv: Button = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/BotonesExportMatriz/BtnExportMatrizCSV
@onready var btn_export_matriz_json: Button = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/BotonesExportMatriz/BtnExportMatrizJSON
@onready var grid_matriz: GridContainer = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelMatriz/Margin/VBox/ScrollMatriz/GridMatriz
@onready var lbl_resumen_overfitting: Label = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelOverfitting/Margin/VBox/LblResumenOverfitting
@onready var grafica_overfitting: Control = $Layout/Cuerpo/TabStack/TabGeneralizacion/BodyGen/PanelOverfitting/Margin/VBox/GraficaOverfitting

# Tab 3: Telemetría e Histograma 170 Genes
@onready var opt_cerebro_hist_a: OptionButton = $Layout/Cuerpo/TabStack/TabTelemetria/TopTel/OptCerebroHistA
@onready var opt_cerebro_hist_b: OptionButton = $Layout/Cuerpo/TabStack/TabTelemetria/TopTel/OptCerebroHistB
@onready var btn_refrescar_tel: Button = $Layout/Cuerpo/TabStack/TabTelemetria/TopTel/BtnRefrescarTel
@onready var histograma_genes: Control = $Layout/Cuerpo/TabStack/TabTelemetria/HistogramaGenes
@onready var vbox_tabla_comparativa: VBoxContainer = $Layout/Cuerpo/TabStack/TabTelemetria/PanelComparativa/Margin/VBox/ScrollComp/TablaComparativa

# Tab 4: Prácticas / Retos Guiados
@onready var lbl_desc_reto_1: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/LblDescReto1
@onready var opt_s1: OptionButton = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/BoxSensores/OptS1
@onready var opt_s2: OptionButton = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/BoxSensores/OptS2
@onready var opt_s3: OptionButton = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/BoxSensores/OptS3
@onready var btn_reto_1: Button = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/BtnReto1
@onready var lbl_res_reto_1: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto1/Margin/VBox/LblResReto1

@onready var lbl_desc_reto_2: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto2/Margin/VBox/LblDescReto2
@onready var lbl_pista_reto_2: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto2/Margin/VBox/LblPistaReto2
@onready var btn_ir_editor_r2: Button = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto2/Margin/VBox/BtnIrEditorR2
@onready var btn_reto_2: Button = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto2/Margin/VBox/BtnReto2
@onready var lbl_res_reto_2: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto2/Margin/VBox/LblResReto2

@onready var lbl_desc_reto_3: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto3/Margin/VBox/LblDescReto3
@onready var box_fisica_r3: VBoxContainer = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto3/Margin/VBox/BoxFisicaR3
@onready var btn_reto_3: Button = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto3/Margin/VBox/BtnReto3
@onready var lbl_res_reto_3: Label = $Layout/Cuerpo/TabStack/TabRetos/ScrollRetos/HBoxRetos/CardReto3/Margin/VBox/LblResReto3

@onready var panel_glosario: Control = $PanelGlosario

var _evaluador: Node = null
var _retos: Node = null
var _presets_mapas: Array[MapaPreset] = []
var _catalogo_cerebros: Array[Dictionary] = []

var _tab_activo: int = 0
var _circuito_activo: Dictionary = {}
var _posiciones_cp: Array[Vector2] = []
var _pos_salida: Vector2 = Vector2.ZERO
var _rot_salida: float = 0.0

var _poblacion: Array[RedNeuronal] = []
var _coches_lab: Array[VehiculoAgente] = []
var _prev_pos_lab: Array[Vector2] = []
var _distancias_lab: PackedFloat64Array = PackedFloat64Array()
var _ticks_vivos_lab: PackedInt32Array = PackedInt32Array()
var _generacion_actual: int = 0
var _tick_gen: int = 0
var _entrenando_activo: bool = false
var _pausado_lab: bool = false
var _avanzar_una_gen: bool = false
var _mostrar_rayos_lider: bool = true
var _escala_vel_lab: float = 2.0
var _rng_lab: RandomNumberGenerator = RandomNumberGenerator.new()
var _mejor_red_lab: RedNeuronal = null
var _mejor_fitness_lab: float = -1.0
var _slider_fisica_r3: Dictionary = {}
var _cfg_fisica_r3: Dictionary = {}
var _reto_en_curso: bool = false
var _reto_token: int = 0
var _ultimos_resultados_matriz: Array[Dictionary] = []
var _ultimo_resumen_overfitting: Dictionary = {}


func _ready() -> void:
	_restaurar_reloj_motor()
	_rng_lab.seed = 202699

	if sub_vp_lab != null:
		sub_vp_lab.world_2d = World2D.new()
		sub_vp_lab.transparent_bg = true
		sub_vp_lab.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if camara_lab != null:
		camara_lab.enabled = true
		camara_lab.make_current()

	_evaluador = EvaluadorScript.new()
	_evaluador.name = "EvaluadorGeneralizacion"
	add_child(_evaluador)
	_evaluador.matriz_progreso.connect(_on_matriz_progreso)
	_evaluador.matriz_completada.connect(_on_matriz_completada)
	_evaluador.overfitting_progreso.connect(_on_overfitting_progreso)
	_evaluador.overfitting_completado.connect(_on_overfitting_completado)

	_retos = RetosScript.new()
	_retos.name = "RetosGuiados"
	add_child(_retos)

	_conectar_navegacion()
	_configurar_tab_entrenamiento()
	_configurar_tab_generalizacion()
	_configurar_tab_telemetria()
	_configurar_tab_retos()
	_refrescar_catalogos_cerebros()

	_cargar_circuito_inicial()
	_reiniciar_poblacion_lab()
	_seleccionar_tab(0)


func _exit_tree() -> void:
	_entrenando_activo = false
	_pausado_lab = false
	_reto_token += 1
	_reto_en_curso = false
	if _evaluador != null and is_instance_valid(_evaluador):
		_evaluador.cancelar()
	if _retos != null and is_instance_valid(_retos):
		_retos.cancelar()
	_limpiar_coches_lab()
	_restaurar_reloj_motor()


func _restaurar_reloj_motor() -> void:
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8


func _aplicar_velocidad_lab() -> void:
	if _tab_activo != 0 or not _entrenando_activo or _pausado_lab:
		_restaurar_reloj_motor()
		return
	var esc := clampf(_escala_vel_lab, 1.0, 8.0)
	Engine.physics_ticks_per_second = int(round(60.0 * esc))
	Engine.time_scale = esc
	Engine.max_physics_steps_per_frame = maxi(8, int(ceil(esc * 4.0)))


func _conectar_navegacion() -> void:
	var btns_tabs := [btn_tab_1, btn_tab_2, btn_tab_3, btn_tab_4]
	for i in range(btns_tabs.size()):
		var idx := i
		btns_tabs[i].pressed.connect(func(): _seleccionar_tab(idx))
	btn_glosario.pressed.connect(func():
		if panel_glosario != null and panel_glosario.has_method("abrir"):
			var temas := ["ag", "overfitting", "topologia", "fitness"]
			panel_glosario.call("abrir", temas[clampi(_tab_activo, 0, temas.size() - 1)])
	)
	btn_ir_carrera.pressed.connect(_on_ir_carrera_pressed)
	btn_volver_menu.pressed.connect(_on_volver_menu_pressed)


func _seleccionar_tab(indice: int) -> void:
	_tab_activo = clampi(indice, 0, 3)
	var paneles := [tab_entrenamiento, tab_generalizacion, tab_telemetria, tab_retos]
	var btns := [btn_tab_1, btn_tab_2, btn_tab_3, btn_tab_4]
	for i in range(paneles.size()):
		paneles[i].visible = (i == _tab_activo)
		btns[i].set_pressed_no_signal(i == _tab_activo)

	if _tab_activo != 0 and _entrenando_activo and not _pausado_lab:
		_establecer_pausa_lab(true)
	if _tab_activo != 1 and _evaluador != null and _evaluador.esta_ejecutando():
		_evaluador.cancelar()
		_actualizar_estado_eval(false)
	if _tab_activo != 3:
		if _retos != null:
			_retos.cancelar()
		if _reto_en_curso:
			_reto_token += 1
			_establecer_retos_en_curso(false)
	if _tab_activo == 2:
		_refrescar_catalogos_cerebros()
		_actualizar_histograma_genes()
		_actualizar_tabla_comparativa()
	elif _tab_activo == 3:
		_actualizar_estado_pista_reto2()
	_aplicar_velocidad_lab()
	if _tab_activo == 0:
		call_deferred("_ajustar_camara_lab")


func _configurar_tab_entrenamiento() -> void:
	_presets_mapas = MapaPreset.cargar_todos()
	opt_circuito_lab.clear()
	opt_circuito_lab.add_item("Pista Activa (Editor / Óvalo)", 0)
	opt_circuito_lab.add_item("Arquetipo: Óvalo Clásico", -1)
	opt_circuito_lab.add_item("Arquetipo: S-Enlazadas", -2)
	opt_circuito_lab.add_item("Arquetipo: Horquilla Técnica", -3)
	for p: MapaPreset in _presets_mapas:
		opt_circuito_lab.add_item("#%02d %s (%dx%d)" % [p.id, p.nombre, p.grosor_celdas, p.grosor_celdas], p.id)
	opt_circuito_lab.select(0)
	opt_circuito_lab.item_selected.connect(_on_circuito_lab_seleccionado)

	slider_poblacion.value_changed.connect(func(v: float): lbl_poblacion.text = "Población: %d coches" % int(roundf(v)))
	slider_tasa_mut.value_changed.connect(func(v: float): lbl_tasa_mut.text = "Tasa de mutación: %.2f" % v)
	slider_sigma.value_changed.connect(func(v: float): lbl_sigma.text = "Intensidad (σ): %.2f" % v)
	slider_elitismo.value_changed.connect(func(v: float): lbl_elitismo.text = "Elitismo: %d" % int(roundf(v)))

	opt_vel_lab.clear()
	for v_escala in VELOCIDADES_LAB:
		opt_vel_lab.add_item("Velocidad: %dx" % int(v_escala), int(v_escala))
	opt_vel_lab.select(1) # 2x por defecto
	opt_vel_lab.item_selected.connect(func(idx: int):
		_escala_vel_lab = float(opt_vel_lab.get_item_id(idx))
		_aplicar_velocidad_lab()
	)

	btn_entrenar_pausar.pressed.connect(_on_entrenar_pausar_pressed)
	btn_siguiente_gen.pressed.connect(_on_siguiente_gen_pressed)
	btn_reiniciar_lab.pressed.connect(_reiniciar_poblacion_lab)
	btn_rayos_lider.toggled.connect(func(on: bool):
		_mostrar_rayos_lider = on
		btn_rayos_lider.text = "Rayos Líder: ON" if on else "Rayos Líder: OFF"
		_actualizar_lider_visual()
	)
	btn_guardar_cerebro.pressed.connect(_on_guardar_cerebro_pressed)
	btn_probar_carrera.pressed.connect(_on_probar_en_carrera_pressed)
	btn_export_fitness_csv.pressed.connect(func(): exportar_fitness_datos("csv"))
	btn_export_fitness_json.pressed.connect(func(): exportar_fitness_datos("json"))
	area_sim_lab.resized.connect(_ajustar_camara_lab)


func _cargar_circuito_inicial() -> void:
	var ds_circ: Dictionary = EvaluadorScript.construir_circuito_desde_datos()
	if not ds_circ.is_empty():
		_aplicar_circuito_lab(ds_circ)
	else:
		var ovalo := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
		ovalo["ancho_pista"] = 48.0
		_aplicar_circuito_lab(ovalo)


func _on_circuito_lab_seleccionado(idx: int) -> void:
	var cid := opt_circuito_lab.get_item_id(idx)
	if cid == 0:
		_cargar_circuito_inicial()
	elif cid == -1:
		var a := ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16)
		a["ancho_pista"] = 48.0
		_aplicar_circuito_lab(a)
	elif cid == -2:
		var a := ArquetiposPista.obtener_arquetipo(ArquetiposPista.S_ENLAZADAS, 16)
		a["ancho_pista"] = 48.0
		_aplicar_circuito_lab(a)
	elif cid == -3:
		var a := ArquetiposPista.obtener_arquetipo(ArquetiposPista.HORQUILLA_TECNICA, 16)
		a["ancho_pista"] = 48.0
		_aplicar_circuito_lab(a)
	else:
		for p: MapaPreset in _presets_mapas:
			if p.id == cid:
				_aplicar_circuito_lab(p.a_diccionario_circuito())
				break
	_reiniciar_poblacion_lab()


func _aplicar_circuito_lab(circuito: Dictionary) -> void:
	_circuito_activo = circuito
	for h in pista_lab.get_children():
		pista_lab.remove_child(h)
		h.queue_free()
	for h in checkpoints_lab.get_children():
		checkpoints_lab.remove_child(h)
		h.queue_free()

	ConstructorPista.construir_pista_suave(pista_lab, circuito["celdas"], true)

	var validacion: Dictionary = circuito.get("validacion", {})
	var cps: Array[Vector2i] = validacion.get("checkpoints", [] as Array[Vector2i])
	var eje: Array[Vector2i] = validacion.get("eje_central", [] as Array[Vector2i])
	var radios: Array[float] = validacion.get("radios_eje", [] as Array[float])
	var tam := float(circuito.get("tam_celda", 16))
	var ancho := float(circuito.get("ancho_pista", 48.0))

	_pos_salida = Vector2(circuito.get("celda_meta", Vector2i(22, 6))) * tam + Vector2.ONE * (tam * 0.5)
	_rot_salida = float(validacion.get("rotacion_salida", 0.0))
	if not cps.is_empty():
		var pos_cp0 := Vector2(cps[0]) * tam + Vector2.ONE * (tam * 0.5)
		_rot_salida = (pos_cp0 - _pos_salida).angle()

	_posiciones_cp.clear()
	if ResourceLoader.exists(ESCENA_CHECKPOINT):
		var ps_cp := load(ESCENA_CHECKPOINT) as PackedScene
		for i in range(cps.size()):
			var pos_cp := Vector2(cps[i]) * tam + Vector2.ONE * (tam * 0.5)
			_posiciones_cp.append(pos_cp)
			var cp := ps_cp.instantiate() as CheckpointArea
			cp.id_checkpoint = i
			cp.visible = false
			cp.position = pos_cp
			var idx_eje := eje.find(cps[i])
			var r_loc := float(radios[idx_eje]) if idx_eje >= 0 and idx_eje < radios.size() else 0.0
			var r_cp := clampf(maxf(r_loc, ancho * 0.5) + 2.0, 16.0, 56.0)
			var col_s := cp.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if col_s != null:
				var f := CircleShape2D.new()
				f.radius = r_cp
				col_s.shape = f
			checkpoints_lab.add_child(cp)

	call_deferred("_ajustar_camara_lab")


func _ajustar_camara_lab() -> void:
	if area_sim_lab == null or camara_lab == null:
		return
	var tam_cont := area_sim_lab.size
	if vp_container_lab != null and vp_container_lab.size.x > 0.0:
		tam_cont = vp_container_lab.size
	var ancho_m := float(DatosSimulacion.ANCHO_GRID * DatosSimulacion.TAMANIO_CELDA)
	var alto_m := float(DatosSimulacion.ALTO_GRID * DatosSimulacion.TAMANIO_CELDA)
	if tam_cont.x <= 4.0 or tam_cont.y <= 4.0:
		return
	var esc := minf(tam_cont.x / ancho_m, tam_cont.y / alto_m)
	camara_lab.position = Vector2(ancho_m * 0.5, alto_m * 0.5)
	camara_lab.zoom = Vector2(maxf(esc, 0.05), maxf(esc, 0.05))


func _reiniciar_poblacion_lab() -> void:
	_entrenando_activo = false
	_pausado_lab = false
	_avanzar_una_gen = false
	_generacion_actual = 0
	_tick_gen = 0
	_mejor_red_lab = null
	_mejor_fitness_lab = -1.0

	var tam_pob := clampi(int(roundf(slider_poblacion.value)), 15, 30)
	_poblacion.clear()
	for i in range(tam_pob):
		var red := RedNeuronal.new()
		red.inicializar_aleatorio(_rng_lab.randi() & 0x7fffffff, 1.0)
		if i % 2 == 0:
			red.sesgos_salida[0] = _rng_lab.randf_range(0.20, 0.70)
		_poblacion.append(red)

	if grafica_fitness != null and grafica_fitness.has_method("limpiar"):
		grafica_fitness.call("limpiar")
	_instanciar_coches_generacion(false)
	_actualizar_botones_lab()
	_restaurar_reloj_motor()


func _limpiar_coches_lab() -> void:
	for c in _coches_lab:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_coches_lab.clear()
	if vehiculos_lab != null:
		for h in vehiculos_lab.get_children():
			vehiculos_lab.remove_child(h)
			h.queue_free()


func _instanciar_coches_generacion(activo: bool) -> void:
	_limpiar_coches_lab()
	if not ResourceLoader.exists(ESCENA_VEHICULO):
		return
	var ps_car := load(ESCENA_VEHICULO) as PackedScene
	var cant_cps := _posiciones_cp.size()
	var cps_packed := PackedVector2Array(_posiciones_cp)
	var cfg := {
		"nombre": "Agente",
		"color": Color(0.25, 0.85, 1.0, 1.0),
		"velocidad_maxima": 0.70,
		"aceleracion": 0.70,
		"frenado": 0.70,
		"control": 0.70,
		"agarre": 0.70,
		"nivel_ia": 1,
		"es_humano": false,
	}

	_prev_pos_lab.clear()
	_distancias_lab.resize(_poblacion.size())
	_distancias_lab.fill(0.0)
	_ticks_vivos_lab.resize(_poblacion.size())
	_ticks_vivos_lab.fill(0)
	_tick_gen = 0

	for i in range(_poblacion.size()):
		var car := ps_car.instantiate() as VehiculoAgente
		car.mostrar_sensores = false
		car.mostrar_estela = false
		vehiculos_lab.add_child(car)
		car.configurar(cfg)
		car.posiciones_checkpoints = cps_packed
		car.cerebro = _poblacion[i]
		car.reiniciar_estado(_pos_salida, _rot_salida, cant_cps)
		car.position = _pos_salida
		car.modulate = Color(0.65, 0.88, 1.0, 0.35)
		car.set_physics_process(activo)
		_coches_lab.append(car)
		_prev_pos_lab.append(_pos_salida)

	_actualizar_lider_visual()


func _on_entrenar_pausar_pressed() -> void:
	if not _entrenando_activo:
		_entrenando_activo = true
		_pausado_lab = false
		for c in _coches_lab:
			if c != null and is_instance_valid(c) and not c.esta_chocado:
				c.set_physics_process(true)
	else:
		_establecer_pausa_lab(not _pausado_lab)
	_actualizar_botones_lab()
	_aplicar_velocidad_lab()


func _establecer_pausa_lab(pausar: bool) -> void:
	_pausado_lab = pausar
	for c in _coches_lab:
		if c != null and is_instance_valid(c):
			c.set_physics_process(not pausar and _entrenando_activo and not c.esta_chocado)
	_actualizar_botones_lab()
	_aplicar_velocidad_lab()


func _on_siguiente_gen_pressed() -> void:
	if not _entrenando_activo:
		_entrenando_activo = true
	_pausado_lab = false
	_avanzar_una_gen = true
	for c in _coches_lab:
		if c != null and is_instance_valid(c) and not c.esta_chocado:
			c.set_physics_process(true)
	_actualizar_botones_lab()
	_aplicar_velocidad_lab()


func _actualizar_botones_lab() -> void:
	if not _entrenando_activo:
		btn_entrenar_pausar.text = "▶ Iniciar"
	elif _pausado_lab:
		btn_entrenar_pausar.text = "▶ Reanudar"
	else:
		btn_entrenar_pausar.text = "⏸ Pausar"


func _physics_process(_delta: float) -> void:
	if _tab_activo != 0 or not _entrenando_activo or _pausado_lab or _coches_lab.is_empty():
		return

	_tick_gen += 1
	var vivos := 0
	for i in range(_coches_lab.size()):
		var car := _coches_lab[i]
		if car == null or not is_instance_valid(car):
			continue
		if not car.esta_chocado:
			vivos += 1
			_ticks_vivos_lab[i] += 1
			var d := car.position.distance_to(_prev_pos_lab[i])
			if is_finite(d):
				_distancias_lab[i] += d
			_prev_pos_lab[i] = car.position

	if _tick_gen % 4 == 0:
		_actualizar_lider_visual()

	lbl_estado_lab.text = "Gen %d | Tick %d/%d | Vivos: %d/%d | Mejor: %.0f" % [
		_generacion_actual + 1, _tick_gen, MAX_TICKS_GEN, vivos, _coches_lab.size(), maxf(0.0, _mejor_fitness_lab)
	]

	if vivos == 0 or _tick_gen >= MAX_TICKS_GEN:
		_cerrar_y_evolucionar_generacion()


func _actualizar_lider_visual() -> void:
	if _coches_lab.is_empty():
		return
	var idx_lider := -1
	var mejor_fit := -INF
	var cant_cps := maxi(1, _posiciones_cp.size())
	for i in range(_coches_lab.size()):
		var car := _coches_lab[i]
		if car == null or not is_instance_valid(car):
			continue
		var sig_cp := (car.ultimo_checkpoint + 1) % cant_cps
		var d_sig := car.position.distance_to(_posiciones_cp[sig_cp]) if not _posiciones_cp.is_empty() else 0.0
		var prog := 1.0 - clampf(d_sig / 200.0, 0.0, 1.0)
		var fit := EntrenadorGenetico.calcular_fitness(car.checkpoints_cruzados, car.vuelta_actual, prog, _distancias_lab[i], _ticks_vivos_lab[i], car.esta_chocado)
		if fit > mejor_fit:
			mejor_fit = fit
			idx_lider = i

	for i in range(_coches_lab.size()):
		var car := _coches_lab[i]
		if car == null or not is_instance_valid(car):
			continue
		if i == idx_lider:
			car.modulate = Color(1.0, 0.92, 0.25, 1.0)
			car.z_index = 5
			car.mostrar_sensores = _mostrar_rayos_lider
		elif car.esta_chocado:
			car.modulate = Color(0.85, 0.28, 0.28, 0.16)
			car.z_index = 1
			car.mostrar_sensores = false
		else:
			car.modulate = Color(0.45, 0.86, 1.0, 0.34)
			car.z_index = 2
			car.mostrar_sensores = false


func _cerrar_y_evolucionar_generacion() -> void:
	var n := _poblacion.size()
	var fitnesses := PackedFloat64Array()
	fitnesses.resize(n)
	var mejor := -INF
	var peor := INF
	var suma := 0.0
	var idx_mejor := 0
	var cant_cps := maxi(1, _posiciones_cp.size())

	for i in range(n):
		var car := _coches_lab[i]
		var sig_cp := (car.ultimo_checkpoint + 1) % cant_cps
		var d_sig := car.position.distance_to(_posiciones_cp[sig_cp]) if not _posiciones_cp.is_empty() else 0.0
		var prog := 1.0 - clampf(d_sig / 200.0, 0.0, 1.0)
		var fit := EntrenadorGenetico.calcular_fitness(car.checkpoints_cruzados, car.vuelta_actual, prog, _distancias_lab[i], _ticks_vivos_lab[i], car.esta_chocado)
		fitnesses[i] = fit
		suma += fit
		if fit > mejor:
			mejor = fit
			idx_mejor = i
		if fit < peor:
			peor = fit

	var prom := suma / float(maxi(1, n))
	if mejor > _mejor_fitness_lab:
		_mejor_fitness_lab = mejor
		_mejor_red_lab = _poblacion[idx_mejor].clonar()

	if grafica_fitness != null and grafica_fitness.has_method("agregar_generacion"):
		grafica_fitness.call("agregar_generacion", mejor, prom, peor)

	_generacion_actual += 1
	var tasa_mut := clampf(slider_tasa_mut.value, 0.02, 0.50)
	var sigma := clampf(slider_sigma.value, 0.05, 1.00)
	var elitismo := clampi(int(roundf(slider_elitismo.value)), 1, mini(6, n))
	var tam_objetivo := clampi(int(roundf(slider_poblacion.value)), 15, 30)

	_poblacion = EntrenadorGenetico.evolucionar_generacion(_poblacion, fitnesses, _rng_lab, elitismo, tasa_mut, sigma)
	while _poblacion.size() < tam_objetivo:
		var clon := _poblacion[0].clonar()
		clon.mutar(tasa_mut, sigma, _rng_lab)
		_poblacion.append(clon)
	if _poblacion.size() > tam_objetivo:
		_poblacion.resize(tam_objetivo)

	if _avanzar_una_gen:
		_avanzar_una_gen = false
		_pausado_lab = true

	_instanciar_coches_generacion(not _pausado_lab)
	_actualizar_botones_lab()
	_aplicar_velocidad_lab()
	lbl_estado_lab.text = "Gen %d completada\nMejor: %.0f  ·  Prom: %.0f  ·  Peor: %.0f" % [_generacion_actual, mejor, prom, peor]


func _exportar_mejor_cerebro_recurso() -> CerebroEntrenado:
	var red := _mejor_red_lab
	if red == null and not _poblacion.is_empty():
		red = _poblacion[0]
	if red == null:
		return null
	var nombre := _sanitizar_nombre(input_nombre_cerebro.text)
	var rec := red.exportar_a_recurso(10, nombre, "Entrenado en Laboratorio ML (%d gen)" % _generacion_actual, maxf(0.0, _mejor_fitness_lab))
	return rec


func _sanitizar_nombre(txt: String) -> String:
	var limpio := txt.strip_edges().replace(" ", "_")
	var out := ""
	for i in range(limpio.length()):
		var c := limpio.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95 or c == 45:
			out += limpio[i]
	return "cerebro_lab" if out.is_empty() else out


func _on_guardar_cerebro_pressed() -> void:
	var rec := _exportar_mejor_cerebro_recurso()
	if rec == null or not rec.es_valido():
		lbl_estado_lab.text = "No hay cerebro válido para exportar aún."
		return
	DirAccess.make_dir_recursive_absolute(DIR_CEREBROS_USUARIO)
	var nombre := _sanitizar_nombre(input_nombre_cerebro.text)
	var ruta := DIR_CEREBROS_USUARIO.path_join("%s.tres" % nombre)
	var err := ResourceSaver.save(rec, ruta)
	if err == OK:
		DatosSimulacion.registrar_cerebro_sesion(nombre, rec, ruta)
		_refrescar_catalogos_cerebros()
		lbl_estado_lab.text = "Exportado: %s (%d gen)" % [ruta.get_file(), _generacion_actual]
	else:
		lbl_estado_lab.text = "Error al guardar cerebro (%d)." % err


func _on_probar_en_carrera_pressed() -> void:
	var rec := _exportar_mejor_cerebro_recurso()
	if rec == null or not rec.es_valido():
		lbl_estado_lab.text = "Inicia al menos 1 generación antes de probar en carrera."
		return
	var nombre := _sanitizar_nombre(input_nombre_cerebro.text)
	DatosSimulacion.registrar_cerebro_sesion(nombre, rec, "")
	DatosSimulacion.sanitizar_config_vehiculos()
	DatosSimulacion.config_vehiculos[0]["es_humano"] = false
	DatosSimulacion.config_vehiculos[0]["cerebro_custom"] = rec
	DatosSimulacion.config_vehiculos[0]["nombre_cerebro_custom"] = nombre
	if DatosSimulacion.celdas_asfalto.is_empty() or not DatosSimulacion.tiene_meta:
		var val: Dictionary = _circuito_activo.get("validacion", {})
		if bool(val.get("valido", false)):
			DatosSimulacion.guardar_pista(
				_circuito_activo["celdas"],
				_circuito_activo["celda_meta"],
				val["checkpoints"],
				float(val["rotacion_salida"]),
				val.get("eje_central", [] as Array[Vector2i]),
				val.get("radios_eje", [] as Array[float]),
				float(_circuito_activo.get("ancho_pista", 48.0))
			)
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_CARRERA):
		get_tree().change_scene_to_file(ESCENA_CARRERA)


static func _escapar_csv(texto: String) -> String:
	if texto.contains(",") or texto.contains("\"") or texto.contains("\n") or texto.contains("\r"):
		return "\"%s\"" % texto.replace("\"", "\"\"")
	return texto


func exportar_fitness_datos(formato: String = "csv", dir_destino: String = DIR_REPORTES_ML) -> String:
	if grafica_fitness == null or not grafica_fitness.has_method("obtener_historial"):
		lbl_estado_lab.text = "Gráfica de fitness no disponible."
		return ""
	var hist: Dictionary = grafica_fitness.call("obtener_historial")
	var mejores: PackedFloat32Array = hist.get("mejores", PackedFloat32Array())
	var promedios: PackedFloat32Array = hist.get("promedios", PackedFloat32Array())
	var peores: PackedFloat32Array = hist.get("peores", PackedFloat32Array())
	if mejores.is_empty():
		lbl_estado_lab.text = "No hay generaciones registradas para exportar aún."
		return ""

	DirAccess.make_dir_recursive_absolute(dir_destino)
	var ext := "json" if formato.to_lower() == "json" else "csv"
	var nombre := _sanitizar_nombre(input_nombre_cerebro.text)
	var ruta := dir_destino.path_join("%s_fitness.%s" % [nombre, ext])
	var contenido := ""

	if ext == "csv":
		var lineas: PackedStringArray = PackedStringArray(["generacion,mejor,promedio,peor"])
		for i in range(mejores.size()):
			var prom_v := promedios[i] if i < promedios.size() else 0.0
			var peor_v := peores[i] if i < peores.size() else 0.0
			lineas.append("%d,%.4f,%.4f,%.4f" % [i + 1, mejores[i], prom_v, peor_v])
		contenido = "\n".join(lineas) + "\n"
	else:
		var filas: Array[Dictionary] = []
		for i in range(mejores.size()):
			filas.append({
				"generacion": i + 1,
				"mejor": mejores[i],
				"promedio": promedios[i] if i < promedios.size() else 0.0,
				"peor": peores[i] if i < peores.size() else 0.0,
			})
		var payload := {
			"nombre_cerebro": nombre,
			"circuito": str(_circuito_activo.get("nombre", "Circuito")),
			"generaciones": mejores.size(),
			"hiperparametros": {
				"poblacion": int(roundf(slider_poblacion.value)),
				"tasa_mutacion": slider_tasa_mut.value,
				"sigma_mutacion": slider_sigma.value,
				"elitismo": int(roundf(slider_elitismo.value)),
			},
			"historial": filas,
		}
		contenido = JSON.stringify(payload, "\t") + "\n"

	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		lbl_estado_lab.text = "Error al exportar fitness (%s)." % ruta.get_file()
		return ""
	f.store_string(contenido)
	f.close()
	lbl_estado_lab.text = "Reporte exportado: %s (%d gen)" % [ruta.get_file(), mejores.size()]
	return ruta


func exportar_matriz_datos(formato: String = "csv", dir_destino: String = DIR_REPORTES_ML) -> String:
	if _ultimos_resultados_matriz.is_empty():
		lbl_progreso_matriz.text = "Ejecuta primero la Matriz 5×4 antes de exportar."
		return ""

	DirAccess.make_dir_recursive_absolute(dir_destino)
	var ext := "json" if formato.to_lower() == "json" else "csv"
	var nombre_raw := "cerebro"
	if opt_cerebro_gen != null and opt_cerebro_gen.selected >= 0 and opt_cerebro_gen.item_count > 0:
		nombre_raw = opt_cerebro_gen.get_item_text(opt_cerebro_gen.selected)
	var nombre := _sanitizar_nombre(nombre_raw)
	var ruta := dir_destino.path_join("matriz_%s.%s" % [nombre, ext])
	var contenido := ""

	if ext == "csv":
		var lineas: PackedStringArray = PackedStringArray([
			"mapa,perfil,estado,checkpoints,total_checkpoints,vueltas_completadas,velocidad_promedio,fitness,chocado,motivo"
		])
		for cel: Dictionary in _ultimos_resultados_matriz:
			lineas.append(",".join([
				_escapar_csv(str(cel.get("mapa_nombre", ""))),
				_escapar_csv(str(cel.get("vehiculo_nombre", ""))),
				_escapar_csv(str(cel.get("estado", ""))),
				str(int(cel.get("checkpoints", 0))),
				str(int(cel.get("total_checkpoints", 0))),
				str(int(cel.get("vueltas_completadas", 0))),
				"%.2f" % float(cel.get("velocidad_promedio", 0.0)),
				"%.4f" % float(cel.get("fitness", 0.0)),
				str(bool(cel.get("chocado", false))),
				_escapar_csv(str(cel.get("motivo", ""))),
			]))
		contenido = "\n".join(lineas) + "\n"
	else:
		var completados := 0
		for cel: Dictionary in _ultimos_resultados_matriz:
			if str(cel.get("estado", "")) == "Completado":
				completados += 1
		var payload := {
			"cerebro": nombre_raw,
			"total_escenarios": _ultimos_resultados_matriz.size(),
			"completados": completados,
			"resultados": _ultimos_resultados_matriz,
		}
		if not _ultimo_resumen_overfitting.is_empty():
			payload["overfitting"] = _ultimo_resumen_overfitting
		contenido = JSON.stringify(payload, "\t") + "\n"

	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		lbl_progreso_matriz.text = "Error al exportar matriz (%s)." % ruta.get_file()
		return ""
	f.store_string(contenido)
	f.close()
	lbl_progreso_matriz.text = "Matriz exportada: %s (%d escenarios)" % [ruta.get_file(), _ultimos_resultados_matriz.size()]
	return ruta


# --- Tab 2: Generalización y Overfitting ---

func _configurar_tab_generalizacion() -> void:
	opt_gen_overfitting.clear()
	opt_gen_overfitting.add_item("8 Gen (Rápido)", 8)
	opt_gen_overfitting.add_item("15 Gen (Estándar)", 15)
	opt_gen_overfitting.add_item("25 Gen (Profundo)", 25)
	opt_gen_overfitting.select(1)

	btn_ejecutar_matriz.pressed.connect(_on_ejecutar_matriz_pressed)
	btn_cancelar_eval.pressed.connect(func():
		if _evaluador != null:
			_evaluador.cancelar()
		_actualizar_estado_eval(false)
		lbl_progreso_matriz.text = "Evaluación cancelada."
	)
	btn_demo_overfitting.pressed.connect(_on_demo_overfitting_pressed)
	btn_export_matriz_csv.pressed.connect(func(): exportar_matriz_datos("csv"))
	btn_export_matriz_json.pressed.connect(func(): exportar_matriz_datos("json"))
	_inicializar_grid_matriz_vacia()


func _inicializar_grid_matriz_vacia() -> void:
	for ch in grid_matriz.get_children():
		ch.queue_free()
	var mapas: Array[Dictionary] = EvaluadorScript.obtener_mapas_matriz()
	var perfiles: Array[String] = EvaluadorScript.PERFILES_MATRIZ
	grid_matriz.columns = 1 + perfiles.size()

	_agregar_celda_header("Circuito \\ Perfil")
	for p: String in perfiles:
		_agregar_celda_header(p)

	for m: Dictionary in mapas:
		_agregar_celda_header(str(m.get("nombre", "Mapa")))
		for _p: String in perfiles:
			_agregar_celda_matriz("Pendiente", Color(0.12, 0.16, 0.22, 0.9))


func _agregar_celda_header(texto: String) -> void:
	var lbl := Label.new()
	lbl.text = texto
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0))
	lbl.custom_minimum_size = Vector2(96, 26)
	lbl.clip_text = true
	grid_matriz.add_child(lbl)


func _agregar_celda_matriz(texto: String, color_fondo: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = color_fondo
	st.set_border_width_all(1)
	st.border_color = Color(0.22, 0.28, 0.38, 1.0)
	st.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(96, 44)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl := Label.new()
	lbl.text = texto
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	p.add_child(lbl)
	grid_matriz.add_child(p)
	return p


func _actualizar_estado_eval(corriendo: bool) -> void:
	btn_ejecutar_matriz.disabled = corriendo
	btn_demo_overfitting.disabled = corriendo
	btn_cancelar_eval.disabled = not corriendo


func _on_ejecutar_matriz_pressed() -> void:
	if _evaluador == null or _evaluador.esta_ejecutando():
		return
	_ultimos_resultados_matriz.clear()
	if btn_export_matriz_csv != null:
		btn_export_matriz_csv.disabled = true
	if btn_export_matriz_json != null:
		btn_export_matriz_json.disabled = true
	var fuente: Variant = _obtener_cerebro_catalogo_sel(opt_cerebro_gen)
	_inicializar_grid_matriz_vacia()
	_actualizar_estado_eval(true)
	lbl_progreso_matriz.text = "Evaluando matriz 5×4 (0/20)..."
	var _res: Array[Dictionary] = await _evaluador.ejecutar_matriz_generalizacion(fuente, 900)
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_actualizar_estado_eval(false)


func _on_matriz_progreso(completados: int, total: int, _celda: Dictionary) -> void:
	lbl_progreso_matriz.text = "Evaluando matriz 5×4 (%d/%d)..." % [completados, total]


func _on_matriz_completada(resultados: Array[Dictionary]) -> void:
	_ultimos_resultados_matriz = resultados.duplicate(true)
	var habilitar := not _ultimos_resultados_matriz.is_empty()
	if btn_export_matriz_csv != null:
		btn_export_matriz_csv.disabled = not habilitar
	if btn_export_matriz_json != null:
		btn_export_matriz_json.disabled = not habilitar
	_poblar_grid_matriz(resultados)


func _poblar_grid_matriz(resultados: Array[Dictionary]) -> void:
	for ch in grid_matriz.get_children():
		ch.queue_free()
	var perfiles: Array[String] = EvaluadorScript.PERFILES_MATRIZ
	grid_matriz.columns = 1 + perfiles.size()
	_agregar_celda_header("Circuito \\ Perfil")
	for p: String in perfiles:
		_agregar_celda_header(p)

	var completados := 0
	var idx := 0
	while idx < resultados.size():
		var mapa_nom := str(resultados[idx]["mapa_nombre"])
		_agregar_celda_header(mapa_nom)
		for _p in range(perfiles.size()):
			if idx >= resultados.size():
				break
			var cel: Dictionary = resultados[idx]
			idx += 1
			var est := str(cel["estado"])
			var col := Color(0.14, 0.42, 0.24, 0.92) if est == "Completado" else (Color(0.45, 0.34, 0.12, 0.92) if est == "Parcial" else Color(0.45, 0.15, 0.17, 0.92))
			if est == "Completado":
				completados += 1
			_agregar_celda_matriz("%s\n%d/%d CP | %.0fpx/s" % [est, int(cel["checkpoints"]), int(cel["total_checkpoints"]), float(cel["velocidad_promedio"])], col)

	lbl_progreso_matriz.text = "Matriz 5×4 completada: %d/%d escenarios completados." % [completados, resultados.size()]


func _on_demo_overfitting_pressed() -> void:
	if _evaluador == null or _evaluador.esta_ejecutando():
		return
	_ultimo_resumen_overfitting.clear()
	_actualizar_estado_eval(true)
	if grafica_overfitting != null and grafica_overfitting.has_method("limpiar"):
		grafica_overfitting.call("limpiar")
	var gens := clampi(opt_gen_overfitting.get_item_id(opt_gen_overfitting.selected), 5, 30)
	lbl_resumen_overfitting.text = "Entrenando especialista solo en Óvalo Clásico (%d gen)..." % gens
	var _resumen: Dictionary = await _evaluador.ejecutar_demo_overfitting({"generaciones": gens, "tamano_poblacion": 16, "max_ticks": 750})
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_actualizar_estado_eval(false)


func _on_overfitting_progreso(gen: int, total_gen: int, mejor: float, prom: float, peor: float) -> void:
	if grafica_overfitting != null and grafica_overfitting.has_method("agregar_generacion"):
		grafica_overfitting.call("agregar_generacion", mejor, prom, peor)
	lbl_resumen_overfitting.text = "Overfitting Gen %d/%d | Mejor Óvalo: %.0f" % [gen, total_gen, mejor]


func _on_overfitting_completado(resumen: Dictionary) -> void:
	_ultimo_resumen_overfitting = resumen.duplicate(true)
	_ultimo_resumen_overfitting.erase("campeon")
	var tr := float(resumen.get("train_score", 0.0))
	var te := float(resumen.get("test_score", 0.0))
	var brecha := float(resumen.get("brecha", 0.0))
	var pct := float(resumen.get("brecha_porcentaje", 0.0))
	lbl_resumen_overfitting.text = (
		"Train (%s): %.0f pts\nTest (%s): %.0f pts\nBrecha de generalización: %+.0f pts (%.1f%%)\n%s" % [
			str(resumen.get("train_nombre", "Óvalo")),
			tr,
			str(resumen.get("test_nombre", "Horquilla")),
			te,
			brecha,
			pct,
			"Conclusión: Memorizó el Óvalo (overfitting) y cae al enfrentar curvas nuevas." if brecha > 100.0 else "Conclusión: Compara ambos puntajes para observar la brecha."
		]
	)


# --- Tab 3: Telemetría e Histograma de 170 Genes ---

func _configurar_tab_telemetria() -> void:
	opt_cerebro_hist_a.item_selected.connect(func(_i: int): _actualizar_histograma_genes())
	opt_cerebro_hist_b.item_selected.connect(func(_i: int): _actualizar_histograma_genes())
	btn_refrescar_tel.pressed.connect(func():
		_refrescar_catalogos_cerebros()
		_actualizar_histograma_genes()
		_actualizar_tabla_comparativa()
	)


func _actualizar_histograma_genes() -> void:
	if histograma_genes == null or not histograma_genes.has_method("establecer_cerebros"):
		return
	var ca: Variant = _obtener_cerebro_catalogo_sel(opt_cerebro_hist_a)
	var cb: Variant = _obtener_cerebro_catalogo_sel(opt_cerebro_hist_b)
	var nom_a := opt_cerebro_hist_a.get_item_text(opt_cerebro_hist_a.selected) if opt_cerebro_hist_a.selected >= 0 else "Nivel 1"
	var nom_b := opt_cerebro_hist_b.get_item_text(opt_cerebro_hist_b.selected) if opt_cerebro_hist_b.selected >= 0 else "Nivel 10"
	var red_a := EvaluadorScript.resolver_red_neuronal(ca)
	var red_b := EvaluadorScript.resolver_red_neuronal(cb)
	histograma_genes.call("establecer_cerebros", red_a, nom_a, red_b, nom_b)


func _actualizar_tabla_comparativa() -> void:
	for ch in vbox_tabla_comparativa.get_children():
		ch.queue_free()
	var resumen := DatosSimulacion.ultimo_resumen_carrera
	if resumen.is_empty():
		var lbl := Label.new()
		lbl.text = "Aún no hay una carrera registrada en Vista 4. Corre una partida (Humano vs IA) y regresa aquí para comparar."
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.7, 0.78, 0.88))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox_tabla_comparativa.add_child(lbl)
		var btn_ir := BotonAnimado.new()
		btn_ir.text = "Configurar carrera Humano vs IA →"
		btn_ir.custom_minimum_size = Vector2(260, 30)
		btn_ir.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn_ir.add_theme_font_size_override("font_size", 12)
		btn_ir.pressed.connect(_on_ir_carrera_pressed)
		vbox_tabla_comparativa.add_child(btn_ir)
		return

	for row: Dictionary in resumen:
		var lbl := Label.new()
		var rol := "Humano" if bool(row.get("es_humano", false)) else ("IA Nivel %d" % int(row.get("nivel_ia", 1)))
		var mv := float(row.get("mejor_vuelta", -1.0))
		var mv_str := "%.2fs" % mv if mv > 0.0 else "--"
		lbl.text = "%d.º  %-14s | %-10s | %-10s | Vtas: %d | CPs: %d | Mejor Vta: %s | Vel.Prom: %.0f px/s | Frenado: %.1f%%" % [
			int(row.get("posicion", 1)),
			str(row.get("nombre", "Vehículo")),
			rol,
			str(row.get("estado", "")),
			int(row.get("vueltas_completadas", 0)),
			int(row.get("checkpoints", 0)),
			mv_str,
			float(row.get("velocidad_promedio", 0.0)),
			float(row.get("porcentaje_frenado", 0.0)),
		]
		lbl.add_theme_font_size_override("font_size", 12)
		vbox_tabla_comparativa.add_child(lbl)


# --- Tab 4: Prácticas / Retos Guiados ---

func _configurar_tab_retos() -> void:
	var defs: Array[Dictionary] = RetosScript.obtener_definiciones_retos()
	lbl_desc_reto_1.text = str(defs[0]["objetivo"])
	lbl_desc_reto_2.text = str(defs[1]["objetivo"])
	lbl_desc_reto_3.text = str(defs[2]["objetivo"])

	for opt: OptionButton in [opt_s1, opt_s2, opt_s3]:
		opt.clear()
		for i in range(RetosScript.ETIQUETAS_ENTRADAS.size()):
			opt.add_item("%d: %s" % [i, RetosScript.ETIQUETAS_ENTRADAS[i]], i)
	opt_s1.select(5)  # 0° frente
	opt_s2.select(4)  # -12°
	opt_s3.select(15) # CPy

	btn_reto_1.pressed.connect(_on_verificar_reto_1)
	btn_ir_editor_r2.pressed.connect(func():
		_restaurar_reloj_motor()
		if ResourceLoader.exists(ESCENA_CREADOR):
			get_tree().change_scene_to_file(ESCENA_CREADOR)
	)
	btn_reto_2.pressed.connect(_on_verificar_reto_2)
	btn_reto_3.pressed.connect(_on_verificar_reto_3)

	# Sliders físicos de Nivel 6 para Reto 3
	_cfg_fisica_r3 = {"velocidad_maxima": 0.85, "aceleracion": 0.85, "frenado": 0.85, "control": 0.85, "agarre": 0.85}
	if not DatosSimulacion.config_vehiculos.is_empty():
		for k: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
			_cfg_fisica_r3[k] = DatosSimulacion.sanitizar_normalizado(DatosSimulacion.config_vehiculos[0].get(k, 0.85), 0.85)
	for ch in box_fisica_r3.get_children():
		ch.queue_free()
	var etiquetas_atr := {"velocidad_maxima": "Vel.Máx", "aceleracion": "Acel", "frenado": "Frenado", "control": "Control", "agarre": "Agarre"}
	for k: String in DatosSimulacion.CLAVES_ATRIBUTOS_VEHICULO:
		var hbox := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s: %.2f" % [etiquetas_atr[k], float(_cfg_fisica_r3[k])]
		lbl.custom_minimum_size = Vector2(105, 0)
		lbl.add_theme_font_size_override("font_size", 11)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(_cfg_fisica_r3[k])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var clave_local := k
		sl.value_changed.connect(func(v: float):
			_cfg_fisica_r3[clave_local] = v
			lbl.text = "%s: %.2f" % [etiquetas_atr[clave_local], v]
			if not DatosSimulacion.config_vehiculos.is_empty():
				DatosSimulacion.config_vehiculos[0][clave_local] = v
		)
		hbox.add_child(lbl)
		hbox.add_child(sl)
		box_fisica_r3.add_child(hbox)
		_slider_fisica_r3[k] = sl

	_actualizar_estado_pista_reto2()


func _actualizar_estado_pista_reto2() -> void:
	var circ := EvaluadorScript.construir_circuito_desde_datos()
	if circ.is_empty():
		lbl_pista_reto_2.text = "Estado: Sin pista válida en el Editor (usa 'Ir al Editor' para diseñar una)."
	else:
		lbl_pista_reto_2.text = "Estado: Pista lista (%d celdas, %d CPs)." % [DatosSimulacion.celdas_asfalto.size(), DatosSimulacion.ruta_checkpoints.size()]


func _establecer_retos_en_curso(activo: bool) -> void:
	_reto_en_curso = activo
	if is_instance_valid(btn_reto_1):
		btn_reto_1.disabled = activo
	if is_instance_valid(btn_reto_2):
		btn_reto_2.disabled = activo
	if is_instance_valid(btn_reto_3):
		btn_reto_3.disabled = activo


func _on_verificar_reto_1() -> void:
	if _retos == null or _reto_en_curso:
		return
	_reto_token += 1
	var token := _reto_token
	_establecer_retos_en_curso(true)
	lbl_res_reto_1.text = "Ejecutando 19 simulaciones de ablación..."
	var sel := [opt_s1.get_item_id(opt_s1.selected), opt_s2.get_item_id(opt_s2.selected), opt_s3.get_item_id(opt_s3.selected)]
	var res: Dictionary = await _retos.evaluar_reto_1_ablacion(sel, 850)
	if not is_instance_valid(self) or not is_inside_tree() or token != _reto_token:
		return
	_establecer_retos_en_curso(false)
	lbl_res_reto_1.text = str(res.get("mensaje", ""))
	lbl_res_reto_1.modulate = Color(0.42, 0.95, 0.56) if bool(res.get("aprobado", false)) else Color(0.98, 0.78, 0.35)


func _on_verificar_reto_2() -> void:
	if _retos == null or _reto_en_curso:
		return
	_reto_token += 1
	var token := _reto_token
	_establecer_retos_en_curso(true)
	lbl_res_reto_2.text = "Evaluando Nivel 7 vs Nivel 10 en tu pista..."
	var res: Dictionary = await _retos.evaluar_reto_2_circuito_adversario({}, 1200)
	if not is_instance_valid(self) or not is_inside_tree() or token != _reto_token:
		return
	_establecer_retos_en_curso(false)
	lbl_res_reto_2.text = str(res.get("mensaje", ""))
	lbl_res_reto_2.modulate = Color(0.42, 0.95, 0.56) if bool(res.get("aprobado", false)) else Color(0.98, 0.78, 0.35)


func _on_verificar_reto_3() -> void:
	if _retos == null or _reto_en_curso:
		return
	_reto_token += 1
	var token := _reto_token
	_establecer_retos_en_curso(true)
	lbl_res_reto_3.text = "Compitiendo Nivel 6 (ajustado) vs Nivel 10..."
	var cfg10 := {"velocidad_maxima": 0.70, "aceleracion": 0.70, "frenado": 0.70, "control": 0.70, "agarre": 0.70}
	var res: Dictionary = await _retos.evaluar_reto_3_ingenieria_fisica(_cfg_fisica_r3, cfg10, {}, 1200)
	if not is_instance_valid(self) or not is_inside_tree() or token != _reto_token:
		return
	_establecer_retos_en_curso(false)
	lbl_res_reto_3.text = str(res.get("mensaje", ""))
	lbl_res_reto_3.modulate = Color(0.42, 0.95, 0.56) if bool(res.get("aprobado", false)) else Color(0.98, 0.78, 0.35)


# --- Catálogo común de cerebros ---

func _refrescar_catalogos_cerebros() -> void:
	_catalogo_cerebros.clear()
	for niv in range(1, 11):
		var tit := str(DatosSimulacion.NIVELES_IA[niv - 1].get("titulo", "IA"))
		_catalogo_cerebros.append({"tipo": "nivel", "nivel": niv, "nombre": "Nivel %d — %s" % [niv, tit], "recurso": null})

	for entry: Dictionary in DatosSimulacion.cerebros_sesion:
		var rec: Variant = entry.get("recurso", null)
		if rec is CerebroEntrenado and (rec as CerebroEntrenado).es_valido():
			_catalogo_cerebros.append({"tipo": "custom", "nivel": 10, "nombre": "Lab: %s" % str(entry.get("nombre", "Sesión")), "recurso": rec})

	if DirAccess.dir_exists_absolute(DIR_CEREBROS_USUARIO):
		var dir := DirAccess.open(DIR_CEREBROS_USUARIO)
		if dir != null:
			dir.list_dir_begin()
			var f := dir.get_next()
			while not f.is_empty():
				if not dir.current_is_dir() and f.to_lower().ends_with(".tres"):
					var rec_d := ResourceLoader.load(DIR_CEREBROS_USUARIO.path_join(f)) as CerebroEntrenado
					if rec_d != null and rec_d.es_valido():
						_catalogo_cerebros.append({"tipo": "custom", "nivel": 10, "nombre": "Disco: %s" % f.get_basename(), "recurso": rec_d})
				f = dir.get_next()
			dir.list_dir_end()

	for opt: OptionButton in [opt_cerebro_gen, opt_cerebro_hist_a, opt_cerebro_hist_b]:
		if opt == null:
			continue
		var prev_sel := opt.selected
		opt.clear()
		for i in range(_catalogo_cerebros.size()):
			opt.add_item(str(_catalogo_cerebros[i]["nombre"]), i)
		if prev_sel >= 0 and prev_sel < opt.item_count:
			opt.select(prev_sel)
		elif opt == opt_cerebro_hist_a:
			opt.select(0) # Nivel 1
		else:
			opt.select(mini(9, opt.item_count - 1)) # Nivel 10


func _obtener_cerebro_catalogo_sel(opt: OptionButton) -> Variant:
	if opt == null or opt.selected < 0:
		return 10
	var idx := opt.get_item_id(opt.selected)
	if idx < 0 or idx >= _catalogo_cerebros.size():
		return 10
	var entry: Dictionary = _catalogo_cerebros[idx]
	if str(entry["tipo"]) == "custom" and entry["recurso"] is CerebroEntrenado:
		return entry["recurso"]
	return int(entry["nivel"])


func _on_ir_carrera_pressed() -> void:
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_CONFIG):
		get_tree().change_scene_to_file(ESCENA_CONFIG)


func _on_volver_menu_pressed() -> void:
	_restaurar_reloj_motor()
	if ResourceLoader.exists(ESCENA_MENU):
		get_tree().change_scene_to_file(ESCENA_MENU)
