extends CanvasLayer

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

var _banner_timer: float = 0.0


func _ready() -> void:
	add_to_group("gameplay_hud")
	if interact_prompt:
		interact_prompt.visible = false
	if banner_label:
		banner_label.visible = false
	if combo_label:
		combo_label.visible = false
	if boss_health_container:
		boss_health_container.visible = false

	var prog: Variant = get_node_or_null("/root/GameProgression")
	if prog and prog.has_signal("progression_updated"):
		if not prog.is_connected("progression_updated", _refresh):
			prog.connect("progression_updated", _refresh)
		_refresh()


func _exit_tree() -> void:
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


func hide_interact_prompt() -> void:
	if interact_prompt:
		interact_prompt.visible = false


func show_banner(text: String, duration: float = 4.0) -> void:
	if banner_label:
		if duration <= 0.0 or text.is_empty():
			banner_label.visible = false
			_banner_timer = 0.0
			return
		banner_label.text = text
		banner_label.visible = true
		_banner_timer = duration
