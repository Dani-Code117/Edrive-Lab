extends Node2D

## Lienzo interactivo del Creador de Mapas (Vista 2).
## Gestiona el TileMapLayer 16x16, la brocha 3x3, el borrador, la meta
## y la validación continua del circuito cerrado.

signal pista_actualizada(es_valida: bool, mensaje_estado: String)
signal historial_cambiado(puede_deshacer: bool, puede_rehacer: bool)

enum Herramienta { PINCEL, BORRADOR, META }

const TILE_PASTO := Vector2i(0, 0)
const TILE_ASFALTO := Vector2i(1, 0)
const MAX_HISTORIAL: int = 50
const DIR_CIRCUITOS_USUARIO := "user://circuitos"

var herramienta_actual: Herramienta = Herramienta.PINCEL
var grosor_pincel: int = 3
var celdas_asfalto: Dictionary = {}
var celda_meta: Vector2i = Vector2i(-1, -1)
var tiene_meta: bool = false

var ultima_validacion: Dictionary = {
	"valido": false,
	"mensaje": "Dibuja un circuito cerrado con la brocha 3x3.",
	"checkpoints": [] as Array[Vector2i],
	"rotacion_salida": 0.0,
}

var _pintando: bool = false
var _borrando_rapido: bool = false
var _celda_hover: Vector2i = Vector2i(-1, -1)
var _ultima_celda_trazo: Vector2i = Vector2i(-1, -1)
var _interaccion_habilitada: bool = true
var _modo_vista_previa: bool = false
var _pila_deshacer: Array[Dictionary] = []
var _pila_rehacer: Array[Dictionary] = []
var _snapshot_pendiente: Dictionary = {}

@onready var tile_map: TileMapLayer = $TileMapLayer
@onready var tile_map_final: TileMapLayer = $TileMapFinal
@onready var overlay: Node2D = $Overlay


func _ready() -> void:
	overlay.draw.connect(_on_overlay_draw)
	_configurar_tileset()
	_cargar_o_inicializar_pista()


func _configurar_tileset() -> void:
	if tile_map.tile_set != null:
		return

	var tam := DatosSimulacion.TAMANIO_CELDA
	var img := Image.create(tam * 2, tam, false, Image.FORMAT_RGBA8)

	# Tile (0, 0): Pasto exterior con textura sutil
	for x in range(tam):
		for y in range(tam):
			var ruido := ((x * 13 + y * 29) % 7) * 0.008
			var col_pasto := Color(0.16 + ruido, 0.34 + ruido, 0.18 + ruido * 0.5, 1.0)
			img.set_pixel(x, y, col_pasto)

	# Tile (1, 0): Asfalto oscuro
	for x in range(tam, tam * 2):
		for y in range(tam):
			var ruido := ((x * 17 + y * 31) % 5) * 0.006
			var col_asfalto := Color(0.18 + ruido, 0.19 + ruido, 0.22 + ruido, 1.0)
			img.set_pixel(x, y, col_asfalto)

	var tex := ImageTexture.create_from_image(img)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = tex
	atlas.texture_region_size = Vector2i(tam, tam)
	atlas.create_tile(TILE_PASTO)
	atlas.create_tile(TILE_ASFALTO)

	var ts := TileSet.new()
	ts.tile_size = Vector2i(tam, tam)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1) # Layer 1: Muros_Pasto
	ts.add_source(atlas, 0)

	# Colisión completa en el tile de pasto
	var half := tam * 0.5
	var poly := PackedVector2Array([
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	])
	var tile_data_pasto := atlas.get_tile_data(TILE_PASTO, 0)
	tile_data_pasto.add_collision_polygon(0)
	tile_data_pasto.set_collision_polygon_points(0, 0, poly)

	tile_map.tile_set = ts


