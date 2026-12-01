@tool
extends EditorPlugin

var _player: AnimationPlayer
var _toolbar: HBoxContainer
var _player_label: Label
var _include_children: CheckBox
var _key_button: Button
var _copy_button: Button
var _paste_button: Button
var _delete_button: Button
var _clipboard: Array[Dictionary] = []


func _enter_tree() -> void:
	_toolbar = HBoxContainer.new()
	_player_label = Label.new()
	_player_label.text = "AnimationPlayer: select one"
	_toolbar.add_child(_player_label)
	_include_children = CheckBox.new()
	_include_children.text = "Children"
	_include_children.tooltip_text = "Also key all descendant Node2D and Node3D transforms."
	_toolbar.add_child(_include_children)
	_key_button = Button.new()
	_key_button.text = "Key Transforms"
	_key_button.tooltip_text = "Key selected transforms at the Animation timeline cursor."
	_key_button.pressed.connect(_key_selected_transforms)
	_toolbar.add_child(_key_button)
	_copy_button = Button.new()
	_copy_button.text = "Copy Keys"
	_copy_button.tooltip_text = "Copy keys at the timeline cursor for the selected node."
	_copy_button.pressed.connect(_copy_keys)
	_toolbar.add_child(_copy_button)
	_paste_button = Button.new()
	_paste_button.text = "Paste Keys"
	_paste_button.tooltip_text = "Paste copied keys at the timeline cursor onto the selected node."
	_paste_button.disabled = true
	_paste_button.pressed.connect(_paste_keys)
	_toolbar.add_child(_paste_button)
	_delete_button = Button.new()
	_delete_button.text = "Delete Keys"
	_delete_button.tooltip_text = "Delete selected node keys at the timeline cursor."
	_delete_button.pressed.connect(_delete_keys)
	_toolbar.add_child(_delete_button)
	add_control_to_container(CONTAINER_TOOLBAR, _toolbar)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	scene_changed.connect(_on_scene_changed)
	_on_selection_changed()


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	remove_control_from_container(CONTAINER_TOOLBAR, _toolbar)
	_toolbar.queue_free()


func _on_scene_changed(_scene_root: Node) -> void:
	_player = null
	_on_selection_changed()


func _on_selection_changed() -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is AnimationPlayer and scene_root != null and (scene_root == node or scene_root.is_ancestor_of(node)):
			_player = node
			break
	if not is_instance_valid(_player) or scene_root == null or not (scene_root == _player or scene_root.is_ancestor_of(_player)):
		_player = _find_only_player(scene_root)
	_player_label.text = "AnimationPlayer: %s" % _player.name if is_instance_valid(_player) else "AnimationPlayer: select one"


func _find_only_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	var players := root.find_children("*", "AnimationPlayer", true, false)
	if root is AnimationPlayer:
		players.append(root)
	if players.size() == 1:
		return players[0] as AnimationPlayer
	return null


