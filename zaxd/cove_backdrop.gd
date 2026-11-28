@tool
extends MeshInstance3D

## Continuous floor, curved corner, and back wall for the cyan studio look.

@export_range(6.0, 60.0, 0.5) var width := 24.0:
    set(value):
        width = value
        _rebuild()

@export_range(1.0, 30.0, 0.5) var floor_depth := 12.0:
    set(value):
        floor_depth = value
        _rebuild()

@export_range(0.2, 8.0, 0.1) var curve_radius := 2.0:
    set(value):
        curve_radius = value
        _rebuild()

@export_range(3.0, 30.0, 0.5) var wall_height := 14.0:
    set(value):
        wall_height = value
        _rebuild()


func _ready() -> void:
    _rebuild()


func _rebuild() -> void:
    if not is_inside_tree():
        return

    var profile: Array[Vector3] = []
    var normals: Array[Vector3] = []
    var colors: Array[Color] = []
    var floor_color := Color("#7bd5d5")
    var wall_color := Color("#1bb8c9")
    var floor_end := -2.0

    for i in range(9):
        profile.append(Vector3(0.0, 0.0, lerpf(floor_depth, floor_end, float(i) / 8.0)))
        normals.append(Vector3.UP)
        colors.append(floor_color)

    for i in range(1, 33):
        var angle := float(i) / 32.0 * PI * 0.5
        profile.append(Vector3(0.0, curve_radius * (1.0 - cos(angle)), floor_end - curve_radius * sin(angle)))
        normals.append(Vector3(0.0, cos(angle), sin(angle)))
        colors.append(floor_color.lerp(wall_color, smoothstep(0.10, 0.94, float(i) / 32.0)))

    for i in range(1, 13):
        profile.append(Vector3(0.0, lerpf(curve_radius, wall_height, float(i) / 12.0), floor_end - curve_radius))
        normals.append(Vector3.BACK)
        colors.append(wall_color)

    var vertices := PackedVector3Array()
    var surface_normals := PackedVector3Array()
    var surface_colors := PackedColorArray()
    var indices := PackedInt32Array()
    var columns := 25
    for x in range(columns):
        var x_position := lerpf(-width * 0.5, width * 0.5, float(x) / float(columns - 1))
        for p in range(profile.size()):
            vertices.append(profile[p] + Vector3(x_position, 0.0, 0.0))
            surface_normals.append(normals[p])
            surface_colors.append(colors[p])

    for x in range(columns - 1):
        for p in range(profile.size() - 1):
            var a := x * profile.size() + p
            var b := (x + 1) * profile.size() + p
            indices.append_array(PackedInt32Array([a, a + 1, b, b, a + 1, b + 1]))

    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = surface_normals
    arrays[Mesh.ARRAY_COLOR] = surface_colors
    arrays[Mesh.ARRAY_INDEX] = indices
    var generated_mesh := ArrayMesh.new()
    generated_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var surface_material := StandardMaterial3D.new()
    surface_material.vertex_color_use_as_albedo = true
    surface_material.roughness = 0.94
    generated_mesh.surface_set_material(0, surface_material)
    mesh = generated_mesh