func _cargar_o_inicializar_pista() -> void:
	_rellenar_pasto()
	if not DatosSimulacion.celdas_asfalto.is_empty():
		celdas_asfalto = DatosSimulacion.celdas_asfalto.duplicate()
		for c: Vector2i in celdas_asfalto.keys():
			tile_map.set_cell(c, 0, TILE_ASFALTO)
		if DatosSimulacion.tiene_meta and celdas_asfalto.has(DatosSimulacion.celda_meta):
			celda_meta = DatosSimulacion.celda_meta
			tiene_meta = true
	_revalidar_pista()


func _rellenar_pasto() -> void:
	tile_map.clear()
	for x in range(DatosSimulacion.ANCHO_GRID):
		for y in range(DatosSimulacion.ALTO_GRID):
			tile_map.set_cell(Vector2i(x, y), 0, TILE_PASTO)


func establecer_herramienta(h: Herramienta) -> void:
	herramienta_actual = h
	overlay.queue_redraw()


func establecer_grosor(grosor: int) -> void:
	grosor_pincel = clampi(grosor, 1, 7)
	overlay.queue_redraw()


func limpiar_todo() -> void:
	if not celdas_asfalto.is_empty() or tiene_meta:
		_registrar_snapshot(_crear_snapshot())
	celdas_asfalto.clear()
	celda_meta = Vector2i(-1, -1)
	tiene_meta = false
	DatosSimulacion.limpiar_pista()
	_rellenar_pasto()
	_revalidar_pista()
	overlay.queue_redraw()


func cargar_arquetipo(celdas: Dictionary, meta: Vector2i, grosor: int = 3) -> void:
	if tile_map.tile_set == null:
		_configurar_tileset()

	var snap_previo := _crear_snapshot()
	if _modo_vista_previa:
		volver_a_edicion()
	else:
		_modo_vista_previa = false
		_interaccion_habilitada = true
		tile_map_final.visible = false
		tile_map.visible = true

	tile_map_final.clear()
	_pintando = false
	_borrando_rapido = false
	_ultima_celda_trazo = Vector2i(-1, -1)

	grosor_pincel = clampi(grosor, 1, 7)
	celdas_asfalto.clear()
	_rellenar_pasto()

	for k in celdas.keys():
		if k is Vector2i and bool(celdas[k]):
			var c: Vector2i = k
			if _celda_en_tablero(c):
				celdas_asfalto[c] = true
				tile_map.set_cell(c, 0, TILE_ASFALTO)

	if _celda_en_tablero(meta) and celdas_asfalto.has(meta):
		celda_meta = meta
		tiene_meta = true
	else:
		celda_meta = Vector2i(-1, -1)
		tiene_meta = false

	if not (snap_previo["celdas"] as Dictionary).is_empty() or bool(snap_previo["tiene_meta"]):
		if not _son_snapshots_iguales(snap_previo, _crear_snapshot()):
			_registrar_snapshot(snap_previo)

	_revalidar_pista()
	overlay.queue_redraw()


func obtener_validacion() -> Dictionary:
	return ultima_validacion


func mostrar_vista_previa_tilemap() -> void:
	_modo_vista_previa = true
	_interaccion_habilitada = false
	_pintando = false
	_borrando_rapido = false
	tile_map.visible = false
	tile_map_final.visible = true
	ConstructorPista.construir_pista_suave(tile_map_final, celdas_asfalto, false)
	overlay.queue_redraw()


func volver_a_edicion() -> void:
	_modo_vista_previa = false
	_interaccion_habilitada = true
	tile_map_final.visible = false
	tile_map.visible = true
	overlay.queue_redraw()