func _key_selected_transforms() -> void:
	if not is_instance_valid(_player):
		push_warning("Select an AnimationPlayer first, then select the objects to key.")
		return
	var animation_name := _player.assigned_animation
	if animation_name.is_empty() or not _player.has_animation(animation_name):
		push_warning("Choose an animation in the Animation timeline first.")
		return
	var animation := _player.get_animation(animation_name)
	var animation_root := _player.get_node_or_null(_player.root_node)
	if animation_root == null:
		push_warning("The AnimationPlayer's root node could not be found.")
		return
	var time := clampf(_player.current_animation_position, 0.0, animation.length)
	var changes: Array[Dictionary] = []
	var targets: Array[Node] = []
	var seen: Dictionary = {}
	for node in EditorInterface.get_selection().get_selected_nodes():
		if not (animation_root == node or animation_root.is_ancestor_of(node)):
			continue
		_collect_targets(node, targets, seen)
	for node in targets:
		var path := animation_root.get_path_to(node)
		if node is Node3D:
			_add_change(changes, animation, Animation.TYPE_POSITION_3D, path, node.position, time)
			_add_change(changes, animation, Animation.TYPE_ROTATION_3D, path, node.quaternion, time)
			_add_change(changes, animation, Animation.TYPE_SCALE_3D, path, node.scale, time)
		else:
			_add_change(changes, animation, Animation.TYPE_VALUE, NodePath("%s:position" % path), node.position, time)
			_add_change(changes, animation, Animation.TYPE_VALUE, NodePath("%s:rotation" % path), node.rotation, time)
			_add_change(changes, animation, Animation.TYPE_VALUE, NodePath("%s:scale" % path), node.scale, time)
			_add_change(changes, animation, Animation.TYPE_VALUE, NodePath("%s:skew" % path), node.skew, time)
	if changes.is_empty():
		push_warning("Select a Node2D or Node3D beneath this AnimationPlayer's root node, or enable Children for a parent node.")
		return
	var undo := get_undo_redo()
	undo.create_action("Key Current Transforms", UndoRedo.MERGE_DISABLE, _player)
	for change in changes:
		undo.add_do_method(self, "_write_key", animation, change.type, change.path, change.time, change.value, 1.0, {})
	for change in changes:
		undo.add_undo_method(self, "_restore_key", animation, change.type, change.path, change.time, change.had_key, change.old_value, change.old_transition, change.new_track)
	undo.commit_action()
	print("Keyed %d transform properties at %.4f s in %s." % [changes.size(), time, animation_name])


func _copy_keys() -> void:
	var anchor := _selected_anchor()
	if anchor == null or not is_instance_valid(_player):
		push_warning("Select one object and an AnimationPlayer before copying keys.")
		return
	var animation_name := _player.assigned_animation
	if animation_name.is_empty() or not _player.has_animation(animation_name):
		push_warning("Choose an animation in the Animation timeline first.")
		return
	var animation_root := _player.get_node_or_null(_player.root_node)
	if animation_root == null or not (animation_root == anchor or animation_root.is_ancestor_of(anchor)):
		push_warning("The selected object must be under the AnimationPlayer's root node.")
		return
	var animation := _player.get_animation(animation_name)
	var time := clampf(_player.current_animation_position, 0.0, animation.length)
	_clipboard.clear()
	for track in animation.get_track_count():
		var path := animation.track_get_path(track)
		var target := _track_target(animation_root, path)
		if target == null or not (anchor == target or (_include_children.button_pressed and anchor.is_ancestor_of(target))):
			continue
		var key := _find_key_at_cursor(animation, track, time)
		if key < 0:
			continue
		var entry := {
			"relative_path": anchor.get_path_to(target),
			"subnames": String(path.get_concatenated_subnames()),
			"type": animation.track_get_type(track),
			"value": animation.track_get_key_value(track, key),
			"transition": animation.track_get_key_transition(track, key),
			"interpolation": animation.track_get_interpolation_type(track),
			"loop_wrap": animation.track_get_interpolation_loop_wrap(track),
		}
		if entry.type == Animation.TYPE_VALUE:
			entry["update_mode"] = animation.value_track_get_update_mode(track)
		_clipboard.append(entry)
	_copy_button.text = "Copy Keys (%d)" % _clipboard.size()
	_paste_button.disabled = _clipboard.is_empty()
	print("Copied %d keys from %s at %.4f s." % [_clipboard.size(), anchor.name, time])


