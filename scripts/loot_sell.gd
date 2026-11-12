class_name LootSell
extends RefCounted
## 铁匠铺常驻回收占位价表（v0.1）。正式「物品占格与售价」表到位后只改本表数字。
## 只回收战利品与可卖装备；种子等农场物资不在表内。
## 出征默认装（铁锄 / 布衣）在已装备时不可误售，避免卖完进不了门。

const QUALITY_CN: PackedStringArray = ["白", "绿", "蓝", "紫", "金", "红"]

## 展示顺序：容器战利品由低到高，装备放最后。
const SELL_ORDER: PackedStringArray = [
	"rags",
	"rusty_nail",
	"wild_herb",
	"copper_ring",
	"void_shard",
	"sun_coin",
	"blood_gem",
	"iron_hoe",
	"cloth_shirt",
	"debug_pass_blade",
]

const SELL_TABLE := {
	"rags": {"name": "破布", "quality": 0, "price": 8, "starter": false},
	"rusty_nail": {"name": "锈钉", "quality": 0, "price": 10, "starter": false},
	"wild_herb": {"name": "野药", "quality": 1, "price": 28, "starter": false},
	"copper_ring": {"name": "铜戒", "quality": 2, "price": 70, "starter": false},
	"void_shard": {"name": "虚空碎片", "quality": 3, "price": 140, "starter": false},
	"sun_coin": {"name": "日轮古币", "quality": 4, "price": 250, "starter": false},
	"blood_gem": {"name": "血色宝石", "quality": 5, "price": 480, "starter": false},
	"iron_hoe": {"name": "铁锄", "quality": 1, "price": 20, "starter": true},
	"cloth_shirt": {"name": "布衣", "quality": 0, "price": 8, "starter": true},
	"debug_pass_blade": {"name": "测试重装", "quality": 2, "price": 75, "starter": false},
}


static func item_def(item_id: String) -> Dictionary:
	var d: Variant = SELL_TABLE.get(item_id, {})
	if typeof(d) == TYPE_DICTIONARY:
		return d
	return {}


static func is_recyclable(item_id: String) -> bool:
	return not item_def(item_id).is_empty()


static func is_starter_protected(item_id: String) -> bool:
	var def := item_def(item_id)
	return bool(def.get("starter", false))


static func sell_price(item_id: String) -> int:
	return int(item_def(item_id).get("price", 0))


static func display_name(item_id: String) -> String:
	return str(item_def(item_id).get("name", item_id))


static func quality_of(item_id: String) -> int:
	return int(item_def(item_id).get("quality", 0))


static func quality_name(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_CN.size() - 1)
	return QUALITY_CN[i]


static func quality_color(q: int) -> Color:
	match clampi(q, 0, 5):
		0:
			return Color(0.86, 0.86, 0.86)
		1:
			return Color(0.32, 0.78, 0.38)
		2:
			return Color(0.32, 0.55, 0.95)
		3:
			return Color(0.74, 0.38, 0.92)
		4:
			return Color(0.95, 0.78, 0.22)
		_:
			return Color(0.92, 0.20, 0.22)


static func equipped_count(item_id: String) -> int:
	var n := 0
	for entry in PlayerData.equipped:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("item_id", "")) == item_id:
			n += 1
	return n


static func inventory_has_loot() -> bool:
	for item_id in SELL_ORDER:
		if PlayerData.count_item(item_id) > 0:
			return true
	return false


static func list_rows() -> Array:
	var rows: Array = []
	for item_id in SELL_ORDER:
		var def := item_def(item_id)
		if def.is_empty():
			continue
		var inv_n: int = PlayerData.count_item(item_id)
		if inv_n > 0:
			rows.append({
				"item_id": item_id,
				"name": str(def.get("name", item_id)),
				"quality": int(def.get("quality", 0)),
				"count": inv_n,
				"price": int(def.get("price", 0)),
				"source": "inventory",
				"locked": false,
				"note": "",
			})
	for entry in PlayerData.equipped:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var item_id := str(item.get("item_id", ""))
		var def := item_def(item_id)
		if def.is_empty():
			continue
		var locked := is_starter_protected(item_id)
		rows.append({
			"item_id": item_id,
			"name": str(def.get("name", item.get("name", item_id))),
			"quality": int(def.get("quality", item.get("quality", 0))),
			"count": 1,
			"price": int(def.get("price", 0)),
			"source": "equipped",
			"locked": locked,
			"note": "出征默认装，不可误售" if locked else "已装备，出售将卸下",
		})
	return rows


## 出售背包里的可回收物。count <= 0 表示全部。
static func sell_inventory(item_id: String, count: int = 1) -> Dictionary:
	if not is_recyclable(item_id):
		return {"ok": false, "reason": "不可回收", "gained": 0, "gold": PlayerData.gold}
	var have: int = PlayerData.count_item(item_id)
	if have <= 0:
		return {"ok": false, "reason": "没有这件物品", "gained": 0, "gold": PlayerData.gold}
	var n: int = have if count <= 0 else mini(count, have)
	var gained: int = sell_price(item_id) * n
	PlayerData.add_item(item_id, -n)
	PlayerData.add_gold(gained)
	print("[LootSell] sell inventory %s x%d +%dG gold=%d" % [item_id, n, gained, PlayerData.gold])
	return {
		"ok": true,
		"reason": "",
		"item_id": item_id,
		"name": display_name(item_id),
		"count": n,
		"gained": gained,
		"gold": PlayerData.gold,
		"source": "inventory",
	}


## 出售一件已装备物品。出征默认装（铁锄/布衣）拒绝出售。
static func sell_equipped(item_id: String) -> Dictionary:
	if not is_recyclable(item_id):
		return {"ok": false, "reason": "不可回收", "gained": 0, "gold": PlayerData.gold}
	if is_starter_protected(item_id):
		return {"ok": false, "reason": "出征默认装不可误售", "gained": 0, "gold": PlayerData.gold}
	var idx := _first_equipped_index(item_id)
	if idx < 0:
		return {"ok": false, "reason": "未装备这件物品", "gained": 0, "gold": PlayerData.gold}
	var next_eq: Array = PlayerData.equipped.duplicate(true)
	next_eq.remove_at(idx)
	var gained: int = sell_price(item_id)
	PlayerData.set_equipped(next_eq)
	PlayerData.add_gold(gained)
	print("[LootSell] sell equipped %s +%dG gold=%d" % [item_id, gained, PlayerData.gold])
	return {
		"ok": true,
		"reason": "",
		"item_id": item_id,
		"name": display_name(item_id),
		"count": 1,
		"gained": gained,
		"gold": PlayerData.gold,
		"source": "equipped",
	}


static func _first_equipped_index(item_id: String) -> int:
	for i in range(PlayerData.equipped.size()):
		var entry: Variant = PlayerData.equipped[i]
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("item_id", "")) == item_id:
			return i
	return -1


## 调试：放入一组成功撤离常见战利品（不含默认装）。
static func debug_grant_extract_loot() -> void:
	PlayerData.add_item("wild_herb", 1)
	PlayerData.add_item("rags", 1)
	PlayerData.add_item("copper_ring", 1)
	PlayerData.add_item("void_shard", 1)
	PlayerData.add_item("blood_gem", 1)
	print("[LootSell] debug grant extract loot")


## 调试：放入失败结算仅保险箱能带回的高价件。
static func debug_grant_safe_loot() -> void:
	PlayerData.add_item("sun_coin", 1)
	print("[LootSell] debug grant safe loot")
