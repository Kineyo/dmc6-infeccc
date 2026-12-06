extends Control

const SETTINGS_PATH: String = "user://mirror_settings.cfg"
const SAVE_PATH: String = "user://mirror_savegame.dat"

@export_file("*.tscn") var first_level_path: String = "res://scenes/levels/town_hub.tscn"

@onready var main_buttons_box: Control = get_node_or_null("%MainButtonsBox")
@onready var options_panel: Control = get_node_or_null("%OptionsPanel")
@onready var controls_panel: Control = get_node_or_null("%ControlsPanel")
@onready var credits_panel: Control = get_node_or_null("%CreditsPanel")
@onready var confirm_new_game_panel: Control = get_node_or_null("%ConfirmNewGamePanel")
@onready var loading_overlay: Control = get_node_or_null("%LoadingOverlay")
@onready var loading_label: Label = get_node_or_null("%LoadingLabel")
@onready var loading_bar: Range = get_node_or_null("%LoadingBar")
@onready var btn_loading_back: BaseButton = get_node_or_null("%BtnLoadingBack")
@onready var save_summary_label: Label = get_node_or_null("%SaveSummaryLabel")

@onready var btn_new_game: BaseButton = get_node_or_null("%BtnNewGame")
@onready var btn_continue: BaseButton = get_node_or_null("%BtnContinue")
@onready var btn_options: BaseButton = get_node_or_null("%BtnOptions")
@onready var btn_controls: BaseButton = get_node_or_null("%BtnControls")
@onready var btn_credits: BaseButton = get_node_or_null("%BtnCredits")
@onready var btn_quit: BaseButton = get_node_or_null("%BtnQuit")

@onready var master_slider: Range = get_node_or_null("%MasterVolumeSlider")
@onready var music_slider: Range = get_node_or_null("%MusicVolumeSlider")
@onready var sfx_slider: Range = get_node_or_null("%SFXVolumeSlider")
@onready var camera_sens_slider: Range = get_node_or_null("%CameraSensitivitySlider")
@onready var camera_sens_value_label: Label = get_node_or_null("%CameraSensValueLabel")
@onready var touch_mode_option: OptionButton = get_node_or_null("%TouchModeOption")
@onready var fullscreen_check: BaseButton = get_node_or_null("%FullscreenCheck")
@onready var vsync_check: BaseButton = get_node_or_null("%VsyncCheck")

@onready var btn_back_options: BaseButton = get_node_or_null("%BtnBackOptions")
@onready var btn_back_controls: BaseButton = get_node_or_null("%BtnBackControls")
@onready var btn_back_credits: BaseButton = get_node_or_null("%BtnBackCredits")
@onready var btn_confirm_new_game: BaseButton = get_node_or_null("%BtnConfirmNewGame")
@onready var btn_cancel_new_game: BaseButton = get_node_or_null("%BtnCancelNewGame")

var _is_loading: bool = false
var _pending_scene_path: String = ""
var _load_progress: Array = []
var _last_submenu_button: Control = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_hide_all_submenus()
	if loading_overlay:
		loading_overlay.visible = false
	if btn_loading_back:
		btn_loading_back.visible = false

	_setup_touch_mode_options()
	_apply_platform_visibility()
	load_settings()
	_connect_signals()
	_refresh_save_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _has_open_submenu() and not _is_loading:
			close_submenus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _has_open_submenu() and not _is_loading:
		close_submenus()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _is_loading or _pending_scene_path.is_empty():
		return

	var status := ResourceLoader.load_threaded_get_status(_pending_scene_path, _load_progress)
	if loading_bar and _load_progress.size() > 0:
		loading_bar.value = float(_load_progress[0]) * 100.0

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_is_loading = false
		var packed := ResourceLoader.load_threaded_get(_pending_scene_path) as PackedScene
		if packed:
			get_tree().change_scene_to_packed(packed)
		else:
			_show_loading_error("Error: Escena inválida al cargar:\n" + _pending_scene_path)
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_show_loading_error("Error al cargar la escena:\n" + _pending_scene_path)


func _setup_touch_mode_options() -> void:
	if not touch_mode_option:
		return
	if touch_mode_option.item_count == 0:
		touch_mode_option.add_item("Auto", 0)
		touch_mode_option.add_item("Activado", 1)
		touch_mode_option.add_item("Desactivado", 2)


func _apply_platform_visibility() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		if btn_quit:
			btn_quit.visible = false
		if fullscreen_check:
			fullscreen_check.visible = false
		if vsync_check:
			vsync_check.visible = false


