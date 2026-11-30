Aquí tienes el código completo en un **solo archivo** (`dmc6_core_system.gd`), listo para copiar, pegar, guardar y subir a GitHub:

```gdscript
class_name DMC6CoreSystem
extends Node

signal combo_step_changed(step: int)
signal lock_on_target_changed(target: Node3D)
signal devil_trigger_toggled(active: bool)
signal game_state_changed(new_mode: Mode)

enum Mode {
	MAIN_MENU,
	GAMEPLAY
}

enum PlayerState {
	IDLE_RUN,
	AIRBORNE,
	ATTACKING,
	DODGING,
	STAGGERED
}

const SETTINGS_PATH: String = "user://dmc6_settings.cfg"
const SAVE_PATH: String = "user://dmc6_savegame.dat"

@export_group("System Mode & Scene")
@export var system_mode: Mode = Mode.GAMEPLAY
@export_file("*.tscn") var first_level_path: String = "res://scenes/levels/mission_01.tscn"
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/ui/main_menu.tscn"

@export_group("Player Movement")
@export var move_speed: float = 8.5
@export var sprint_speed: float = 12.5
@export var acceleration: float = 45.0
@export var rotation_speed: float = 14.0
@export var jump_velocity: float = 11.5
@export var double_jump_velocity: float = 10.0
@export var gravity_scale: float = 2.6

@export_group("Player Combat & Dodge")
@export var dodge_speed: float = 18.0
@export var dodge_duration: float = 0.28
@export var dodge_cooldown: float = 0.45
@export var max_combo_hits: int = 4
@export var combo_reset_time: float = 0.85
@export var lock_on_range: float = 20.0
@export var attack_impulse: float = 5.5
@export var attack_recovery_duration: float = 0.36

@onready var main_buttons_box: Control = get_node_or_null("%MainButtonsBox")
@onready var options_panel: Control = get_node_or_null("%OptionsPanel")
@onready var credits_panel: Control = get_node_or_null("%CreditsPanel")
@onready var loading_overlay: Control = get_node_or_null("%LoadingOverlay")
@onready var loading_bar: Range = get_node_or_null("%LoadingBar")

@onready var btn_new_game: BaseButton = get_node_or_null("%BtnNewGame")
@onready var btn_continue: BaseButton = get_node_or_null("%BtnContinue")
@onready var btn_options: BaseButton = get_node_or_null("%BtnOptions")
@onready var btn_credits: BaseButton = get_node_or_null("%BtnCredits")
@onready var btn_quit: BaseButton = get_node_or_null("%BtnQuit")

@onready var master_slider: Range = get_node_or_null("%MasterVolumeSlider")
@onready var music_slider: Range = get_node_or_null("%MusicVolumeSlider")
@onready var sfx_slider: Range = get_node_or_null("%SFXVolumeSlider")
@onready var fullscreen_check: BaseButton = get_node_or_null("%FullscreenCheck")
@onready var vsync_check: BaseButton = get_node_or_null("%VsyncCheck")
@onready var btn_back_options: BaseButton = get_node_or_null("%BtnBackOptions")
@onready var btn_back_credits: BaseButton = get_node_or_null("%BtnBackCredits")

var _body: CharacterBody3D
var _visual_mesh: Node3D
var _camera_pivot: Node3D
var _hitbox_area: Area3D

var _is_loading: bool = false
var _load_progress: Array = []

var current_state: PlayerState = PlayerState.IDLE_RUN
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _jumps_remaining: int = 2
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var is_invulnerable: bool = false

var _combo_step: int = 0
var _combo_window_timer: float = 0.0
var _attack_buffered: bool = false
var _attack_recovery_timer: float = 0.0
var _is_devil_trigger_active: bool = false
var locked_target: Node3D = null


func _ready() -> void:
	_resolve_3d_references()
	_setup_menu_if_present()
	load_settings()
	game_state_changed.emit(system_mode)


func _resolve_3d_references() -> void:
	if self is CharacterBody3D:
		_body = self as CharacterBody3D
	elif get_parent() is CharacterBody3D:
		_body = get_parent() as CharacterBody3D

	if _body:
		_visual_mesh = _body.get_node_or_null("VisualMesh")
		_camera_pivot = _body.get_node_or_null("CameraPivot")
		_hitbox_area = _body.get_node_or_null("VisualMesh/WeaponHitbox")
		if _hitbox_area:
			_hitbox_area.monitoring = false


func _setup_menu_if_present() -> void:
	if options_panel:
		options_panel.visible = false
	if credits_panel:
		credits_panel.visible = false
	if loading_overlay:
		loading_overlay.visible = false

	if btn_new_game:
		btn_new_game.pressed.connect(start_new_game)
	if btn_continue:
		btn_continue.pressed.connect(continue_game)
		btn_continue.disabled = not FileAccess.file_exists(SAVE_PATH)
	if btn_options:
		btn_options.pressed.connect(open_options)
	if btn_credits:
		btn_credits.pressed.connect(open_credits)
	if btn_quit:
		btn_quit.pressed.connect(quit_game)

	if btn_back_options:
		btn_back_options.pressed.connect(close_submenus)
	if btn_back_credits:
		btn_back_credits.pressed.connect(close_submenus)

	if master_slider:
		master_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("Master", v))
	if music_slider:
		music_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("Music", v))
	if sfx_slider:
		sfx_slider.value_changed.connect(func(v: float) -> void: set_bus_volume("SFX", v))
	if fullscreen_check:
		fullscreen_check.toggled.connect(set_fullscreen)
	if vsync_check:
		vsync_check.toggled.connect(set_vsync)

	if btn_new_game and system_mode == Mode.MAIN_MENU:
		btn_new_game.grab_focus()


func _process(delta: float) -> void:
	if not _is_loading:
		return

	var status := ResourceLoader.load_threaded_get_status(first_level_path, _load_progress)
	if loading_bar and _load_progress.size() > 0:
		loading_bar.value = _load_progress[0] * 100.0

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_is_loading = false
		var packed := ResourceLoader.load_threaded_get(first_level_path) as PackedScene
		if packed:
			get_tree().change_scene_to_packed(packed)
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		_is_loading = false
		if loading_overlay:
			loading_overlay.visible = false
		push_error("No se pudo cargar el nivel: " + first_level_path)


func _physics_process(delta: float) -> void:
	if system_mode != Mode.GAMEPLAY or not _body:
		return

	_update_timers(delta)
	_handle_lock_on_input()

	match current_state:
		PlayerState.IDLE_RUN:
			_process_ground_movement(delta)
			_check_combat_and_dodge_inputs()
		PlayerState.AIRBORNE:
			_process_air_movement(delta)
			_check_combat_and_dodge_inputs()
		PlayerState.ATTACKING:
			_process_attack_state(delta)
		PlayerState.DODGING:
			_process_dodge_state(delta)
		PlayerState.STAGGERED:
			_apply_gravity(delta)
			_body.move_and_slide()

	_update_visual_rotation(delta)


func _unhandled_input(event: InputEvent) -> void:
	if system_mode == Mode.MAIN_MENU and event.is_action_pressed("ui_cancel"):
		if (options_panel and options_panel.visible) or (credits_panel and credits_panel.visible):
			close_submenus()


func start_new_game() -> void:
	system_mode = Mode.GAMEPLAY
	_request_scene_load(first_level_path)


func continue_game() -> void:
	system_mode = Mode.GAMEPLAY
	_request_scene_load(first_level_path)


func open_options() -> void:
	if main_buttons_box:
		main_buttons_box.visible = false
	if options_panel:
		options_panel.visible = true
	if master_slider:
		master_slider.grab_focus()


func open_credits() -> void:
	if main_buttons_box:
		main_buttons_box.visible = false
	if credits_panel:
		credits_panel.visible = true
	if btn_back_credits:
		btn_back_credits.grab_focus()


func close_submenus() -> void:
	if options_panel:
		options_panel.visible = false
	if credits_panel:
		credits_panel.visible = false
	if main_buttons_box:
		main_buttons_box.visible = true
	save_settings()
	if btn_new_game:
		btn_new_game.grab_focus()


func quit_game() -> void:
	save_settings()
	get_tree().quit()


func _request_scene_load(target_path: String) -> void:
	if not ResourceLoader.exists(target_path):
		push_warning("Escena no encontrada aún: " + target_path)
		return
	_is_loading = true
	if loading_overlay:
		loading_overlay.visible = true
	if loading_bar:
		loading_bar.value = 0.0
	ResourceLoader.load_threaded_request(target_path)


func set_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear_val, 0.0001, 1.5)))
		AudioServer.set_bus_mute(idx, linear_val <= 0.01)


func set_fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)


func set_vsync(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)


func save_settings() -> void:
	var cfg := ConfigFile.new()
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
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var master_v: float = cfg.get_value("audio", "master", 1.0)
	var music_v: float = cfg.get_value("audio", "music", 0.8)
	var sfx_v: float = cfg.get_value("audio", "sfx", 0.9)
	var fs_v: bool = cfg.get_value("video", "fullscreen", false)
	var vs_v: bool = cfg.get_value("video", "vsync", true)

	if master_slider:
		master_slider.value = master_v
	if music_slider:
		music_slider.value = music_v
	if sfx_slider:
		sfx_slider.value = sfx_v
	if fullscreen_check:
		fullscreen_check.button_pressed = fs_v
	if vsync_check:
		vsync_check.button_pressed = vs_v

	set_bus_volume("Master", master_v)
	set_bus_volume("Music", music_v)
	set_bus_volume("SFX", sfx_v)
	set_fullscreen(fs_v)
	set_vsync(vs_v)


func _update_timers(delta: float) -> void:
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer -= delta
	if _combo_step > 0 and current_state != PlayerState.ATTACKING:
		_combo_window_timer -= delta
		if _combo_window_timer <= 0.0:
			_reset_combo()


func _get_camera_relative_input() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input_dir.length_squared() < 0.01:
		return Vector3.ZERO
	var basis := _camera_pivot.global_transform.basis if _camera_pivot else _body.global_transform.basis
	var forward := basis.z
	var right := basis.x
	forward.y = 0.0
	right.y = 0.0
	return (forward.normalized() * input_dir.y + right.normalized() * input_dir.x).normalized()


func _process_ground_movement(delta: float) -> void:
	if not _body.is_on_floor():
		current_state = PlayerState.AIRBORNE
		return

	_jumps_remaining = 2
	var dir := _get_camera_relative_input()
	var spd := sprint_speed if Input.is_action_pressed("sprint") and not locked_target else move_speed

	if dir != Vector3.ZERO:
		_body.velocity.x = move_toward(_body.velocity.x, dir.x * spd, acceleration * delta)
		_body.velocity.z = move_toward(_body.velocity.z, dir.z * spd, acceleration * delta)
	else:
		_body.velocity.x = move_toward(_body.velocity.x, 0.0, acceleration * delta)
		_body.velocity.z = move_toward(_body.velocity.z, 0.0, acceleration * delta)

	if Input.is_action_just_pressed("jump"):
		_perform_jump(jump_velocity)

	_body.move_and_slide()


func _process_air_movement(delta: float) -> void:
	_apply_gravity(delta)
	var dir := _get_camera_relative_input()
	if dir != Vector3.ZERO:
		_body.velocity.x = move_toward(_body.velocity.x, dir.x * move_speed, (acceleration * 0.65) * delta)
		_body.velocity.z = move_toward(_body.velocity.z, dir.z * move_speed, (acceleration * 0.65) * delta)

	if Input.is_action_just_pressed("jump") and _jumps_remaining > 0:
		_perform_jump(double_jump_velocity)

	_body.move_and_slide()
	if _body.is_on_floor() and _body.velocity.y <= 0.0:
		current_state = PlayerState.IDLE_RUN


func _perform_jump(force: float) -> void:
	_body.velocity.y = force
	_jumps_remaining -= 1
	current_state = PlayerState.AIRBORNE


func _apply_gravity(delta: float) -> void:
	if not _body.is_on_floor():
		_body.velocity.y -= _gravity * gravity_scale * delta


func _check_combat_and_dodge_inputs() -> void:
	if Input.is_action_just_pressed("dodge") and _dodge_cooldown_timer <= 0.0:
		_start_dodge()
	elif Input.is_action_just_pressed("attack_melee"):
		_start_melee_attack()
	elif Input.is_action_just_pressed("devil_trigger"):
		_is_devil_trigger_active = not _is_devil_trigger_active
		devil_trigger_toggled.emit(_is_devil_trigger_active)


func _start_dodge() -> void:
	current_state = PlayerState.DODGING
	_dodge_timer = dodge_duration
	_dodge_cooldown_timer = dodge_cooldown
	is_invulnerable = true

	var dir := _get_camera_relative_input()
	if dir != Vector3.ZERO:
		_dodge_direction = dir
	elif _visual_mesh:
		_dodge_direction = -_visual_mesh.global_transform.basis.z.normalized()
	else:
		_dodge_direction = -_body.global_transform.basis.z.normalized()


func _process_dodge_state(delta: float) -> void:
	_dodge_timer -= delta
	_body.velocity.x = _dodge_direction.x * dodge_speed
	_body.velocity.z = _dodge_direction.z * dodge_speed
	_apply_gravity(delta)
	_body.move_and_slide()

	if _dodge_timer <= 0.0:
		is_invulnerable = false
		current_state = PlayerState.IDLE_RUN if _body.is_on_floor() else PlayerState.AIRBORNE


func _start_melee_attack() -> void:
	current_state = PlayerState.ATTACKING
	_combo_step = (_combo_step % max_combo_hits) + 1
	_combo_window_timer = combo_reset_time
	_attack_recovery_timer = attack_recovery_duration
	_attack_buffered = false
	combo_step_changed.emit(_combo_step)

	var forward := -_body.global_transform.basis.z.normalized()
	if _visual_mesh:
		forward = -_visual_mesh.global_transform.basis.z.normalized()
	if locked_target and is_instance_valid(locked_target):
		var to_target := locked_target.global_position - _body.global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.001:
			forward = to_target.normalized()

	_body.velocity.x = forward.x * attack_impulse
	_body.velocity.z = forward.z * attack_impulse
	if _hitbox_area:
		_hitbox_area.monitoring = true


func _process_attack_state(delta: float) -> void:
	_attack_recovery_timer -= delta
	_body.velocity.x = move_toward(_body.velocity.x, 0.0, 28.0 * delta)
	_body.velocity.z = move_toward(_body.velocity.z, 0.0, 28.0 * delta)

	if not _body.is_on_floor():
		_body.velocity.y = move_toward(_body.velocity.y, -1.5, _gravity * delta)

	_body.move_and_slide()

	if Input.is_action_just_pressed("attack_melee"):
		_attack_buffered = true

	if Input.is_action_just_pressed("dodge") and _dodge_cooldown_timer <= 0.0:
		if _hitbox_area:
			_hitbox_area.monitoring = false
		_start_dodge()
		return

	if _attack_recovery_timer <= 0.0:
		if _hitbox_area:
			_hitbox_area.monitoring = false
		if _attack_buffered:
			_start_melee_attack()
		else:
			current_state = PlayerState.IDLE_RUN if _body.is_on_floor() else PlayerState.AIRBORNE


func _reset_combo() -> void:
	_combo_step = 0
	combo_step_changed.emit(_combo_step)


func _handle_lock_on_input() -> void:
	if Input.is_action_pressed("lock_on"):
		if not locked_target or not is_instance_valid(locked_target):
			locked_target = _find_nearest_enemy()
			lock_on_target_changed.emit(locked_target)
	elif locked_target != null:
		locked_target = null
		lock_on_target_changed.emit(null)


func _find_nearest_enemy() -> Node3D:
	var closest: Node3D = null
	var min_dist := lock_on_range
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node3D:
			var dist := _body.global_position.distance_to(node.global_position)
			if dist < min_dist:
				min_dist = dist
				closest = node
	return closest


func _update_visual_rotation(delta: float) -> void:
	if not _visual_mesh:
		return
	var look_dir := Vector3.ZERO
	if locked_target and is_instance_valid(locked_target):
		look_dir = locked_target.global_position - _body.global_position
	else:
		look_dir = Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	look_dir.y = 0.0
	if look_dir.length_squared() > 0.01:
		var target_angle := atan2(-look_dir.x, -look_dir.z)
		_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, target_angle, rotation_speed * delta)

```
