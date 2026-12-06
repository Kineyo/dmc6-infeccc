class_name EnemyBase
extends CharacterBody3D

signal damaged(new_hp: int, max_hp: int)
signal died(enemy: EnemyBase)

enum AIState {
	IDLE,
	PATROL,
	CHASE,
	TELEGRAPH,
	ATTACK,
	STAGGER,
	DEAD
}

@export_group("Identity & Rewards")
@export var enemy_name: String = "Sectario"
@export var max_hp: int = 50
@export var coin_reward: int = 20

@export_group("Movement & AI")
@export var move_speed: float = 4.2
@export var patrol_speed: float = 2.0
@export var patrol_radius: float = 4.5
@export var detection_range: float = 16.0
@export var lose_interest_range: float = 24.0
@export var turn_speed: float = 9.0
@export var gravity_scale: float = 2.4

@export_group("Combat")
@export var attack_range: float = 2.3
@export var attack_damage: int = 12
@export var attack_knockback: float = 6.5
@export var telegraph_duration: float = 0.55
@export var attack_duration: float = 0.34
@export var attack_lunge_speed: float = 7.5
@export var attack_cooldown: float = 1.15
@export var stagger_duration: float = 0.28
@export var poise_threshold: int = 0

var current_state: AIState = AIState.IDLE
var current_hp: int = 50

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _spawn_origin: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _poise_damage_accum: int = 0
var _anim_time: float = 0.0
var _hit_player_this_attack: bool = false
var _attack_dir: Vector3 = Vector3.FORWARD

var _visual_mesh: Node3D
var _weapon_node: Node3D
var _weapon_base_rot: Vector3 = Vector3.ZERO
var _arm_l_pivot: Node3D
var _arm_r_pivot: Node3D
var _leg_l_pivot: Node3D
var _leg_r_pivot: Node3D
var _legs_pivot: Node3D
var _head_pivot: Node3D
var _body_node: Node3D
var _hurtbox: Area3D
var _attack_hitbox: Area3D
var _body_shape: CollisionShape3D

var _mesh_instances: Array[MeshInstance3D] = []
var _original_overrides: Dictionary = {}
var _flash_material: StandardMaterial3D
var _telegraph_material: StandardMaterial3D


func _ready() -> void:
	current_hp = max_hp
	_spawn_origin = global_position
	_patrol_target = _spawn_origin
	add_to_group("enemies")

	# Enforce Layer 3 (4) Enemy/Boss body, Mask 7 (World 1 + Player 2 + Enemy 4)
	collision_layer = 4
	collision_mask = 7

	_visual_mesh = get_node_or_null("VisualMesh")
	_hurtbox = get_node_or_null("Hurtbox")
	_attack_hitbox = get_node_or_null("VisualMesh/AttackHitbox")
	if not _attack_hitbox:
		_attack_hitbox = get_node_or_null("AttackHitbox")
	_body_shape = get_node_or_null("CollisionShape3D")

	if _visual_mesh:
		_setup_enemy_pivots()
		if _weapon_node:
			_weapon_base_rot = _weapon_node.rotation
		_collect_mesh_instances(_visual_mesh)

	if _hurtbox:
		# Layer 5 (16) Enemy/Boss Hurtbox, Mask 8 (Player WeaponHitbox)
		_hurtbox.collision_layer = 16
		_hurtbox.collision_mask = 8

	if _attack_hitbox:
		# Layer 6 (32) Enemy/Boss AttackHitbox, Mask 64 (Player Hurtbox)
		_attack_hitbox.collision_layer = 32
		_attack_hitbox.collision_mask = 64
		_attack_hitbox.monitoring = false
		if not _attack_hitbox.area_entered.is_connected(_on_attack_hitbox_area_entered):
			_attack_hitbox.area_entered.connect(_on_attack_hitbox_area_entered)

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.35, 0.28)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 0.45, 0.35)
	_flash_material.emission_energy_multiplier = 2.4

	_telegraph_material = StandardMaterial3D.new()
	_telegraph_material.albedo_color = Color(0.95, 0.25, 0.18)
	_telegraph_material.emission_enabled = true
	_telegraph_material.emission = Color(0.95, 0.2, 0.12)
	_telegraph_material.emission_energy_multiplier = 1.4

	_state_timer = randf_range(0.6, 1.8)
	_on_enemy_ready()


