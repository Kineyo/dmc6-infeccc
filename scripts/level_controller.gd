class_name LevelController
extends Node3D

@export var level_id: int = 1
@export var demon_king_name: String = "Bael"
@export var town_hub_path: String = "res://scenes/levels/town_hub.tscn"
@export var require_boss_for_portal: bool = false
@export var lore_pedestal_path: NodePath
@export var return_portal_path: NodePath

var _boss_defeated: bool = false


func _ready() -> void:
	var prog: Variant = get_node_or_null("/root/GameProgression")
	if prog:
		if _is_level_already_completed(prog):
			_boss_defeated = true
			prog.set("current_objective", "Dominio de %s purificado. Usa el Portal de Regreso o explora." % demon_king_name)
		else:
			prog.set("current_objective", "Derrota al Rey Demonio %s y recoge el fragmento de lore." % demon_king_name)
		if prog.has_signal("progression_updated"):
			prog.emit_signal("progression_updated")

	_wire_lore_pedestal()
	_refresh_return_portal_visuals()


func _is_level_already_completed(prog: Variant) -> bool:
	var lvls: Variant = prog.get("levels")
	if not (lvls is Array):
		return false
	for lvl in lvls:
		if lvl is Dictionary and int(lvl.get("id", -1)) == level_id:
			return bool(lvl.get("completed", false))
	return false


func _wire_lore_pedestal() -> void:
	if lore_pedestal_path.is_empty():
		return
	var pedestal := get_node_or_null(lore_pedestal_path) as NPCInteractable
	if pedestal and not pedestal.interacted.is_connected(_on_lore_pedestal_interacted):
		pedestal.interacted.connect(_on_lore_pedestal_interacted)


func _on_lore_pedestal_interacted(_actor: Node) -> void:
	if _boss_defeated:
		get_tree().call_group("gameplay_hud", "show_banner", "Crónica de %s archivada en tu grimorio." % demon_king_name, 3.5)
	else:
		get_tree().call_group("gameplay_hud", "show_banner", "Sello salomónico activo: derrota a %s para purificarlo." % demon_king_name, 3.5)


func _refresh_return_portal_visuals() -> void:
	if return_portal_path.is_empty():
		return
	var portal := get_node_or_null(return_portal_path) as NPCInteractable
	if not portal:
		return
	if _boss_defeated:
		portal.prompt_text = "[E] Regresar al Pueblo (Sello Purificado)"
	elif require_boss_for_portal:
		portal.prompt_text = "[E] Portal Sellado (Derrota a %s)" % demon_king_name
	else:
		portal.prompt_text = "[E] Regresar al Pueblo"


func is_boss_defeated() -> bool:
	return _boss_defeated


func mark_boss_defeated() -> void:
	if _boss_defeated:
		return
	_boss_defeated = true
	var prog: Variant = get_node_or_null("/root/GameProgression")
	if prog and prog.has_method("complete_level"):
		prog.call("complete_level", level_id)
	_refresh_return_portal_visuals()
	get_tree().call_group("gameplay_hud", "show_banner", "¡%s derrotado! Fragmento de lore obtenido. Portal de regreso activo." % demon_king_name)


func return_to_town() -> void:
	if require_boss_for_portal and not _boss_defeated:
		get_tree().call_group("gameplay_hud", "show_banner", "El portal está sellado. Derrota primero al Rey Demonio %s." % demon_king_name, 3.0)
		return
	if not ResourceLoader.exists(town_hub_path):
		push_error("No se encontró la escena del pueblo: " + town_hub_path)
		return
	var err := get_tree().change_scene_to_file(town_hub_path)
	if err == OK:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		push_error("Error al regresar al pueblo: %d" % err)