func procesar_input_lienzo(event: InputEvent) -> void:
	if not _interaccion_habilitada:
		return

	if event is InputEventMouseMotion:
		var nueva_celda := _pos_local_a_celda(event.position)
		if nueva_celda != _celda_hover:
			_celda_hover = nueva_celda
			overlay.queue_redraw()
		if _pintando:
			_aplicar_trazo_interpolado(_ultima_celda_trazo, _celda_hover, false)
			_ultima_celda_trazo = _celda_hover
		elif _borrando_rapido:
			_aplicar_trazo_interpolado(_ultima_celda_trazo, _celda_hover, true)
			_ultima_celda_trazo = _celda_hover

	elif event is InputEventMouseButton:
		var celda := _pos_local_a_celda(event.position)
		_celda_hover = celda

		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if not _celda_en_tablero(celda):
					return
				if herramienta_actual == Herramienta.META:
					_colocar_meta(celda)
				else:
					_snapshot_pendiente = _crear_snapshot()
					_pintando = true
					_ultima_celda_trazo = celda
					_aplicar_herramienta_en_celda(celda, false)
					_revalidar_pista()
			else:
				if _pintando:
					_pintando = false
					if not _snapshot_pendiente.is_empty() and not _son_snapshots_iguales(_snapshot_pendiente, _crear_snapshot()):
						_registrar_snapshot(_snapshot_pendiente)
					_snapshot_pendiente = {}
					_revalidar_pista()

		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if not _celda_en_tablero(celda):
					return
				_snapshot_pendiente = _crear_snapshot()
				_borrando_rapido = true
				_ultima_celda_trazo = celda
				_aplicar_herramienta_en_celda(celda, true)
				_revalidar_pista()
			else:
				if _borrando_rapido:
					_borrando_rapido = false
					if not _snapshot_pendiente.is_empty() and not _son_snapshots_iguales(_snapshot_pendiente, _crear_snapshot()):
						_registrar_snapshot(_snapshot_pendiente)
					_snapshot_pendiente = {}
					_revalidar_pista()


func ajustar_a_contenedor(tam_contenedor: Vector2) -> void:
	var ancho_mapa := float(DatosSimulacion.ANCHO_GRID * DatosSimulacion.TAMANIO_CELDA)
	var alto_mapa := float(DatosSimulacion.ALTO_GRID * DatosSimulacion.TAMANIO_CELDA)
	if ancho_mapa <= 0.0 or alto_mapa <= 0.0 or tam_contenedor.x <= 0.0 or tam_contenedor.y <= 0.0:
		return
	var escala := minf(tam_contenedor.x / ancho_mapa, tam_contenedor.y / alto_mapa)
	scale = Vector2(escala, escala)
	position = (tam_contenedor - Vector2(ancho_mapa, alto_mapa) * escala) * 0.5


func _pos_local_a_celda(pos_en_lienzo: Vector2) -> Vector2i:
	var pos_en_editor := (pos_en_lienzo - position) / scale
	return tile_map.local_to_map(pos_en_editor)


func _celda_en_tablero(c: Vector2i) -> bool:
	return (
		c.x >= 0
		and c.x < DatosSimulacion.ANCHO_GRID
		and c.y >= 0
		and c.y < DatosSimulacion.ALTO_GRID
	)


func _aplicar_trazo_interpolado(desde: Vector2i, hasta: Vector2i, forzar_borrador: bool) -> void:
	if desde == Vector2i(-1, -1):
		_aplicar_herramienta_en_celda(hasta, forzar_borrador)
		return

	var pasos := maxi(absi(hasta.x - desde.x), absi(hasta.y - desde.y))
	if pasos == 0:
		_aplicar_herramienta_en_celda(hasta, forzar_borrador)
		return

	var hubo_cambio := false
	for i in range(1, pasos + 1):
		var t := float(i) / float(pasos)
		var interp := Vector2i(
			roundi(lerpf(desde.x, hasta.x, t)),
			roundi(lerpf(desde.y, hasta.y, t))
		)
		if _aplicar_herramienta_en_celda(interp, forzar_borrador):
			hubo_cambio = true

	if hubo_cambio:
		_revalidar_pista()