func _on_enemy_ready() -> void:
	pass


func is_dead() -> bool:
	return current_state == AIState.DEAD


func _physics_process(delta: float) -> void:
	_anim_time += delta
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer -= delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			if current_state == AIState.TELEGRAPH:
				_apply_material_override(_telegraph_material)
			else:
				_restore_materials()

	_apply_gravity(delta)

	match current_state:
		AIState.IDLE:
			_process_idle(delta)
		AIState.PATROL:
			_process_patrol(delta)
		AIState.CHASE:
			_process_chase(delta)
		AIState.TELEGRAPH:
			_process_telegraph(delta)
		AIState.ATTACK:
			_process_attack(delta)
		AIState.STAGGER:
			_process_stagger(delta)
		AIState.DEAD:
			_process_dead(delta)

	move_and_slide()
	_update_procedural_visuals(delta)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * gravity_scale * delta


func _get_player_body() -> Node3D:
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Node3D and is_instance_valid(p):
			return p
	return null


func _is_player_alive(player: Node3D) -> bool:
	if not player:
		return false
	var core := player.get_node_or_null("CoreSystem") as MirrorCoreSystem
	if core:
		return core.current_state != MirrorCoreSystem.PlayerState.DEAD
	return true


func _process_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)

	var player := _get_player_body()
	if _is_player_alive(player) and global_position.distance_to(player.global_position) <= detection_range:
		_enter_chase(player)
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_pick_patrol_point()
		current_state = AIState.PATROL
		_state_timer = randf_range(2.2, 4.0)


func _process_patrol(delta: float) -> void:
	var player := _get_player_body()
	if _is_player_alive(player) and global_position.distance_to(player.global_position) <= detection_range:
		_enter_chase(player)
		return

	var to_pt := _patrol_target - global_position
	to_pt.y = 0.0
	_state_timer -= delta
	if to_pt.length() < 0.65 or _state_timer <= 0.0:
		current_state = AIState.IDLE
		_state_timer = randf_range(1.0, 2.4)
		return

	var dir := to_pt.normalized()
	velocity.x = move_toward(velocity.x, dir.x * patrol_speed, 14.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * patrol_speed, 14.0 * delta)
	_rotate_toward(dir, delta)


func _process_chase(delta: float) -> void:
	var player := _get_player_body()
	if not _is_player_alive(player):
		current_state = AIState.IDLE
		_state_timer = 1.2
		return

	var to_player := player.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat.length()

	if dist > lose_interest_range:
		current_state = AIState.PATROL
		_pick_patrol_point()
		_state_timer = 3.0
		return

	if dist <= attack_range and _attack_cooldown_timer <= 0.0:
		var atk_dir := (flat / dist) if dist > 0.05 else -global_transform.basis.z.normalized()
		_begin_telegraph(atk_dir)
		return

	if dist > 0.05:
		var dir := flat / dist
		_rotate_toward(dir, delta)
		if dist > attack_range * 0.8:
			var spd := _get_chase_speed()
			velocity.x = move_toward(velocity.x, dir.x * spd, 18.0 * delta)
			velocity.z = move_toward(velocity.z, dir.z * spd, 18.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)


func _get_chase_speed() -> float:
	return move_speed


func _enter_chase(_player: Node3D) -> void:
	current_state = AIState.CHASE


func _begin_telegraph(dir: Vector3) -> void:
	current_state = AIState.TELEGRAPH
	_attack_dir = dir.normalized()
	_state_timer = _get_telegraph_duration()
	if _attack_hitbox:
		_attack_hitbox.monitoring = false
	_apply_material_override(_telegraph_material)


func _get_telegraph_duration() -> float:
	return telegraph_duration


func _process_telegraph(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)

	var player := _get_player_body()
	if _is_player_alive(player) and _state_timer > _get_telegraph_duration() * 0.35:
		var flat := player.global_position - global_position
		flat.y = 0.0
		if flat.length_squared() > 0.01:
			_attack_dir = flat.normalized()
			_rotate_toward(_attack_dir, delta * 1.3)

	_state_timer -= delta
	if _state_timer <= 0.0:
		_begin_attack()


