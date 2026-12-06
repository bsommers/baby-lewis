extends CanvasLayer
## Minimal, unstyled dialog UI (W1-C): subtitle box (speaker + line), choice buttons, Continue / Press / Present.
## Listens only to Events.dialog_* and drives DialogRunner; it never reads dialog JSON.
## Present lists the clues the current node reacts to that the player holds (Casebook.has_clue).

@onready var panel: PanelContainer = $Panel
@onready var speaker_label: Label = $Panel/Box/Speaker
@onready var text_label: Label = $Panel/Box/Text
@onready var choices_box: VBoxContainer = $Panel/Box/Choices
@onready var continue_button: Button = $Panel/Box/Actions/Continue
@onready var press_button: Button = $Panel/Box/Actions/Press
@onready var present_button: MenuButton = $Panel/Box/Actions/Present

var _present_ids: PackedStringArray = []


func _ready() -> void:
	panel.visible = false
	Events.dialog_started.connect(_on_started)
	Events.dialog_line.connect(_on_line)
	Events.dialog_choices.connect(_on_choices)
	Events.dialog_ended.connect(_on_ended)
	continue_button.pressed.connect(func() -> void: DialogRunner.advance())
	press_button.pressed.connect(func() -> void: DialogRunner.press())
	present_button.about_to_popup.connect(_fill_present)
	present_button.get_popup().id_pressed.connect(_on_present_picked)


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible and event.is_action_pressed("ui_accept") and continue_button.visible:
		DialogRunner.advance()
		get_viewport().set_input_as_handled()


func _on_started(_dialog_id: String) -> void:
	panel.visible = true
	_clear_choices()


func _on_line(_dialog_id: String, _node_id: String, speaker: String, text: String, _shot: String, _anim: String) -> void:
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	text_label.text = text
	_clear_choices()
	_refresh_actions()


func _on_choices(_dialog_id: String, _node_id: String, choices: Array) -> void:
	_clear_choices()
	for i: int in choices.size():
		var b: Button = Button.new()
		b.text = "%d. %s" % [i + 1, String(choices[i].get("text", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var pos: int = i
		b.pressed.connect(func() -> void: DialogRunner.choose(pos))
		choices_box.add_child(b)
	_refresh_actions()
	if choices_box.get_child_count() > 0:
		_focus_first.call_deferred()


func _focus_first() -> void:
	if choices_box.get_child_count() > 0 and choices_box.get_child(0).is_inside_tree():
		(choices_box.get_child(0) as Button).grab_focus()


func _on_ended(_dialog_id: String, _end_node: String) -> void:
	panel.visible = false
	_clear_choices()


func _refresh_actions() -> void:
	var choosing: bool = DialogRunner.is_choosing()
	continue_button.visible = DialogRunner.is_running() and not choosing
	press_button.visible = DialogRunner.can_press()
	present_button.visible = not _held_presentable().is_empty()


func _held_presentable() -> PackedStringArray:
	var out: PackedStringArray = []
	for ref: String in DialogRunner.presentable():
		if Casebook.has_clue(ref.trim_prefix("clue:")) and not ref in out:
			out.append(ref)
	return out


func _fill_present() -> void:
	var popup: PopupMenu = present_button.get_popup()
	popup.clear()
	_present_ids = _held_presentable()
	for i: int in _present_ids.size():
		popup.add_item(_present_ids[i].trim_prefix("clue:").replace("_", " "), i)


func _on_present_picked(id: int) -> void:
	if id >= 0 and id < _present_ids.size():
		DialogRunner.present(_present_ids[id])


func _clear_choices() -> void:
	for c: Node in choices_box.get_children():
		choices_box.remove_child(c)
		c.queue_free()