func _connect_signals() -> void:
	if btn_new_game:
		btn_new_game.pressed.connect(_on_new_game_pressed)
	if btn_continue:
		btn_continue.pressed.connect(continue_game)
	if btn_options:
		btn_options.pressed.connect(open_options)
	if btn_controls:
		btn_controls.pressed.connect(open_controls)
	if btn_credits:
		btn_credits.pressed.connect(open_credits)
	if btn_quit:
		btn_quit.pressed.connect(quit_game)

	if btn_back_options:
		btn_back_options.pressed.connect(close_submenus)
	if btn_back_controls:
		btn_back_controls.pressed.connect(close_submenus)
	if btn_back_credits:
		btn_back_credits.pressed.connect(close_submenus)
	if btn_confirm_new_game:
		btn_confirm_new_game.pressed.connect(_confirm_start_new_game)
	if btn_cancel_new_game:
		btn_cancel_new_game.pressed.connect(close_submenus)
	if btn_loading_back:
		btn_loading_back.pressed.connect(_dismiss_loading_error)

	if master_slider:
		master_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("Master", v))
	if music_slider:
		music_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("Music", v))
	if sfx_slider:
		sfx_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("SFX", v))
	if camera_sens_slider:
		camera_sens_slider.value_changed.connect(_on_camera_sensitivity_changed)
	if touch_mode_option:
		touch_mode_option.item_selected.connect(func(_idx: int) -> void: save_settings())
	if fullscreen_check:
		fullscreen_check.toggled.connect(set_fullscreen)
	if vsync_check:
		vsync_check.toggled.connect(set_vsync)


func _refresh_save_state() -> void:
	var has_save := FileAccess.file_exists(SAVE_PATH)
	if btn_continue:
		btn_continue.disabled = not has_save

	if save_summary_label:
		if has_save:
			var summary_text := _build_save_summary()
			save_summary_label.text = summary_text
			save_summary_label.visible = not summary_text.is_empty()
		else:
			save_summary_label.visible = false

	_focus_default_main_button()


func _build_save_summary() -> String:
	var prog := get_node_or_null("/root/GameProgression")
	if prog:
		prog.call("load_progress")
		var completed := int(prog.call("get_completed_levels_count"))
		var levels_arr: Variant = prog.get("levels")
		var total: int = levels_arr.size() if typeof(levels_arr) == TYPE_ARRAY else 9
		var coins := int(prog.get("money"))
		return "Partida guardada: %d/%d reinos | %d monedas" % [completed, total, coins]
	return ""


func _focus_default_main_button() -> void:
	if btn_continue and not btn_continue.disabled and btn_continue.visible:
		btn_continue.grab_focus()
	elif btn_new_game and btn_new_game.visible:
		btn_new_game.grab_focus()


func _on_new_game_pressed() -> void:
	if _is_loading:
		return
	if FileAccess.file_exists(SAVE_PATH) and confirm_new_game_panel:
		_open_submenu(confirm_new_game_panel, btn_new_game, btn_cancel_new_game)
		return
	_confirm_start_new_game()


func _confirm_start_new_game() -> void:
	if _is_loading:
		return
	if has_node("/root/GameProgression"):
		get_node("/root/GameProgression").call("reset_progress")
	_request_scene_load(first_level_path)


func continue_game() -> void:
	if _is_loading:
		return
	if has_node("/root/GameProgression"):
		get_node("/root/GameProgression").call("load_progress")
	_request_scene_load(first_level_path)


func open_options() -> void:
	_open_submenu(options_panel, btn_options, master_slider)


func open_controls() -> void:
	_open_submenu(controls_panel, btn_controls, btn_back_controls)


func open_credits() -> void:
	_open_submenu(credits_panel, btn_credits, btn_back_credits)


func _open_submenu(panel: Control, opener_button: Control, initial_focus: Control) -> void:
	_hide_all_submenus()
	_last_submenu_button = opener_button
	if main_buttons_box:
		main_buttons_box.visible = false
	if panel:
		panel.visible = true
	if initial_focus and initial_focus.visible:
		initial_focus.grab_focus()


func close_submenus() -> void:
	var was_options_open := options_panel != null and options_panel.visible
	_hide_all_submenus()
	if main_buttons_box:
		main_buttons_box.visible = true
	if was_options_open:
		save_settings()

	if _last_submenu_button and is_instance_valid(_last_submenu_button) and _last_submenu_button.visible:
		if not (_last_submenu_button is BaseButton and (_last_submenu_button as BaseButton).disabled):
			_last_submenu_button.grab_focus()
			_last_submenu_button = null
			return
	_last_submenu_button = null
	_focus_default_main_button()


func _hide_all_submenus() -> void:
	if options_panel:
		options_panel.visible = false
	if controls_panel:
		controls_panel.visible = false
	if credits_panel:
		credits_panel.visible = false
	if confirm_new_game_panel:
		confirm_new_game_panel.visible = false