func _begin_attack() -> void:
	current_state = AIState.ATTACK
	_state_timer = _get_attack_duration()
	_hit_player_this_attack = false
	if _hit_flash_timer <= 0.0:
		_restore_materials()
	var lunge := _get_attack_lunge_speed()
	velocity.x = _attack_dir.x * lunge
	velocity.z = _attack_dir.z * lunge
	if _attack_hitbox:
		_attack_hitbox.monitoring = true
		for area: Area3D in _attack_hitbox.get_overlapping_areas():
			_on_attack_hitbox_area_entered(area)


func _get_attack_duration() -> float:
	return attack_duration


func _get_attack_lunge_speed() -> float:
	return attack_lunge_speed


func _get_attack_cooldown() -> float:
	return attack_cooldown


func _get_attack_damage() -> int:
	return attack_damage


func _process_attack(delta: float) -> void:
	_state_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
	if _state_timer <= 0.0:
		if _attack_hitbox:
			_attack_hitbox.monitoring = false
		_attack_cooldown_timer = _get_attack_cooldown()
		current_state = AIState.CHASE


func _process_stagger(delta: float) -> void:
	_state_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
	if _state_timer <= 0.0:
		current_state = AIState.CHASE


func _process_dead(delta: float) -> void:
	_state_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
	if _state_timer <= 0.0:
		queue_free()


func take_damage(amount: int, knockback: Vector3 = Vector3.ZERO) -> void:
	if current_state == AIState.DEAD:
		return

	var dmg := maxi(amount, 1)
	current_hp = maxi(current_hp - dmg, 0)
	_hit_flash_timer = 0.14
	_apply_material_override(_flash_material)
	damaged.emit(current_hp, max_hp)
	_on_damaged(dmg)

	var kb_scale := 0.35 if poise_threshold > 0 else 1.0
	if knockback.length_squared() > 0.001:
		velocity.x = knockback.x * kb_scale
		velocity.z = knockback.z * kb_scale
		velocity.y = maxf(velocity.y, knockback.y * kb_scale)

	if current_hp <= 0:
		_die()
		return

	if poise_threshold <= 0:
		if _attack_hitbox:
			_attack_hitbox.monitoring = false
		current_state = AIState.STAGGER
		_state_timer = stagger_duration
	else:
		_poise_damage_accum += dmg
		if _poise_damage_accum >= poise_threshold:
			_poise_damage_accum = 0
			if _attack_hitbox:
				_attack_hitbox.monitoring = false
			current_state = AIState.STAGGER
			_state_timer = stagger_duration * 0.8


func _on_damaged(_amount: int) -> void:
	pass


func _die() -> void:
	current_state = AIState.DEAD
	_state_timer = 0.75
	_hit_flash_timer = 0.0
	_restore_materials()
	if _attack_hitbox:
		_attack_hitbox.monitoring = false
	if _hurtbox:
		_hurtbox.set_deferred("monitoring", false)
		_hurtbox.set_deferred("monitorable", false)
	if _body_shape:
		_body_shape.set_deferred("disabled", true)
	remove_from_group("enemies")

	var prog := get_node_or_null("/root/GameProgression")
	if prog and coin_reward > 0 and prog.has_method("add_money"):
		prog.call("add_money", coin_reward)

	_on_died()
	died.emit(self)


func _on_died() -> void:
	pass


func _on_attack_hitbox_area_entered(area: Area3D) -> void:
	if current_state != AIState.ATTACK or _hit_player_this_attack or not area:
		return

	var receiver: Object = null
	if area.has_meta("damage_receiver"):
		receiver = area.get_meta("damage_receiver")
	elif area.get_parent():
		var core := area.get_parent().get_node_or_null("CoreSystem")
		if core and core.has_method("take_damage"):
			receiver = core
		elif area.get_parent().has_method("take_damage"):
			receiver = area.get_parent()

	if receiver and receiver.has_method("take_damage"):
		_hit_player_this_attack = true
		var kb := _attack_dir * attack_knockback + Vector3(0.0, 2.0, 0.0)
		receiver.call("take_damage", _get_attack_damage(), kb)


