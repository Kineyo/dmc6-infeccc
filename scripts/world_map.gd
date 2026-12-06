extends Control

@onready var level_list: VBoxContainer = get_node_or_null("%LevelList") as VBoxContainer
@onready var status_label: Label = get_node_or_null("%MapStatusLabel") as Label
@onready var btn_close: Button = get_node_or_null("%BtnCloseMap") as Button


func _ready() -> void:
	visible = false
	if btn_close:
		btn_close.pressed.connect(close_panel)


func open_panel() -> void:
	visible = true
	get_tree().call_group("gameplay_hud", "hide_interact_prompt")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_populate_levels()


func close_panel() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _populate_levels() -> void:
	if status_label:
		status_label.text = "Selecciona un dominio desbloqueado:"
	if not level_list:
		return
	for child in level_list.get_children():
		level_list.remove_child(child)
		child.queue_free()

	var prog: Variant = get_node_or_null("/root/GameProgression")
	if not prog:
		return
	var lvls: Variant = prog.get("levels")
	if not (lvls is Array):
		return

	var first_focus: Control = null
	for lvl in lvls:
		if not (lvl is Dictionary):
			continue
		var d: Dictionary = lvl
		var btn := Button.new()
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size.y = 44
		var completed := bool(d.get("completed", false))
		var unlocked := bool(d.get("unlocked", false))
		var lvl_name := str(d.get("name", "Nivel"))
		var king := str(d.get("demon_king", "Desconocido"))
		var state_tag := "[Completado]" if completed else ("[Disponible]" if unlocked else "[Bloqueado]")
		btn.text = "%s — Rey %s %s" % [lvl_name, king, state_tag]
		btn.disabled = not unlocked
		btn.pressed.connect(func() -> void: _enter_level(d))
		level_list.add_child(btn)
		if not first_focus and not btn.disabled:
			first_focus = btn

	if first_focus:
		first_focus.call_deferred("grab_focus")
	elif btn_close:
		btn_close.call_deferred("grab_focus")


func _enter_level(lvl: Dictionary) -> void:
	var path: String = str(lvl.get("scene_path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		if status_label:
			status_label.text = "Zona '%s' aún en construcción. Niveles 1, 2 y 3 disponibles." % str(lvl.get("name", ""))
		return
	var err := get_tree().change_scene_to_file(path)
	if err == OK:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if status_label:
			status_label.text = "No se pudo cargar '%s' (código %d)." % [path, err]
