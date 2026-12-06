extends Node

signal progression_updated
signal level_unlocked(level_id: int)
signal level_completed(level_id: int)
signal lore_collected(level_id: int, title: String)
signal quest_updated(quest_id: String)

const SAVE_PATH: String = "user://mirror_savegame.dat"


func _ready() -> void:
	_ensure_input_map()
	if FileAccess.file_exists(SAVE_PATH):
		load_progress()


func _ensure_input_map() -> void:
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("sprint", [KEY_SHIFT])
	_ensure_key_action("jump", [KEY_SPACE])
	_ensure_key_action("dodge", [KEY_CTRL, KEY_K])
	_ensure_key_action("attack_melee", [KEY_J])
	_ensure_key_action("interact", [KEY_E, KEY_F])
	_ensure_key_action("yamagh_curse", [KEY_V, KEY_Q])

	if not _has_mouse_binding("attack_melee", MOUSE_BUTTON_LEFT):
		var mb_atk := InputEventMouseButton.new()
		mb_atk.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack_melee", mb_atk)

	if not InputMap.has_action("lock_on"):
		InputMap.add_action("lock_on", 0.2)
	if not _has_mouse_binding("lock_on", MOUSE_BUTTON_RIGHT):
		var mb_lock := InputEventMouseButton.new()
		mb_lock.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("lock_on", mb_lock)

	# Evita conflicto heredado si E quedó asociada a lock_on en caché local
	for ev in InputMap.action_get_events("lock_on"):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			if kev.keycode == KEY_E or kev.physical_keycode == KEY_E:
				InputMap.action_erase_event("lock_on", ev)


func _ensure_key_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	for raw_key in keys:
		var key_code: Key = raw_key as Key
		if not _has_key_binding(action_name, key_code):
			var ev := InputEventKey.new()
			ev.keycode = key_code
			ev.physical_keycode = key_code
			InputMap.action_add_event(action_name, ev)


func _has_key_binding(action_name: String, key_code: Key) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			if kev.keycode == key_code or kev.physical_keycode == key_code:
				return true
	return false


func _has_mouse_binding(action_name: String, button_idx: MouseButton) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton:
			var mev := ev as InputEventMouseButton
			if mev.button_index == button_idx:
				return true
	return false

var money: int = 150
var talked_to_priest_intro: bool = false
var current_objective: String = "Habla con el Padre en el Convento del Pueblo."

var inventory_items: Array[String] = []
var active_buffs: Array[String] = []
var collected_lore: Array[int] = []

# Los 9 niveles temáticos regidos por los 9 Reyes del Infierno (mito salomónico)
var levels: Array[Dictionary] = [
	{
		"id": 1,
		"name": "I. Umbral del Rey Bael",
		"demon_king": "Bael",
		"scene_path": "res://scenes/levels/level_01_bael.tscn",
		"unlocked": true,
		"completed": false,
		"lore_title": "Crónica de Bael y el Ex-Pastor"
	},
	{
		"id": 2,
		"name": "II. Dominio de Paimon",
		"demon_king": "Paimon",
		"scene_path": "res://scenes/levels/level_02_paimon.tscn",
		"unlocked": false,
		"completed": false,
		"lore_title": "Ecos de la Procesión de Paimon"
	},
	{
		"id": 3,
		"name": "III. Bastión de Beleth",
		"demon_king": "Beleth",
		"scene_path": "res://scenes/levels/level_03_beleth.tscn",
		"unlocked": false,
		"completed": false,
		"lore_title": "El Juramento Roto del Convento"
	},
	{
		"id": 4,
		"name": "IV. Abismo de Purson",
		"demon_king": "Purson",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "El Espejo de Yamagh"
	},
	{
		"id": 5,
		"name": "V. Fragua de Asmoday",
		"demon_king": "Asmoday",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "Cenizas del Poblado Costero"
	},
	{
		"id": 6,
		"name": "VI. Marea de Vine",
		"demon_king": "Vine",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "Torre Sumergida de la Secta"
	},
	{
		"id": 7,
		"name": "VII. Senda de Balam",
		"demon_king": "Balam",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "Profecía de las Tres Cabezas"
	},
	{
		"id": 8,
		"name": "VIII. Alambique de Zagan",
		"demon_king": "Zagan",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "Transmutación de la Plaga"
	},
	{
		"id": 9,
		"name": "IX. Trono de Belial",
		"demon_king": "Belial",
		"scene_path": "",
		"unlocked": false,
		"completed": false,
		"lore_title": "El Verdadero Rostro del Ex-Pastor"
	}
]

