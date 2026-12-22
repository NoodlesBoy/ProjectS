class_name UiTypography
extends RefCounted

## Centralized cyberpunk pixel-arcade typography helper modeled on Kick Off:
## Chakra Petch Bold/SemiBold (EN/VI), Press Start 2P (arcade display/tags),
## VT323 (pixel terminal subtitles/hints), and Galmuri11 fallback (KO Hangul).

const FONT_BODY: Font = preload("res://ui/theme/vietnamese_font.tres")
const FONT_SUBHEAD: Font = preload("res://ui/theme/font_subhead.tres")
const FONT_HEAD: Font = preload("res://ui/theme/font_head.tres")
const FONT_ARCADE: Font = preload("res://ui/theme/font_arcade.tres")
const FONT_PIXEL_VN: Font = preload("res://ui/theme/font_pixel_vn.tres")

const DEFAULT_OUTLINE_COLOR: Color = Color(0.031, 0.027, 0.078, 1.0)


static func apply_arcade(lbl: Label, size_px: int = 16, outline_px: int = 3) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_ARCADE)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_outline_color", DEFAULT_OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", outline_px)


static func apply_pixel_vn(lbl: Label, size_px: int = 20, outline_px: int = 2) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_PIXEL_VN)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_outline_color", DEFAULT_OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", outline_px)


static func apply_head(lbl: Label, size_px: int = 23, outline_px: int = 4) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_HEAD)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_outline_color", DEFAULT_OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", outline_px)


static func apply_subhead(lbl: Label, size_px: int = 20, outline_px: int = 3) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_SUBHEAD)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_outline_color", DEFAULT_OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", outline_px)


static func apply_body_bold(lbl: Label, size_px: int = 15, outline_px: int = 2) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_SUBHEAD)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_outline_color", DEFAULT_OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", outline_px)
