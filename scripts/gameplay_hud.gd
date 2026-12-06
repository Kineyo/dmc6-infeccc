extends CanvasLayer

const SETTINGS_PATH: String = "user://mirror_settings.cfg"
const JOYSTICK_DEADZONE: float = 0.18
const JOYSTICK_SPRINT_THRESHOLD: float = 0.82

@onready var hp_bar: ProgressBar = get_node_or_null("%HPBar") as ProgressBar
@onready var hp_label: Label = get_node_or_null("%HPLabel") as Label
@onready var objective_label: Label = get_node_or_null("%ObjectiveLabel") as Label
@onready var stats_label: Label = get_node_or_null("%StatsLabel") as Label
@onready var yamagh_label: Label = get_node_or_null("%YamaghLabel") as Label
@onready var combo_label: Label = get_node_or_null("%ComboLabel") as Label
@onready var interact_prompt: Label = get_node_or_null("%InteractPrompt") as Label
@onready var banner_label: Label = get_node_or_null("%BannerLabel") as Label
@onready var boss_health_container: Control = get_node_or_null("%BossHealthContainer") as Control
@onready var boss_name_label: Label = get_node_or_null("%BossNameLabel") as Label
@onready var boss_hp_bar: ProgressBar = get_node_or_null("%BossHPBar") as ProgressBar

@onready var touch_controls: Control = get_node_or_null("%TouchControls") as Control
@onready var virtual_joystick: Control = get_node_or_null("%VirtualJoystick") as Control
@onready var touch_pause: Button = get_node_or_null("%TouchPause") as Button
@onready var touch_interact: Button = get_node_or_null("%TouchInteract") as Button
@onready var touch_attack: Button = get_node_or_null("%TouchAttack") as Button
@onready var touch_dodge: Button = get_node_or_null("%TouchDodge") as Button
@onready var touch_jump: Button = get_node_or_null("%TouchJump") as Button
@onready var touch_lock_on: Button = get_node_or_null("%TouchLockOn") as Button
@onready var touch_yamagh: Button = get_node_or_null("%TouchYamagh") as Button
@onready var pause_menu: Control = get_node_or_null("%PauseMenu") as Control

var _touch_mode_setting: int = 0
var _banner_timer: float = 0.0
var _joystick_touch_id: int = -1
var _joystick_vec: Vector2 = Vector2.ZERO
var _joystick_held_actions: Dictionary = {}
var _button_touches: Dictionary = {}
var _touch_action_buttons: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("gameplay_hud")
	if interact_prompt:
		interact_prompt.visible = false
	if touch_interact:
		touch_interact.visible = false
	if banner_label:
		banner_label.visible = false
	if combo_label:
		combo_label.visible = false
	if boss_health_container:
		boss_health_container.visible = false

	_setup_touch_controls()
	reload_settings()

	if pause_menu:
		if pause_menu.has_signal("settings_changed") and not pause_menu.is_connected("settings_changed", reload_settings):
			pause_menu.connect("settings_changed", reload_settings)
		if pause_menu.has_signal("pause_opened") and not pause_menu.is_connected("pause_opened", release_all_touch_actions):
			pause_menu.connect("pause_opened", release_all_touch_actions)

	var prog: Variant = get_node_or_null("/root/GameProgression")
	if prog and prog.has_signal("progression_updated"):
		if not prog.is_connected("progression_updated", _refresh):
			prog.connect("progression_updated", _refresh)
		_refresh()


func _exit_tree() -> void:
	release_all_touch_actions()
	var prog: Variant = get_node_or_null("/root/GameProgression")
	if prog and prog.is_connected("progression_updated", _refresh):
		prog.disconnect("progression_updated", _refresh)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and banner_label:
			banner_label.visible = false


