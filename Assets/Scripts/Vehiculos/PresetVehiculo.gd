class_name PresetVehiculo
extends Resource

## Recurso serializable (.tres) que define un preset de vehículo con atributos
## físicos normalizados [0.00, 1.00] cuantizados a pasos de 0.01 (Vista 3).

const RUTA_DIRECTORIO_PRESETS := "res://Assets/Presets_vehiculos/"
const PATRON_RUTA_PRESET := "res://Assets/Presets_vehiculos/vehiculo_%02d.tres"
const MIN_ID: int = 1
const MAX_ID: int = 50
const PASO_CUANTIZACION: float = 0.01
const TOLERANCIA_CUANTIZACION: float = 1e-5

@export var id: int = 1
@export var clave: String = ""
@export var nombre: String = ""
@export var categoria: String = ""
@export_multiline var descripcion: String = ""
@export_range(0.0, 1.0, 0.01) var velocidad_maxima: float = 0.50
@export_range(0.0, 1.0, 0.01) var aceleracion: float = 0.50
@export_range(0.0, 1.0, 0.01) var frenado: float = 0.50
@export_range(0.0, 1.0, 0.01) var control: float = 0.50
@export_range(0.0, 1.0, 0.01) var agarre: float = 0.50


func es_valido() -> bool:
	if id < MIN_ID or id > MAX_ID:
		return false
	if clave.strip_edges().is_empty() or nombre.strip_edges().is_empty():
		return false
	return (
		_es_atributo_valido(velocidad_maxima)
		and _es_atributo_valido(aceleracion)
		and _es_atributo_valido(frenado)
		and _es_atributo_valido(control)
		and _es_atributo_valido(agarre)
	)


func a_diccionario() -> Dictionary:
	return {
		"id": id,
		"clave": clave,
		"nombre": nombre,
		"categoria": categoria,
		"velocidad_maxima": velocidad_maxima,
		"aceleracion": aceleracion,
		"frenado": frenado,
		"control": control,
		"agarre": agarre,
		"arquetipo": _obtener_arquetipo_personalizado(),
	}


static func ruta_para_id(p_id: int) -> String:
	return PATRON_RUTA_PRESET % p_id


static func cargar_todos(carpeta: String = RUTA_DIRECTORIO_PRESETS) -> Array[PresetVehiculo]:
	var resultado: Array[PresetVehiculo] = []
	var carpeta_limpia := carpeta.trim_suffix("/")
	var usar_patron_defecto := carpeta == RUTA_DIRECTORIO_PRESETS
	for p_id in range(MIN_ID, MAX_ID + 1):
		var ruta := ruta_para_id(p_id) if usar_patron_defecto else "%s/vehiculo_%02d.tres" % [carpeta_limpia, p_id]
		if not ResourceLoader.exists(ruta):
			continue
		var rec := ResourceLoader.load(ruta) as PresetVehiculo
		if rec != null:
			resultado.append(rec)
	return resultado


static func _es_atributo_valido(valor: float) -> bool:
	if not is_finite(valor):
		return false
	if valor < 0.0 or valor > 1.0:
		return false
	return absf(valor * 100.0 - roundf(valor * 100.0)) < TOLERANCIA_CUANTIZACION


static func _obtener_arquetipo_personalizado() -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var ds: Node = (ml as SceneTree).root.get_node_or_null("DatosSimulacion")
		if ds != null and "ARQUETIPO_PERSONALIZADO" in ds:
			return str(ds.get("ARQUETIPO_PERSONALIZADO"))
	return "Personalizado"
