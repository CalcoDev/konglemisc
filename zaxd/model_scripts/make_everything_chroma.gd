@tool
extends Node3D

## Expand this resource in the Inspector to preview the material and edit its wave settings.
@export var chroma_material: ShaderMaterial = preload("res://zaxd/model_scripts/chroma_wave_material.tres")

@export_tool_button("Do This") var apply_chroma_button: Callable = apply_chroma


func _ready() -> void:
	if not Engine.is_editor_hint():
		apply_chroma()


func apply_chroma() -> void:
	if chroma_material == null:
		push_warning("Choose a chroma material before applying it.")
		return
	var mesh_count := _apply_to_children(self, chroma_material)
	if Engine.is_editor_hint() and mesh_count > 0:
		EditorInterface.mark_scene_as_unsaved()


func _apply_to_children(parent: Node, chroma_material: ShaderMaterial) -> int:
	var mesh_count := 0
	for child in parent.get_children():
		if child is MeshInstance3D and child.mesh != null:
			child.material_override = chroma_material
			mesh_count += 1
		mesh_count += _apply_to_children(child, chroma_material)
	return mesh_count
