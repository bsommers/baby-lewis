extends CanvasLayer
## The deduction screen: the player pins 2-3 held clues or facts and links them (deduction_board.gd holds the
## rules). Opens on the `casebook` action, pauses the game while open, and never says which links are right.

const Board: GDScript = preload("res://scripts/investigation/deduction_board.gd")

var board: RefCounted = null
var link_button: Button = null
var result_label: Label = null
var _composure_label: Label = null
var _detail: Label = null
var _list: VBoxContainer = null
var _buttons: Dictionary = {}  # ref -> Button
var _accusations: VBoxContainer = null
var _accuse_buttons: Dictionary = {}  # accusation id -> Button
var _armed: String = ""  # accusation waiting for its confirming press
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open() -> void:
	if visible or get_tree().paused or DialogRunner.is_running() or Casebook.case_data.is_empty():
		return
	board = Board.new()
	result_label.text = ""
	_detail.text = ""
	_armed = ""
	_refresh()
	visible = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	if _list.get_child_count() > 0 and _list.get_child(0) is Button:
		(_list.get_child(0) as Button).grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = _mouse_before
	get_tree().paused = false


## The pin button for a ref ("clue:x" / "fact:y"), or null when it is not held.
func input_button(ref: String) -> Button:
	return _buttons.get(ref) as Button


## The button for an accusation, or null when the player has no grounds for it (or the case is closed).
func accuse_button(id: String) -> Button:
	return _accuse_buttons.get(id) as Button


func _unhandled_input(event: InputEvent) -> void:
	var toggled: bool = InputMap.has_action("casebook") and event.is_action_pressed("casebook")
	if visible and (toggled or event.is_action_pressed("ui_cancel")):
		close()
	elif toggled:
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func _build() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.985)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)
	_text(page, "Casebook. Pin two or three things that belong together.", 26)
	_composure_label = _text(page, "", 18)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 32)
	page.add_child(cols)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size.x = 460.0
	scroll.follow_focus = true
	cols.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_detail = _text(cols, "", 20)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_FILL

	_accusations = VBoxContainer.new()
	page.add_child(_accusations)
	result_label = _text(page, "", 20)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(actions)
	link_button = Button.new()
	link_button.text = "Link"
	link_button.pressed.connect(_on_link)
	actions.add_child(link_button)
	var shut: Button = Button.new()
	shut.text = "Close (J)"
	shut.pressed.connect(close)
	actions.add_child(shut)


func _text(parent: Control, text: String, size: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func _refresh() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_buttons.clear()
	var fact_defs: Dictionary = Casebook.case_data.get("facts", {})
	for entry: Dictionary in board.call("available_inputs"):
		var ref: String = entry["ref"]
		# World-state facts (the freed valve) are not case knowledge, so they cannot be pinned.
		if entry["kind"] == "fact" and not fact_defs.has(ref.trim_prefix("fact:")):
			continue
		var b: Button = Button.new()
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("title", ("Conclusion: %s" if entry["kind"] == "fact" else "%s") % String(entry["name"]))
		b.button_pressed = (board.get("links") as PackedStringArray).has(ref)
		_mark(b)
		b.toggled.connect(_on_toggled.bind(ref, b))
		var about: String = "%s\n\n%s" % [entry["name"], entry["text"]]
		b.focus_entered.connect(func() -> void: _detail.text = about)
		b.mouse_entered.connect(func() -> void: _detail.text = about)
		_list.add_child(b)
		_buttons[ref] = b
	if _buttons.is_empty():
		_text(_list, "You have found nothing to link yet.", 18)
	_composure_label.text = "Composure %d/%d" % [Casebook.composure, Casebook.MAX_COMPOSURE]
	link_button.disabled = not board.call("can_submit")
	_refresh_accusations()


func _refresh_accusations() -> void:
	for c: Node in _accusations.get_children():
		_accusations.remove_child(c)
		c.queue_free()
	_accuse_buttons.clear()
	if bool(Casebook.flags.get("case_solved", false)):
		_text(_accusations, "The case is closed.", 20)
		return
	for id: String in board.call("available_accusations"):
		var b: Button = Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = ("Press again to accuse: %s" if id == _armed else "Accuse: %s") % String(Casebook.find_accusation(id).get("text", ""))
		b.pressed.connect(_on_accuse.bind(id))
		_accusations.add_child(b)
		_accuse_buttons[id] = b


func _on_accuse(id: String) -> void:
	if _armed != id:
		_armed = id
		_refresh_accusations()
		accuse_button(id).grab_focus()
		return
	_armed = ""
	if board.call("accuse", id):
		var boiler: String = "" if Casebook.has_fact("valve_freed") or Casebook.flags.get("exploded", false) \
				or get_tree().get_first_node_in_group("boiler") == null else " But the boiler is still climbing."
		var face: String = "" if Casebook.flags.get("crale_runs", false) else " Now face him in the boiler house."
		result_label.text = "Case solved. %s%s%s" % [String(Casebook.find_accusation(id).get("text", "")), face, boiler]
	else:
		result_label.text = "The charge does not hold. You lose a little composure."
	_refresh()


func _on_toggled(on: bool, ref: String, button: Button) -> void:
	if on != (board.get("links") as PackedStringArray).has(ref) and not board.call("toggle", ref):
		button.set_pressed_no_signal(false)
		result_label.text = "No more than three at once."
	_mark(button)
	link_button.disabled = not board.call("can_submit")


## A pinned entry is starred, so it reads at a glance.
func _mark(button: Button) -> void:
	button.text = ("* %s" if button.button_pressed else "   %s") % String(button.get_meta("title"))


func _on_link() -> void:
	if not board.call("can_submit"):
		return
	var d: Dictionary = Casebook.find_deduction_for(board.get("links"))
	var known: bool = Casebook.has_fact(String(d.get("yields", "")).trim_prefix("fact:"))
	var result: Dictionary = board.call("submit")
	if not result["ok"]:
		result_label.text = "Those do not connect. You lose a little composure."
	elif known:
		result_label.text = "You had already worked that out."
	else:
		result_label.text = "%s. %s" % [String(d.get("name", "")), String(d.get("text", ""))]
	_refresh()
