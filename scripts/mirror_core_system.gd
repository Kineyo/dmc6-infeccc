class_name MirrorCoreSystem
extends Node

signal combo_step_changed(step: int)
signal lock_on_target_changed(target: Node3D)
signal yamagh_curse_toggled(active: bool)
signal game_state_changed(new_mode: Mode)
signal hp_changed(current_hp: int, max_hp: int)
signal player_died

enum Mode {
	MAIN_MENU,
	GAMEPLAY
}

enum PlayerState {
	IDLE_RUN,
	AIRBORNE,
	ATTACKING,
	DODGING,
	STAGGERED,
	DEAD
}

const SETTINGS_PATH: String = "user://mirror_settings.cfg"
const SAVE_PATH: String = "user://mirror_savegame.dat"

@export_group("System Mode & Scene")
@export var system_mode: Mode = Mode.GAMEPLAY
@export_file("*.tscn") var first_level_path: String = "res://scenes/levels/town_hub.tscn"
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/ui/main_menu.tscn"

@export_group("Player Health & Stats (Francisco)")
@export var max_hp: int = 100
@export var base_attack_damage: int = 18
@export var hit_invuln_duration: float = 0.55
@export var stagger_duration: float = 0.16
@export var respawn_delay: float = 1.2

@export_group("Player Movement (Francisco)")
@export var move_speed: float = 8.5
@export var sprint_speed: float = 12.5
@export var acceleration: float = 45.0
@export var rotation_speed: float = 14.0
@export var jump_velocity: float = 11.5
@export var double_jump_velocity: float = 10.0
@export var gravity_scale: float = 2.6

@export_group("Combat & Yamagh Curse")
@export var dodge_speed: float = 18.0
@export var dodge_duration: float = 0.28
@export var dodge_cooldown: float = 0.45
@export var max_combo_hits: int = 4
@export var combo_reset_time: float = 0.75
@export var lock_on_range: float = 20.0
@export var attack_impulse: float = 5.5
@export var attack_recovery_duration: float = 0.24
@export var yamagh_speed_multiplier: float = 1.2
@export var yamagh_damage_multiplier: float = 1.35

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
var _weapon_node: Node3D
var _arm_l_pivot: Node3D
var _arm_r_pivot: Node3D
var _leg_l_pivot: Node3D
var _leg_r_pivot: Node3D
var _head_pivot: Node3D
var _coat_node: Node3D
var _body_node: Node3D
var _camera_pivot: Node3D
var _hitbox_area: Area3D
var _hurtbox_area: Area3D
var _yamagh_node: Node3D
var _yamagh_light: OmniLight3D

var _is_loading: bool = false
var _load_progress: Array = []

var current_state: PlayerState = PlayerState.IDLE_RUN
var current_hp: int = 100
var _effective_max_hp: int = 100
var _bonus_damage: int = 0
var _damage_reduction: float = 0.0
var _yamagh_buff_mult: float = 1.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _jumps_remaining: int = 2
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var is_invulnerable: bool = false
var _hit_invuln_timer: float = 0.0
var _stagger_timer: float = 0.0
var _hit_flash_timer: float = 0.0

var _combo_step: int = 0
var _combo_window_timer: float = 0.0
var _attack_buffered: bool = false
var _attack_recovery_timer: float = 0.0
var _hit_targets_this_swing: Array[Node] = []

var _is_yamagh_curse_active: bool = false
var locked_target: Node3D = null

var _anim_time: float = 0.0
var _yamagh_time: float = 0.0
var _yamagh_world_pos: Vector3 = Vector3.ZERO
var _weapon_base_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	_resolve_3d_references()
	_setup_menu_if_present()
	load_settings()

	if system_mode == Mode.GAMEPLAY:
		_recalculate_progression_bonuses(true)
		var prog := get_node_or_null("/root/GameProgression")
		if prog and prog.has_signal("progression_updated"):
			prog.progression_updated.connect(_on_progression_updated)
		call_deferred("_sync_hud_initial")

	game_state_changed.emit(system_mode)


func _on_progression_updated() -> void:
	_recalculate_progression_bonuses(false)


