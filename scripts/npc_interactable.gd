class_name NPCInteractable
extends Area3D

signal interacted(actor: Node)

enum InteractionType {
	DIALOGUE,
	PRIEST_CONVENT,
	WORLD_MAP,
	QUEST_BOARD,
	SHOP,
	RETURN_TOWN
}

@export var interaction_type: InteractionType = InteractionType.DIALOGUE
@export var display_name: String = "Aldeano"
@export var prompt_text: String = "[E] Interactuar"
@export var interact_radius: float = 3.4
@export_multiline var dialogue_lines: PackedStringArray = ["..."]

var _body_inside: bool = false
var _player_in_range: bool = false
var _player_dist_sq: float = INF
var _last_prompt_shown: String = ""
var _anim_time: float = 0.0
var _npc_visual: Node3D
var _npc_head: Node3D
var _base_visual_y: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	# Enforce Layer 8 (128) NPCInteractable, Mask 2 (Player)
	collision_layer = 128
	collision_mask = 2
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_anim_time = randf() * TAU
	if interaction_type == InteractionType.DIALOGUE or interaction_type == InteractionType.PRIEST_CONVENT:
		_npc_visual = get_parent().get_node_or_null("VisualMesh") as Node3D
		if not _npc_visual:
			_npc_visual = get_parent().find_child("*Model*", false, false) as Node3D
		if _npc_visual:
			_base_visual_y = _npc_visual.position.y
			_npc_head = _npc_visual.find_child("head", true, false) as Node3D


func _physics_process(delta: float) -> void:
	_anim_time += delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var in_distance := false
	_player_dist_sq = INF
	if player and is_instance_valid(player):
		var delta_pos := player.global_position - global_position
		delta_pos.y = 0.0
		_player_dist_sq = delta_pos.length_squared()
		in_distance = _player_dist_sq <= (interact_radius * interact_radius)

	_player_in_range = _body_inside or in_distance
	_refresh_hud_prompt()

	if _npc_visual:
		var breath := sin(_anim_time * 2.0)
		_npc_visual.position.y = _base_visual_y + breath * 0.018
		_npc_visual.rotation.z = sin(_anim_time * 1.1) * 0.025
		if _npc_head:
			_npc_head.rotation.y = sin(_anim_time * 0.85) * 0.14
			_npc_head.rotation.x = breath * 0.04


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	if _is_any_hub_modal_open():
		return
	if not _is_closest_interactable():
		return

	var pressed := InputMap.has_action("interact") and event.is_action_pressed("interact")
	if not pressed and not InputMap.has_action("interact") and event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			pressed = (
				kev.keycode == KEY_E
				or kev.physical_keycode == KEY_E
				or kev.keycode == KEY_F
				or kev.physical_keycode == KEY_F
			)

	if pressed:
		get_viewport().set_input_as_handled()
		interacted.emit(self)
		get_tree().call_group("hub_ui", "handle_interaction", self)


func is_in_range() -> bool:
	return _player_in_range


func get_player_dist_sq() -> float:
	return _player_dist_sq


func _is_closest_interactable() -> bool:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node == self:
			continue
		if node is NPCInteractable:
			var other := node as NPCInteractable
			if other.is_in_range():
				if other.get_player_dist_sq() < _player_dist_sq:
					return false
				if is_equal_approx(other.get_player_dist_sq(), _player_dist_sq) and other.get_instance_id() < get_instance_id():
					return false
	return true


func _refresh_hud_prompt() -> void:
	if _is_any_hub_modal_open():
		if not _last_prompt_shown.is_empty():
			_last_prompt_shown = ""
			get_tree().call_group("gameplay_hud", "hide_interact_prompt")
		return

	if _player_in_range and _is_closest_interactable():
		var msg := "%s — %s" % [display_name, prompt_text]
		if _last_prompt_shown != msg:
			_last_prompt_shown = msg
			get_tree().call_group("gameplay_hud", "show_interact_prompt", msg)
		return

	_last_prompt_shown = ""
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is NPCInteractable and (node as NPCInteractable).is_in_range():
			return
	get_tree().call_group("gameplay_hud", "hide_interact_prompt")


func _is_any_hub_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("hub_ui"):
		if node.has_method("is_modal_open") and bool(node.call("is_modal_open")):
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_body_inside = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_body_inside = false
