extends SceneTree

## Pruebas automatizadas M1: MapaPreset, 50 presets mapa_01.tres..mapa_50.tres,
## geometría suavizada de ConstructorPista, GeneradorCheckpoints, seguridad de spawn
## e invariantes del repositorio.

const RUTA_VEHICULO := "res://Assets/Escenas/Componentes/vehiculo_agente.tscn"
const WAYPOINTS_INEDITO: Array[Vector2i] = [
	Vector2i(5, 4),
	Vector2i(22, 4),
	Vector2i(26, 9),
	Vector2i(39, 9),
	Vector2i(41, 13),
	Vector2i(41, 22),
	Vector2i(25, 22),
	Vector2i(21, 17),
	Vector2i(14, 22),
	Vector2i(5, 22),
	Vector2i(3, 18),
	Vector2i(3, 8),
	Vector2i(5, 4),
]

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


func _firma_celdas(dict: Dictionary) -> String:
	var arr: Array[Vector2i] = []
	for k in dict.keys():
		if k is Vector2i:
			arr.append(k as Vector2i)
	arr.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x or (a.x == b.x and a.y < b.y)
	)
	var partes := PackedStringArray()
	for v in arr:
		partes.append("%d:%d" % [v.x, v.y])
	return ",".join(partes)


func _calcular_suma_cruz_horaria(puntos: Array) -> float:
	if puntos.size() < 3:
		return 0.0
	var suma := 0.0
	for i in range(puntos.size()):
		var a := Vector2(puntos[i])
		var b := Vector2(puntos[(i + 1) % puntos.size()])
		suma += a.x * b.y - b.x * a.y
	return suma


