class_name MapaPreset
extends Resource

## Recurso serializable (.tres) que almacena el trazado de celdas, meta,
## dimensiones y metadatos descriptivos de un preset de pista reutilizable.

const RUTA_DIRECTORIO_PRESETS := "res://Assets/Presets_mapas/"
const PATRON_RUTA_PRESET := "res://Assets/Presets_mapas/mapa_%02d.tres"
const TOTAL_PRESETS: int = 50
const TAM_CELDA_ESTANDAR: int = 16
const MIN_X: int = 1
const MAX_X: int = 43
const MIN_Y: int = 1
const MAX_Y: int = 25

@export_range(1, 50) var id: int = 1
@export var clave: String = ""
@export var nombre: String = ""
@export var categoria: String = ""
@export_multiline var descripcion: String = ""
@export_range(1, 7) var grosor_celdas: int = 3
@export var tam_celda: int = TAM_CELDA_ESTANDAR
@export var ancho_pista: float = 48.0
@export var celda_meta: Vector2i = Vector2i(-1, -1)
@export var celdas_asfalto: Array[Vector2i] = []
@export var etiquetas: PackedStringArray = PackedStringArray()


func obtener_diccionario_celdas() -> Dictionary:
	var dict: Dictionary = {}
	for celda in celdas_asfalto:
		dict[celda] = true
	return dict


func validar() -> Dictionary:
	return GeneradorCheckpoints.validar_y_generar(
		obtener_diccionario_celdas(),
		celda_meta,
		true,
		tam_celda
	)


func es_valido() -> bool:
	if id < 1 or id > TOTAL_PRESETS:
		return false
	if clave.strip_edges().is_empty():
		return false
	if nombre.strip_edges().is_empty():
		return false
	if grosor_celdas < 1 or grosor_celdas > 7:
		return false
	if tam_celda != TAM_CELDA_ESTANDAR:
		return false
	if not is_finite(ancho_pista) or ancho_pista < 32.0:
		return false
	if celdas_asfalto.size() < 9:
		return false

	var dict: Dictionary = {}
	for celda in celdas_asfalto:
		if celda.x < MIN_X or celda.x > MAX_X or celda.y < MIN_Y or celda.y > MAX_Y:
			return false
		if dict.has(celda):
			return false
		dict[celda] = true

	if not dict.has(celda_meta):
		return false

	var validacion := GeneradorCheckpoints.validar_y_generar(dict, celda_meta, true, tam_celda)
	return bool(validacion.get("valido", false))


func a_diccionario_circuito() -> Dictionary:
	var celdas := obtener_diccionario_celdas()
	var validacion := GeneradorCheckpoints.validar_y_generar(celdas, celda_meta, true, tam_celda)
	return {
		"id": id,
		"clave": clave,
		"nombre": nombre,
		"categoria": categoria,
		"grosor_celdas": grosor_celdas,
		"celdas": celdas,
		"celda_meta": celda_meta,
		"tam_celda": tam_celda,
		"ancho_pista": ancho_pista,
		"validacion": validacion,
	}


static func ruta_para_id(p_id: int) -> String:
	return PATRON_RUTA_PRESET % clampi(p_id, 1, TOTAL_PRESETS)


static func cargar_todos() -> Array[MapaPreset]:
	var lista: Array[MapaPreset] = []
	for i in range(1, TOTAL_PRESETS + 1):
		var ruta := ruta_para_id(i)
		if ResourceLoader.exists(ruta):
			var rec := ResourceLoader.load(ruta) as MapaPreset
			if rec != null:
				lista.append(rec)
	return lista