func _obtener_rango_brocha() -> Array[int]:
	var offset_min := -floori((grosor_pincel - 1) / 2.0)
	var offset_max := offset_min + grosor_pincel - 1
	return [offset_min, offset_max]


func _aplicar_herramienta_en_celda(centro: Vector2i, forzar_borrador: bool) -> bool:
	if not _celda_en_tablero(centro):
		return false

	var es_borrador := forzar_borrador or herramienta_actual == Herramienta.BORRADOR
	var cambio := false

	var rango := _obtener_rango_brocha()
	var off_min := rango[0]
	var off_max := rango[1]

	# Deja un margen mínimo de 1 celda de pasto en los bordes del lienzo
	var cx := clampi(centro.x, 1 - off_min, DatosSimulacion.ANCHO_GRID - 2 - off_max)
	var cy := clampi(centro.y, 1 - off_min, DatosSimulacion.ALTO_GRID - 2 - off_max)
	var centro_ajustado := Vector2i(cx, cy)

	for dx in range(off_min, off_max + 1):
		for dy in range(off_min, off_max + 1):
			var c := centro_ajustado + Vector2i(dx, dy)
			if es_borrador:
				if celdas_asfalto.has(c):
					celdas_asfalto.erase(c)
					tile_map.set_cell(c, 0, TILE_PASTO)
					cambio = true
					if tiene_meta and c == celda_meta:
						tiene_meta = false
						celda_meta = Vector2i(-1, -1)
			else:
				if not celdas_asfalto.has(c):
					celdas_asfalto[c] = true
					tile_map.set_cell(c, 0, TILE_ASFALTO)
					cambio = true

	if cambio:
		overlay.queue_redraw()
	return cambio


func _colocar_meta(celda: Vector2i) -> void:
	if not celdas_asfalto.has(celda):
		ultima_validacion = {
			"valido": false,
			"mensaje": "La meta debe colocarse sobre una celda de asfalto.",
			"checkpoints": [] as Array[Vector2i],
			"rotacion_salida": 0.0,
		}
		pista_actualizada.emit(false, ultima_validacion["mensaje"])
		return

	if not tiene_meta or celda_meta != celda:
		_registrar_snapshot(_crear_snapshot())
	celda_meta = celda
	tiene_meta = true
	_revalidar_pista()
	overlay.queue_redraw()


func puede_deshacer() -> bool:
	return not _pila_deshacer.is_empty() and not _pintando and not _borrando_rapido and not _modo_vista_previa


func puede_rehacer() -> bool:
	return not _pila_rehacer.is_empty() and not _pintando and not _borrando_rapido and not _modo_vista_previa


func deshacer() -> bool:
	if _pintando or _borrando_rapido or _modo_vista_previa or _pila_deshacer.is_empty():
		return false
	_pila_rehacer.append(_crear_snapshot())
	if _pila_rehacer.size() > MAX_HISTORIAL:
		_pila_rehacer.pop_front()
	var snap: Dictionary = _pila_deshacer.pop_back()
	_aplicar_snapshot(snap)
	historial_cambiado.emit(puede_deshacer(), puede_rehacer())
	return true


func rehacer() -> bool:
	if _pintando or _borrando_rapido or _modo_vista_previa or _pila_rehacer.is_empty():
		return false
	_pila_deshacer.append(_crear_snapshot())
	if _pila_deshacer.size() > MAX_HISTORIAL:
		_pila_deshacer.pop_front()
	var snap: Dictionary = _pila_rehacer.pop_back()
	_aplicar_snapshot(snap)
	historial_cambiado.emit(puede_deshacer(), puede_rehacer())
	return true


func _crear_snapshot() -> Dictionary:
	return {
		"celdas": celdas_asfalto.duplicate(),
		"celda_meta": celda_meta,
		"tiene_meta": tiene_meta,
		"grosor": grosor_pincel,
	}


