class_name PanelGlosario
extends Control

## Modal contextual "¿Qué está pasando?" con tarjetas educativas breves
## sobre Machine Learning, Algoritmo Genético y la arquitectura 18 -> 8 -> 2.

signal cerrado

const TARJETAS_GLOSARIO: Array[Dictionary] = [
	{
		"clave": "ag",
		"titulo": "1. Algoritmo Genético (AG)",
		"formula": "Población -> Evaluación -> Selección -> Cruce + Mutación",
		"resumen": "En lugar de programar reglas manuales ('si hay muro, gira'), evolucionamos una población de redes neuronales. Cada coche prueba su cerebro en el circuito; los mejores sobreviven y transmiten sus pesos a la siguiente generación.",
	},
	{
		"clave": "fitness",
		"titulo": "2. Función de Fitness",
		"formula": "F = 120·CP + 350·Vueltas + 60·Progreso + 0.12·Dist + 0.05·Ticks",
		"resumen": "Es la calificación objetiva que mide qué tan bien condujo cada agente. Recompensa cruzar checkpoints en orden horario, completar vueltas, avanzar hacia el siguiente punto y mantenerse vivo sin chocar.",
	},
	{
		"clave": "tanh",
		"titulo": "3. Activación tanh()",
		"formula": "y = tanh(Σ w_i · x_i + b) ∈ [-1.0, +1.0]",
		"resumen": "Cada neurona suma sus entradas multiplicadas por sus pesos sinápticos más un sesgo (bias), y aplica la tangente hiperbólica. Esto comprime la salida al rango [-1, +1], ideal para controlar aceleración/reversa y giro izquierda/derecha.",
	},
	{
		"clave": "elitismo",
		"titulo": "4. Elitismo",
		"formula": "Top E individuos -> Copia exacta en Gen(t + 1)",
		"resumen": "Garantiza que los mejores cerebros de la generación actual pasen intactos a la siguiente sin sufrir mutaciones destructivas. Evita perder buenas soluciones ya descubiertas mientras el resto de la población explora.",
	},
	{
		"clave": "cruce",
		"titulo": "5. Cruce (Crossover)",
		"formula": "gen_hijo[i] = gen_A[i] (50%) o gen_B[i] (50%)",
		"resumen": "Combina genes de dos padres seleccionados por torneo. Permite reunir rasgos útiles descubiertos por separado (por ejemplo, un padre que frena bien en horquillas y otro que traza curvas rápidas).",
	},
	{
		"clave": "mutacion",
		"titulo": "6. Mutación Gaussiana (σ)",
		"formula": "w' = clamp(w + N(0, σ), -10, +10) con prob. p_mut",
		"resumen": "Introduce pequeñas variaciones aleatorias en los pesos con desviación estándar σ. Sin mutación la población se estancaría; con σ demasiado alta se destruye el comportamiento aprendido.",
	},
	{
		"clave": "topologia",
		"titulo": "7. Topología 18 -> 8 -> 2 (170 Genes)",
		"formula": "144 pesos + 8 sesgos (oculta) + 16 pesos + 2 sesgos (salida) = 170",
		"resumen": "El coche percibe 14 RayCast2D (11 frontales, 3 traseros), 2 coordenadas de brújula al próximo checkpoint y 2 señales de estado (velocidad y memoria). La capa oculta de 8 neuronas sintetiza esos datos en 2 comandos motores.",
	},
	{
		"clave": "overfitting",
		"titulo": "8. Overfitting vs. Generalización",
		"formula": "Brecha = Score(Entrenamiento) - Score(Circuito Nuevo)",
		"resumen": "Un cerebro memoriza un solo circuito (overfitting) si siempre entrena en la misma geometría: saca gran nota ahí pero choca en curvas nuevas. Entrenar en múltiples mapas y físicas desarrolla verdadera generalización.",
	},
]

@onready var _fondo_atenuado: ColorRect = $FondoAtenuado
@onready var _lista_tarjetas: VBoxContainer = $Centro/TarjetaModal/Margen/VBoxPrincipal/ScrollTarjetas/ListaTarjetas
@onready var _scroll_tarjetas: ScrollContainer = $Centro/TarjetaModal/Margen/VBoxPrincipal/ScrollTarjetas
@onready var _btn_cerrar: BotonAnimado = $Centro/TarjetaModal/Margen/VBoxPrincipal/Encabezado/BtnCerrarGlosario
@onready var _btn_entendido: BotonAnimado = $Centro/TarjetaModal/Margen/VBoxPrincipal/Pie/BtnEntendidoGlosario

