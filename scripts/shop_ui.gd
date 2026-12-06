extends Control

@onready var shop_list: VBoxContainer = get_node_or_null("%ShopList") as VBoxContainer
@onready var money_label: Label = get_node_or_null("%ShopMoneyLabel") as Label
@onready var btn_close: Button = get_node_or_null("%BtnCloseShop") as Button


func _ready() -> void:
	visible = false
	if btn_close:
		btn_close.pressed.connect(close_panel)


func open_panel() -> void:
	visible = true
	get_tree().call_group("gameplay_hud", "hide_interact_prompt")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_populate_shop()


func close_panel() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _populate_shop() -> void:
	if not shop_list:
		return
	for child in shop_list.get_children():
		shop_list.remove_child(child)
		child.queue_free()

	var prog: Variant = get_node_or_null("/root/GameProgression")
	if not prog:
		return
	var current_money := int(prog.get("money"))
	if money_label:
		money_label.text = "Monedas disponibles: %d" % current_money

	var catalog: Variant = prog.get("shop_catalog")
	if not (catalog is Array):
		return

	var first_focus: Control = null
	for entry in catalog:
		if not (entry is Dictionary):
			continue
		var item: Dictionary = entry
		var purchased := bool(item.get("purchased", false))
		var price := int(item.get("price", 0))
		var item_id := str(item.get("id", ""))
		var btn := Button.new()
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size.y = 44
		var state := "Comprado" if purchased else "%d monedas" % price
		btn.text = "[%s] %s — %s (%s)" % [str(item.get("type", "")), str(item.get("name", "")), str(item.get("description", "")), state]
		btn.disabled = purchased or current_money < price
		btn.pressed.connect(func() -> void:
			if is_instance_valid(prog) and prog.has_method("buy_shop_item"):
				prog.call("buy_shop_item", item_id)
			_populate_shop()
		)
		shop_list.add_child(btn)
		if not first_focus and not btn.disabled:
			first_focus = btn

	if first_focus:
		first_focus.call_deferred("grab_focus")
	elif btn_close:
		btn_close.call_deferred("grab_focus")
