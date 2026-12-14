extends CanvasLayer
## Interaction prompt, the latest message line, and the boiler countdown for Case 2.

@export var director_path: NodePath

var _prompt: Label
var _message: Label
var _timer: Label
var _objective: Label
var _msg_left: float = 0.0


func _ready() -> void:
	_prompt = _label(Vector2(0.5, 0.82))
	_message = _label(Vector2(0.5, 0.08))
	_timer = _label(Vector2(0.9, 0.05))
	_label(Vector2(0.08, 0.95)).text = "[J] Casebook"
	_objective = _label(Vector2(0.5, 0.2))
	_message.custom_minimum_size.x = 900.0
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Events.message.connect(func(t: String) -> void:
		_message.text = t
		_msg_left = maxf(5.0, t.length() / 25.0))


func _label(anchor: Vector2) -> Label:
	var l: Label = Label.new()
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.anchor_left = anchor.x
	l.anchor_right = anchor.x
	l.anchor_top = anchor.y
	l.anchor_bottom = anchor.y
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l


func _process(delta: float) -> void:
	var d: Case02Director = get_node_or_null(director_path) as Case02Director
	if d == null:
		return
	_prompt.text = d.prompt_text
	_msg_left -= delta
	if _msg_left <= 0.0:
		_message.text = ""
	var chase: CraleChase = d.get_node_or_null(^"../Chase") as CraleChase
	_objective.text = chase.objective() if chase != null else ""
	var p: BoilerPressure = d.pressure
	if p != null and p.running and not p.freed and not p.has_burst:
		_timer.text = "BOILER  %d s" % int(ceilf(p.seconds_left()))
	else:
		_timer.text = ""