func _resolve_3d_references() -> void:
	var self_node: Node = self
	var parent_node: Node = get_parent()
	if self_node is CharacterBody3D:
		_body = self_node as CharacterBody3D
	elif parent_node is CharacterBody3D:
		_body = parent_node as CharacterBody3D

	if _body:
		# Enforce Layer 2 (2) Player body, Mask 5 (World 1 + Enemy 4)
		_body.collision_layer = 2
		_body.collision_mask = 5

		_visual_mesh = _body.get_node_or_null("VisualMesh")
		_camera_pivot = _body.get_node_or_null("CameraPivot")
		_hitbox_area = _body.get_node_or_null("VisualMesh/WeaponHitbox")
		_hurtbox_area = _body.get_node_or_null("Hurtbox")
		_yamagh_node = _body.get_node_or_null("YamaghCompanion")

		if _visual_mesh:
			_setup_limb_pivots()
			if _weapon_node:
				_weapon_base_rot = _weapon_node.rotation

		if _hitbox_area:
			# Layer 4 (8) Player WeaponHitbox, Mask 16 (Enemy Hurtbox)
			_hitbox_area.collision_layer = 8
			_hitbox_area.collision_mask = 16
			_hitbox_area.monitoring = false
			if not _hitbox_area.area_entered.is_connected(_on_weapon_hitbox_area_entered):
				_hitbox_area.area_entered.connect(_on_weapon_hitbox_area_entered)

		if _hurtbox_area:
			# Layer 7 (64) Player Hurtbox, Mask 32 (Enemy AttackHitbox)
			_hurtbox_area.collision_layer = 64
			_hurtbox_area.collision_mask = 32
			_hurtbox_area.set_meta("damage_receiver", self)

		if _yamagh_node:
			_yamagh_node.top_level = true
			_yamagh_world_pos = _body.global_position + Vector3(0.95, 1.55, 0.55)
			_yamagh_node.global_position = _yamagh_world_pos
			_yamagh_light = _yamagh_node.get_node_or_null("YamaghLight") as OmniLight3D


func _sync_hud_initial() -> void:
	hp_changed.emit(current_hp, _effective_max_hp)
	get_tree().call_group("gameplay_hud", "update_player_hp", current_hp, _effective_max_hp)
	get_tree().call_group("gameplay_hud", "update_combo", _combo_step)
	get_tree().call_group("gameplay_hud", "set_yamagh_active", _is_yamagh_curse_active)


