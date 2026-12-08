extends RefCounted
## 每种字重独立加载，避免可变轴修改污染其它文字。2D/3D 共用缓存。
const FONT_PATH := "res://assets/fonts/NotoSansSC-VF.ttf"
static var _cache: Dictionary = {}

static func get_font(weight: int = 400) -> Font:
	if not _cache.has(weight):
		var source := load(FONT_PATH) as FontFile
		if source == null:
			push_error("无法加载内置字体：" + FONT_PATH)
			return ThemeDB.fallback_font
		# Load through ResourceLoader so exported .fontdata remaps are respected.
		var font := source.duplicate() as FontFile
		font.set_variation_coordinates(0, {2003265652: float(weight)})
		_cache[weight] = font
	return _cache[weight]

static func title_style(label: Label, weight: int = 900, outline: int = 3,
		outline_color: Color = Color(0.06, 0.04, 0.02, 0.95)) -> void:
	label.add_theme_font_override("font", get_font(weight))
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_constant_override("shadow_offset_x", 4)
	label.add_theme_constant_override("shadow_offset_y", 4)