func _paste_keys() -> void:
	if _clipboard.is_empty():
		push_warning("Copy keys at a timeline frame first.")
		return
	var anchor := _selected_anchor()
	if anchor == null or not is_instance_valid(_player):
		push_warning("Select one destination object and an AnimationPlayer before pasting.")
		return
	var animation_name := _player.assigned_animation
	if animation_name.is_empty() or not _player.has_animation(animation_name):
		push_warning("Choose an animation in the Animation timeline first.")
		return
	var animation_root := _player.get_node_or_null(_player.root_node)
	if animation_root == null or not (animation_root == anchor or animation_root.is_ancestor_of(anchor)):
		push_warning("The destination object must be under the AnimationPlayer's root node.")
		return
	var animation := _player.get_animation(animation_name)
	var time := clampf(_player.current_animation_position, 0.0, animation.length)
	var changes: Array[Dictionary] = []
	for entry in _clipboard:
		if entry.relative_path != NodePath(".") and not _include_children.button_pressed:
			continue
		var target: Node = anchor if entry.relative_path == NodePath(".") else anchor.get_node_or_null(entry.relative_path)
		if target == null:
			continue
		if entry.type in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D] and not target is Node3D:
			continue
		var path := animation_root.get_path_to(target)
		if not entry.subnames.is_empty():
			path = NodePath("%s:%s" % [path, entry.subnames])
		var before := changes.size()
		_add_change(changes, animation, entry.type, path, entry.value, time)
		if changes.size() > before:
			changes[-1]["transition"] = entry.transition
			changes[-1]["settings"] = entry
	if changes.is_empty():
		push_warning("No copied keys match this object. Enable Children to include descendant tracks.")
		return
	var undo := get_undo_redo()
	undo.create_action("Paste Animation Keys", UndoRedo.MERGE_DISABLE, _player)
	for change in changes:
		undo.add_do_method(self, "_write_key", animation, change.type, change.path, change.time, change.value, change.transition, change.settings)
	for change in changes:
		undo.add_undo_method(self, "_restore_key", animation, change.type, change.path, change.time, change.had_key, change.old_value, change.old_transition, change.new_track)
	undo.commit_action()
	print("Pasted %d keys onto %s at %.4f s." % [changes.size(), anchor.name, time])


func _delete_keys() -> void:
	var anchor := _selected_anchor()
	if anchor == null or not is_instance_valid(_player):
		push_warning("Select one object and an AnimationPlayer before deleting keys.")
		return
	var animation_name := _player.assigned_animation
	if animation_name.is_empty() or not _player.has_animation(animation_name):
		push_warning("Choose an animation in the Animation timeline first.")
		return
	var animation_root := _player.get_node_or_null(_player.root_node)
	if animation_root == null or not (animation_root == anchor or animation_root.is_ancestor_of(anchor)):
		push_warning("The selected object must be under the AnimationPlayer's root node.")
		return
	var animation := _player.get_animation(animation_name)
	var time := clampf(_player.current_animation_position, 0.0, animation.length)
	var keys: Array[Dictionary] = []
	for track in animation.get_track_count():
		if animation.track_is_imported(track) or animation.track_is_compressed(track):
			continue
		var path := animation.track_get_path(track)
		var target := _track_target(animation_root, path)
		if target == null or not (anchor == target or (_include_children.button_pressed and anchor.is_ancestor_of(target))):
			continue
		var key := _find_key_at_cursor(animation, track, time)
		if key < 0:
			continue
		keys.append({
			"type": animation.track_get_type(track),
			"path": path,
			"time": animation.track_get_key_time(track, key),
			"value": animation.track_get_key_value(track, key),
			"transition": animation.track_get_key_transition(track, key),
		})
	if keys.is_empty():
		push_warning("No editable keys were found at this frame for the selected object.")
		return
	var undo := get_undo_redo()
	undo.create_action("Delete Animation Keys", UndoRedo.MERGE_DISABLE, _player)
	for key in keys:
		undo.add_do_method(self, "_remove_key", animation, key.type, key.path, key.time)
	for key in keys:
		undo.add_undo_method(self, "_write_key", animation, key.type, key.path, key.time, key.value, key.transition, {})
	undo.commit_action()
	print("Deleted %d keys from %s at %.4f s." % [keys.size(), anchor.name, time])


