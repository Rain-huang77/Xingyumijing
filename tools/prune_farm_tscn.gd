extends SceneTree
## farm.tscn 孤儿资源修剪：删除未被任何节点引用的 sub_resource 块，
## 再删除未被引用的 ext_resource 行。
## 用法：godot --headless --path <工程> -s res://tools/prune_farm_tscn.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var f := FileAccess.open("res://scenes/farm/farm.tscn", FileAccess.READ)
	if f == null:
		quit(1)
		return
	var text := f.get_as_text()
	f.close()

	# 按块切分：每个块以 "[" 开头的行开始
	var blocks: Array = []
	var cur := PackedStringArray()
	for line in text.split("\n"):
		if line.begins_with("[") and cur.size() > 0:
			blocks.append("\n".join(cur))
			cur = PackedStringArray()
		cur.append(line)
	if cur.size() > 0:
		blocks.append("\n".join(cur))

	var header_blocks: Array = []
	var ext_blocks: Array = []
	var sub_blocks: Array = []
	var node_blocks: Array = []
	for b in blocks:
		if b.begins_with("[gd_scene"):
			header_blocks.append(b)
		elif b.begins_with("[ext_resource"):
			ext_blocks.append(b)
		elif b.begins_with("[sub_resource"):
			sub_blocks.append(b)
		elif b.begins_with("[node"):
			node_blocks.append(b)

	# 1) 收集节点引用的 SubResource id
	var used_subs := {}
	var sub_re := RegEx.new()
	sub_re.compile("SubResource\\(\"([^\"]+)\"\\)")
	for nb in node_blocks:
		for m in sub_re.search_all(nb):
			used_subs[m.get_string(1)] = true

	# 2) 保留被引用的 sub_resource 块，收集它们引用的 ExtResource id
	var kept_subs: Array = []
	var used_exts := {}
	var ext_re := RegEx.new()
	ext_re.compile("ExtResource\\(\"([^\"]+)\"\\)")
	for sb in sub_blocks:
		var id_m := ext_re  # 占位
		var id_match := RegEx.new()
		id_match.compile("id=\"([^\"]+)\"")
		var idm := id_match.search(sb)
		var sid: String = idm.get_string(1) if idm != null else ""
		if used_subs.has(sid):
			kept_subs.append(sb)
			for m in ext_re.search_all(sb):
				used_exts[m.get_string(1)] = true

	# 3) 保留被引用的 ext_resource 行
	var kept_exts: Array = []
	for eb in ext_blocks:
		var id_match2 := RegEx.new()
		id_match2.compile("id=\"([^\"]+)\"")
		var idm2 := id_match2.search(eb)
		var eid: String = idm2.get_string(1) if idm2 != null else ""
		if used_exts.has(eid):
			kept_exts.append(eb)

	var removed := sub_blocks.size() - kept_subs.size() + ext_blocks.size() - kept_exts.size()
	var parts: Array = []
	parts.append_array(header_blocks)
	parts.append_array(kept_exts)
	parts.append_array(kept_subs)
	parts.append_array(node_blocks)

	var fout := FileAccess.open("res://scenes/farm/farm.tscn", FileAccess.WRITE)
	fout.store_string("\n\n".join(parts) + "\n")
	fout.close()
	print("[prune] removed %d 孤儿块; final lines=%d" % [removed, "\n\n".join(parts).count("\n") + 1])
	quit(0)