func _son_snapshots_iguales(a: Dictionary, b: Dictionary) -> bool:
	if bool(a.get("tiene_meta", false)) != bool(b.get("tiene_meta", false)):
		return false
	if a.get("celda_meta", Vector2i(-1, -1)) != b.get("celda_meta", Vector2i(-1, -1)):
		return false
	var ca: Dictionary = a.get("celdas", {})
	var cb: Dictionary = b.get("celdas", {})
	if ca.size() != cb.size():
		return false
	for k in ca.keys():
		if not cb.has(k):
			return false
	return true


func _registrar_snapshot(snap: Dictionary) -> void:
	_pila_deshacer.append(snap)
	if _pila_deshacer.size() > MAX_HISTORIAL:
		_pila_deshacer.pop_front()
	_pila_rehacer.clear()
	historial_cambiado.emit(puede_deshacer(), puede_rehacer())


func _aplicar_snapshot(snap: Dictionary) -> void:
	if tile_map.tile_set == null:
		_configurar_tileset()
	_rellenar_pasto()
	celdas_asfalto = (snap.get("celdas", {}) as Dictionary).duplicate()
	for k in celdas_asfalto.keys():
		if k is Vector2i and _celda_en_tablero(k):
			tile_map.set_cell(k, 0, TILE_ASFALTO)
	var meta: Vector2i = snap.get("celda_meta", Vector2i(-1, -1))
	var con_meta := bool(snap.get("tiene_meta", false))
	if con_meta and _celda_en_tablero(meta) and celdas_asfalto.has(meta):
		celda_meta = meta
		tiene_meta = true
	else:
		celda_meta = Vector2i(-1, -1)
		tiene_meta = false
	grosor_pincel = clampi(int(snap.get("grosor", grosor_pincel)), 1, 7)
	_revalidar_pista()
	overlay.queue_redraw()


static func sanitizar_nombre_archivo(nombre: String) -> String:
	var raw := nombre.strip_edges().replace(" ", "_")
	var limpio := ""
	for idx in range(raw.length()):
		var ch := raw.unicode_at(idx)
		var es_letra := (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122)
		var es_digito := ch >= 48 and ch <= 57
		var es_sep := ch == 95 or ch == 45 # '_' or '-'
		if es_letra or es_digito or es_sep:
			limpio += raw[idx]
	while limpio.contains("__"):
		limpio = limpio.replace("__", "_")
	limpio = limpio.strip_edges()
	if limpio.is_empty():
		return "circuito_propio"
	return limpio


func exportar_a_json_dict(nombre: String = "circuito_propio") -> Dictionary:
	var lista_celdas: Array = []
	for k in celdas_asfalto.keys():
		if k is Vector2i and bool(celdas_asfalto[k]):
			var c: Vector2i = k
			lista_celdas.append([c.x, c.y])
	return {
		"version": 1,
		"nombre": sanitizar_nombre_archivo(nombre),
		"grosor": clampi(grosor_pincel, 1, 7),
		"tiene_meta": tiene_meta,
		"celda_meta": [celda_meta.x, celda_meta.y],
		"celdas": lista_celdas,
	}


func guardar_circuito_usuario(nombre: String, ruta_dir: String = DIR_CIRCUITOS_USUARIO) -> Dictionary:
	if celdas_asfalto.is_empty():
		return {"ok": false, "ruta": "", "mensaje": "No hay celdas de asfalto para guardar."}
	var nombre_seguro := sanitizar_nombre_archivo(nombre)
	var err_dir := DirAccess.make_dir_recursive_absolute(ruta_dir)
	if err_dir != OK and not DirAccess.dir_exists_absolute(ruta_dir):
		return {"ok": false, "ruta": "", "mensaje": "No se pudo crear la carpeta de circuitos."}
	var ruta := ruta_dir.path_join("%s.json" % nombre_seguro)
	var payload := exportar_a_json_dict(nombre_seguro)
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "ruta": ruta, "mensaje": "No se pudo escribir el archivo del circuito."}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return {"ok": true, "ruta": ruta, "nombre": nombre_seguro, "mensaje": "Circuito guardado: %s.json" % nombre_seguro}