func _selected_anchor() -> Node:
	var selected := EditorInterface.get_selection().get_selected_nodes()
	if selected.size() != 1:
		return null
	return selected[0]


func _track_target(root: Node, path: NodePath) -> Node:
	var names := String(path.get_concatenated_names())
	return root if names.is_empty() else root.get_node_or_null(NodePath(names))


func _collect_targets(node: Node, targets: Array[Node], seen: Dictionary) -> void:
	if seen.has(node.get_instance_id()):
		return
	seen[node.get_instance_id()] = true
	if node is Node2D or node is Node3D:
		targets.append(node)
	if _include_children.button_pressed:
		for child in node.get_children():
			_collect_targets(child, targets, seen)


func _add_change(changes: Array[Dictionary], animation: Animation, type: Animation.TrackType, path: NodePath, value: Variant, time: float) -> void:
	var track := _find_track(animation, type, path)
	if track >= 0 and (animation.track_is_imported(track) or animation.track_is_compressed(track)):
		return
	var key := _find_key_at_cursor(animation, track, time) if track >= 0 else -1
	changes.append({
		"type": type,
		"path": path,
		"time": animation.track_get_key_time(track, key) if key >= 0 else time,
		"value": value,
		"had_key": key >= 0,
		"old_value": animation.track_get_key_value(track, key) if key >= 0 else null,
		"old_transition": animation.track_get_key_transition(track, key) if key >= 0 else 1.0,
		"new_track": track < 0,
	})


func _find_key_at_cursor(animation: Animation, track: int, time: float) -> int:
	# Allow tiny cursor/key rounding differences without catching an adjacent frame.
	var tolerance := minf(animation.step * 0.49, 0.001) if animation.step > 0.0 else 0.001
	var best_key := -1
	var best_distance := tolerance + 0.000000001
	for key in animation.track_get_key_count(track):
		var distance := absf(animation.track_get_key_time(track, key) - time)
		if distance < best_distance:
			best_distance = distance
			best_key = key
	return best_key


func _find_track(animation: Animation, type: Animation.TrackType, path: NodePath) -> int:
	for track in animation.get_track_count():
		if animation.track_get_type(track) == type and animation.track_get_path(track) == path:
			return track
	return -1


func _write_key(animation: Animation, type: Animation.TrackType, path: NodePath, time: float, value: Variant, transition: float, settings: Dictionary) -> void:
	var track := _find_track(animation, type, path)
	if track < 0:
		track = animation.add_track(type)
		animation.track_set_path(track, path)
		if settings.has("interpolation"):
			animation.track_set_interpolation_type(track, settings.interpolation)
			animation.track_set_interpolation_loop_wrap(track, settings.loop_wrap)
		if type == Animation.TYPE_VALUE and settings.has("update_mode"):
			animation.value_track_set_update_mode(track, settings.update_mode)
	var key := animation.track_insert_key(track, time, value, transition)
	if key >= 0:
		animation.track_set_key_transition(track, key, transition)


func _remove_key(animation: Animation, type: Animation.TrackType, path: NodePath, time: float) -> void:
	var track := _find_track(animation, type, path)
	if track >= 0:
		var key := animation.track_find_key(track, time, Animation.FIND_MODE_EXACT)
		if key >= 0:
			animation.track_remove_key(track, key)


func _restore_key(animation: Animation, type: Animation.TrackType, path: NodePath, time: float, had_key: bool, old_value: Variant, old_transition: float, new_track: bool) -> void:
	var track := _find_track(animation, type, path)
	if track < 0:
		return
	if new_track:
		animation.remove_track(track)
		return
	var key := animation.track_find_key(track, time, Animation.FIND_MODE_EXACT)
	if key >= 0:
		animation.track_remove_key(track, key)
	if had_key:
		_write_key(animation, type, path, time, old_value, old_transition, {})