func _recalculate_progression_bonuses(reset_hp: bool) -> void:
	var prev_max := _effective_max_hp
	_effective_max_hp = max_hp
	_bonus_damage = 0
	_damage_reduction = 0.0
	_yamagh_buff_mult = 1.0

	var prog := get_node_or_null("/root/GameProgression")
	if prog:
		if "inventory_items" in prog:
			if prog.inventory_items.has("Estaca Consagrada"):
				_bonus_damage += 8
			if prog.inventory_items.has("Frasco de Agua Bendita"):
				_effective_max_hp += 25
		if "active_buffs" in prog:
			if prog.active_buffs.has("Sello de Salomón"):
				_yamagh_buff_mult = 1.25
			if prog.active_buffs.has("Bendición Salina (+Defensa)"):
				_damage_reduction = 0.25
			if prog.active_buffs.has("Llama de Yamagh (+Ataque)"):
				_bonus_damage += 7

	if reset_hp:
		current_hp = _effective_max_hp
	elif _effective_max_hp > prev_max:
		current_hp = mini(current_hp + (_effective_max_hp - prev_max), _effective_max_hp)
	else:
		current_hp = mini(current_hp, _effective_max_hp)

	hp_changed.emit(current_hp, _effective_max_hp)
	get_tree().call_group("gameplay_hud", "update_player_hp", current_hp, _effective_max_hp)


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
	if _is_loading:
		var status := ResourceLoader.load_threaded_get_status(first_level_path, _load_progress)
		if loading_bar and _load_progress.size() > 0:
			loading_bar.value = _load_progress[0] * 100.0

		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_is_loading = false
			var packed := ResourceLoader.load_threaded_get(first_level_path) as PackedScene
			if packed:
				get_tree().change_scene_to_packed(packed)
			else:
				if loading_overlay:
					loading_overlay.visible = false
				push_error("Escena inválida al cargar: " + first_level_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED:
			_is_loading = false
			if loading_overlay:
				loading_overlay.visible = false
			push_error("No se pudo cargar la escena inicial: " + first_level_path)

	if system_mode == Mode.GAMEPLAY and _body:
		_update_procedural_animation(delta)
		_update_yamagh_companion(delta)


func _is_hub_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("hub_ui"):
		if node.has_method("is_modal_open") and node.is_modal_open():
			return true
	return false


func _physics_process(delta: float) -> void:
	if system_mode != Mode.GAMEPLAY or not _body:
		return

	_update_timers(delta)
	if current_state == PlayerState.DEAD or _is_hub_modal_open():
		if _hitbox_area and _hitbox_area.monitoring:
			_hitbox_area.monitoring = false
		if _is_hub_modal_open() and (current_state == PlayerState.ATTACKING or current_state == PlayerState.DODGING):
			is_invulnerable = false
			current_state = PlayerState.IDLE_RUN if _body.is_on_floor() else PlayerState.AIRBORNE
		_apply_gravity(delta)
		_body.velocity.x = move_toward(_body.velocity.x, 0.0, 24.0 * delta)
		_body.velocity.z = move_toward(_body.velocity.z, 0.0, 24.0 * delta)
		_body.move_and_slide()
		return

	if _body.global_position.y < -25.0:
		_respawn_in_town()
		return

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
			_process_stagger_state(delta)

	_update_visual_rotation(delta)


func _unhandled_input(event: InputEvent) -> void:
	if system_mode == Mode.MAIN_MENU and event.is_action_pressed("ui_cancel"):
		if (options_panel and options_panel.visible) or (credits_panel and credits_panel.visible):
			close_submenus()


func take_damage(amount: int, knockback: Vector3 = Vector3.ZERO) -> void:
	if current_state == PlayerState.DEAD or is_invulnerable or _hit_invuln_timer > 0.0:
		return

	var mitigated := maxi(int(round(float(amount) * (1.0 - _damage_reduction))), 1)
	current_hp = maxi(current_hp - mitigated, 0)
	_hit_invuln_timer = hit_invuln_duration
	_hit_flash_timer = 0.16

	if _hitbox_area:
		_hitbox_area.monitoring = false

	hp_changed.emit(current_hp, _effective_max_hp)
	get_tree().call_group("gameplay_hud", "update_player_hp", current_hp, _effective_max_hp)

	if _body and knockback.length_squared() > 0.001:
		_body.velocity.x = knockback.x
		_body.velocity.z = knockback.z
		_body.velocity.y = maxf(_body.velocity.y, knockback.y)

	if current_hp <= 0:
		_die()
		return

	current_state = PlayerState.STAGGERED
	_stagger_timer = stagger_duration


func heal(amount: int) -> void:
	if current_state == PlayerState.DEAD:
		return
	current_hp = mini(current_hp + maxi(amount, 0), _effective_max_hp)
	hp_changed.emit(current_hp, _effective_max_hp)
	get_tree().call_group("gameplay_hud", "update_player_hp", current_hp, _effective_max_hp)


func _die() -> void:
	current_state = PlayerState.DEAD
	is_invulnerable = true
	if _hitbox_area:
		_hitbox_area.monitoring = false
	locked_target = null
	lock_on_target_changed.emit(null)
	player_died.emit()
	get_tree().call_group("gameplay_hud", "show_banner", "Francisco ha caído... Regresando al Pueblo.", respawn_delay + 0.5)

	var timer := get_tree().create_timer(respawn_delay)
	timer.timeout.connect(_respawn_in_town)


func _respawn_in_town() -> void:
	if not is_inside_tree():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ResourceLoader.exists(first_level_path):
		get_tree().change_scene_to_file(first_level_path)


func _on_weapon_hitbox_area_entered(area: Area3D) -> void:
	if current_state != PlayerState.ATTACKING or not area:
		return
	var target := _resolve_enemy_from_hurtbox(area)
	if not target or _hit_targets_this_swing.has(target):
		return

	_hit_targets_this_swing.append(target)

	var combo_mult := 1.0 + (0.15 * float(maxi(_combo_step - 1, 0)))
	if _combo_step == max_combo_hits:
		combo_mult = 1.55

	var curse_mult := (yamagh_damage_multiplier * _yamagh_buff_mult) if _is_yamagh_curse_active else 1.0
	var dmg := maxi(int(round(float(base_attack_damage + _bonus_damage) * combo_mult * curse_mult)), 1)

	var kb_dir := Vector3.ZERO
	if _body and target is Node3D:
		kb_dir = (target as Node3D).global_position - _body.global_position
		kb_dir.y = 0.0
		if kb_dir.length_squared() > 0.001:
			kb_dir = kb_dir.normalized()
	var kb_force := 9.0 if _combo_step == max_combo_hits else 5.2
	var knockback := kb_dir * kb_force + Vector3(0.0, 2.2 if _combo_step == max_combo_hits else 0.8, 0.0)

	if target and target.has_method("take_damage"):
		target.call("take_damage", dmg, knockback)


func _resolve_enemy_from_hurtbox(area: Area3D) -> Node:
	var candidate: Node = area.get_parent()
	for _i in range(3):
		if not candidate:
			break
		if candidate == _body or candidate == self:
			return null
		if candidate.has_method("take_damage"):
			return candidate
		candidate = candidate.get_parent()
	if area.owner and area.owner != _body and area.owner.has_method("take_damage"):
		return area.owner
	return null


func start_new_game() -> void:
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
	if _is_loading:
		return
	if not ResourceLoader.exists(target_path):
		var msg := "Escena no encontrada aún: " + target_path
		push_warning(msg)
		if loading_overlay:
			var loading_label := loading_overlay.find_child("LoadingLabel", true, false) as Label
			if loading_label:
				loading_label.text = msg
			if loading_bar:
				loading_bar.visible = false
			loading_overlay.visible = true
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				if not _is_loading and is_instance_valid(loading_overlay):
					loading_overlay.visible = false
					if loading_bar:
						loading_bar.visible = true
					if loading_label and is_instance_valid(loading_label):
						loading_label.text = "Cargando..."
			)
		else:
			get_tree().call_group("gameplay_hud", "show_banner", msg, 4.0)
		return
	_is_loading = true
	if loading_overlay:
		var loading_label := loading_overlay.find_child("LoadingLabel", true, false) as Label
		if loading_label:
			loading_label.text = "Cargando..."
		loading_overlay.visible = true
	if loading_bar:
		loading_bar.visible = true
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
	if system_mode != Mode.MAIN_MENU:
		return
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
	if system_mode == Mode.MAIN_MENU:
		set_fullscreen(fs_v)
		set_vsync(vs_v)


