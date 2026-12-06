extends Control

@onready var quest_list: VBoxContainer = get_node_or_null("%QuestList") as VBoxContainer
@onready var btn_close: Button = get_node_or_null("%BtnCloseQuests") as Button


func _ready() -> void:
	visible = false
	if btn_close:
		btn_close.pressed.connect(close_panel)


func open_panel() -> void:
	visible = true
	get_tree().call_group("gameplay_hud", "hide_interact_prompt")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_populate_quests()


func close_panel() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _populate_quests() -> void:
	if not quest_list:
		return
	for child in quest_list.get_children():
		quest_list.remove_child(child)
		child.queue_free()

	var prog: Variant = get_node_or_null("/root/GameProgression")
	if not prog or not prog.has_method("get_completed_levels_count"):
		return

	var completed_levels: int = int(prog.call("get_completed_levels_count"))
	var quests_arr: Variant = prog.get("quests")
	if not (quests_arr is Array):
		return

	var first_focus: Control = null
	for entry in quests_arr:
		if not (entry is Dictionary):
			continue
		var q: Dictionary = entry
		var req_level := int(q.get("required_level", 1))
		var accepted := bool(q.get("accepted", false))
		var completed := bool(q.get("completed", false))
		var q_id := str(q.get("id", ""))
		var unlocked: bool = completed_levels + 1 >= req_level
		var btn := Button.new()
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size.y = 44
		var status := "Completado" if completed else ("Aceptado" if accepted else ("Disponible" if unlocked else "Requiere Nivel %d" % req_level))
		btn.text = "%s (%s) — %s | Recompensa: %d monedas + %s" % [str(q.get("title", "")), str(q.get("giver", "")), status, int(q.get("reward_money", 0)), str(q.get("reward_buff", ""))]
		btn.disabled = (not unlocked) or accepted or completed
		btn.pressed.connect(func() -> void:
			if is_instance_valid(prog) and prog.has_method("accept_quest"):
				prog.call("accept_quest", q_id)
			_populate_quests()
		)
		quest_list.add_child(btn)
		if not first_focus and not btn.disabled:
			first_focus = btn

	if first_focus:
		first_focus.call_deferred("grab_focus")
	elif btn_close:
		btn_close.call_deferred("grab_focus")