func _pick_patrol_point() -> void:
	var angle := randf() * TAU
	var dist := randf_range(minf(1.5, patrol_radius), patrol_radius)
	_patrol_target = _spawn_origin + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


func _rotate_toward(dir: Vector3, delta: float) -> void:
	var target_yaw := atan2(-dir.x, -dir.z)
	if _visual_mesh:
		_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, target_yaw, turn_speed * delta)
	else:
		rotation.y = lerp_angle(rotation.y, target_yaw, turn_speed * delta)


func _wrap_enemy_pivot(node_name: String, joint_pos: Vector3) -> Node3D:
	if not _visual_mesh:
		return null
	var target := _visual_mesh.find_child(node_name, true, false) as Node3D
	if not target or not target.get_parent():
		return null
	var parent_node := target.get_parent()
	var pivot := Node3D.new()
	pivot.name = node_name + "_pivot"
	pivot.position = joint_pos
	parent_node.add_child(pivot)
	parent_node.remove_child(target)
	pivot.add_child(target)
	target.position -= joint_pos
	return pivot


func _setup_enemy_pivots() -> void:
	_body_node = _visual_mesh.find_child("body", true, false) as Node3D
	_arm_l_pivot = _wrap_enemy_pivot("arm_l", Vector3(-0.24, 1.38, 0.0))
	_arm_r_pivot = _wrap_enemy_pivot("arm_r", Vector3(0.24, 1.38, 0.0))
	_leg_l_pivot = _wrap_enemy_pivot("leg_l", Vector3(-0.13, 0.72, 0.0))
	_leg_r_pivot = _wrap_enemy_pivot("leg_r", Vector3(0.13, 0.72, 0.0))
	_legs_pivot = _wrap_enemy_pivot("legs", Vector3(0.0, 0.55, 0.0))

	for head_name: String in ["head", "crown", "horns"]:
		_head_pivot = _wrap_enemy_pivot(head_name, Vector3(0.0, 1.48, 0.0))
		if _head_pivot:
			break

	var raw_weapon := _visual_mesh.find_child("weapon", true, false) as Node3D
	if not raw_weapon:
		raw_weapon = _visual_mesh.find_child("*weapon*", true, false) as Node3D
	if raw_weapon and _arm_r_pivot:
		var hand_pivot := Node3D.new()
		hand_pivot.name = "weapon_hand_pivot"
		hand_pivot.position = Vector3(0.11, -0.34, -0.28)
		_arm_r_pivot.add_child(hand_pivot)
		if raw_weapon.get_parent():
			raw_weapon.get_parent().remove_child(raw_weapon)
		hand_pivot.add_child(raw_weapon)
		raw_weapon.position = Vector3(-0.35, -1.04, 0.28)
		_weapon_node = hand_pivot
	elif raw_weapon:
		_weapon_node = _wrap_enemy_pivot(raw_weapon.name, Vector3(0.35, 1.35, 0.0))


