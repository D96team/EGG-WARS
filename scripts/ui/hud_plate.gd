extends Control
## 通用 HUD 装饰件：半透明卡片 / 单体体素图标 / 仅四角括号。
## 纯显示层、MOUSE_FILTER_IGNORE、不进容器；加多少都不改变既有 Label 的坐标与锚点。
## 静态类型 GDScript；中文注释。
## 用 preload 而非全局类名引用绘制库：不依赖编辑器类缓存刷新，即时可编译。

const VoxelDecoLib := preload("res://scripts/ui/voxel_deco.gd")

@export var accent: Color = VoxelDecoLib.COPPER
@export var draw_frame: bool = true
@export var corners_only: bool = false
@export var icon_kind: StringName = &"":
	set(v):
		if icon_kind != v:
			icon_kind = v
			queue_redraw()
@export var icon_at: Vector2 = Vector2(12.0, 12.0)
@export var icon_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 外部改 offset/size 后必须重画，否则卡片还停在旧尺寸
	resized.connect(queue_redraw)


func _draw() -> void:
	if draw_frame:
		VoxelDecoLib.panel(self, Rect2(Vector2.ZERO, size), accent, corners_only)
	if icon_kind != &"":
		VoxelDecoLib.icon(self, icon_kind, icon_at, accent, icon_scale)