func _update_timers(delta: float) -> void:
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer -= delta
	if _hit_invuln_timer > 0.0:
		_hit_invuln_timer -= delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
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
		_jumps_remaining = 1
		current_state = PlayerState.AIRBORNE
		return

	_jumps_remaining = 2
	var dir := _get_camera_relative_input()
	var base_spd := sprint_speed if Input.is_action_pressed("sprint") and not locked_target else move_speed
	var yamagh_mult := (yamagh_speed_multiplier * (1.08 if _yamagh_buff_mult > 1.0 else 1.0)) if _is_yamagh_curse_active else 1.0
	var spd := base_spd * yamagh_mult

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
	elif Input.is_action_just_pressed("yamagh_curse"):
		_is_yamagh_curse_active = not _is_yamagh_curse_active
		yamagh_curse_toggled.emit(_is_yamagh_curse_active)
		get_tree().call_group("gameplay_hud", "set_yamagh_active", _is_yamagh_curse_active)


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
	_combo_step = (_combo_step % maxi(max_combo_hits, 1)) + 1
	_combo_window_timer = combo_reset_time
	_attack_recovery_timer = attack_recovery_duration
	_attack_buffered = false
	_hit_targets_this_swing.clear()
	combo_step_changed.emit(_combo_step)
	get_tree().call_group("gameplay_hud", "update_combo", _combo_step)

	var forward := -_body.global_transform.basis.z.normalized()
	if _visual_mesh:
		forward = -_visual_mesh.global_transform.basis.z.normalized()
	if locked_target and is_instance_valid(locked_target):
		var to_target := locked_target.global_position - _body.global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.001:
			forward = to_target.normalized()

	var step_impulse := attack_impulse * (1.35 if _combo_step == max_combo_hits else 1.0)
	_body.velocity.x = forward.x * step_impulse
	_body.velocity.z = forward.z * step_impulse
	if _hitbox_area:
		_hitbox_area.monitoring = true
		for area: Area3D in _hitbox_area.get_overlapping_areas():
			_on_weapon_hitbox_area_entered(area)