func _refresh() -> void:
	var prog: Variant = get_node_or_null("/root/GameProgression")
	if not prog:
		return
	if objective_label:
		objective_label.text = "Objetivo: " + str(prog.get("current_objective"))
	if stats_label:
		var lore_arr: Variant = prog.get("collected_lore")
		var lore_count: int = lore_arr.size() if lore_arr is Array else 0
		stats_label.text = "Monedas: %d | Lore: %d/9" % [int(prog.get("money")), lore_count]


func update_player_hp(current_hp: int, max_hp: int) -> void:
	if hp_bar:
		hp_bar.max_value = maxf(float(max_hp), 1.0)
		hp_bar.value = clampf(float(current_hp), 0.0, float(max_hp))
	if hp_label:
		hp_label.text = "Francisco: %d / %d HP" % [maxi(current_hp, 0), maxi(max_hp, 1)]


func update_combo(step: int) -> void:
	if not combo_label:
		return
	if step <= 0:
		combo_label.visible = false
	else:
		combo_label.visible = true
		combo_label.text = "COMBO x%d" % step
		combo_label.modulate = Color(1.0, 0.35, 0.25) if step >= 4 else Color(0.95, 0.82, 0.45)


func set_yamagh_active(active: bool) -> void:
	if yamagh_label:
		yamagh_label.text = "Yamagh: MALDICIÓN ACTIVA" if active else "Yamagh: Latente [V/Q]"
		yamagh_label.modulate = Color(0.95, 0.35, 0.35) if active else Color(0.85, 0.85, 0.9)


func show_boss_health(boss_name: String, current_hp: int, max_hp: int) -> void:
	if boss_name_label:
		boss_name_label.text = boss_name.to_upper()
	if boss_hp_bar:
		boss_hp_bar.max_value = maxf(float(max_hp), 1.0)
		boss_hp_bar.value = clampf(float(current_hp), 0.0, float(max_hp))
	if boss_health_container:
		boss_health_container.visible = true


func update_boss_health(current_hp: int, max_hp: int) -> void:
	if boss_hp_bar:
		boss_hp_bar.max_value = maxf(float(max_hp), 1.0)
		boss_hp_bar.value = clampf(float(current_hp), 0.0, float(max_hp))


func hide_boss_health() -> void:
	if boss_health_container:
		boss_health_container.visible = false


func show_interact_prompt(text: String) -> void:
	if interact_prompt:
		interact_prompt.text = text
		interact_prompt.visible = true
	if touch_interact:
		touch_interact.visible = true
		touch_interact.modulate = Color(1.0, 0.96, 0.72, 1.0)


func hide_interact_prompt() -> void:
	if interact_prompt:
		interact_prompt.visible = false
	if touch_interact:
		touch_interact.visible = false
		_release_button_by_node(touch_interact)


func show_banner(text: String, duration: float = 4.0) -> void:
	if banner_label:
		if duration <= 0.0 or text.is_empty():
			banner_label.visible = false
			_banner_timer = 0.0
			return
		banner_label.text = text
		banner_label.visible = true
		_banner_timer = duration


func reload_settings() -> void:
	var touch_mode: int = 0
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		touch_mode = clampi(int(cfg.get_value("controls", "touch_mode", 0)), 0, 2)
	_touch_mode_setting = touch_mode

	var should_show := (touch_mode == 1) or (touch_mode == 0 and (OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()))
	if touch_controls:
		touch_controls.visible = should_show
		if not should_show:
			release_all_touch_actions()


func release_all_touch_actions() -> void:
	_joystick_touch_id = -1
	_joystick_vec = Vector2.ZERO
	if virtual_joystick:
		virtual_joystick.queue_redraw()
	for action_name: String in _joystick_held_actions.keys():
		if bool(_joystick_held_actions[action_name]):
			_safe_action_release(action_name)
	_joystick_held_actions.clear()

	for touch_id in _button_touches.keys():
		var info: Dictionary = _button_touches[touch_id]
		var btn: Button = info.get("button") as Button
		var action_name: String = str(info.get("action", ""))
		if not action_name.is_empty():
			_safe_action_release(action_name)
		if btn and is_instance_valid(btn):
			btn.modulate = Color.WHITE
	_button_touches.clear()


