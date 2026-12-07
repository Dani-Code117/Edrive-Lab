extends SceneTree

## Opaque-Box 4-Tier E2E Test Runner for Edrive-Lab.
##
## Usage:
##   godot --headless --path <proj> --script res://tests/e2e/run_e2e.gd -- [FLAGS]
##
## Flags:
##   --all                 Run all 4 tiers sequentially (default)
##   --tier=1..4           Run specific tier(s), repeatable or comma-separated (e.g. --tier=1,2)
##   --feature=F1..F8      Filter features on Tiers 1-2 (repeatable or comma-separated)
##   --verbose             Print detailed diagnostics
##   --help, -h            Show this help and exit 0

const H := preload("res://tests/e2e/e2e_helpers.gd")

const TIER_INFO := {
	1: {"nombre": "Feature Coverage", "ruta": "res://tests/e2e/test_e2e_tier1.gd"},
	2: {"nombre": "Boundary & Negative Cases", "ruta": "res://tests/e2e/test_e2e_tier2.gd"},
	3: {"nombre": "Cross-Feature Integration", "ruta": "res://tests/e2e/test_e2e_tier3.gd"},
	4: {"nombre": "Real-World Scenarios", "ruta": "res://tests/e2e/test_e2e_tier4.gd"},
}

const VALID_FEATURES := ["F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8"]

var _tiers: Array[int] = []
var _features: Array[String] = []
var _verbose: bool = false
var _show_help: bool = false
var _parse_error: String = ""


func _initialize() -> void:
	_parse_args(OS.get_cmdline_user_args())
	call_deferred("_run")


func _parse_args(args: PackedStringArray) -> void:
	var run_all := false
	for raw_arg in args:
		var arg := str(raw_arg).strip_edges()
		if arg.is_empty():
			continue
		if arg == "--help" or arg == "-h":
			_show_help = true
			return
		elif arg == "--all":
			run_all = true
		elif arg == "--verbose":
			_verbose = true
		elif arg.begins_with("--tier="):
			var vals := arg.substr(7).split(",", false)
			if vals.is_empty():
				_parse_error = "Empty --tier= value"
				return
			for v_str in vals:
				if not v_str.is_valid_int():
					_parse_error = "Invalid tier: %s" % v_str
					return
				var t := int(v_str)
				if t < 1 or t > 4:
					_parse_error = "Tier out of range (1..4): %d" % t
					return
				if not (t in _tiers):
					_tiers.append(t)
		elif arg.begins_with("--feature="):
			var fvals := arg.substr(10).split(",", false)
			if fvals.is_empty():
				_parse_error = "Empty --feature= value"
				return
			for f_raw in fvals:
				var f := f_raw.strip_edges().to_upper()
				if not (f in VALID_FEATURES):
					_parse_error = "Invalid feature (F1..F8): %s" % f_raw
					return
				if not (f in _features):
					_features.append(f)
		else:
			_parse_error = "Unknown CLI flag: %s" % arg
			return

	if run_all or _tiers.is_empty():
		_tiers = [1, 2, 3, 4]
	else:
		_tiers.sort()


func _print_usage() -> void:
	print("Edrive-Lab E2E Suite Runner (Tiers 1-4)")
	print("Flags:")
	print("  --all                 Run all tiers 1..4 (default)")
	print("  --tier=1..4           Run selected tier(s), repeatable or comma-separated")
	print("  --feature=F1..F8      Filter features in Tiers 1-2, repeatable or comma-separated")
	print("  --verbose             Print detailed pass/fail diagnostics")
	print("  --help, -h            Print this help message and exit 0")


func _run() -> void:
	if _show_help:
		_print_usage()
		_cleanup_global()
		quit(0)
		return

	if not _parse_error.is_empty():
		printerr("[ERROR] %s" % _parse_error)
		_print_usage()
		_cleanup_global()
		quit(1)
		return

	await process_frame

	var suite_t0 := Time.get_ticks_msec()
	var total_checks := 0
	var total_failures := 0

	for t: int in _tiers:
		var info: Dictionary = TIER_INFO[t]
		var nombre := str(info["nombre"])
		var ruta := str(info["ruta"])
		var scr := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		var tracker := H.SuiteTracker.new(_verbose)
		var tier_t0 := Time.get_ticks_msec()

		if scr == null or not scr.can_instantiate():
			tracker.record("TIER-%d" % t, false, "No se pudo cargar o instanciar %s" % ruta)
		else:
			var suite_obj: Variant = scr.new()
			if t == 1 or t == 2:
				await suite_obj.run(self, tracker, _features)
			else:
				await suite_obj.run(self, tracker)

		var tier_ms := Time.get_ticks_msec() - tier_t0
		var passed := tracker.checks - tracker.failures
		print("=== Tier %d (%s): %d/%d pasaron (%d fallos) [%d ms] ===" % [
			t, nombre, passed, tracker.checks, tracker.failures, tier_ms
		])
		total_checks += tracker.checks
		total_failures += tracker.failures
		_cleanup_global()

	var total_ms := Time.get_ticks_msec() - suite_t0
	print("=== Resumen E2E: %d verificaciones, %d fallos [%d ms] ===" % [
		total_checks, total_failures, total_ms
	])

	_cleanup_global()
	quit(0 if total_failures == 0 else 1)


func _cleanup_global() -> void:
	var ds := root.get_node_or_null("DatosSimulacion")
	H.restaurar_estado_global(ds)