func _process_attack_state(delta: float) -> void:
	_attack_recovery_timer -= delta

	# Allow running and strafing while attacking so the player is never rooted in place.
	var dir := _get_camera_relative_input()
	if dir != Vector3.ZERO:
		var base_spd := (sprint_speed * 0.78) if (Input.is_action_pressed("sprint") and not locked_target) else (move_speed * 0.85)
		var yamagh_mult := (yamagh_speed_multiplier * (1.08 if _yamagh_buff_mult > 1.0 else 1.0)) if _is_yamagh_curse_active else 1.0
		var spd := base_spd * yamagh_mult
		_body.velocity.x = move_toward(_body.velocity.x, dir.x * spd, acceleration * 0.85 * delta)
		_body.velocity.z = move_toward(_body.velocity.z, dir.z * spd, acceleration * 0.85 * delta)
	else:
		_body.velocity.x = move_toward(_body.velocity.x, 0.0, 22.0 * delta)
		_body.velocity.z = move_toward(_body.velocity.z, 0.0, 22.0 * delta)

	_apply_gravity(delta)
	_body.move_and_slide()

	if Input.is_action_just_pressed("attack_melee"):
		_attack_buffered = true

	if Input.is_action_just_pressed("dodge") and _dodge_cooldown_timer <= 0.0:
		if _hitbox_area:
			_hitbox_area.monitoring = false
		_start_dodge()
		return

	if Input.is_action_just_pressed("jump") and _body.is_on_floor() and _attack_recovery_timer <= attack_recovery_duration * 0.55:
		if _hitbox_area:
			_hitbox_area.monitoring = false
		_perform_jump(jump_velocity)
		return

	if _attack_recovery_timer <= 0.0:
		if _hitbox_area:
			_hitbox_area.monitoring = false
		if _attack_buffered:
			_start_melee_attack()
		else:
			current_state = PlayerState.IDLE_RUN if _body.is_on_floor() else PlayerState.AIRBORNE


func _process_stagger_state(delta: float) -> void:
	_stagger_timer -= delta
	_body.velocity.x = move_toward(_body.velocity.x, 0.0, 24.0 * delta)
	_body.velocity.z = move_toward(_body.velocity.z, 0.0, 24.0 * delta)
	_apply_gravity(delta)
	_body.move_and_slide()

	if Input.is_action_just_pressed("dodge") and _dodge_cooldown_timer <= 0.0 and _stagger_timer <= stagger_duration * 0.65:
		_start_dodge()
		return

	if _stagger_timer <= 0.0:
		current_state = PlayerState.IDLE_RUN if _body.is_on_floor() else PlayerState.AIRBORNE


func _reset_combo() -> void:
	_combo_step = 0
	combo_step_changed.emit(_combo_step)
	get_tree().call_group("gameplay_hud", "update_combo", _combo_step)


func _handle_lock_on_input() -> void:
	var prev_target := locked_target
	if Input.is_action_pressed("lock_on"):
		var invalid := not locked_target or not is_instance_valid(locked_target) or _is_target_dead(locked_target)
		if not invalid and _body.global_position.distance_to(locked_target.global_position) > lock_on_range * 1.35:
			invalid = true
		if invalid:
			locked_target = _find_nearest_enemy()
			if locked_target != prev_target:
				lock_on_target_changed.emit(locked_target)
	elif locked_target != null:
		locked_target = null
		lock_on_target_changed.emit(null)


func _is_target_dead(node: Node) -> bool:
	return node.has_method("is_dead") and bool(node.call("is_dead"))


func _find_nearest_enemy() -> Node3D:
	var closest: Node3D = null
	var min_dist := lock_on_range
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node3D and not _is_target_dead(node):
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