func cargar_circuito_usuario(nombre_o_ruta: String, ruta_dir: String = DIR_CIRCUITOS_USUARIO) -> Dictionary:
	var ruta := nombre_o_ruta
	if not ruta.begins_with("user://") and not ruta.begins_with("res://"):
		var nombre_seg := sanitizar_nombre_archivo(nombre_o_ruta.trim_suffix(".json"))
		ruta = ruta_dir.path_join("%s.json" % nombre_seg)
	if not FileAccess.file_exists(ruta):
		return {"ok": false, "ruta": ruta, "mensaje": "No existe el circuito '%s'." % ruta.get_file()}

	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return {"ok": false, "ruta": ruta, "mensaje": "No se pudo abrir el circuito."}
	var texto := f.get_as_text()
	f.close()

	var json := JSON.new()
	if json.parse(texto) != OK or not (json.data is Dictionary):
		return {"ok": false, "ruta": ruta, "mensaje": "Archivo JSON de circuito inválido."}

	var datos: Dictionary = json.data
	var raw_celdas: Variant = datos.get("celdas", null)
	if not (raw_celdas is Array) or (raw_celdas as Array).is_empty():
		return {"ok": false, "ruta": ruta, "mensaje": "El archivo no contiene celdas de asfalto válidas."}

	var nuevas_celdas: Dictionary = {}
	for item in (raw_celdas as Array):
		if not (item is Array) or (item as Array).size() < 2:
			return {"ok": false, "ruta": ruta, "mensaje": "Formato de celda inválido en JSON."}
		var par := item as Array
		if not ((par[0] is int or par[0] is float) and (par[1] is int or par[1] is float)):
			return {"ok": false, "ruta": ruta, "mensaje": "Coordenadas de celda no numéricas en JSON."}
		var cx := int(par[0])
		var cy := int(par[1])
		if cx < 1 or cx > DatosSimulacion.ANCHO_GRID - 2 or cy < 1 or cy > DatosSimulacion.ALTO_GRID - 2:
			return {"ok": false, "ruta": ruta, "mensaje": "Celda fuera del margen válido [1..43, 1..25]."}
		nuevas_celdas[Vector2i(cx, cy)] = true

	var raw_grosor: Variant = datos.get("grosor", 3)
	var grosor := clampi(int(raw_grosor) if (raw_grosor is int or raw_grosor is float) else 3, 1, 7)
	var con_meta := bool(datos.get("tiene_meta", false))
	var meta := Vector2i(-1, -1)
	if con_meta:
		var raw_meta: Variant = datos.get("celda_meta", null)
		if not (raw_meta is Array) or (raw_meta as Array).size() < 2:
			return {"ok": false, "ruta": ruta, "mensaje": "Meta inválida en JSON."}
		var par_meta := raw_meta as Array
		if not ((par_meta[0] is int or par_meta[0] is float) and (par_meta[1] is int or par_meta[1] is float)):
			return {"ok": false, "ruta": ruta, "mensaje": "Coordenadas de meta no numéricas en JSON."}
		meta = Vector2i(int(par_meta[0]), int(par_meta[1]))
		if not nuevas_celdas.has(meta):
			return {"ok": false, "ruta": ruta, "mensaje": "La meta del archivo no está sobre el asfalto."}

	cargar_arquetipo(nuevas_celdas, meta, grosor)
	return {
		"ok": true,
		"ruta": ruta,
		"nombre": str(datos.get("nombre", ruta.get_file().get_basename())),
		"grosor": grosor,
		"mensaje": "Circuito cargado: %s" % ruta.get_file(),
	}