var quests: Array[Dictionary] = [
	{
		"id": "q_coastal_relic",
		"title": "Reliquia de la Marea",
		"giver": "Aldeana Marta (Tablón)",
		"description": "Recupera el rosario perdido en el primer dominio salomónico.",
		"required_level": 1,
		"reward_money": 120,
		"reward_buff": "Bendición Salina (+Defensa)",
		"accepted": false,
		"completed": false
	},
	{
		"id": "q_convent_candles",
		"title": "Cirios del Convento",
		"giver": "Sacristán Tomás (Tablón)",
		"description": "Purifica los altares profanados tras derrotar a Bael.",
		"required_level": 1,
		"reward_money": 200,
		"reward_buff": "Llama de Yamagh (+Ataque)",
		"accepted": false,
		"completed": false
	}
]

var shop_catalog: Array[Dictionary] = [
	{
		"id": "weapon_estaca_plata",
		"name": "Estaca Consagrada",
		"type": "Arma",
		"price": 100,
		"description": "Arma ligera contra espectros y sectarios.",
		"purchased": false
	},
	{
		"id": "item_agua_bendita",
		"name": "Frasco de Agua Bendita",
		"type": "Objeto",
		"price": 45,
		"description": "Restaura vitalidad y debilita demonios menores.",
		"purchased": false
	},
	{
		"id": "buff_sello_salomon",
		"name": "Sello de Salomón",
		"type": "Buff",
		"price": 180,
		"description": "Potencia la resonancia con Yamagh.",
		"purchased": false
	}
]


func _init_default_state() -> void:
	money = 150
	talked_to_priest_intro = false
	current_objective = "Habla con el Padre en el Convento del Pueblo."
	inventory_items.clear()
	active_buffs.clear()
	collected_lore.clear()
	for i in range(levels.size()):
		levels[i]["unlocked"] = (i == 0)
		levels[i]["completed"] = false
	for q in quests:
		q["accepted"] = false
		q["completed"] = false
	for item in shop_catalog:
		item["purchased"] = false


func reset_progress() -> void:
	_init_default_state()
	save_progress()
	progression_updated.emit()


func talk_to_priest() -> String:
	if not talked_to_priest_intro:
		talked_to_priest_intro = true
		unlock_level(1)
		current_objective = "Usa el Mapamundi para entrar a: I. Umbral del Rey Bael."
		save_progress()
		progression_updated.emit()
		return "Padre: Francisco, la secta ha roto el primer sello. Ve al Umbral de Bael y recupera el fragmento de lore."
	var completed_count := get_completed_levels_count()
	if completed_count < levels.size():
		return "Padre: Has purificado %d de %d dominios salomónicos. Consulta el mapamundi cuando estés listo." % [completed_count, levels.size()]
	return "Padre: Todos los Reyes del Infierno han caído. El pueblo está a salvo."


func unlock_level(level_id: int, persist: bool = true) -> void:
	for lvl in levels:
		if lvl["id"] == level_id and not lvl["unlocked"]:
			lvl["unlocked"] = true
			level_unlocked.emit(level_id)
			if persist:
				save_progress()
				progression_updated.emit()
			return