func _wrap_limb_pivot(node_name: String, joint_pos: Vector3, pivot_suffix: String = "_pivot") -> Node3D:
	if not _visual_mesh:
		return null
	var target := _visual_mesh.find_child(node_name, true, false) as Node3D
	if not target or not target.get_parent():
		return null
	var parent_node := target.get_parent()
	var pivot := Node3D.new()
	pivot.name = node_name + pivot_suffix
	pivot.position = joint_pos
	parent_node.add_child(pivot)
	parent_node.remove_child(target)
	pivot.add_child(target)
	target.position -= joint_pos
	return pivot


func _setup_limb_pivots() -> void:
	_body_node = _visual_mesh.find_child("body", true, false) as Node3D
	_coat_node = _visual_mesh.find_child("coat", true, false) as Node3D
	_arm_l_pivot = _wrap_limb_pivot("arm_l", Vector3(-0.23, 1.33, 0.0))
	_arm_r_pivot = _wrap_limb_pivot("arm_r", Vector3(0.23, 1.33, 0.0))
	_leg_l_pivot = _wrap_limb_pivot("leg_l", Vector3(-0.12, 0.85, 0.0))
	_leg_r_pivot = _wrap_limb_pivot("leg_r", Vector3(0.12, 0.85, 0.0))
	_head_pivot = _wrap_limb_pivot("head", Vector3(0.0, 1.48, 0.0))

	var raw_weapon := _visual_mesh.find_child("weapon", true, false) as Node3D
	if not raw_weapon:
		raw_weapon = _visual_mesh.find_child("*weapon*", true, false) as Node3D
	if raw_weapon and _arm_r_pivot:
		# Parent sword under right-shoulder pivot with a wrist pivot at the right hand (0.30, 1.00, 0.23).
		var wrist := Node3D.new()
		wrist.name = "weapon_wrist_pivot"
		wrist.position = Vector3(0.07, -0.33, 0.23)
		_arm_r_pivot.add_child(wrist)
		if raw_weapon.get_parent():
			raw_weapon.get_parent().remove_child(raw_weapon)
		wrist.add_child(raw_weapon)
		raw_weapon.position = Vector3(-0.30, -1.00, -0.23)
		_weapon_node = wrist
	else:
		_weapon_node = raw_weapon