func _has_open_submenu() -> bool:
	return (
		(options_panel != null and options_panel.visible)
		or (controls_panel != null and controls_panel.visible)
		or (credits_panel != null and credits_panel.visible)
		or (confirm_new_game_panel != null and confirm_new_game_panel.visible)
	)


func quit_game() -> void:
	save_settings()
	get_tree().quit()


func _request_scene_load(target_path: String) -> void:
	if _is_loading:
		return
	if not ResourceLoader.exists(target_path):
		push_warning("Escena no encontrada aún: " + target_path)
		_show_loading_error("No se encontró la escena:\n" + target_path)
		return
	_pending_scene_path = target_path
	_is_loading = true
	if loading_overlay:
		loading_overlay.visible = true
	if loading_label:
		loading_label.text = "Cargando..."
	if loading_bar:
		loading_bar.visible = true
		loading_bar.value = 0.0
	if btn_loading_back:
		btn_loading_back.visible = false
	ResourceLoader.load_threaded_request(target_path)


func _show_loading_error(message: String) -> void:
	_is_loading = false
	_pending_scene_path = ""
	if loading_overlay:
		loading_overlay.visible = true
	if loading_bar:
		loading_bar.visible = false
	if loading_label:
		loading_label.text = message
	if btn_loading_back:
		btn_loading_back.visible = true
		btn_loading_back.grab_focus()


func _dismiss_loading_error() -> void:
	if loading_overlay:
		loading_overlay.visible = false
	if btn_loading_back:
		btn_loading_back.visible = false
	if loading_bar:
		loading_bar.visible = true
		loading_bar.value = 0.0
	if loading_label:
		loading_label.text = "Cargando..."
	_focus_default_main_button()


func set_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear_val, 0.0001, 1.5)))
		AudioServer.set_bus_mute(idx, linear_val <= 0.01)


func set_fullscreen(enabled: bool) -> void:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)


func set_vsync(enabled: bool) -> void:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)


func _on_camera_sensitivity_changed(value: float) -> void:
	_update_camera_sens_label(value)


func _update_camera_sens_label(value: float) -> void:
	if camera_sens_value_label:
		camera_sens_value_label.text = "Sensibilidad de Cámara: %.2fx" % value


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	if master_slider:
		cfg.set_value("audio", "master", master_slider.value)
	if music_slider:
		cfg.set_value("audio", "music", music_slider.value)
	if sfx_slider:
		cfg.set_value("audio", "sfx", sfx_slider.value)
	if fullscreen_check:
		cfg.set_value("video", "fullscreen", fullscreen_check.button_pressed)
	if vsync_check:
		cfg.set_value("video", "vsync", vsync_check.button_pressed)
	if camera_sens_slider:
		cfg.set_value("controls", "camera_sensitivity", camera_sens_slider.value)
	if touch_mode_option:
		cfg.set_value("controls", "touch_mode", touch_mode_option.selected)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var master_v: float = 1.0
	var music_v: float = 0.8
	var sfx_v: float = 0.9
	var fs_v: bool = false
	var vs_v: bool = true
	var cam_sens_v: float = 1.0
	var touch_mode_v: int = 0

	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		master_v = float(cfg.get_value("audio", "master", master_v))
		music_v = float(cfg.get_value("audio", "music", music_v))
		sfx_v = float(cfg.get_value("audio", "sfx", sfx_v))
		fs_v = bool(cfg.get_value("video", "fullscreen", fs_v))
		vs_v = bool(cfg.get_value("video", "vsync", vs_v))
		cam_sens_v = float(cfg.get_value("controls", "camera_sensitivity", cam_sens_v))
		touch_mode_v = clampi(int(cfg.get_value("controls", "touch_mode", touch_mode_v)), 0, 2)

	if master_slider:
		master_slider.set_value_no_signal(master_v)
	if music_slider:
		music_slider.set_value_no_signal(music_v)
	if sfx_slider:
		sfx_slider.set_value_no_signal(sfx_v)
	if camera_sens_slider:
		camera_sens_slider.min_value = 0.05
		camera_sens_slider.max_value = 2.5
		camera_sens_slider.step = 0.05
		camera_sens_slider.set_value_no_signal(cam_sens_v)
	_update_camera_sens_label(cam_sens_v)
	if touch_mode_option:
		touch_mode_option.select(touch_mode_v)
	if fullscreen_check:
		fullscreen_check.set_pressed_no_signal(fs_v)
	if vsync_check:
		vsync_check.set_pressed_no_signal(vs_v)

	set_bus_volume("Master", master_v)
	set_bus_volume("Music", music_v)
	set_bus_volume("SFX", sfx_v)
	set_fullscreen(fs_v)
	set_vsync(vs_v)