func add_money(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	save_progress()
	progression_updated.emit()


func complete_level(level_id: int) -> void:
	for lvl in levels:
		if lvl["id"] == level_id:
			var first_completion: bool = not bool(lvl["completed"])
			lvl["completed"] = true
			if not collected_lore.has(level_id):
				collected_lore.append(level_id)
				lore_collected.emit(level_id, str(lvl["lore_title"]))
			if first_completion:
				money += 150
			level_completed.emit(level_id)
			if level_id < levels.size():
				unlock_level(level_id + 1, false)
				current_objective = "Vuelve al Convento o entra al siguiente nivel en el Mapamundi."
			else:
				current_objective = "Has derrotado a los 9 Reyes del Infierno."
			_complete_eligible_quests()
			save_progress()
			progression_updated.emit()
			return


func _complete_eligible_quests() -> void:
	var completed_count := get_completed_levels_count()
	for q in quests:
		if bool(q["accepted"]) and not bool(q["completed"]) and completed_count >= int(q["required_level"]):
			q["completed"] = true
			money += int(q["reward_money"])
			var reward_buff := str(q["reward_buff"])
			if not reward_buff.is_empty() and not active_buffs.has(reward_buff):
				active_buffs.append(reward_buff)
			quest_updated.emit(str(q["id"]))


func complete_quest(quest_id: String) -> bool:
	for q in quests:
		if str(q["id"]) == quest_id and not bool(q["completed"]):
			q["accepted"] = true
			q["completed"] = true
			money += int(q["reward_money"])
			var reward_buff := str(q["reward_buff"])
			if not reward_buff.is_empty() and not active_buffs.has(reward_buff):
				active_buffs.append(reward_buff)
			save_progress()
			quest_updated.emit(quest_id)
			progression_updated.emit()
			return true
	return false


func get_completed_levels_count() -> int:
	var count := 0
	for lvl in levels:
		if lvl["completed"]:
			count += 1
	return count


func accept_quest(quest_id: String) -> bool:
	for q in quests:
		if q["id"] == quest_id and not q["accepted"]:
			q["accepted"] = true
			_complete_eligible_quests()
			save_progress()
			quest_updated.emit(quest_id)
			progression_updated.emit()
			return true
	return false


func buy_shop_item(item_id: String) -> bool:
	for item in shop_catalog:
		if item["id"] == item_id and not item["purchased"] and money >= item["price"]:
			money -= item["price"]
			item["purchased"] = true
			if item["type"] == "Buff":
				active_buffs.append(item["name"])
			else:
				inventory_items.append(item["name"])
			save_progress()
			progression_updated.emit()
			return true
	return false


func save_progress() -> void:
	var data := {
		"money": money,
		"talked_to_priest_intro": talked_to_priest_intro,
		"current_objective": current_objective,
		"inventory_items": inventory_items,
		"active_buffs": active_buffs,
		"collected_lore": collected_lore,
		"levels": levels,
		"quests": quests,
		"shop_catalog": shop_catalog
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var(data)


func _assign_string_array(target: Array[String], raw_value: Variant) -> void:
	if typeof(raw_value) != TYPE_ARRAY:
		return
	var filtered: Array[String] = []
	for entry in raw_value:
		if entry is String:
			filtered.append(entry)
	target.assign(filtered)


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file or file.get_length() == 0:
		return
	var raw_data: Variant = file.get_var()
	if typeof(raw_data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = raw_data
	_init_default_state()
	money = int(data.get("money", 150))
	talked_to_priest_intro = bool(data.get("talked_to_priest_intro", false))
	current_objective = str(data.get("current_objective", current_objective))
	_assign_string_array(inventory_items, data.get("inventory_items"))
	_assign_string_array(active_buffs, data.get("active_buffs"))
	if typeof(data.get("collected_lore")) == TYPE_ARRAY:
		var filtered_lore: Array[int] = []
		for entry in data["collected_lore"]:
			if entry is int:
				filtered_lore.append(entry)
		collected_lore.assign(filtered_lore)
	if typeof(data.get("levels")) == TYPE_ARRAY:
		var saved_levels: Array = data["levels"]
		for i in range(mini(levels.size(), saved_levels.size())):
			if saved_levels[i] is Dictionary:
				var saved_lvl: Dictionary = saved_levels[i]
				levels[i]["unlocked"] = bool(saved_lvl.get("unlocked", levels[i]["unlocked"]))
				levels[i]["completed"] = bool(saved_lvl.get("completed", levels[i]["completed"]))
	if typeof(data.get("quests")) == TYPE_ARRAY:
		var saved_quests: Array = data["quests"]
		for sq in saved_quests:
			if sq is Dictionary:
				var q_id := str(sq.get("id", ""))
				for q in quests:
					if str(q["id"]) == q_id:
						q["accepted"] = bool(sq.get("accepted", q["accepted"]))
						q["completed"] = bool(sq.get("completed", q["completed"]))
	if typeof(data.get("shop_catalog")) == TYPE_ARRAY:
		var saved_shop: Array = data["shop_catalog"]
		for si in saved_shop:
			if si is Dictionary:
				var s_id := str(si.get("id", ""))
				for item in shop_catalog:
					if str(item["id"]) == s_id:
						item["purchased"] = bool(si.get("purchased", item["purchased"]))
	progression_updated.emit()