func _update_procedural_animation(delta: float) -> void:
	if not _visual_mesh:
		return
	_anim_time += delta

	var horiz_speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	var target_pos_y := 0.0
	var target_pitch := 0.0
	var target_yaw_twist := 0.0
	var target_roll := 0.0
	var target_scale := Vector3.ONE

	var arm_l_rot := Vector3(0.06, 0.0, 0.05)
	var arm_r_rot := Vector3(-0.10, 0.0, -0.08)
	var leg_l_rot := Vector3.ZERO
	var leg_r_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO
	var weapon_rot_offset := Vector3.ZERO

	match current_state:
		PlayerState.IDLE_RUN:
			if horiz_speed > 0.45:
				var stride_freq := clampf(horiz_speed * 1.15, 6.5, 14.0)
				var stride_amp := clampf(horiz_speed / move_speed, 0.25, 1.15)
				var phase := _anim_time * stride_freq
				var s := sin(phase)
				target_pos_y = absf(s) * 0.075 * stride_amp
				target_pitch = -clampf(horiz_speed / sprint_speed, 0.0, 1.0) * 0.16
				target_roll = s * 0.045 * stride_amp
				target_yaw_twist = s * 0.09 * stride_amp

				leg_l_rot = Vector3(s * 0.68 * stride_amp, 0.0, 0.0)
				leg_r_rot = Vector3(-s * 0.68 * stride_amp, 0.0, 0.0)
				arm_l_rot = Vector3(-s * 0.52 * stride_amp + 0.14, 0.0, 0.10)
				arm_r_rot = Vector3(s * 0.48 * stride_amp - 0.18, 0.0, -0.14)
				head_rot = Vector3(-target_pitch * 0.5, -target_yaw_twist * 0.6, 0.0)
			else:
				var breath := sin(_anim_time * 2.2)
				target_pos_y = breath * 0.020
				arm_l_rot = Vector3(0.08 + breath * 0.05, 0.0, 0.06)
				arm_r_rot = Vector3(-0.12 - breath * 0.04, 0.0, -0.08)
				head_rot = Vector3(breath * 0.03, sin(_anim_time * 0.85) * 0.08, 0.0)
		PlayerState.AIRBORNE:
			target_pitch = clampf(-_body.velocity.y * 0.025, -0.22, 0.22)
			target_scale = Vector3(0.96, 1.06, 0.96)
			leg_l_rot = Vector3(0.38, 0.0, 0.0)
			leg_r_rot = Vector3(-0.28, 0.0, 0.0)
			arm_l_rot = Vector3(-0.35, 0.0, 0.48)
			arm_r_rot = Vector3(-0.35, 0.0, -0.48)
		PlayerState.DODGING:
			target_pos_y = -0.14
			target_pitch = -0.32
			target_scale = Vector3(1.08, 0.84, 1.08)
			arm_l_rot = Vector3(-0.75, 0.0, 0.20)
			arm_r_rot = Vector3(-0.75, 0.0, -0.20)
			leg_l_rot = Vector3(0.45, 0.0, 0.0)
			leg_r_rot = Vector3(-0.55, 0.0, 0.0)
		PlayerState.ATTACKING:
			var t := 1.0 - clampf(_attack_recovery_timer / maxf(attack_recovery_duration, 0.01), 0.0, 1.0)
			var swing := sin(t * PI)
			var stride_run := 0.0
			if horiz_speed > 0.6:
				stride_run = sin(_anim_time * 10.5) * 0.42
			match _combo_step:
				1:
					# Wide forehand horizontal slash (right shoulder + torso twist)
					target_pitch = -0.18 * swing
					target_yaw_twist = lerpf(-0.35, 0.42, t)
					target_roll = -0.15 * swing
					arm_r_rot = Vector3(lerpf(-0.95, 1.15, t), lerpf(-0.85, 1.05, t), -0.55 * swing)
					arm_l_rot = Vector3(-0.45 * swing, 0.0, 0.25 * swing)
					leg_l_rot = Vector3(0.35 + stride_run, 0.0, 0.0)
					leg_r_rot = Vector3(-0.35 - stride_run, 0.0, 0.0)
					weapon_rot_offset = Vector3(0.55 * swing, 0.65 * (t - 0.5), 0.30 * swing)
				2:
					# Backhand reverse slash
					target_pitch = -0.20 * swing
					target_yaw_twist = lerpf(0.40, -0.42, t)
					target_roll = 0.16 * swing
					arm_r_rot = Vector3(lerpf(1.05, -0.85, t), lerpf(0.95, -0.95, t), 0.35 * swing)
					arm_l_rot = Vector3(0.35 * swing, 0.0, 0.22)
					leg_l_rot = Vector3(-0.35 + stride_run, 0.0, 0.0)
					leg_r_rot = Vector3(0.35 - stride_run, 0.0, 0.0)
					weapon_rot_offset = Vector3(0.60 * swing, -0.75 * (t - 0.5), -0.35 * swing)
				3:
					# Rising diagonal uppercut
					target_pitch = -0.12 * swing
					target_yaw_twist = lerpf(-0.25, 0.30, t)
					arm_r_rot = Vector3(lerpf(1.15, -1.55, t), lerpf(0.45, -0.55, t), -0.35 * swing)
					arm_l_rot = Vector3(-0.55 * swing, 0.0, 0.32)
					leg_l_rot = Vector3(0.42 + stride_run, 0.0, 0.0)
					leg_r_rot = Vector3(-0.42 - stride_run, 0.0, 0.0)
					weapon_rot_offset = Vector3(-0.65 * swing, 0.35 * swing, 0.15 * swing)
				_:
					# Overhead finisher slam
					target_pos_y = 0.12 * swing
					target_pitch = lerpf(0.18, -0.36, t)
					target_scale = Vector3(1.06, 0.94, 1.06)
					arm_r_rot = Vector3(lerpf(-2.15, 1.35, t), 0.0, -0.15)
					arm_l_rot = Vector3(lerpf(-1.20, 0.55, t), 0.0, 0.25)
					leg_l_rot = Vector3(0.50 + stride_run, 0.0, 0.0)
					leg_r_rot = Vector3(-0.45 - stride_run, 0.0, 0.0)
					weapon_rot_offset = Vector3(0.85 * swing, 0.0, 0.0)
		PlayerState.STAGGERED:
			target_pitch = 0.26
			target_scale = Vector3(1.06, 0.92, 1.06)
			arm_l_rot = Vector3(-0.45, 0.0, 0.45)
			arm_r_rot = Vector3(-0.45, 0.0, -0.45)
			head_rot = Vector3(-0.25, 0.0, 0.0)
		PlayerState.DEAD:
			target_pos_y = -0.55
			target_pitch = 1.25

	if _hit_flash_timer > 0.0:
		target_scale *= 1.04

	var anim_t := clampf(18.0 * delta, 0.0, 1.0)
	_visual_mesh.position.y = lerpf(_visual_mesh.position.y, target_pos_y, anim_t)
	_visual_mesh.rotation.x = lerpf(_visual_mesh.rotation.x, target_pitch, anim_t)
	_visual_mesh.rotation.z = lerpf(_visual_mesh.rotation.z, target_roll, anim_t)
	_visual_mesh.scale = _visual_mesh.scale.lerp(target_scale, anim_t)

	if _body_node:
		_body_node.rotation.y = lerpf(_body_node.rotation.y, target_yaw_twist, anim_t)
	if _coat_node:
		_coat_node.rotation.y = lerpf(_coat_node.rotation.y, target_yaw_twist * 0.85, anim_t)
	if _arm_l_pivot:
		_arm_l_pivot.rotation = _arm_l_pivot.rotation.lerp(arm_l_rot, anim_t)
	if _arm_r_pivot:
		_arm_r_pivot.rotation = _arm_r_pivot.rotation.lerp(arm_r_rot, anim_t)
	if _leg_l_pivot:
		_leg_l_pivot.rotation = _leg_l_pivot.rotation.lerp(leg_l_rot, anim_t)
	if _leg_r_pivot:
		_leg_r_pivot.rotation = _leg_r_pivot.rotation.lerp(leg_r_rot, anim_t)
	if _head_pivot:
		_head_pivot.rotation = _head_pivot.rotation.lerp(head_rot, anim_t)
	if _weapon_node:
		_weapon_node.rotation = _weapon_node.rotation.lerp(_weapon_base_rot + weapon_rot_offset, anim_t)


