extends Control

signal settings_changed
signal pause_opened
signal pause_closed

const SETTINGS_PATH: String = "user://mirror_settings.cfg"
const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"

@onready var main_pause_box: Control = get_node_or_null("%MainPauseBox") as Control
@onready var options_panel: Control = get_node_or_null("%OptionsPanel") as Control
@onready var controls_panel: Control = get_node_or_null("%ControlsPanel") as Control

@onready var btn_resume: Button = get_node_or_null("%BtnResume") as Button
@onready var btn_options: Button = get_node_or_null("%BtnOptions") as Button
@onready var btn_controls: Button = get_node_or_null("%BtnControls") as Button
@onready var btn_main_menu: Button = get_node_or_null("%BtnMainMenu") as Button
@onready var btn_quit: Button = get_node_or_null("%BtnQuit") as Button

@onready var master_slider: HSlider = get_node_or_null("%MasterVolumeSlider") as HSlider
@onready var music_slider: HSlider = get_node_or_null("%MusicVolumeSlider") as HSlider
@onready var sfx_slider: HSlider = get_node_or_null("%SFXVolumeSlider") as HSlider
@onready var sensitivity_slider: HSlider = get_node_or_null("%SensitivitySlider") as HSlider
@onready var sensitivity_value_label: Label = get_node_or_null("%SensitivityValueLabel") as Label
@onready var touch_mode_option: OptionButton = get_node_or_null("%TouchModeOption") as OptionButton
@onready var btn_back_options: Button = get_node_or_null("%BtnBackOptions") as Button
@onready var btn_back_controls: Button = get_node_or_null("%BtnBackControls") as Button

var _is_open: bool = false
var _last_submenu_opener: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	visible = false
	_is_open = false

	if touch_mode_option:
		touch_mode_option.clear()
		touch_mode_option.add_item("Auto", 0)
		touch_mode_option.add_item("Sí", 1)
		touch_mode_option.add_item("No", 2)

	if btn_quit and (OS.has_feature("mobile") or OS.has_feature("web")):
		btn_quit.visible = false

	_load_settings()

	if btn_resume:
		btn_resume.pressed.connect(resume_game)
	if btn_options:
		btn_options.pressed.connect(_open_options)
	if btn_controls:
		btn_controls.pressed.connect(_open_controls)
	if btn_main_menu:
		btn_main_menu.pressed.connect(_return_to_main_menu)
	if btn_quit:
		btn_quit.pressed.connect(_quit_game)
	if btn_back_options:
		btn_back_options.pressed.connect(_close_submenus)
	if btn_back_controls:
		btn_back_controls.pressed.connect(_close_submenus)

	if master_slider:
		master_slider.value_changed.connect(_on_master_changed)
	if music_slider:
		music_slider.value_changed.connect(_on_music_changed)
	if sfx_slider:
		sfx_slider.value_changed.connect(_on_sfx_changed)
	if sensitivity_slider:
		sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	if touch_mode_option:
		touch_mode_option.item_selected.connect(_on_touch_mode_selected)


func _exit_tree() -> void:
	if _is_open and get_tree():
		get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _can_toggle_pause():
			_handle_cancel_or_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _can_toggle_pause():
			get_viewport().set_input_as_handled()
			_handle_cancel_or_back()


func _handle_cancel_or_back() -> void:
	if not _is_open:
		open_pause()
	elif (options_panel and options_panel.visible) or (controls_panel and controls_panel.visible):
		_close_submenus()
	else:
		resume_game()


func _can_toggle_pause() -> bool:
	if _is_in_main_menu():
		return false
	if not _is_open and _is_hub_modal_open():
		return false
	return true


func _is_in_main_menu() -> bool:
	var current: Node = get_tree().current_scene
	if not current:
		return false
	if current.scene_file_path == MAIN_MENU_SCENE:
		return true
	return current.name == "MainMenu"


func _is_hub_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("hub_ui"):
		if node.has_method("is_modal_open") and bool(node.call("is_modal_open")):
			return true
	return false


func is_pause_open() -> bool:
	return _is_open


func open_pause() -> void:
	if _is_open or not _can_toggle_pause():
		return
	_is_open = true
	visible = true
	_load_settings()
	if main_pause_box:
		main_pause_box.visible = true
	if options_panel:
		options_panel.visible = false
	if controls_panel:
		controls_panel.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group("gameplay_hud", "release_all_touch_actions")
	pause_opened.emit()
	if btn_resume:
		btn_resume.call_deferred("grab_focus")