func _setup_touch_controls() -> void:
	_touch_action_buttons = [
		{"button": touch_attack, "action": "attack_melee"},
		{"button": touch_dodge, "action": "dodge"},
		{"button": touch_jump, "action": "jump"},
		{"button": touch_lock_on, "action": "lock_on"},
		{"button": touch_yamagh, "action": "yamagh_curse"},
		{"button": touch_interact, "action": "interact"},
		{"button": touch_pause, "action": "__pause__"},
	]
	if virtual_joystick and not virtual_joystick.is_connected("draw", _on_joystick_draw):
		virtual_joystick.draw.connect(_on_joystick_draw)


func _is_hub_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("hub_ui"):
		if node.has_method("is_modal_open") and bool(node.call("is_modal_open")):
			return true
	return false


func _input(event: InputEvent) -> void:
	if touch_controls and not touch_controls.visible and _touch_mode_setting == 0 and event is InputEventScreenTouch:
		var auto_touch := event as InputEventScreenTouch
		if auto_touch.pressed:
			touch_controls.visible = true

	if not touch_controls or not touch_controls.visible:
		return
	if get_tree().paused or _is_hub_modal_open():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _joystick_touch_id == -1 and virtual_joystick and virtual_joystick.visible and virtual_joystick.get_global_rect().has_point(touch.position):
				_joystick_touch_id = touch.index
				_update_joystick(touch.position)
				get_viewport().set_input_as_handled()
				return

			for entry in _touch_action_buttons:
				var btn := entry.get("button") as Button
				if btn and btn.visible and btn.get_global_rect().has_point(touch.position):
					var action_name := str(entry.get("action", ""))
					if action_name == "__pause__":
						btn.modulate = Color(1.0, 0.85, 0.5, 1.0)
						_button_touches[touch.index] = entry
						get_viewport().set_input_as_handled()
						if pause_menu and pause_menu.has_method("open_pause"):
							pause_menu.call("open_pause")
						return
					elif not action_name.is_empty():
						_button_touches[touch.index] = entry
						btn.modulate = Color(1.0, 0.85, 0.5, 1.0)
						_safe_action_press(action_name)
						get_viewport().set_input_as_handled()
						return
		else:
			if touch.index == _joystick_touch_id:
				_joystick_touch_id = -1
				_joystick_vec = Vector2.ZERO
				_apply_joystick_actions(Vector2.ZERO)
				if virtual_joystick:
					virtual_joystick.queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if _button_touches.has(touch.index):
				var entry: Dictionary = _button_touches[touch.index]
				var btn := entry.get("button") as Button
				var action_name := str(entry.get("action", ""))
				if not action_name.is_empty() and action_name != "__pause__":
					_safe_action_release(action_name)
				if btn and is_instance_valid(btn):
					btn.modulate = Color(1.0, 0.96, 0.72, 1.0) if btn == touch_interact else Color.WHITE
				_button_touches.erase(touch.index)
				get_viewport().set_input_as_handled()
				return

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joystick_touch_id:
			_update_joystick(drag.position)
			get_viewport().set_input_as_handled()
			return
		if _button_touches.has(drag.index):
			get_viewport().set_input_as_handled()
			return


func _update_joystick(global_pos: Vector2) -> void:
	if not virtual_joystick:
		return
	var rect := virtual_joystick.get_global_rect()
	var center := rect.get_center()
	var max_radius := maxf(minf(rect.size.x, rect.size.y) * 0.42, 24.0)
	var delta := global_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_joystick_vec = delta / max_radius
	_apply_joystick_actions(_joystick_vec)
	virtual_joystick.queue_redraw()


