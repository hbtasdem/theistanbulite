# phone_font.gd
# ---------------------------------------------------------------------------
# The font the phone's own screens use (Messages, the "new message" banner),
# so they look like a real phone: the device's system font. That's SF Pro
# on an iPhone or a Mac, Roboto on Android. If none of them is there, the
# game's normal font is used.
#
#     some_control.theme = PhoneFont.theme()   # every child inherits it
#     var font := PhoneFont.font()             # e.g. to measure text
# ---------------------------------------------------------------------------
class_name PhoneFont
extends RefCounted

# Tried in order: the first one the device has wins.
const NAMES := ["SF Pro Text", ".AppleSystemUIFont", "Helvetica Neue", "Roboto", "Noto Sans", "Segoe UI", "Arial"]

static var _font: SystemFont
static var _theme: Theme


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(NAMES)
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font()
	return _theme
