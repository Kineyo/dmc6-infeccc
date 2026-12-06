class_name CameraOrbit3Quarter
extends Node3D

@export_group("3/4 Perspective")
@export var pitch_deg: float = -38.0
@export var yaw_deg: float = 35.0
@export var min_pitch_deg: float = -52.0
@export var max_pitch_deg: float = -24.0
@export var spring_length: float = 10.5
@export var camera_fov: float = 48.0
@export var pivot_offset: Vector3 = Vector3(0.0, 1.45, 0.0)

@export_group("Damping & Mouse Orbit")
@export var sensitivity: float = 0.0020
@export var follow_damping: float = 9.0
@export var rotation_damping: float = 12.0
@export var allow_mouse_pitch: bool = true

@export_group("Lock-On Framing")
@export var lock_on_focus_weight: float = 0.24
@export var lock_on_max_offset: float = 3.2
@export var lock_on_yaw_assist: float = 2.5
@export var lock_on_extra_distance: float = 1.6

@onready var spring_arm: SpringArm3D = get_node_or_null("SpringArm3D")
@onready var camera: Camera3D = get_node_or_null("SpringArm3D/Camera3D")

const SETTINGS_PATH: String = "user://mirror_settings.cfg"

var _follow_target: Node3D
var _locked_target: Node3D
var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _camera_sensitivity_mult: float = 1.0
var _camera_touch_id: int = -1
var _skip_next_mouse_motion: bool = false


func _ready() -> void:
	add_to_group("camera_orbit")
	reload_settings()

	_follow_target = get_parent() as Node3D
	_target_yaw = deg_to_rad(yaw_deg)
	_target_pitch = deg_to_rad(clampf(pitch_deg, min_pitch_deg, max_pitch_deg))

	top_level = true
	if _follow_target:
		global_position = _follow_target.global_position + pivot_offset
		var core := _follow_target.get_node_or_null("CoreSystem")
		if core and core.has_signal("lock_on_target_changed"):
			core.lock_on_target_changed.connect(set_locked_target)

	rotation = Vector3(_target_pitch, _target_yaw, 0.0)

	if spring_arm:
		spring_arm.spring_length = spring_length
		spring_arm.collision_mask = 1
	if camera:
		camera.fov = camera_fov

	if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
		_skip_next_mouse_motion = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func reload_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_camera_sensitivity_mult = clampf(float(cfg.get_value("controls", "camera_sensitivity", 1.0)), 0.05, 2.5)
	else:
		_camera_sensitivity_mult = 1.0


func set_locked_target(target: Node3D) -> void:
	_locked_target = target


func _is_hub_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("hub_ui"):
		if node.has_method("is_modal_open") and bool(node.call("is_modal_open")):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if _is_hub_modal_open() or get_tree().paused:
		_camera_touch_id = -1
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _camera_touch_id == -1:
				var vp_w := get_viewport().get_visible_rect().size.x
				if touch.position.x >= vp_w * 0.5:
					_camera_touch_id = touch.index
		elif touch.index == _camera_touch_id:
			_camera_touch_id = -1
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _camera_touch_id:
			var touch_sens := sensitivity * 1.4 * _camera_sensitivity_mult
			_target_yaw -= drag.relative.x * touch_sens
			if allow_mouse_pitch:
				_target_pitch = clampf(
					_target_pitch - drag.relative.y * touch_sens,
					deg_to_rad(min_pitch_deg),
					deg_to_rad(max_pitch_deg)
				)
		return

	if not OS.has_feature("mobile") and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == -1:
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_skip_next_mouse_motion = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		if mm.device == -1:
			return
		if _skip_next_mouse_motion:
			_skip_next_mouse_motion = false
			return
		# Clamp single-frame pointer-warp spikes on X11 / Wayland / xwayland-satellite.
		var rel := mm.relative.limit_length(85.0)
		var mouse_sens := sensitivity * _camera_sensitivity_mult
		_target_yaw -= rel.x * mouse_sens
		if allow_mouse_pitch:
			_target_pitch = clampf(
				_target_pitch - rel.y * mouse_sens,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)


func _physics_process(delta: float) -> void:
	if not _follow_target or not is_instance_valid(_follow_target):
		return

	var desired_pos := _follow_target.global_position + pivot_offset
	var desired_length := spring_length

	if _locked_target and is_instance_valid(_locked_target):
		var to_enemy := _locked_target.global_position - _follow_target.global_position
		var flat_dir := Vector3(to_enemy.x, 0.0, to_enemy.z)
		var dist := flat_dir.length()
		if dist > 0.1:
			var clamped_shift := flat_dir.normalized() * minf(dist * lock_on_focus_weight, lock_on_max_offset)
			desired_pos += clamped_shift
			desired_pos.y += clampf(to_enemy.y * 0.18, -0.6, 1.4)

			# Gentle yaw bias to keep enemy and Francisco comfortably framed in 3/4 view
			var ideal_yaw := atan2(-flat_dir.x, -flat_dir.z) + deg_to_rad(18.0)
			_target_yaw = lerp_angle(_target_yaw, ideal_yaw, clampf(lock_on_yaw_assist * delta, 0.0, 1.0))
			desired_length += clampf(dist * 0.12, 0.0, lock_on_extra_distance)

	var pos_t := 1.0 - exp(-follow_damping * delta)
	var rot_t := 1.0 - exp(-rotation_damping * delta)

	global_position = global_position.lerp(desired_pos, pos_t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, rot_t)
	rotation.x = lerpf(rotation.x, _target_pitch, rot_t)

	if spring_arm:
		spring_arm.spring_length = lerpf(spring_arm.spring_length, desired_length, pos_t)
