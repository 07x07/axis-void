extends CanvasLayer
## HUD plus input. Every visible string arrives through tr() keys (see LOCALIZATION_SPEC.md).
## Preserves Stage 1's proven left/right screen-half gravity taps and top-right language switcher.
## Stage 2 adds THE NULL danger bar and the bottom-center NULL BREAKER button + energy readout.

signal gravity_requested(direction: int)
signal language_requested
signal pulse_requested

var info: Label
var message: Label
var hint_left: Label
var hint_right: Label
var lang_button: Label
var pulse_button: Label
var null_bar: ProgressBar
var energy_label: Label
var lang_name: String = ""
var pulse_ready: bool = true
var energy_pct: int = 40
var charge_count: int = 1


func _ready() -> void:
	layer = 10
	info = _make_label(28)
	message = _make_label(38)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_left = _make_label(24)
	hint_right = _make_label(24)
	hint_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_left.modulate = Color(1.0, 1.0, 1.0, 0.55)
	hint_right.modulate = Color(1.0, 1.0, 1.0, 0.55)

	lang_button = _make_label(24)
	lang_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lang_button.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lang_button.add_theme_stylebox_override("normal", _make_box(Color(0.3, 0.9, 1.0, 0.75)))

	pulse_button = _make_label(22)
	pulse_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pulse_button.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pulse_button.add_theme_stylebox_override("normal", _make_box(Color(0.82, 0.24, 1.0, 0.9)))

	energy_label = _make_label(18)
	energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	null_bar = ProgressBar.new()
	null_bar.max_value = 100.0
	null_bar.value = 20.0
	null_bar.show_percentage = false
	null_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(null_bar)

	refresh()


func _make_box(border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.08, 0.2, 0.72)
	box.set_corner_radius_all(12)
	box.set_border_width_all(2)
	box.border_color = border
	box.set_content_margin_all(8.0)
	return box


func _make_label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	l.add_theme_constant_override("outline_size", 8)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func set_language_name(value: String) -> void:
	lang_name = value


func set_null_danger(ratio: float) -> void:
	if null_bar:
		null_bar.value = clampf(ratio * 100.0, 0.0, 100.0)


func set_energy(pct: float, charges: int) -> void:
	energy_pct = int(clampf(pct, 0.0, 100.0))
	charge_count = charges
	pulse_ready = charges > 0
	if pulse_button:
		pulse_button.modulate = Color(1.0, 1.0, 1.0, 1.0) if pulse_ready else Color(1.0, 1.0, 1.0, 0.45)
		pulse_button.text = tr("HUD_PULSE_BTN").format({"count": charge_count})
	if energy_label:
		energy_label.text = tr("HUD_ENERGY").format({"pct": energy_pct})


func refresh() -> void:
	hint_left.text = tr("HUD_HINT_LEFT")
	hint_right.text = tr("HUD_HINT_RIGHT")
	lang_button.text = tr("SETTINGS_LANGUAGE_VALUE").format({"name": lang_name})
	set_energy(float(energy_pct), charge_count)
	_layout()


func set_info(text: String) -> void:
	info.text = text


func set_message(text: String) -> void:
	message.text = text


func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var button_w: float = clampf(vp.x * 0.28, 220.0, 380.0)
	lang_button.size = Vector2(button_w, 54.0)
	lang_button.position = Vector2(vp.x - button_w - 24.0, 14.0)
	info.position = Vector2(24.0, 14.0)
	info.size = Vector2(maxf(vp.x - button_w - 72.0, 200.0), 48.0)

	null_bar.position = Vector2(vp.x * 0.28, 72.0)
	null_bar.size = Vector2(vp.x * 0.44, 14.0)

	message.position = Vector2(vp.x * 0.1, vp.y * 0.30)
	message.size = Vector2(vp.x * 0.8, 120.0)

	var pw: float = clampf(vp.x * 0.20, 190.0, 260.0)
	pulse_button.size = Vector2(pw, 58.0)
	pulse_button.position = Vector2((vp.x - pw) * 0.5, vp.y - 84.0)
	energy_label.size = Vector2(pw, 28.0)
	energy_label.position = Vector2((vp.x - pw) * 0.5, vp.y - 114.0)

	hint_left.position = Vector2(28.0, vp.y - 78.0)
	hint_left.size = Vector2(vp.x * 0.34, 52.0)
	hint_right.position = Vector2(vp.x * 0.66 - 28.0, vp.y - 78.0)
	hint_right.size = Vector2(vp.x * 0.34, 52.0)


func _process(_delta: float) -> void:
	_layout()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			if lang_button.get_global_rect().has_point(t.position):
				language_requested.emit()
			elif pulse_button.get_global_rect().has_point(t.position):
				pulse_requested.emit()
			else:
				var w: float = get_viewport().get_visible_rect().size.x
				gravity_requested.emit(-1 if t.position.x < w * 0.5 else 1)
	elif event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo:
			if k.keycode == KEY_LEFT or k.keycode == KEY_A:
				gravity_requested.emit(-1)
			elif k.keycode == KEY_RIGHT or k.keycode == KEY_D:
				gravity_requested.emit(1)
			elif k.keycode == KEY_SPACE:
				pulse_requested.emit()
