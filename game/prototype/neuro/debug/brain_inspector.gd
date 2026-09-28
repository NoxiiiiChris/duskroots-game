extends CanvasLayer
## Brain inspector (neurobiological-ai.md §13): sensors, drives, network
## outputs, the chosen intention and memory of one creature as text bars, so
## every number the creature uses is visible.

const BAR_WIDTH := 16
const FONT_SIZE := 13
const PANEL_POSITION := Vector2(12, 12)

var label := Label.new()

func _ready() -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.09, 0.82)
	style.border_color = Color("c88a4a")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = PANEL_POSITION
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Consolas", "DejaVu Sans Mono", "monospace"])
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", Color("e1c682"))
	panel.add_child(label)
	add_child(panel)

static func _bar(value: float, signed: bool = false) -> String:
	var v := clampf(absf(value) if not signed else (value+1.0)*0.5, 0.0, 1.0)
	var filled := int(round(v*BAR_WIDTH))
	return "█".repeat(filled)+"·".repeat(BAR_WIDTH-filled)

func show_brain(title: String, info: Dictionary, footer: String) -> void:
	var lines := [title, ""]
	for section: String in ["sensors", "drives", "outputs"]:
		var values: Dictionary = info.get(section, {})
		if values.is_empty(): continue
		lines.append(section.to_upper())
		for key: String in values:
			var v := float(values[key])
			lines.append("  %-24s %6.2f %s" % [key, v, _bar(v, section=="outputs")])
	lines.append("")
	lines.append("STATE      %s" % str(info.get("state", "")))
	lines.append("INTENTION  %s" % str(info.get("intention", "")))
	var memory: Array = info.get("memory", [])
	if not memory.is_empty():
		lines.append("MEMORY")
		for m in memory: lines.append("  "+str(m))
	lines.append("")
	lines.append(footer)
	label.text = "\n".join(lines)
