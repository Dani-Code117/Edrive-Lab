extends Control

const ESCENA_CREADOR_MAPA := "res://Assets/Escenas/Vistas/creador_mapa.tscn"
const ESCENA_LAB_ML := "res://Assets/Escenas/Vistas/laboratorio_ml.tscn"

@onready var btn_iniciar: Button = $MarginContainer/CenterContainer/PanelCard/CardMargin/VBoxPrincipal/Botones/BtnIniciar
@onready var btn_lab_ml: Button = $MarginContainer/CenterContainer/PanelCard/CardMargin/VBoxPrincipal/Botones/BtnLabML
@onready var btn_guia_menu: Button = $MarginContainer/CenterContainer/PanelCard/CardMargin/VBoxPrincipal/Botones/HBoxSecundario/BtnGuiaMenu
@onready var btn_salir: Button = $MarginContainer/CenterContainer/PanelCard/CardMargin/VBoxPrincipal/Botones/BtnSalir
@onready var panel_glosario: Control = $PanelGlosario


func _ready() -> void:
	btn_iniciar.pressed.connect(_on_btn_iniciar_pressed)
	if btn_lab_ml != null:
		btn_lab_ml.pressed.connect(_on_btn_lab_ml_pressed)
	if btn_guia_menu != null:
		btn_guia_menu.pressed.connect(_on_btn_guia_pressed)
	btn_salir.pressed.connect(_on_btn_salir_pressed)
	btn_iniciar.grab_focus()


func _on_btn_iniciar_pressed() -> void:
	if ResourceLoader.exists(ESCENA_CREADOR_MAPA):
		get_tree().change_scene_to_file(ESCENA_CREADOR_MAPA)
	else:
		print("Edrive-Lab: La escena '%s' aún no está implementada." % ESCENA_CREADOR_MAPA)


func _on_btn_lab_ml_pressed() -> void:
	if ResourceLoader.exists(ESCENA_LAB_ML):
		get_tree().change_scene_to_file(ESCENA_LAB_ML)


func _on_btn_guia_pressed() -> void:
	if panel_glosario != null and panel_glosario.has_method("abrir"):
		panel_glosario.call("abrir", "")


func _on_btn_salir_pressed() -> void:
	get_tree().quit()
