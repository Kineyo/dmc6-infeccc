class_name BossBase
extends EnemyBase

@export_group("Solomonic Boss Settings")
@export var boss_display_name: String = "Rey Bael"
@export var level_controller_path: NodePath
@export var phase_two_hp_ratio: float = 0.5
@export var phase_two_speed_mult: float = 1.25
@export var phase_two_cooldown_mult: float = 0.72

var _boss_hud_active: bool = false
var _attack_pattern_index: int = 0
var _is_phase_two: bool = false


func _on_enemy_ready() -> void:
	enemy_name = boss_display_name
	if poise_threshold <= 0:
		poise_threshold = 45
	if coin_reward < 100:
		coin_reward = 150


func _enter_chase(player: Node3D) -> void:
	super._enter_chase(player)
	_show_boss_hud()


func _show_boss_hud() -> void:
	if _boss_hud_active or current_state == AIState.DEAD:
		return
	_boss_hud_active = true
	get_tree().call_group("gameplay_hud", "show_boss_health", boss_display_name, current_hp, max_hp)


func _on_damaged(_amount: int) -> void:
	if _boss_hud_active:
		get_tree().call_group("gameplay_hud", "update_boss_health", current_hp, max_hp)
	if current_hp <= 0:
		return
	if not _boss_hud_active:
		_show_boss_hud()

	if not _is_phase_two and float(current_hp) <= float(max_hp) * phase_two_hp_ratio:
		_is_phase_two = true
		get_tree().call_group("gameplay_hud", "show_banner", "¡%s desata su poder salomónico!" % boss_display_name, 3.0)


func _begin_telegraph(dir: Vector3) -> void:
	_attack_pattern_index = (_attack_pattern_index + 1) % 3
	super._begin_telegraph(dir)


func _get_chase_speed() -> float:
	return move_speed * (phase_two_speed_mult if _is_phase_two else 1.0)


func _get_telegraph_duration() -> float:
	var base := telegraph_duration
	match _attack_pattern_index:
		0:
			base *= 0.9
		1:
			base *= 1.15
		2:
			base *= 1.35
	return base * (0.85 if _is_phase_two else 1.0)


func _get_attack_duration() -> float:
	match _attack_pattern_index:
		1:
			return attack_duration * 1.25
		2:
			return attack_duration * 1.35
		_:
			return attack_duration


func _get_attack_lunge_speed() -> float:
	match _attack_pattern_index:
		1:
			return attack_lunge_speed * 1.45
		2:
			return attack_lunge_speed * 0.75
		_:
			return attack_lunge_speed


func _get_attack_damage() -> int:
	var dmg := attack_damage
	match _attack_pattern_index:
		1:
			dmg = int(round(float(attack_damage) * 1.15))
		2:
			dmg = int(round(float(attack_damage) * 1.4))
	return maxi(dmg, 1)


func _get_attack_cooldown() -> float:
	var cd := attack_cooldown
	if _attack_pattern_index == 2:
		cd *= 1.2
	return cd * (phase_two_cooldown_mult if _is_phase_two else 1.0)


func _on_died() -> void:
	get_tree().call_group("gameplay_hud", "hide_boss_health")

	var ctrl: Node = get_node_or_null(level_controller_path) if not level_controller_path.is_empty() else null
	if not ctrl or not ctrl.has_method("mark_boss_defeated"):
		var current_scene := get_tree().current_scene
		if current_scene and current_scene.has_method("mark_boss_defeated"):
			ctrl = current_scene

	if ctrl and ctrl.has_method("mark_boss_defeated"):
		ctrl.call("mark_boss_defeated")
