extends Node

## Cargador opcional y seguro para exportación de MCPRuntimeServer.
## Si addons/godot_mcp_toolkit no está presente en un clon limpio,
## permanece como un Node inerte sin producir errores de autoload ni
## forzar la inclusión de addons/* en los paquetes exportados.


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if not OS.has_feature("editor"):
		set_process(false)
		return

	# Construir la ruta dinámicamente para evitar que el escáner de exportación
	# empaquete addons/* al detectar literales load("res://addons/...").
	var ruta_mcp := "res://addons/" + "godot_mcp_toolkit/runtime/mcp_runtime_server.gd"
	if not FileAccess.file_exists(ruta_mcp) or not ResourceLoader.exists(ruta_mcp):
		set_process(false)
		return

	var scr := ResourceLoader.load(ruta_mcp)
	if scr is GDScript and scr.can_instantiate():
		var inst: Node = scr.new() as Node
		if inst != null:
			inst.name = "MCPRuntimeServerImpl"
			add_child(inst)
			return

	set_process(false)
