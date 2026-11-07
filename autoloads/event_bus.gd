extends Node
## 轻量事件总线（autoload: EventBus）

signal toast(text: String)
signal region_hint(text: String)


func emit_toast(text: String) -> void:
	toast.emit(text)


func emit_region_hint(text: String) -> void:
	region_hint.emit(text)