func _run_all() -> void:
	await physics_frame

	var ds := root.get_node_or_null("DatosSimulacion")
	var ds_celdas_antes: Dictionary = ds.celdas_asfalto.duplicate() if ds != null else {}
	var ds_meta_antes: Vector2i = ds.celda_meta if ds != null else Vector2i(-1, -1)

	var mapas := _test_1_carga_metadatos_y_validacion_negativa()
	_test_2_distincion_y_exclusion_circuitos_existentes(mapas)
	_test_3_limites_conectividad_bordes_y_1x1(mapas)
	_test_4_generador_checkpoints_y_meta_en_lazo(mapas)
	await _test_5_colisiones_suavizado_holgura_y_spawn(mapas)
	_test_6_invariantes_repositorio(ds, ds_celdas_antes, ds_meta_antes)

	print("=== Resumen Presets Mapas: %d verificaciones, %d fallos ===" % [_total_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_1_carga_metadatos_y_validacion_negativa() -> Array[MapaPreset]:
	print("--- Test 1: MapaPreset.cargar_todos(), metadatos, cobertura y validacion negativa ---")
	var todos_existen := true
	for i in range(1, 51):
		var ruta_esp := "res://Assets/Presets_mapas/mapa_%02d.tres" % i
		if MapaPreset.ruta_para_id(i) != ruta_esp or not ResourceLoader.exists(ruta_esp):
			todos_existen = false
			printerr("Falta o ruta incorrecta para id %d: %s" % [i, MapaPreset.ruta_para_id(i)])
	_assert_true(todos_existen, "MapaPreset.ruta_para_id(1..50) coincide y existen los 50 archivos .tres")

	var mapas := MapaPreset.cargar_todos()
	_assert_true(mapas.size() == 50, "MapaPreset.cargar_todos() carga exactamente 50 presets")

	var claves: Dictionary = {}
	var nombres: Dictionary = {}
	var grosores_cubiertos: Dictionary = {}
	var categorias_cubiertas: Dictionary = {}
	var tiene_curvas_cerradas := false
	var metadatos_ok := mapas.size() == 50
	var todos_validos := mapas.size() == 50

	for i in range(mapas.size()):
		var m := mapas[i]
		if m == null:
			metadatos_ok = false
			todos_validos = false
			continue
		if m.id != i + 1:
			metadatos_ok = false
		if m.clave.strip_edges().is_empty() or m.nombre.strip_edges().is_empty():
			metadatos_ok = false
		if m.categoria.strip_edges().is_empty() or m.descripcion.strip_edges().is_empty():
			metadatos_ok = false
		if m.etiquetas.size() < 1:
			metadatos_ok = false
		if m.tam_celda != 16 or m.grosor_celdas < 1 or m.grosor_celdas > 7:
			metadatos_ok = false
		var ancho_esp := maxf(float(m.grosor_celdas * 16), 32.0)
		if not is_equal_approx(m.ancho_pista, ancho_esp):
			metadatos_ok = false
		if not m.es_valido():
			todos_validos = false
			printerr("Preset invalido id=%d (%s)" % [m.id, m.clave])
		claves[m.clave] = true
		nombres[m.nombre] = true
		grosores_cubiertos[m.grosor_celdas] = true
		categorias_cubiertas[m.categoria] = true
		if m.categoria.find("curvas_cerradas") >= 0 or Array(m.etiquetas).has("curvas_cerradas"):
			tiene_curvas_cerradas = true

	_assert_true(metadatos_ok, "Todos los 50 presets tienen id secuencial, metadatos completos, tam_celda=16 y ancho_pista coherente")
	_assert_true(todos_validos, "Los 50 presets devuelven MapaPreset.es_valido() == true")
	_assert_true(claves.size() == 50 and nombres.size() == 50, "Las 50 claves y los 50 nombres son unicos")

	var cubre_1_a_7 := true
	for g in range(1, 8):
		if not grosores_cubiertos.has(g):
			cubre_1_a_7 = false
	_assert_true(cubre_1_a_7, "Los 50 presets cubren todos los grosores del 1x1 al 7x7")
	_assert_true(
		categorias_cubiertas.has("lazo_peninsula")
		and categorias_cubiertas.has("espolon_callejon")
		and categorias_cubiertas.has("ancho_variable")
		and tiene_curvas_cerradas,
		"Los presets cubren lazo_peninsula, espolon_callejon, ancho_variable y curvas cerradas"
	)

	# Pruebas negativas de es_valido()
	if not mapas.is_empty():
		var base := mapas[0]
		var p_id_bad := base.duplicate(true) as MapaPreset
		p_id_bad.id = 0
		var p_clave_bad := base.duplicate(true) as MapaPreset
		p_clave_bad.clave = "   "
		var p_grosor_bad := base.duplicate(true) as MapaPreset
		p_grosor_bad.grosor_celdas = 8
		var p_tam_bad := base.duplicate(true) as MapaPreset
		p_tam_bad.tam_celda = 8
		var p_oob := base.duplicate(true) as MapaPreset
		p_oob.celdas_asfalto.append(Vector2i(0, 5))
		var p_dup := base.duplicate(true) as MapaPreset
		p_dup.celdas_asfalto.append(p_dup.celdas_asfalto[0])
		var p_meta_bad := base.duplicate(true) as MapaPreset
		p_meta_bad.celda_meta = Vector2i(1, 1)
		_assert_true(
			not p_id_bad.es_valido()
			and not p_clave_bad.es_valido()
			and not p_grosor_bad.es_valido()
			and not p_tam_bad.es_valido()
			and not p_oob.es_valido()
			and not p_dup.es_valido()
			and not p_meta_bad.es_valido(),
			"MapaPreset.es_valido() rechaza id/clave/grosor/tam_celda/fuera_de_rango/duplicados/meta invalida"
		)

	return mapas


func _test_2_distincion_y_exclusion_circuitos_existentes(mapas: Array[MapaPreset]) -> void:
	print("--- Test 2: Distincion por pares y exclusion de los 8 circuitos existentes ---")
	var firmas_presets: Dictionary = {}
	for m in mapas:
		var sig := _firma_celdas(m.obtener_diccionario_celdas())
		firmas_presets[sig] = m.clave
	_assert_true(firmas_presets.size() == 50, "Los 50 presets tienen conjuntos de celdas distintos entre si (%d unicos)" % firmas_presets.size())

	var existentes: Array[Dictionary] = [
		ArquetiposPista.obtener_arquetipo(ArquetiposPista.OVALO_CLASICO, 16),
		ArquetiposPista.obtener_arquetipo(ArquetiposPista.S_ENLAZADAS, 16),
		ArquetiposPista.obtener_arquetipo(ArquetiposPista.HORQUILLA_TECNICA, 16),
		EntrenadorGenetico.crear_circuito_estrecho_2x2(),
		EntrenadorGenetico.crear_circuito_espolon_agudo(),
		EntrenadorGenetico.crear_circuito_horquilla_espolon_izq(),
		EntrenadorGenetico.crear_circuito_lazo_peninsula(),
		{"clave": "inedito_l_chicana", "celdas": ArquetiposPista.construir_celdas_trazo(WAYPOINTS_INEDITO, 1)},
	]

	var colisiones := 0
	for ex in existentes:
		var sig_ex := _firma_celdas(ex.get("celdas", {}))
		if firmas_presets.has(sig_ex):
			colisiones += 1
			printerr("Colision con circuito existente %s vs %s" % [str(ex.get("clave", "")), str(firmas_presets[sig_ex])])
	_assert_true(colisiones == 0, "Ninguno de los 50 presets duplica a los 8 circuitos oficiales/existentes del repo")


func _test_3_limites_conectividad_bordes_y_1x1(mapas: Array[MapaPreset]) -> void:
	print("--- Test 3: Limites [1..43, 1..25], 4-conectividad, borde de pasto, 1 hueco y puentes 1x1 ---")
	for m in mapas:
		var dict := m.obtener_diccionario_celdas()
		var sin_duplicados := m.celdas_asfalto.size() == dict.size() and m.celdas_asfalto.size() >= 9
		var dentro_limites := true
		for c in m.celdas_asfalto:
			if c.x < 1 or c.x > 43 or c.y < 1 or c.y > 25:
				dentro_limites = false
				break

		var bfs := GeneradorCheckpoints._bfs_conectividad(dict, m.celda_meta)
		var conectado_4 := bfs.size() == dict.size()

		var regiones := ConstructorPista._obtener_exterior_e_interior(dict)
		var huecos: Array = regiones.get("huecos", [])
		var un_solo_hueco := huecos.size() == 1

		var puentes_1x1_ok := true
		if m.grosor_celdas == 1:
			for c: Vector2i in dict.keys():
				if dict.has(c + Vector2i(1, 1)):
					if not dict.has(c + Vector2i(1, 0)) and not dict.has(c + Vector2i(0, 1)):
						puentes_1x1_ok = false
						break
				if dict.has(c + Vector2i(1, -1)):
					if not dict.has(c + Vector2i(1, 0)) and not dict.has(c + Vector2i(0, -1)):
						puentes_1x1_ok = false
						break

		_assert_true(
			sin_duplicados and dentro_limites and conectado_4 and un_solo_hueco and puentes_1x1_ok,
			"Mapa %02d (%s): sin duplicados, en [1..43,1..25], 4-conectado, huecos=%d, puentes1x1=%s" % [
				m.id, m.clave, huecos.size(), str(puentes_1x1_ok)
			]
		)


func _test_4_generador_checkpoints_y_meta_en_lazo(mapas: Array[MapaPreset]) -> void:
	print("--- Test 4: GeneradorCheckpoints, diccionario circuito, sentido horario y meta en lazo ---")
	var claves_req := [
		"id", "clave", "nombre", "categoria", "grosor_celdas",
		"celdas", "celda_meta", "tam_celda", "ancho_pista", "validacion",
	]
	for m in mapas:
		var dict_circ := m.a_diccionario_circuito()
		var esquema_ok := true
		for k in claves_req:
			if not dict_circ.has(k):
				esquema_ok = false
				break

		var celdas: Dictionary = dict_circ.get("celdas", {})
		var val := GeneradorCheckpoints.validar_y_generar(celdas, m.celda_meta, true, 16)
		var cps: Array = val.get("checkpoints", [])
		var eje: Array = val.get("eje_central", [])
		var radios: Array = val.get("radios_eje", [])
		var suma_cruz := _calcular_suma_cruz_horaria(eje)

		var eje_bruto := GeneradorCheckpoints._extraer_eje_central(celdas)
		var eje_podado := GeneradorCheckpoints._podar_espolones(eje_bruto)
		var inicio_bruto := GeneradorCheckpoints._celda_mas_cercana(eje_bruto, m.celda_meta)
		var inicio_poda := GeneradorCheckpoints._celda_mas_cercana(eje_podado, m.celda_meta)
		var dist_bruto := Vector2(m.celda_meta).distance_squared_to(Vector2(inicio_bruto))
		var dist_poda := Vector2(m.celda_meta).distance_squared_to(Vector2(inicio_poda))

		_assert_true(
			esquema_ok
			and bool(val.get("valido", false))
			and cps.size() >= 6
			and eje.size() >= 10
			and radios.size() == eje.size()
			and suma_cruz > 0.0
			and dist_poda <= dist_bruto,
			"Mapa %02d (%s): valido=true, cps=%d, eje=%d, cruz=%.1f, dist_poda=%.1f<=%.1f" % [
				m.id, m.clave, cps.size(), eje.size(), suma_cruz, dist_poda, dist_bruto
			]
		)


func _test_5_colisiones_suavizado_holgura_y_spawn(mapas: Array[MapaPreset]) -> void:
	print("--- Test 5: ConstructorPista suave, holgura en eje/checkpoints (r=3.0) y spawn VehiculoAgente ---")
	var escena_car := ResourceLoader.load(RUTA_VEHICULO) as PackedScene
	_assert_true(escena_car != null, "Escena VehiculoAgente carga correctamente")
	if escena_car == null:
		return

	var forma := CircleShape2D.new()
	forma.radius = 3.0

	for m in mapas:
		var pista_node := Node2D.new()
		pista_node.name = "TestPista_%02d" % m.id
		root.add_child(pista_node)

		var dict_circ := m.a_diccionario_circuito()
		var celdas: Dictionary = dict_circ["celdas"]
		var val: Dictionary = dict_circ["validacion"]
		var eje: Array = val["eje_central"]
		var cps: Array = val["checkpoints"]
		var rot_salida: float = float(val["rotacion_salida"])

		ConstructorPista.construir_pista_suave(pista_node, celdas, true)
		var muros := pista_node.get_node_or_null("MurosPasto") as StaticBody2D
		var col_polys := 0
		var polys_validos := true
		if muros != null:
			for h in muros.get_children():
				if h is CollisionPolygon2D:
					col_polys += 1
					if (h as CollisionPolygon2D).polygon.size() < 3:
						polys_validos = false

		await _esperar_fisicas(1)

		var space := pista_node.get_world_2d().direct_space_state
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = forma
		query.collision_mask = 1
		query.collide_with_bodies = true
		query.collide_with_areas = false

		var puntos_bloqueados := 0
		var tam := float(m.tam_celda)
		for pt_cell in eje:
			query.transform = Transform2D(0.0, Vector2(pt_cell) * tam + Vector2.ONE * (tam * 0.5))
			if not space.intersect_shape(query, 1).is_empty():
				puntos_bloqueados += 1
		for cp_cell in cps:
			query.transform = Transform2D(0.0, Vector2(cp_cell) * tam + Vector2.ONE * (tam * 0.5))
			if not space.intersect_shape(query, 1).is_empty():
				puntos_bloqueados += 1

		var car := escena_car.instantiate() as VehiculoAgente
		pista_node.add_child(car)
		car.configurar({"es_humano": false, "nombre": "ProbeM1"})
		var pos_meta := Vector2(m.celda_meta) * tam + Vector2.ONE * (tam * 0.5)
		car.reiniciar_estado(pos_meta, rot_salida, cps.size())
		await _esperar_fisicas(2)

		var dist_izq := car.lecturas_sensores[0] * car.longitud_rayo
		var dist_der := car.lecturas_sensores[10] * car.longitud_rayo
		var dist_frente := car.lecturas_sensores[5] * car.longitud_rayo

		_assert_true(
			muros != null
			and muros.collision_layer == 1
			and col_polys >= 2
			and polys_validos
			and puntos_bloqueados == 0
			and not car.esta_chocado
			and dist_izq > 4.0
			and dist_der > 4.0
			and dist_frente >= 16.0,
			"Mapa %02d (%s): MurosPasto=%d, bloqueados=%d, chocado=%s, L=%.1f, R=%.1f, F=%.1f" % [
				m.id, m.clave, col_polys, puntos_bloqueados, str(car.esta_chocado), dist_izq, dist_der, dist_frente
			]
		)

		pista_node.queue_free()
		await process_frame


func _test_6_invariantes_repositorio(ds: Node, ds_celdas_antes: Dictionary, ds_meta_antes: Vector2i) -> void:
	print("--- Test 6: Invariantes del repositorio ---")
	var lista := ArquetiposPista.obtener_lista()
	var claves_ok := (
		lista.size() == 3
		and String(lista[0].get("clave", "")) == "ovalo_clasico"
		and String(lista[1].get("clave", "")) == "s_enlazadas"
		and String(lista[2].get("clave", "")) == "horquilla_tecnica"
	)
	_assert_true(claves_ok, "ArquetiposPista.obtener_lista() preserva intactos los 3 arquetipos oficiales")

	if ds != null:
		_assert_true(
			_firma_celdas(ds.celdas_asfalto) == _firma_celdas(ds_celdas_antes)
			and ds.celda_meta == ds_meta_antes,
			"DatosSimulacion no fue mutado durante las pruebas de presets de mapas"
		)
