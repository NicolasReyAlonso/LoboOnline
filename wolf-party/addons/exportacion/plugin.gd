@tool
extends EditorPlugin
## Los ajustes de exportación dejan fuera addons/godot_mcp, pero su autoload sigue en project.godot y el juego exportado
## daba tres errores al arrancar. Mientras se exporta se quita ese autoload; al acabar se deja como estaba.

var _exportacion := Exportacion.new()


func _enter_tree() -> void:
	add_export_plugin(_exportacion)


func _exit_tree() -> void:
	remove_export_plugin(_exportacion)


class Exportacion extends EditorExportPlugin:
	const AJUSTE := "autoload/MCPRuntime"

	var _guardado: Variant = null

	func _get_name() -> String:
		return "exportacion_wolf_party"

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if ProjectSettings.has_setting(AJUSTE):
			_guardado = ProjectSettings.get_setting(AJUSTE)
			ProjectSettings.set_setting(AJUSTE, null)

	func _export_end() -> void:
		if _guardado != null:
			ProjectSettings.set_setting(AJUSTE, _guardado)
			_guardado = null
