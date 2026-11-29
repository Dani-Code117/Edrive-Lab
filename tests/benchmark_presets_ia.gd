extends SceneTree

## Benchmark educativo de los 10 presets IA (nivel_01.tres .. nivel_10.tres).
## Mide hasta donde llega cada nivel sobre los 3 arquetipos oficiales y un
## 4to circuito inedito para verificar progresion educativa y generalizacion.

const RUTA_PRESETS := "res://Assets/Presets_ia"
const TICKS_EVAL: int = 1800 # 30 s reales a 60 Hz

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
	call_deferred("_run_benchmark")


func _assert_true(cond: bool, msg: String) -> void:
	_total_checks += 1
	if cond:
		print("[PASS] %s" % msg)
	else:
		_failures += 1
		printerr("[FAIL] %s" % msg)


func _crear_circuito_inedito() -> Dictionary:
	var celdas := ArquetiposPista.construir_celdas_trazo(WAYPOINTS_INEDITO, 1)
	var meta := Vector2i(13, 4)
	var val := GeneradorCheckpoints.validar_y_generar(celdas, meta, true, 16)
	return {
		"id": 99,
		"clave": "inedito_l_chicana",
		"nombre": "Circuito Inédito",
		"celdas": celdas,
		"celda_meta": meta,
		"tam_celda": 16,
		"validacion": val,
	}