func _apply_joystick_actions(vec: Vector2) -> void:
	var mag := vec.length()
	if mag < JOYSTICK_DEADZONE:
		_set_joystick_action("move_left", false, 0.0)
		_set_joystick_action("move_right", false, 0.0)
		_set_joystick_action("move_forward", false, 0.0)
		_set_joystick_action("move_backward", false, 0.0)
		_set_joystick_action("sprint", false, 0.0)
		return

	if vec.x < -JOYSTICK_DEADZONE:
		_set_joystick_action("move_left", true, clampf(-vec.x, 0.0, 1.0))
		_set_joystick_action("move_right", false, 0.0)
	elif vec.x > JOYSTICK_DEADZONE:
		_set_joystick_action("move_right", true, clampf(vec.x, 0.0, 1.0))
		_set_joystick_action("move_left", false, 0.0)
	else:
		_set_joystick_action("move_left", false, 0.0)
		_set_joystick_action("move_right", false, 0.0)

	if vec.y < -JOYSTICK_DEADZONE:
		_set_joystick_action("move_forward", true, clampf(-vec.y, 0.0, 1.0))
		_set_joystick_action("move_backward", false, 0.0)
	elif vec.y > JOYSTICK_DEADZONE:
		_set_joystick_action("move_backward", true, clampf(vec.y, 0.0, 1.0))
		_set_joystick_action("move_forward", false, 0.0)
	else:
		_set_joystick_action("move_forward", false, 0.0)
		_set_joystick_action("move_backward", false, 0.0)

	_set_joystick_action("sprint", mag >= JOYSTICK_SPRINT_THRESHOLD, 1.0)


func _set_joystick_action(action_name: String, pressed: bool, strength: float) -> void:
	var was_pressed := bool(_joystick_held_actions.get(action_name, false))
	if pressed:
		_joystick_held_actions[action_name] = true
		if InputMap.has_action(action_name):
			Input.action_press(action_name, strength)
	elif was_pressed:
		_joystick_held_actions[action_name] = false
		_safe_action_release(action_name)


func _release_button_by_node(target_btn: Button) -> void:
	var to_erase: Array = []
	for touch_id in _button_touches.keys():
		var entry: Dictionary = _button_touches[touch_id]
		if entry.get("button") == target_btn:
			var action_name := str(entry.get("action", ""))
			if not action_name.is_empty() and action_name != "__pause__":
				_safe_action_release(action_name)
			to_erase.append(touch_id)
	for touch_id in to_erase:
		_button_touches.erase(touch_id)


func _safe_action_press(action_name: String) -> void:
	if InputMap.has_action(action_name):
		Input.action_press(action_name)


func _safe_action_release(action_name: String) -> void:
	if InputMap.has_action(action_name):
		Input.action_release(action_name)


func _on_joystick_draw() -> void:
	if not virtual_joystick:
		return
	var size := virtual_joystick.size
	var center := size * 0.5
	var max_radius := maxf(minf(size.x, size.y) * 0.42, 24.0)
	var is_sprinting := _joystick_vec.length() >= JOYSTICK_SPRINT_THRESHOLD

	virtual_joystick.draw_circle(center, max_radius, Color(0.06, 0.08, 0.12, 0.45))
	virtual_joystick.draw_arc(
		center,
		max_radius,
		0.0,
		TAU,
		48,
		Color(0.94, 0.72, 0.28, 0.85) if is_sprinting else Color(0.85, 0.47, 0.02, 0.65),
		2.5
	)
	var knob_pos := center + (_joystick_vec * max_radius)
	var knob_color := Color(0.78, 0.16, 0.18, 0.9) if is_sprinting else Color(0.85, 0.47, 0.02, 0.85)
	virtual_joystick.draw_circle(knob_pos, max_radius * 0.34, knob_color)
	virtual_joystick.draw_arc(knob_pos, max_radius * 0.34, 0.0, TAU, 32, Color(0.96, 0.88, 0.68, 0.9), 2.0)