func _update_yamagh_companion(delta: float) -> void:
	if not _yamagh_node or not _body:
		return
	var curse_mult := 1.6 if _is_yamagh_curse_active else 1.0
	_yamagh_time += delta * curse_mult

	var ref_basis := _visual_mesh.global_transform.basis if _visual_mesh else _body.global_transform.basis
	var orbit_angle := _yamagh_time * 1.45
	var local_offset := Vector3(
		0.95 + cos(orbit_angle) * 0.28,
		1.55 + sin(_yamagh_time * 2.6) * 0.16,
		0.55 + sin(orbit_angle) * 0.28
	)
	if _is_yamagh_curse_active:
		local_offset.x *= 0.85
		local_offset.y += 0.22

	var target_world := _body.global_position + (ref_basis * local_offset)
	var follow_t := 1.0 - exp(-7.5 * delta)
	_yamagh_world_pos = _yamagh_world_pos.lerp(target_world, follow_t)
	_yamagh_node.global_position = _yamagh_world_pos

	# Face same direction as Francisco or locked enemy
	var look_dir := -ref_basis.z
	if locked_target and is_instance_valid(locked_target):
		look_dir = locked_target.global_position - _yamagh_node.global_position
	look_dir.y = 0.0
	if look_dir.length_squared() > 0.01:
		var yaw := atan2(-look_dir.x, -look_dir.z)
		_yamagh_node.rotation.y = lerp_angle(_yamagh_node.rotation.y, yaw, clampf(8.0 * delta, 0.0, 1.0))

	if _yamagh_light:
		var pulse := 0.5 + 0.5 * sin(_yamagh_time * 3.8)
		var target_energy := (2.2 + 0.9 * pulse) if _is_yamagh_curse_active else (1.05 + 0.3 * pulse)
		var target_color := Color(0.98, 0.22, 0.18) if _is_yamagh_curse_active else Color(0.86, 0.48, 0.22)
		_yamagh_light.light_energy = lerpf(_yamagh_light.light_energy, target_energy, clampf(6.0 * delta, 0.0, 1.0))
		_yamagh_light.light_color = _yamagh_light.light_color.lerp(target_color, clampf(6.0 * delta, 0.0, 1.0))