func _run_benchmark() -> void:
	await process_frame

	var tps_orig := Engine.physics_ticks_per_second
	var scale_orig := Engine.time_scale
	var max_steps_orig := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = 3600
	Engine.time_scale = 60.0
	Engine.max_physics_steps_per_frame = 240

	var redes: Array[RedNeuronal] = []
	var recursos: Array[CerebroEntrenado] = []
	var carga_ok := true
	for niv in range(1, 11):
		var ruta := CerebroEntrenado.ruta_para_nivel(niv)
		if not ResourceLoader.exists(ruta):
			carga_ok = false
			break
		var rec := ResourceLoader.load(ruta) as CerebroEntrenado
		if rec == null or not rec.es_valido() or rec.nivel != niv:
			carga_ok = false
			break
		recursos.append(rec)
		redes.append(RedNeuronal.new(rec))

	_assert_true(carga_ok and redes.size() == 10, "Los 10 presets nivel_01.tres..nivel_10.tres cargan y son validos")
	if not carga_ok:
		Engine.physics_ticks_per_second = tps_orig
		Engine.time_scale = scale_orig
		Engine.max_physics_steps_per_frame = max_steps_orig
		quit(1)
		return

	# Verificar pesos distintos entre los 10 presets
	var distintos := true
	for i in range(10):
		for j in range(i + 1, 10):
			if EntrenadorGenetico._distancia_pesos(redes[i], redes[j]) < 0.05:
				distintos = false
				break
	_assert_true(distintos, "Los 10 presets poseen pesos neuronales distintos entre si")

	var c_ovalo := EntrenadorGenetico.crear_circuito_entrenamiento(ArquetiposPista.OVALO_CLASICO)
	var c_s := EntrenadorGenetico.crear_circuito_entrenamiento(ArquetiposPista.S_ENLAZADAS)
	var c_horq := EntrenadorGenetico.crear_circuito_entrenamiento(ArquetiposPista.HORQUILLA_TECNICA)
	var c_ined := _crear_circuito_inedito()
	var c_2x2 := EntrenadorGenetico.crear_circuito_estrecho_2x2()
	var c_espolon_d := EntrenadorGenetico.crear_circuito_espolon_agudo()
	var c_espolon_i := EntrenadorGenetico.crear_circuito_horquilla_espolon_izq()
	var c_pen := EntrenadorGenetico.crear_circuito_lazo_peninsula()
	_assert_true(bool(c_ined["validacion"].get("valido", false)), "Circuito Inedito de evaluacion valida correctamente")
	_assert_true(bool(c_2x2["validacion"].get("valido", false)), "Circuito Estrecho 2x2 de evaluacion valida correctamente")
	_assert_true(bool(c_espolon_d["validacion"].get("valido", false)), "Circuito Espolon Agudo Der valida correctamente")
	_assert_true(bool(c_espolon_i["validacion"].get("valido", false)), "Circuito Espolon Agudo Izq valida correctamente")
	_assert_true(bool(c_pen["validacion"].get("valido", false)), "Circuito Lazo Peninsula valida correctamente")

	var so := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_ovalo, TICKS_EVAL, 0.70)
	var ss := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_s, TICKS_EVAL, 0.70)
	var sh := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_horq, TICKS_EVAL, 0.70)
	var si := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_ined, TICKS_EVAL, 0.70)
	var s2 := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_2x2, TICKS_EVAL, 0.70)
	var sed := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_espolon_d, TICKS_EVAL, 0.70)
	var sei := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_espolon_i, TICKS_EVAL, 0.70)
	var spen := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_pen, TICKS_EVAL, 0.70)
	var spenv := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_pen, TICKS_EVAL, EntrenadorGenetico.PERFIL_VELOCISTA)
	var s_esc := await EntrenadorGenetico._evaluar_escape_callejon(self, redes, c_espolon_d, 600, 0.70)
	var sot := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_ovalo, TICKS_EVAL, EntrenadorGenetico.PERFIL_TECNICO)
	var shv := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_horq, TICKS_EVAL, EntrenadorGenetico.PERFIL_VELOCISTA)
	var ssv := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_s, TICKS_EVAL, EntrenadorGenetico.PERFIL_VELOCISTA)
	var shd := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_horq, TICKS_EVAL, EntrenadorGenetico.PERFIL_DRIFT)
	var shh := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_horq, TICKS_EVAL, EntrenadorGenetico.PERFIL_HIPER)
	var sedv := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_espolon_d, TICKS_EVAL, EntrenadorGenetico.PERFIL_VELOCISTA)
	var so_lento := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_ovalo, TICKS_EVAL, 0.25)
	var so_eq := await EntrenadorGenetico._evaluar_poblacion_en_pista(self, redes, c_ovalo, TICKS_EVAL, 0.50)

	Engine.physics_ticks_per_second = tps_orig
	Engine.time_scale = scale_orig
	Engine.max_physics_steps_per_frame = max_steps_orig

	print("\n=== BENCHMARK EDUCATIVO PRESETS IA (30s @ 60Hz, perfil 0.70 + 2x2/Espolones/Peninsula/Escape/AltaVelocidad) ===")
	print("Niv | Titulo                   | Ovalo (CP/Vta/Est/Vel)       | S-Enlaz (CP/Vta/Est)     | Horq (CP/Vta/Est)        | Inedito (CP/Vta/Est)     | 2x2 (CP/Vta)   | EspD (CP/Vta)  | EspI (CP/Vta)  | Penin(0.70)    | Penin+Vel      | Escape (CP/Est/F/R) | TecO (CP/Vta)  | HorqVel  | S+Vel (CP/V)   | H+Drift        | H+Hiper (f)    | EspD+Vel (f)   | OLento | FitProm")
	print("----+--------------------------+------------------------------+--------------------------+--------------------------+--------------------------+----------------+----------------+----------------+----------------+----------------+---------------------+----------------+----------+----------------+----------------+----------------+----------------+--------+--------")

	var totales_cps: Array[int] = []
	var fits_prom: Array[float] = []
	for i in range(10):
		var o := so[i]
		var s := ss[i]
		var h := sh[i]
		var ind := si[i]
		var r2 := s2[i]
		var ed := sed[i]
		var ei := sei[i]
		var pen := spen[i]
		var penv := spenv[i]
		var esc := s_esc[i]
		var ot := sot[i]
		var hv := shv[i]
		var sv := ssv[i]
		var hd := shd[i]
		var hh := shh[i]
		var edv := sedv[i]
		var ol := so_lento[i]
		var total_cp := int(o["checkpoints"]) + int(s["checkpoints"]) + int(h["checkpoints"])
		var fit_prom := (float(o["fitness"]) + float(s["fitness"]) + float(h["fitness"])) / 3.0
		totales_cps.append(total_cp)
		fits_prom.append(fit_prom)

		var est_o := str(o["motivo"]) if bool(o["chocado"]) else "Corriendo"
		var est_s := str(s["motivo"]) if bool(s["chocado"]) else "Corriendo"
		var est_h := str(h["motivo"]) if bool(h["chocado"]) else "Corriendo"
		var est_i := str(ind["motivo"]) if bool(ind["chocado"]) else "Corriendo"

		print("%2d  | %-24s | %3dcp v%d %-9s %5.1fpx/s | %3dcp v%d %-9s      | %3dcp v%d %-9s      | %3dcp v%d %-9s      | %3dcp v%-2d %-4s | %3dcp v%-2d %-4s | %3dcp v%-2d %-4s | %3dcp v%-2d %-4s | %3dcp v%-2d %-4s | %2dcp %-2s f%-3d/r%-3d  | %3dcp v%-2d %-4s | %3dcp v%d | %3dcp v%d %-4s | %3dcp v%d %-4s | %3dcp %-2s f%-3d | %3dcp %-2s f%-3d | f%-5d | %7.1f" % [
			i + 1,
			recursos[i].titulo.left(24),
			int(o["checkpoints"]), int(o["vueltas"]), est_o, float(o["vel_media"]),
			int(s["checkpoints"]), int(s["vueltas"]), est_s,
			int(h["checkpoints"]), int(h["vueltas"]), est_h,
			int(ind["checkpoints"]), int(ind["vueltas"]), est_i,
			int(r2["checkpoints"]), int(r2["vueltas"]), ("OK" if not bool(r2["chocado"]) else "CH"),
			int(ed["checkpoints"]), int(ed["vueltas"]), ("OK" if not bool(ed["chocado"]) else "CH"),
			int(ei["checkpoints"]), int(ei["vueltas"]), ("OK" if not bool(ei["chocado"]) else "CH"),
			int(pen["checkpoints"]), int(pen["vueltas"]), ("OK" if not bool(pen["chocado"]) else "CH"),
			int(penv["checkpoints"]), int(penv["vueltas"]), ("OK" if not bool(penv["chocado"]) else "CH"),
			int(esc["checkpoints"]), ("OK" if not bool(esc["chocado"]) else "CH"), int(esc["ticks_frenado"]), int(esc["ticks_reversa"]),
			int(ot["checkpoints"]), int(ot["vueltas"]), ("OK" if not bool(ot["chocado"]) else "CH"),
			int(hv["checkpoints"]), int(hv["vueltas"]),
			int(sv["checkpoints"]), int(sv["vueltas"]), ("OK" if not bool(sv["chocado"]) else "CH"),
			int(hd["checkpoints"]), int(hd["vueltas"]), ("OK" if not bool(hd["chocado"]) else "CH"),
			int(hh["checkpoints"]), ("OK" if not bool(hh["chocado"]) else "CH"), int(hh["ticks_frenado"]),
			int(edv["checkpoints"]), ("OK" if not bool(edv["chocado"]) else "CH"), int(edv["ticks_frenado"]),
			int(ol["ticks_frenado"]),
			fit_prom,
		])

	# Criterios objetivos educativos
	_assert_true(int(so[0]["checkpoints"]) <= 3 and bool(so[0]["chocado"]), "Nivel 1 (Novato Caotico) choca temprano (<= 3 CPs en Ovalo)")
	_assert_true(int(so[3]["checkpoints"]) > int(so[0]["checkpoints"]), "Nivel 4 supera claramente a Nivel 1 en Ovalo")
	_assert_true(int(so[4]["vueltas"]) >= 2 or int(so[4]["checkpoints"]) >= 18, "Nivel 5 (Conductor Basico) completa al menos 1 vuelta en Ovalo")
	_assert_true(int(ss[5]["checkpoints"]) >= 12 or int(ss[5]["vueltas"]) >= 2, "Nivel 6 (Trazada Estable) progresa o completa S-Enlazadas")
	_assert_true(int(sh[7]["vueltas"]) >= 2 or int(sh[8]["vueltas"]) >= 2 or int(sh[9]["vueltas"]) >= 2, "Niveles avanzados (8-10) completan vuelta en Horquilla Tecnica")
	_assert_true(
		int(so[9]["vueltas"]) >= 2 and int(ss[9]["vueltas"]) >= 2 and int(sh[9]["vueltas"]) >= 2,
		"Nivel 10 (Maestro Autonomo) completa vueltas en los 3 arquetipos oficiales"
	)
	_assert_true(int(si[9]["checkpoints"]) >= 12, "Nivel 10 generaliza al Circuito Inedito (>= 12 CPs)")
	_assert_true(int(s2[9]["vueltas"]) >= 2 and not bool(s2[9]["chocado"]), "Nivel 10 completa vueltas en Circuito Estrecho 2x2 sin chocar")
	_assert_true(int(sed[9]["vueltas"]) >= 2 and not bool(sed[9]["chocado"]), "Nivel 10 completa vuelta en Espolon Agudo Der sin entrar al callejon ni chocar")
	_assert_true(int(sei[9]["vueltas"]) >= 2 or int(sei[9]["checkpoints"]) >= 18, "Nivel 10 progresa/completa Espolon Agudo Izq")
	_assert_true(int(spen[9]["vueltas"]) >= 2 and not bool(spen[9]["chocado"]), "Nivel 10 completa vuelta en Lazo Peninsula (0.70) sin atascarse ni chocar")
	_assert_true(
		(int(spenv[9]["vueltas"]) >= 2 or int(spenv[9]["checkpoints"]) >= 20) and not bool(spenv[9]["chocado"]),
		"Nivel 10 supera Lazo Peninsula + Velocista sin atascarse ni chocar"
	)
	_assert_true(
		int(s_esc[9]["checkpoints"]) >= 6 and not bool(s_esc[9]["chocado"]) and (int(s_esc[9]["ticks_frenado"]) > 0 or int(s_esc[9]["ticks_reversa"]) > 0),
		"Nivel 10 frena/reversa y gira 180° para escapar del callejon sin salida"
	)
	_assert_true(int(sot[9]["vueltas"]) >= 2 and not bool(sot[9]["chocado"]), "Nivel 10 completa vueltas en Ovalo + perfil Tecnico sin atascarse")
	_assert_true(int(shv[9]["checkpoints"]) >= 20, "Nivel 10 mejora claramente en Horquilla + perfil Velocista (>= 20 CPs)")
	_assert_true(int(ssv[9]["vueltas"]) >= 2 and not bool(ssv[9]["chocado"]), "Nivel 10 completa vuelta en S-Enlazadas + perfil Velocista sin chocar")
	_assert_true(int(shd[9]["vueltas"]) >= 2 and not bool(shd[9]["chocado"]), "Nivel 10 completa vuelta en Horquilla + perfil Drift sin chocar")
	_assert_true(
		(int(shh[9]["vueltas"]) >= 2 or int(shh[9]["checkpoints"]) >= 45) and not bool(shh[9]["chocado"]) and int(shh[9]["ticks_frenado"]) > 0,
		"Nivel 10 frena activamente y supera Horquilla + perfil Hiper (vel=1.0) sin chocar"
	)
	_assert_true(
		int(sedv[9]["vueltas"]) >= 2 and not bool(sedv[9]["chocado"]) and int(sedv[9]["ticks_frenado"]) > 0,
		"Nivel 10 frena a tiempo y completa Espolon Agudo Der + Velocista sin chocar"
	)
	_assert_true(
		int(shh[9]["ticks_frenado"]) > int(so_lento[9]["ticks_frenado"]),
		"Nivel 10 frena mas en alta velocidad (Horquilla+Hiper) que en coche lento (Ovalo 0.25)"
	)
	_assert_true(int(so_eq[9]["vueltas"]) >= 2 or int(so_eq[9]["checkpoints"]) >= 16, "Nivel 10 mantiene conduccion estable con perfil Equilibrado (0.50)")
	_assert_true(
		totales_cps[9] > totales_cps[6] and totales_cps[6] > totales_cps[3] and totales_cps[3] > totales_cps[0],
		"Progresion clara por bloques en checkpoints totales (N1 < N4 < N7 < N10)"
	)

	print("=== Resumen Benchmark: %d verificaciones, %d fallos ===" % [_total_checks, _failures])
	quit(0 if _failures == 0 else 1)