func _update_procedural_visuals(delta: float) -> void:
	if not _visual_mesh:
		return

	var pos_y := 0.0
	var pitch := 0.0
	var yaw_twist := 0.0
	var roll := 0.0
	var target_scale := Vector3.ONE
	var weapon_rot_offset := Vector3.ZERO
	var arm_l_rot := Vector3.ZERO
	var arm_r_rot := Vector3.ZERO
	var leg_l_rot := Vector3.ZERO
	var leg_r_rot := Vector3.ZERO
	var legs_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO
	var horiz_speed := Vector2(velocity.x, velocity.z).length()

	match current_state:
		AIState.IDLE:
			var breath := sin(_anim_time * 2.1)
			pos_y = breath * 0.025
			arm_l_rot = Vector3(breath * 0.06, 0.0, 0.04)
			arm_r_rot = Vector3(-breath * 0.06, 0.0, -0.04)
			head_rot = Vector3(breath * 0.04, sin(_anim_time * 0.9) * 0.08, 0.0)
		AIState.PATROL, AIState.CHASE:
			var freq := clampf(horiz_speed * 1.45, 5.5, 13.0)
			var s := sin(_anim_time * freq)
			var amp := clampf(horiz_speed / maxf(move_speed, 0.1), 0.35, 1.15)
			pos_y = absf(s) * 0.075 * amp
			pitch = -0.11 * amp
			roll = s * 0.055 * amp
			yaw_twist = s * 0.10 * amp
			leg_l_rot = Vector3(s * 0.62 * amp, 0.0, 0.0)
			leg_r_rot = Vector3(-s * 0.62 * amp, 0.0, 0.0)
			legs_rot = Vector3(s * 0.38 * amp, 0.0, 0.0)
			arm_l_rot = Vector3(-s * 0.48 * amp, 0.0, 0.08)
			arm_r_rot = Vector3(s * 0.45 * amp, 0.0, -0.08)
			head_rot = Vector3(-pitch * 0.4, -yaw_twist * 0.5, 0.0)
		AIState.TELEGRAPH:
			pos_y = -0.08
			pitch = 0.24
			yaw_twist = -0.25
			target_scale = Vector3(1.06, 0.92, 1.06)
			arm_r_rot = Vector3(-1.35, -0.35, -0.25)
			arm_l_rot = Vector3(0.45, 0.0, 0.30)
			head_rot = Vector3(-0.18, 0.15, 0.0)
			weapon_rot_offset = Vector3(-0.65, 0.20, 0.0)
		AIState.ATTACK:
			pos_y = 0.04
			pitch = -0.28
			yaw_twist = 0.32
			target_scale = Vector3(0.96, 1.05, 1.06)
			arm_r_rot = Vector3(1.25, 0.45, 0.20)
			arm_l_rot = Vector3(-0.65, 0.0, 0.25)
			leg_l_rot = Vector3(0.35, 0.0, 0.0)
			leg_r_rot = Vector3(-0.35, 0.0, 0.0)
			weapon_rot_offset = Vector3(0.85, -0.30, 0.0)
		AIState.STAGGER:
			pitch = 0.32
			target_scale = Vector3(1.08, 0.9, 1.08)
			arm_l_rot = Vector3(-0.4, 0.0, 0.4)
			arm_r_rot = Vector3(-0.4, 0.0, -0.4)
			head_rot = Vector3(-0.25, 0.0, 0.0)
		AIState.DEAD:
			pos_y = -0.45
			pitch = 1.35

	var t := clampf(15.0 * delta, 0.0, 1.0)
	_visual_mesh.position.y = lerpf(_visual_mesh.position.y, pos_y, t)
	_visual_mesh.rotation.x = lerpf(_visual_mesh.rotation.x, pitch, t)
	_visual_mesh.rotation.z = lerpf(_visual_mesh.rotation.z, roll, t)
	_visual_mesh.scale = _visual_mesh.scale.lerp(target_scale, t)

	if _body_node:
		_body_node.rotation.y = lerpf(_body_node.rotation.y, yaw_twist, t)
	if _arm_l_pivot:
		_arm_l_pivot.rotation = _arm_l_pivot.rotation.lerp(arm_l_rot, t)
	if _arm_r_pivot:
		_arm_r_pivot.rotation = _arm_r_pivot.rotation.lerp(arm_r_rot, t)
	if _leg_l_pivot:
		_leg_l_pivot.rotation = _leg_l_pivot.rotation.lerp(leg_l_rot, t)
	if _leg_r_pivot:
		_leg_r_pivot.rotation = _leg_r_pivot.rotation.lerp(leg_r_rot, t)
	if _legs_pivot:
		_legs_pivot.rotation = _legs_pivot.rotation.lerp(legs_rot, t)
	if _head_pivot:
		_head_pivot.rotation = _head_pivot.rotation.lerp(head_rot, t)
	if _weapon_node:
		_weapon_node.rotation = _weapon_node.rotation.lerp(_weapon_base_rot + weapon_rot_offset, t)


func _collect_mesh_instances(root: Node) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			_mesh_instances.append(mi)
			_original_overrides[mi] = mi.material_override
		if child.get_child_count() > 0:
			_collect_mesh_instances(child)


func _apply_material_override(mat: Material) -> void:
	for mi in _mesh_instances:
		if is_instance_valid(mi):
			mi.material_override = mat


func _restore_materials() -> void:
	for mi in _mesh_instances:
		if is_instance_valid(mi):
			mi.material_override = _original_overrides.get(mi, null)