func resume_game() -> void:
	if not _is_open:
		return
	_save_settings()
	_is_open = false
	visible = false
	if options_panel:
		options_panel.visible = false
	if controls_panel:
		controls_panel.visible = false
	if main_pause_box:
		main_pause_box.visible = true
	get_tree().paused = false
	if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pause_closed.emit()


func _open_options() -> void:
	_last_submenu_opener = btn_options
	if main_pause_box:
		main_pause_box.visible = false
	if controls_panel:
		controls_panel.visible = false
	if options_panel:
		options_panel.visible = true
	if master_slider:
		master_slider.call_deferred("grab_focus")


func _open_controls() -> void:
	_last_submenu_opener = btn_controls
	if main_pause_box:
		main_pause_box.visible = false
	if options_panel:
		options_panel.visible = false
	if controls_panel:
		controls_panel.visible = true
	if btn_back_controls:
		btn_back_controls.call_deferred("grab_focus")


func _close_submenus() -> void:
	_save_settings()
	if options_panel:
		options_panel.visible = false
	if controls_panel:
		controls_panel.visible = false
	if main_pause_box:
		main_pause_box.visible = true
	if _last_submenu_opener and is_instance_valid(_last_submenu_opener):
		_last_submenu_opener.call_deferred("grab_focus")
	elif btn_resume:
		btn_resume.call_deferred("grab_focus")


func _return_to_main_menu() -> void:
	_save_settings()
	_is_open = false
	visible = false
	get_tree().call_group("gameplay_hud", "release_all_touch_actions")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ResourceLoader.exists(MAIN_MENU_SCENE):
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _quit_game() -> void:
	_save_settings()
	get_tree().paused = false
	get_tree().quit()


func _on_master_changed(val: float) -> void:
	_set_bus_volume("Master", val)
	_save_settings()


func _on_music_changed(val: float) -> void:
	_set_bus_volume("Music", val)
	_save_settings()


func _on_sfx_changed(val: float) -> void:
	_set_bus_volume("SFX", val)
	_save_settings()


func _on_sensitivity_changed(val: float) -> void:
	_update_sensitivity_label(val)
	_save_settings()
	_notify_settings_changed()


func _on_touch_mode_selected(_index: int) -> void:
	_save_settings()
	_notify_settings_changed()


func _notify_settings_changed() -> void:
	settings_changed.emit()
	get_tree().call_group("gameplay_hud", "reload_settings")
	get_tree().call_group("camera_orbit", "reload_settings")


func _update_sensitivity_label(val: float) -> void:
	if sensitivity_value_label:
		sensitivity_value_label.text = "%.2fx" % val


func _set_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear_val, 0.0001, 1.5)))
		AudioServer.set_bus_mute(idx, linear_val <= 0.01)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	var master_v: float = 1.0
	var music_v: float = 0.8
	var sfx_v: float = 0.9
	var sens_v: float = 1.0
	var touch_mode: int = 0

	if err == OK:
		master_v = float(cfg.get_value("audio", "master", 1.0))
		music_v = float(cfg.get_value("audio", "music", 0.8))
		sfx_v = float(cfg.get_value("audio", "sfx", 0.9))
		sens_v = clampf(float(cfg.get_value("controls", "camera_sensitivity", 1.0)), 0.2, 2.5)
		touch_mode = clampi(int(cfg.get_value("controls", "touch_mode", 0)), 0, 2)

	if master_slider:
		master_slider.set_value_no_signal(master_v)
	if music_slider:
		music_slider.set_value_no_signal(music_v)
	if sfx_slider:
		sfx_slider.set_value_no_signal(sfx_v)
	if sensitivity_slider:
		sensitivity_slider.min_value = 0.05
		sensitivity_slider.max_value = 2.5
		sensitivity_slider.step = 0.05
		sensitivity_slider.set_value_no_signal(sens_v)
	_update_sensitivity_label(sens_v)
	if touch_mode_option:
		touch_mode_option.select(touch_mode)

	_set_bus_volume("Master", master_v)
	_set_bus_volume("Music", music_v)
	_set_bus_volume("SFX", sfx_v)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	if master_slider:
		cfg.set_value("audio", "master", master_slider.value)
	if music_slider:
		cfg.set_value("audio", "music", music_slider.value)
	if sfx_slider:
		cfg.set_value("audio", "sfx", sfx_slider.value)
	if sensitivity_slider:
		cfg.set_value("controls", "camera_sensitivity", sensitivity_slider.value)
	if touch_mode_option:
		cfg.set_value("controls", "touch_mode", touch_mode_option.get_selected_id())
	cfg.save(SETTINGS_PATH)
