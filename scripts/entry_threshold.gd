class_name EntryThreshold
extends RefCounted
## 入场装备价值门槛（占位表 v0.1）。正式估价公式到位后只改表内数字。
## 只计已装备的武器 + 防具；消耗品 / 战利品 / 保险箱物品不计。

const MAP_ENTRY := "entry"

const QUALITY_CN: PackedStringArray = ["白", "绿", "蓝", "紫", "金", "红"]

## 图册门槛。进阶 / 高危分档本档不开，仅预留键位。
const MAP_THRESHOLDS := {
	"entry": 150,
	# "advanced": 0,
	# "hazard": 0,
}

## 占位估价。未知 id 价值为 0（不计入场）。
const ITEM_VALUES := {
	"iron_hoe": {"name": "铁锄", "kind": "weapon", "quality": 1, "value": 80},
	"cloth_shirt": {"name": "布衣", "kind": "armor", "quality": 0, "value": 20},
	"debug_pass_blade": {"name": "测试重装", "kind": "weapon", "quality": 2, "value": 150},
}

const COUNTABLE_KINDS := ["weapon", "armor"]


static func threshold(map_id: String = MAP_ENTRY) -> int:
	return int(MAP_THRESHOLDS.get(map_id, 150))


static func item_def(item_id: String) -> Dictionary:
	var d: Variant = ITEM_VALUES.get(item_id, {})
	if typeof(d) == TYPE_DICTIONARY:
		return d
	return {}


static func item_kind(item: Dictionary) -> String:
	var kind := str(item.get("kind", ""))
	if kind != "":
		return kind
	var def := item_def(str(item.get("item_id", "")))
	return str(def.get("kind", ""))


static func item_value(item: Dictionary) -> int:
	if typeof(item) != TYPE_DICTIONARY:
		return 0
	var kind := item_kind(item)
	if not kind in COUNTABLE_KINDS:
		return 0
	var def := item_def(str(item.get("item_id", "")))
	if def.is_empty():
		return 0
	return int(def.get("value", 0))


static func equipped_value(equipped: Array) -> int:
	var total := 0
	for entry in equipped:
		if typeof(entry) == TYPE_DICTIONARY:
			total += item_value(entry)
	return total


static func shortfall(equipped: Array, map_id: String = MAP_ENTRY) -> int:
	return maxi(0, threshold(map_id) - equipped_value(equipped))


static func can_pay(gold: int, equipped: Array, map_id: String = MAP_ENTRY) -> bool:
	var need := shortfall(equipped, map_id)
	return need > 0 and gold >= need


static func quality_name(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_CN.size() - 1)
	return QUALITY_CN[i]


static func make_item(item_id: String) -> Dictionary:
	var def := item_def(item_id)
	return {
		"item_id": item_id,
		"name": str(def.get("name", item_id)),
		"quality": int(def.get("quality", 0)),
		"kind": str(def.get("kind", "")),
		"identified": true,
	}


static func starter_loadout() -> Array:
	return [make_item("iron_hoe"), make_item("cloth_shirt")]


static func debug_pass_loadout() -> Array:
	return [make_item("debug_pass_blade")]


static func loadout_text(equipped: Array) -> String:
	if equipped.is_empty():
		return "空装（价值 0）"
	var parts: PackedStringArray = []
	for entry in equipped:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var q: int = int(item.get("quality", 0))
		parts.append("%s（%s，%d）" % [str(item.get("name", "?")), quality_name(q), item_value(item)])
	if parts.is_empty():
		return "空装（价值 0）"
	return " · ".join(parts)