var _tarjetas_nodos: Dictionary = {}
var _estilo_tarjeta_normal: StyleBoxFlat = null
var _estilo_tarjeta_activa: StyleBoxFlat = null


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_estilo_tarjeta_normal = StyleBoxFlat.new()
	_estilo_tarjeta_normal.bg_color = Color(0.071, 0.094, 0.133, 0.94)
	_estilo_tarjeta_normal.border_color = Color(0.165, 0.212, 0.282, 1.0)
	_estilo_tarjeta_normal.set_border_width_all(1)
	_estilo_tarjeta_normal.set_corner_radius_all(6)
	_estilo_tarjeta_normal.set_content_margin_all(10)

	_estilo_tarjeta_activa = _estilo_tarjeta_normal.duplicate() as StyleBoxFlat
	_estilo_tarjeta_activa.bg_color = Color(0.06, 0.14, 0.21, 0.98)
	_estilo_tarjeta_activa.border_color = Color(0.0, 0.898, 1.0, 1.0)
	_estilo_tarjeta_activa.set_border_width_all(2)

	_construir_tarjetas()
	if _btn_cerrar != null:
		_btn_cerrar.focus_mode = Control.FOCUS_NONE
		_btn_cerrar.pressed.connect(cerrar)
	if _btn_entendido != null:
		_btn_entendido.focus_mode = Control.FOCUS_NONE
		_btn_entendido.pressed.connect(cerrar)
	if _fondo_atenuado != null:
		_fondo_atenuado.gui_input.connect(_on_fondo_gui_input)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cerrar()
		get_viewport().set_input_as_handled()


func obtener_tarjetas() -> Array[Dictionary]:
	return TARJETAS_GLOSARIO.duplicate(true)


func abrir(tema_clave: String = "") -> void:
	visible = true
	if _scroll_tarjetas != null:
		_scroll_tarjetas.scroll_vertical = 0
	var clave := tema_clave.strip_edges().to_lower()
	for k in _tarjetas_nodos.keys():
		var panel: PanelContainer = _tarjetas_nodos[k]
		if is_instance_valid(panel):
			var es_activa := (not clave.is_empty() and str(k) == clave)
			panel.self_modulate = Color(1.12, 1.18, 1.25, 1.0) if es_activa else Color.WHITE
			if _estilo_tarjeta_activa != null and _estilo_tarjeta_normal != null:
				panel.add_theme_stylebox_override("panel", _estilo_tarjeta_activa if es_activa else _estilo_tarjeta_normal)
	if not clave.is_empty() and _tarjetas_nodos.has(clave) and _scroll_tarjetas != null:
		var objetivo: Control = _tarjetas_nodos[clave]
		call_deferred("_desplazar_a_tarjeta", objetivo)


func cerrar() -> void:
	if not visible:
		return
	visible = false
	cerrado.emit()


func _desplazar_a_tarjeta(objetivo: Control) -> void:
	if _scroll_tarjetas != null and is_instance_valid(objetivo):
		_scroll_tarjetas.ensure_control_visible(objetivo)


func _on_fondo_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cerrar()


func _construir_tarjetas() -> void:
	if _lista_tarjetas == null:
		return
	for hijo in _lista_tarjetas.get_children():
		hijo.queue_free()
	_tarjetas_nodos.clear()

	for item: Dictionary in TARJETAS_GLOSARIO:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var lbl_tit := Label.new()
		lbl_tit.text = str(item["titulo"])
		lbl_tit.add_theme_font_size_override("font_size", 16)
		lbl_tit.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0))
		lbl_tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(lbl_tit)

		var lbl_formula := Label.new()
		lbl_formula.text = str(item["formula"])
		lbl_formula.add_theme_font_size_override("font_size", 12)
		lbl_formula.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28, 1.0))
		lbl_formula.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(lbl_formula)

		var lbl_desc := Label.new()
		lbl_desc.text = str(item["resumen"])
		lbl_desc.add_theme_font_size_override("font_size", 13)
		lbl_desc.add_theme_color_override("font_color", Color(0.86, 0.91, 0.96, 1.0))
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(lbl_desc)

		_lista_tarjetas.add_child(card)
		_tarjetas_nodos[str(item["clave"])] = card
