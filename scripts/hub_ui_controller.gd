extends CanvasLayer

@onready var dialogue_panel: PanelContainer = get_node_or_null("%DialoguePanel") as PanelContainer
@onready var dialogue_speaker: Label = get_node_or_null("%DialogueSpeaker") as Label
@onready var dialogue_text: Label = get_node_or_null("%DialogueText") as Label
@onready var btn_close_dialogue: Button = get_node_or_null("%BtnCloseDialogue") as Button

@onready var world_map_ui: Control = get_node_or_null("WorldMapUI") as Control
@onready var quest_board_ui: Control = get_node_or_null("QuestBoardUI") as Control
@onready var shop_ui: Control = get_node_or_null("ShopUI") as Control

var _opened_frame: int = -1


func _ready() -> void:
	add_to_group("hub_ui")
	if dialogue_panel:
		dialogue_panel.visible = false
	if btn_close_dialogue:
		btn_close_dialogue.pressed.connect(_close_dialogue)


func is_modal_open() -> bool:
	if dialogue_panel and dialogue_panel.visible:
		return true
	if world_map_ui and world_map_ui.visible:
		return true
	if quest_board_ui and quest_board_ui.visible:
		return true
	if shop_ui and shop_ui.visible:
		return true
	return false


func _input(event: InputEvent) -> void:
	if not is_modal_open():
		return
	if Engine.get_process_frames() <= _opened_frame:
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_all_modals()
		return

	if dialogue_panel and dialogue_panel.visible:
		var advance_pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
		if not advance_pressed and not InputMap.has_action("interact") and event is InputEventKey:
			var kev := event as InputEventKey
			if kev.pressed and not kev.echo:
				advance_pressed = (kev.keycode == KEY_E or kev.physical_keycode == KEY_E or kev.keycode == KEY_F or kev.physical_keycode == KEY_F)
		if advance_pressed:
			get_viewport().set_input_as_handled()
			_close_dialogue()


func handle_interaction(actor: NPCInteractable) -> void:
	if not actor:
		return
	if is_modal_open():
		_close_all_modals()
	_opened_frame = Engine.get_process_frames()
	get_tree().call_group("gameplay_hud", "hide_interact_prompt")

	match actor.interaction_type:
		NPCInteractable.InteractionType.PRIEST_CONVENT:
			var prog: Variant = get_node_or_null("/root/GameProgression")
			var msg: String = str(prog.call("talk_to_priest")) if (prog and prog.has_method("talk_to_priest")) else "Padre: Que la luz te guíe, Francisco."
			_show_dialogue("El Padre (Convento)", msg)
		NPCInteractable.InteractionType.DIALOGUE:
			var joined := "\n".join(actor.dialogue_lines)
			_show_dialogue(actor.display_name, joined)
		NPCInteractable.InteractionType.WORLD_MAP:
			if world_map_ui and world_map_ui.has_method("open_panel"):
				world_map_ui.call("open_panel")
		NPCInteractable.InteractionType.QUEST_BOARD:
			if quest_board_ui and quest_board_ui.has_method("open_panel"):
				quest_board_ui.call("open_panel")
		NPCInteractable.InteractionType.SHOP:
			if shop_ui and shop_ui.has_method("open_panel"):
				shop_ui.call("open_panel")
		NPCInteractable.InteractionType.RETURN_TOWN:
			var ctrl: Node = get_tree().current_scene
			if ctrl and ctrl.has_method("return_to_town"):
				ctrl.call("return_to_town")
			elif ResourceLoader.exists("res://scenes/levels/town_hub.tscn"):
				get_tree().change_scene_to_file("res://scenes/levels/town_hub.tscn")


func _show_dialogue(speaker: String, text: String) -> void:
	if dialogue_speaker:
		dialogue_speaker.text = speaker
	if dialogue_text:
		dialogue_text.text = text
	if dialogue_panel:
		dialogue_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if btn_close_dialogue:
		btn_close_dialogue.call_deferred("grab_focus")


func _close_dialogue() -> void:
	if dialogue_panel:
		dialogue_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _close_all_modals() -> void:
	if dialogue_panel and dialogue_panel.visible:
		dialogue_panel.visible = false
	if world_map_ui and world_map_ui.visible and world_map_ui.has_method("close_panel"):
		world_map_ui.call("close_panel")
	if quest_board_ui and quest_board_ui.visible and quest_board_ui.has_method("close_panel"):
		quest_board_ui.call("close_panel")
	if shop_ui and shop_ui.visible and shop_ui.has_method("close_panel"):
		shop_ui.call("close_panel")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