static func listar_circuitos_usuario(ruta_dir: String = DIR_CIRCUITOS_USUARIO) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(ruta_dir):
		return resultado
	var dir := DirAccess.open(ruta_dir)
	if dir == null:
		return resultado
	dir.list_dir_begin()
	var archivo := dir.get_next()
	while not archivo.is_empty():
		if not dir.current_is_dir() and archivo.to_lower().ends_with(".json"):
			resultado.append({
				"nombre": archivo.get_basename(),
				"archivo": archivo,
				"ruta": ruta_dir.path_join(archivo),
			})
		archivo = dir.get_next()
	dir.list_dir_end()
	resultado.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["nombre"]).naturalnocasecmp_to(str(b["nombre"])) < 0
	)
	return resultado


func _revalidar_pista() -> void:
	ultima_validacion = GeneradorCheckpoints.validar_y_generar(
		celdas_asfalto,
		celda_meta,
		tiene_meta,
		DatosSimulacion.TAMANIO_CELDA
	)
	pista_actualizada.emit(ultima_validacion["valido"], ultima_validacion["mensaje"])
	overlay.queue_redraw()


func _on_overlay_draw() -> void:
	var tam := float(DatosSimulacion.TAMANIO_CELDA)
	var ancho_px := DatosSimulacion.ANCHO_GRID * tam
	var alto_px := DatosSimulacion.ALTO_GRID * tam

	# 1. Cuadrícula sutil (solo en modo edición)
	if not _modo_vista_previa:
		var col_grid := Color(1.0, 1.0, 1.0, 0.05)
		for x in range(DatosSimulacion.ANCHO_GRID + 1):
			overlay.draw_line(Vector2(x * tam, 0), Vector2(x * tam, alto_px), col_grid, 1.0)
		for y in range(DatosSimulacion.ALTO_GRID + 1):
			overlay.draw_line(Vector2(0, y * tam), Vector2(ancho_px, y * tam), col_grid, 1.0)

		# 2. Bordes de pista (pianitos blancos donde el asfalto toca pasto)
		var col_borde := Color(0.88, 0.88, 0.92, 0.65)
		for c: Vector2i in celdas_asfalto.keys():
			var p := Vector2(c) * tam
			if not celdas_asfalto.has(c + Vector2i(0, -1)):
				overlay.draw_line(p, p + Vector2(tam, 0), col_borde, 2.0)
			if not celdas_asfalto.has(c + Vector2i(0, 1)):
				overlay.draw_line(p + Vector2(0, tam), p + Vector2(tam, tam), col_borde, 2.0)
			if not celdas_asfalto.has(c + Vector2i(-1, 0)):
				overlay.draw_line(p, p + Vector2(0, tam), col_borde, 2.0)
			if not celdas_asfalto.has(c + Vector2i(1, 0)):
				overlay.draw_line(p + Vector2(tam, 0), p + Vector2(tam, tam), col_borde, 2.0)

		# 2b. Guía visual cuando el tablero está vacío
		if celdas_asfalto.is_empty():
			var fuente := ThemeDB.fallback_font
			if fuente != null:
				var caja_w := 340.0
				var caja_h := 112.0
				var caja_rect := Rect2((ancho_px - caja_w) * 0.5, (alto_px - caja_h) * 0.5, caja_w, caja_h)
				overlay.draw_rect(caja_rect, Color(0.055, 0.082, 0.125, 0.88), true)
				overlay.draw_rect(caja_rect, Color(0.0, 0.898, 1.0, 0.72), false, 1.5)
				overlay.draw_string(fuente, Vector2(caja_rect.position.x + 12.0, caja_rect.position.y + 28.0), "Lienzo vacío — Crea o elige tu circuito", HORIZONTAL_ALIGNMENT_CENTER, caja_w - 24.0, 14, Color(0.0, 0.898, 1.0, 1.0))
				overlay.draw_string(fuente, Vector2(caja_rect.position.x + 14.0, caja_rect.position.y + 52.0), "1. Dibuja un lazo cerrado con el Pincel (clic der. borra)", HORIZONTAL_ALIGNMENT_CENTER, caja_w - 28.0, 11, Color(0.88, 0.92, 0.97, 1.0))
				overlay.draw_string(fuente, Vector2(caja_rect.position.x + 14.0, caja_rect.position.y + 72.0), "2. Selecciona «Colocar Meta» y haz clic sobre el asfalto", HORIZONTAL_ALIGNMENT_CENTER, caja_w - 28.0, 11, Color(0.88, 0.92, 0.97, 1.0))
				overlay.draw_string(fuente, Vector2(caja_rect.position.x + 14.0, caja_rect.position.y + 94.0), "— o elige un circuito listo en el panel izquierdo —", HORIZONTAL_ALIGNMENT_CENTER, caja_w - 28.0, 11, Color(0.62, 0.74, 0.86, 1.0))

	# 3. Previsualización de checkpoints generados si la pista es válida
	if ultima_validacion.get("valido", false):
		var cps: Array = ultima_validacion.get("checkpoints", [])
		for i in range(cps.size()):
			var centro_cp := Vector2(cps[i]) * tam + Vector2.ONE * (tam * 0.5)
			overlay.draw_circle(centro_cp, 2.5, Color(0.2, 0.85, 1.0, 0.75))

	# 4. Marcador de meta
	if tiene_meta:
		var pm := Vector2(celda_meta) * tam
		var cuadros := 4
		var sub := tam / float(cuadros)
		for ix in range(cuadros):
			for iy in range(cuadros):
				var es_blanco := (ix + iy) % 2 == 0
				var col_cuadro := Color(0.95, 0.95, 0.95, 0.9) if es_blanco else Color(0.1, 0.1, 0.1, 0.9)
				overlay.draw_rect(Rect2(pm + Vector2(ix * sub, iy * sub), Vector2(sub, sub)), col_cuadro)

		if ultima_validacion.get("valido", false):
			var rot: float = ultima_validacion.get("rotacion_salida", 0.0)
			var centro_m := pm + Vector2.ONE * (tam * 0.5)
			var dir := Vector2.RIGHT.rotated(rot)
			overlay.draw_line(centro_m, centro_m + dir * 12.0, Color(1.0, 0.85, 0.15, 0.95), 2.0)

	# 5. Previsualización de la brocha bajo el cursor (solo en modo edición)
	if not _modo_vista_previa and _celda_en_tablero(_celda_hover):
		if herramienta_actual == Herramienta.META:
			var rect_meta := Rect2(Vector2(_celda_hover) * tam, Vector2(tam, tam))
			overlay.draw_rect(rect_meta, Color(1.0, 0.85, 0.15, 0.35), true)
			overlay.draw_rect(rect_meta, Color(1.0, 0.85, 0.15, 0.95), false, 2.0)
		else:
			var rango := _obtener_rango_brocha()
			var off_min := rango[0]
			var off_max := rango[1]
			var cx := clampi(_celda_hover.x, 1 - off_min, DatosSimulacion.ANCHO_GRID - 2 - off_max)
			var cy := clampi(_celda_hover.y, 1 - off_min, DatosSimulacion.ALTO_GRID - 2 - off_max)
			var top_left := Vector2(cx + off_min, cy + off_min) * tam
			var rect_brocha := Rect2(top_left, Vector2(tam * grosor_pincel, tam * grosor_pincel))
			var col_preview := Color(0.95, 0.3, 0.3, 0.25) if herramienta_actual == Herramienta.BORRADOR else Color(0.3, 0.9, 0.45, 0.25)
			var col_linea := Color(0.95, 0.3, 0.3, 0.9) if herramienta_actual == Herramienta.BORRADOR else Color(0.3, 0.9, 0.45, 0.9)
			overlay.draw_rect(rect_brocha, col_preview, true)
			overlay.draw_rect(rect_brocha, col_linea, false, 2.0)
