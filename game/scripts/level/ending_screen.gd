extends CanvasLayer
## The coda to Case 2: what became of Crale and of the Works, and the column Clara files. Pauses the game.

@export var chase_path: NodePath = ^"../Chase"

var title_label: Label = null
var body_label: Label = null
var again_button: Button = null
var stay_button: Button = null
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	var chase: CraleChase = get_node(chase_path) as CraleChase
	chase.case_ended.connect(open)


static func ending_text(caught: bool, saved: bool) -> String:
	var man: String = "Mr Crale went to Scotland Yard in Hale's custody, with chocolate on his cuffs and no whiskers at all." \
			if caught else "Mr Crale was not caught that night. Hale took him the next morning, at his club, over breakfast."
	var works: String = "The valve held. Penhallow's Works opened on Monday, and Hannah Penhallow sold nothing that had not been tasted." \
			if saved else "The boiling house went up before dawn. Nobody was inside. Hannah Penhallow will be scraping the walls until spring."
	return "%s\n\n%s\n\nClara wrote it up before the ink on the order paper was dry: THE HOUSE WAS NOT IN BAD AIR. The Water and Sewers Bill divides again on Thursday." % [man, works]


func open(caught: bool, saved: bool) -> void:
	title_label.text = "Case closed" if caught and saved else "Case closed, at a cost"
	body_label.text = ending_text(caught, saved)
	visible = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	again_button.grab_focus()


func close() -> void:
	visible = false
	Input.mouse_mode = _mouse_before
	get_tree().paused = false


func _again() -> void:
	close()
	get_tree().reload_current_scene()


func _build() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.985)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var page: VBoxContainer = VBoxContainer.new()
	page.custom_minimum_size.x = 820.0
	page.add_theme_constant_override("separation", 24)
	centre.add_child(page)
	title_label = _text(page, 36)
	body_label = _text(page, 22)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	page.add_child(actions)
	again_button = Button.new()
	again_button.text = "Start the case again"
	again_button.pressed.connect(_again)
	actions.add_child(again_button)
	stay_button = Button.new()
	stay_button.text = "Look around"
	stay_button.pressed.connect(close)
	actions.add_child(stay_button)


func _text(parent: Control, size: int) -> Label:
	var l: Label = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l
