class_name BotonAnimado
extends Button

## Botón reutilizable con animación suave de brillo mediante Tween sin reescalar
## el texto (scale = Vector2.ONE) para mantener tipografía nítida en todo momento.

@export var escala_hover: Vector2 = Vector2.ONE
@export var escala_presionado: Vector2 = Vector2.ONE
@export var duracion_animacion: float = 0.14

var _tween: Tween
var _cursor_encima: bool = false


func _ready() -> void:
	scale = Vector2.ONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(_actualizar_pivote)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	call_deferred("_actualizar_pivote")


func _actualizar_pivote() -> void:
	pivot_offset = size * 0.5
	scale = Vector2.ONE


func _on_mouse_entered() -> void:
	_cursor_encima = true
	if disabled:
		return
	_animar_brillo(Color(1.08, 1.12, 1.18, 1.0))


func _on_mouse_exited() -> void:
	_cursor_encima = false
	_animar_brillo(Color.WHITE)


func _on_button_down() -> void:
	if disabled:
		return
	_animar_brillo(Color(0.90, 0.95, 1.0, 1.0))


func _on_button_up() -> void:
	if disabled:
		_animar_brillo(Color.WHITE)
		return
	_animar_brillo(Color(1.08, 1.12, 1.18, 1.0) if _cursor_encima else Color.WHITE)


func _animar_brillo(objetivo: Color) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "self_modulate", objetivo, duracion_animacion)
