extends RefCounted
## The named trades of a `district/v1` street: a facade whose JSON entry has "business". Each gets its own wall
## (brick colour and bond, stucco, ashlar or weatherboard), roofline, frontage, window stock and pavement props,
## a fascia sign, and a hanging board that reads from up and down the street. Exteriors only.
## `b` is the district_builder, whose primitives this draws with; `f` is the facade frame (front on z = 0).
## JSON: business, sign, wall, storeys, roof, paint, board (hanging sign text), bay (canted upper bay).

const GOLD: Color = Color(0.92, 0.77, 0.42)
const CREAM: Color = Color(0.88, 0.84, 0.70)


static func build(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var kind: String = String(seg["business"])
	f.add_to_group(&"business")
	f.set_meta(&"business", kind)
	f.set_meta(&"sign", String(seg.get("sign", "")))
	var storeys: int = int(seg.get("storeys", 3))
	var h: float = b.GROUND_STOREY + (storeys - 1) * b.STOREY
	var style: String = String(seg.get("wall", "stock"))
	var wall: Material = wall_material(b, style)
	b._box(f, Vector3(0, h * 0.5, -b.DEPTH * 0.5), Vector3(w, h, b.DEPTH), wall)
	b._collide(f.transform * Vector3(0, h * 0.5, -b.DEPTH * 0.5), (f.basis * Vector3(w, h, b.DEPTH)).abs())
	b._box(f, Vector3(0, b.GROUND_STOREY, 0.05), Vector3(w, 0.18, 0.14), _stone(b))
	_upper(b, f, seg, w, storeys, style)
	_roof(b, f, String(seg.get("roof", "parapet")), w, h, wall)
	_downpipe(b, f, w, h)
	match kind:
		"tannery":
			_tannery(b, f, seg, w)
		"butcher":
			_butcher(b, f, seg, w)
		"pub":
			_pub(b, f, seg, w)
		"clothier":
			_clothier(b, f, seg, w)
		"bakery":
			_bakery(b, f, seg, w)
		"accountant":
			_accountant(b, f, seg, w)
		"investigator":
			_investigator(b, f, seg, w)
		_:
			push_error("business_front: unknown business '%s'" % kind)


# --- walls and upper floors ----------------------------------------------------------------------

static func wall_material(b: Node3D, style: String) -> Material:
	match style:
		"stock":  # London stock yellow, Flemish bond
			return _brick(b, style, Color(0.66, 0.51, 0.24), Color(0.55, 0.33, 0.20), 0.08, 0.3, 1)
		"red":  # red brick, English bond
			return _brick(b, style, Color(0.50, 0.24, 0.16), Color(0.52, 0.17, 0.11), 0.85, 0.25, 2)
		"soot":  # soot-blackened, stretcher bond
			return _brick(b, style, Color(0.20, 0.17, 0.15), Color(0.22, 0.12, 0.10), 0.3, 0.8, 0)
		"stucco":
			return b._worn("biz_stucco", 1, Color(0.62, 0.56, 0.42), 0.9, Color(0.34, 0.18, 0.12), 0.45)
		"stone":
			return b._worn("biz_ashlar", 5, Color(0.50, 0.47, 0.39), 0.85, Color(0.2, 0.19, 0.17), 0.7)
		"tar":  # tarred weatherboard
			return b._worn("biz_tar", 4, Color(0.17, 0.12, 0.085), 0.65, Color(0.22, 0.16, 0.10), 0.7)
		"sage":  # painted weatherboard
			return b._worn("biz_sage", 4, Color(0.36, 0.43, 0.34), 0.75, Color(0.22, 0.16, 0.10), 0.6)
	push_error("business_front: unknown wall '%s'" % style)
	return b.BRICK[0]


static func _brick(b: Node3D, key: String, stock: Color, red: Color, red_fraction: float, soot: float,
		bond: int) -> Material:
	var k: String = "biz_brick_" + key
	if not b._mats.has(k):
		var m: ShaderMaterial = b.BRICK[0].duplicate() as ShaderMaterial
		m.set_shader_parameter(&"stock_color", stock)
		m.set_shader_parameter(&"red_color", red)
		m.set_shader_parameter(&"red_fraction", red_fraction)
		m.set_shader_parameter(&"soot_amount", soot)
		m.set_shader_parameter(&"bond", bond)
		b._mats[k] = m
	return b._mats[k]


static func _upper(b: Node3D, f: Node3D, seg: Dictionary, w: float, storeys: int, style: String) -> void:
	var cols: int = maxi(2, int(w / 2.3))
	var bay: bool = bool(seg.get("bay", false))
	var timber: Material = _paint(b, Color(String(seg.get("paint", "#3A2A20"))))
	var red_arch: Material = b._std("gauged", Color(0.46, 0.16, 0.09), 0.85)
	var stucco_trim: Material = b._worn("biz_trim", 1, Color(0.66, 0.62, 0.52), 0.85, Color(0.3, 0.16, 0.1), 0.3)
	for s: int in range(1, storeys):
		var wh: float = 1.75 if s == 1 else (1.55 if s == 2 else 1.25)
		var cy: float = b.GROUND_STOREY + (s - 1) * b.STOREY + 1.55
		for c: int in cols:
			var cx: float = -w * 0.5 + (c + 0.5) * w / cols
			if bay and s == 1 and absf(cx) < 1.9:
				continue
			b._sash(f, Vector3(cx, cy, 0.0), Vector2(1.0, wh), b.upper_kind(0.14, 0.25))
			match style:
				"stock":  # gauged red brick arch
					b._box(f, Vector3(cx, cy + wh * 0.5 + 0.3, 0.02), Vector3(1.2, 0.2, 0.05), red_arch)
				"red", "stucco":  # hood mould
					b._box(f, Vector3(cx, cy + wh * 0.5 + 0.3, 0.1), Vector3(1.4, 0.1, 0.2), stucco_trim)
				"tar", "sage":  # open shutters
					for sx: float in [-1.0, 1.0]:
						b._box(f, Vector3(cx + sx * 0.76, cy, 0.05), Vector3(0.4, wh, 0.05), timber)
	if bay:
		_bay(b, f, b.GROUND_STOREY + 1.55, timber)
	if style == "stone":
		for sx: float in [-1.0, 1.0]:  # giant pilasters
			var top: float = b.GROUND_STOREY + (storeys - 1) * b.STOREY
			b._box(f, Vector3(sx * (w * 0.5 - 0.22), (b.GROUND_STOREY + top) * 0.5, 0.07),
					Vector3(0.36, top - b.GROUND_STOREY, 0.14), _stone(b))
	if style == "tar" or style == "sage":
		for sx: float in [-1.0, 1.0]:  # corner boards
			var th: float = b.GROUND_STOREY + (storeys - 1) * b.STOREY
			b._box(f, Vector3(sx * (w * 0.5 - 0.09), th * 0.5, 0.05), Vector3(0.18, th, 0.1), timber)


## A canted bay hung on the first floor.
static func _bay(b: Node3D, f: Node3D, cy: float, wood: Material) -> void:
	var out: float = 0.5
	for face: Array in [[0.0, out, 0.0, 1.5], [-1.0, out * 0.5, -45.0, out * 1.414], [1.0, out * 0.5, 45.0, out * 1.414]]:
		var n: Node3D = Node3D.new()
		n.position = Vector3(float(face[0]) * (0.75 + out * 0.5), cy, float(face[1]))
		n.rotation_degrees.y = float(face[2])
		f.add_child(n)
		var fw: float = float(face[3])
		b._box(n, Vector3(0, 0, -0.04), Vector3(fw, 2.2, 0.06), wood)
		b._pane(n, Vector3(0, 0.05, 0.0), Vector2(fw - 0.18, 1.6), "red_curtain" if float(face[0]) == 0.0 else "candle",
				Vector2(3, 4) if fw > 1.0 else Vector2(1, 4))
		for dy: float in [-1.12, 1.12]:
			b._box(n, Vector3(0, dy, -0.02), Vector3(fw + 0.08, 0.14, 0.16), _stone(b))
	for dy: float in [-1.15, 1.15]:
		b._box(f, Vector3(0, cy + dy, out * 0.5 - 0.02), Vector3(1.5, 0.1, out), _stone(b))
	b._box(f, Vector3(0, cy - 1.35, 0.12), Vector3(1.1, 0.3, 0.26), _stone(b))  # corbel


# --- rooflines -----------------------------------------------------------------------------------

static func _roof(b: Node3D, f: Node3D, kind: String, w: float, h: float, wall: Material) -> void:
	var slate: Material = b._wet("slate", Color(0.11, 0.115, 0.135), 0.55)
	var stone: Material = _stone(b)
	var chimney: Material = wall_material(b, "soot")
	var d: float = b.DEPTH
	var rise: float = 1.9
	match kind:
		"parapet":
			b._box(f, Vector3(0, h + 0.4, -0.15), Vector3(w, 0.8, 0.3), wall)
			b._box(f, Vector3(0, h + 0.86, -0.1), Vector3(w + 0.05, 0.14, 0.45), stone)
			b._box(f, Vector3(0, h - 0.12, 0.12), Vector3(w, 0.16, 0.24), stone)
			b._prism(f, Vector3(0, h + rise * 0.35, -d * 0.5 - 0.3), Vector3(d - 0.8, rise * 0.7, w), 90.0, slate)
		"gable":  # the end of the roof faces the street
			rise = 2.6
			b._prism(f, Vector3(0, h + rise * 0.5, -0.16), Vector3(w, rise, 0.32), 0.0, wall)
			b._prism(f, Vector3(0, h + rise * 0.5 - 0.04, -d * 0.5 - 0.16), Vector3(w, rise, d - 0.32), 0.0, slate)
			var slope: float = atan2(rise, w * 0.5)
			var barge: Material = _paint(b, Color(0.55, 0.50, 0.40))
			for sx: float in [-1.0, 1.0]:
				var rafter: MeshInstance3D = b._box(f, Vector3(sx * w * 0.25, h + rise * 0.5 + 0.06, 0.08),
						Vector3(Vector2(w * 0.5, rise).length(), 0.18, 0.14), barge)
				rafter.rotation.z = -sx * slope
			b._pane(f, Vector3(0, h + 0.9, 0.012), Vector2(0.7, 0.8), "dim", Vector2(2, 2))
		"stepped":
			rise = 2.4
			for i: int in 4:
				var sw: float = w * (1.0 - i * 0.23)
				b._box(f, Vector3(0, h + 0.3 + i * 0.6, -0.16), Vector3(sw, 0.6, 0.32), wall)
				b._box(f, Vector3(0, h + 0.62 + i * 0.6, -0.12), Vector3(sw + 0.1, 0.08, 0.44), stone)
			b._prism(f, Vector3(0, h + 0.9, -d * 0.5 - 0.3), Vector3(d - 0.8, 1.8, w), 90.0, slate)
		"pediment":
			rise = 1.7
			b._box(f, Vector3(0, h + 0.1, 0.12), Vector3(w, 0.3, 0.3), stone)
			b._prism(f, Vector3(0, h + 0.25 + 0.6, 0.0), Vector3(w * 0.8, 1.2, 0.22), 0.0, stone)
			b._prism(f, Vector3(0, h + 0.25 + 0.45, 0.115), Vector3(w * 0.55, 0.75, 0.02), 0.0, wall)
			b._prism(f, Vector3(0, h + rise * 0.5, -d * 0.5 - 0.2), Vector3(d - 0.4, rise, w), 90.0, slate)
		"mansard":
			rise = 1.8
			var tip: float = atan2(0.8, rise)
			var front: MeshInstance3D = b._box(f, Vector3(0, h + rise * 0.5, -0.4),
					Vector3(w - 0.3, Vector2(0.8, rise).length(), 0.12), slate)
			front.rotation.x = -tip
			b._box(f, Vector3(0, h + rise * 0.5 - 0.05, -d * 0.5 - 0.4), Vector3(w - 0.3, rise, d - 0.9), slate)
			b._box(f, Vector3(0, h + 0.06, 0.06), Vector3(w, 0.14, 0.36), stone)
			for sx: float in [-1.0, 1.0]:  # party walls
				b._box(f, Vector3(sx * (w * 0.5 - 0.14), h + 1.05, -d * 0.5), Vector3(0.28, 2.1, d), wall)
			for x: float in [-w * 0.22, w * 0.22]:
				b._box(f, Vector3(x, h + 0.8, -0.4), Vector3(1.0, 1.1, 0.6), _paint(b, Color(0.55, 0.50, 0.40)))
				b._pane(f, Vector3(x, h + 0.8, -0.09), Vector2(0.72, 0.85), "oil" if x < 0.0 else "dark", Vector2(2, 2))
				b._prism(f, Vector3(x, h + 1.55, -0.45), Vector3(1.2, 0.45, 0.75), 0.0, slate)
		"loft":  # a tanner's louvred drying loft under a low roof
			rise = 2.6
			var slat: Material = _paint(b, Color(0.20, 0.13, 0.08))
			b._box(f, Vector3(0, h + 0.75, -d * 0.5 - 0.35), Vector3(w - 0.3, 1.5, d - 0.7),
					b._std("void", Color(0.008, 0.006, 0.005), 1.0))
			for i: int in 6:
				var louvre: MeshInstance3D = b._box(f, Vector3(0, h + 0.14 + i * 0.25, -0.22), Vector3(w - 0.2, 0.17, 0.05), slat)
				louvre.rotation_degrees.x = 32.0
			for i: int in int(w / 1.3) + 1:
				b._box(f, Vector3(-w * 0.5 + 0.1 + i * (w - 0.2) / int(w / 1.3), h + 0.75, -0.14), Vector3(0.14, 1.5, 0.16), slat)
			b._prism(f, Vector3(0, h + 1.5 + 0.55, -d * 0.5), Vector3(d + 0.4, 1.1, w), 90.0, slate)
		_:
			push_error("business_front: unknown roof '%s'" % kind)
	b._chimneys(f, w, h, rise, chimney)


static func _downpipe(b: Node3D, f: Node3D, w: float, h: float) -> void:
	b._cyl(f, Vector3(w * 0.5 - 0.06, h * 0.5, 0.14), 0.05, 0.05, h, b._iron())


# --- shared frontage parts -----------------------------------------------------------------------

static func _stone(b: Node3D) -> Material:
	return b._worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))


static func _paint(b: Node3D, col: Color) -> Material:
	return b._worn("paint_" + col.to_html(), 0, col, 0.45, Color(0.22, 0.16, 0.10))


static func _flat(b: Node3D, col: Color, rough: float = 0.8, metal: float = 0.0) -> Material:
	return b._std("biz_%s_%.2f_%.2f" % [col.to_html(), rough, metal], col, rough, metal)


static func _ball(b: Node3D, p: Node3D, at: Vector3, r: float, scale: Vector3, mat: Material) -> MeshInstance3D:
	var s: MeshInstance3D = b._sphere(p, at, r, mat)
	s.scale = scale
	return s


## Something on the pavement the player cannot walk through; `size` is in the facade's frame.
static func _solid(b: Node3D, f: Node3D, at: Vector3, size: Vector3) -> void:
	b._collide(f.transform * at, (f.basis * size).abs())


static func _fascia(b: Node3D, f: Node3D, seg: Dictionary, w: float, wood: Material, lit: Color = GOLD) -> void:
	b._box(f, Vector3(0, 2.93, 0.14), Vector3(w - 0.14, 0.52, 0.2), wood)
	b._box(f, Vector3(0, 3.24, 0.19), Vector3(w - 0.06, 0.1, 0.34), wood)
	for sx: float in [-1.0, 1.0]:  # consoles closing the fascia
		b._box(f, Vector3(sx * (w * 0.5 - 0.14), 2.93, 0.22), Vector3(0.2, 0.62, 0.3), wood)
	b._sign(f, String(seg.get("sign", "")), Vector3(0, 2.93, 0.246), w - 0.8, 0.36, lit)
	var lamp: OmniLight3D = OmniLight3D.new()  # picks the lettering out of the dark
	lamp.name = "SignLight"
	lamp.position = Vector3(0, 3.05, 1.0)
	lamp.light_color = Color("#FFC074")
	lamp.light_energy = 0.55
	lamp.omni_range = 2.6
	f.add_child(lamp)


static func _glow(f: Node3D, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "ShopGlow"
	glow.position = at
	glow.light_color = col
	glow.light_energy = energy
	glow.omni_range = reach
	glow.light_volumetric_fog_energy = 1.2
	f.add_child(glow)


## A lit display window from x0 to x1 with its sill, glazing bars and riser.
static func _window(b: Node3D, f: Node3D, x0: float, x1: float, wood: Material, kind: String = "shop",
		panes: float = 0.7) -> void:
	var ww: float = x1 - x0
	var cx: float = (x0 + x1) * 0.5
	b._pane(f, Vector3(cx, 1.68, 0.056), Vector2(ww, 1.74), kind, Vector2(maxf(2.0, roundf(ww / panes)), 3))
	b._box(f, Vector3(cx, 0.4, 0.14), Vector3(ww + 0.12, 0.72, 0.2), wood)
	b._box(f, Vector3(cx, 0.8, 0.19), Vector3(ww + 0.22, 0.08, 0.36), wood)  # sill the display stands on
	for x: float in [x0 - 0.06, x1 + 0.06]:
		b._box(f, Vector3(x, 1.4, 0.14), Vector3(0.14, 2.6, 0.2), wood)


## The board that hangs out over the pavement: the trade's emblem and name, both faces.
static func _hanging(b: Node3D, f: Node3D, seg: Dictionary, x: float, ground: Color) -> void:
	var iron: Material = b._iron()
	b._box(f, Vector3(x, 4.36, 0.55), Vector3(0.05, 0.05, 1.1), iron)
	var brace: MeshInstance3D = b._box(f, Vector3(x, 4.56, 0.28), Vector3(0.03, 0.03, 0.66), iron)
	brace.rotation_degrees.x = 35.0
	b._box(f, Vector3(x, 3.83, 0.62), Vector3(0.07, 0.96, 0.9), _paint(b, ground))
	for z: float in [0.3, 0.94]:
		b._box(f, Vector3(x, 4.33, z), Vector3(0.02, 0.06, 0.02), iron)
	var lines: PackedStringArray = String(seg.get("board", "")).split("\n")
	var longest: int = 1
	for line: String in lines:
		longest = maxi(longest, line.length())
	for side: float in [-1.0, 1.0]:
		var n: Node3D = Node3D.new()
		n.name = "Board%s" % ("A" if side < 0.0 else "B")
		n.position = Vector3(x + side * 0.042, 3.83, 0.62)
		n.rotation_degrees.y = 90.0 * side
		f.add_child(n)
		for gy: float in [-0.45, 0.45]:
			b._box(n, Vector3(0, gy, 0), Vector3(0.86, 0.025, 0.01), _flat(b, Color(0.6, 0.45, 0.14), 0.4, 0.6))
		_emblem(b, n, String(seg["business"]))
		var l: Label3D = Label3D.new()
		l.text = String(seg.get("board", ""))
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = minf(0.17 / 64.0, 0.8 / (longest * 40.0))
		l.line_spacing = -8.0
		l.modulate = CREAM
		l.shaded = false  # must read at night from down the street
		l.position = Vector3(0, -0.22, 0.012)
		n.add_child(l)


static func _emblem(b: Node3D, n: Node3D, kind: String) -> void:
	var at: Vector3 = Vector3(0, 0.19, 0.02)
	match kind:
		"pub":
			_parrot_or_tankard(b, n, at)
		"tannery":  # a stretched hide
			var hide: Material = _flat(b, Color(0.55, 0.36, 0.17))
			b._box(n, at, Vector3(0.24, 0.32, 0.02), hide)
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					var leg: MeshInstance3D = b._box(n, at + Vector3(sx * 0.15, sy * 0.14, 0), Vector3(0.14, 0.07, 0.018), hide)
					leg.rotation_degrees.z = sx * sy * 35.0
		"butcher":  # a cleaver
			b._box(n, at + Vector3(-0.05, 0.02, 0), Vector3(0.3, 0.2, 0.02), _flat(b, Color(0.65, 0.67, 0.70), 0.35, 0.7))
			b._box(n, at + Vector3(0.2, 0.08, 0), Vector3(0.22, 0.055, 0.03), _flat(b, Color(0.35, 0.2, 0.08)))
		"clothier":  # a tall hat
			var felt: Material = _flat(b, Color(0.62, 0.55, 0.38), 0.6)
			b._box(n, at + Vector3(0, -0.11, 0), Vector3(0.36, 0.045, 0.02), felt)
			b._box(n, at + Vector3(0, 0.05, 0), Vector3(0.22, 0.28, 0.02), felt)
			b._box(n, at + Vector3(0, -0.05, 0.012), Vector3(0.22, 0.05, 0.005), _flat(b, Color(0.4, 0.05, 0.06)))
		"bakery":  # a wheat sheaf of loaves
			var crust: Material = _flat(b, Color(0.70, 0.42, 0.13), 0.6)
			for i: int in 3:
				var loaf: MeshInstance3D = _ball(b, n, at + Vector3((i - 1) * 0.16, -0.03 if i != 1 else 0.07, 0), 0.11,
						Vector3(0.75, 1.0, 0.2), crust)
				loaf.rotation_degrees.z = (1 - i) * 25.0
		"accountant":  # an open ledger
			for sx: float in [-1.0, 1.0]:
				var leaf: MeshInstance3D = b._box(n, at + Vector3(sx * 0.12, 0, 0), Vector3(0.23, 0.26, 0.015), _flat(b, CREAM, 0.9))
				leaf.rotation_degrees.z = sx * 6.0
				for i: int in 4:
					b._box(n, at + Vector3(sx * 0.12, 0.08 - i * 0.05, 0.011), Vector3(0.17, 0.012, 0.003), _flat(b, Color(0.1, 0.07, 0.05)))
		"investigator":  # a magnifying glass
			var brass: Material = _flat(b, Color(0.72, 0.52, 0.16), 0.35, 0.8)
			var rim: MeshInstance3D = b._cyl(n, at + Vector3(-0.05, 0.03, 0), 0.17, 0.17, 0.02, brass, 16)
			rim.rotation_degrees.x = 90.0
			var glass: MeshInstance3D = b._cyl(n, at + Vector3(-0.05, 0.03, 0.006), 0.13, 0.13, 0.02,
					_flat(b, Color(0.35, 0.55, 0.62), 0.1), 16)
			glass.rotation_degrees.x = 90.0
			var grip: MeshInstance3D = b._box(n, at + Vector3(0.14, -0.14, 0), Vector3(0.22, 0.05, 0.03), brass)
			grip.rotation_degrees.z = -42.0


static func _parrot_or_tankard(b: Node3D, n: Node3D, at: Vector3) -> void:
	if "PARROT" in String((n.get_parent() as Node3D).get_meta(&"sign", "")):
		var p: Node3D = _parrot(b, n, at + Vector3(0, 0.02, 0.01), 0.62)
		p.scale.z *= 0.2
		return
	var pewter: Material = _flat(b, Color(0.60, 0.62, 0.66), 0.3, 0.8)
	b._box(n, at, Vector3(0.2, 0.28, 0.02), pewter)
	b._box(n, at + Vector3(0.16, 0, 0), Vector3(0.05, 0.18, 0.02), pewter)
	for sx: float in [-1.0, 0.0, 1.0]:
		_ball(b, n, at + Vector3(sx * 0.07, 0.16, 0), 0.06, Vector3(1, 1, 0.3), _flat(b, CREAM))


## A parrot, facing +x of `parent`, standing about 0.6 m tall at scale 1.
static func _parrot(b: Node3D, parent: Node3D, at: Vector3, s: float) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = "Parrot"
	p.position = at
	p.scale = Vector3(s, s, s)
	parent.add_child(p)
	var green: Material = _flat(b, Color(0.10, 0.55, 0.16), 0.5)
	var yellow: Material = _flat(b, Color(0.90, 0.72, 0.08), 0.5)
	var red: Material = _flat(b, Color(0.72, 0.08, 0.05), 0.5)
	var dark: Material = _flat(b, Color(0.03, 0.03, 0.03), 0.4)
	var body: MeshInstance3D = _ball(b, p, Vector3(0, 0, 0), 0.16, Vector3(0.85, 1.35, 0.85), green)
	body.rotation_degrees.z = -18.0
	_ball(b, p, Vector3(0.1, 0.25, 0), 0.11, Vector3.ONE, green)
	_ball(b, p, Vector3(0.13, 0.33, 0), 0.06, Vector3(1.0, 0.8, 0.9), yellow)
	_ball(b, p, Vector3(0.18, 0.27, 0.08), 0.022, Vector3.ONE, dark)
	_ball(b, p, Vector3(0.18, 0.27, -0.08), 0.022, Vector3.ONE, dark)
	var beak: MeshInstance3D = b._cyl(p, Vector3(0.23, 0.21, 0), 0.0, 0.055, 0.13, yellow, 6)
	beak.rotation_degrees.z = -125.0
	var wing: MeshInstance3D = _ball(b, p, Vector3(-0.05, 0.0, 0.12), 0.1, Vector3(0.8, 1.6, 0.35), red)
	wing.rotation_degrees.z = -30.0
	var tail: MeshInstance3D = b._box(p, Vector3(-0.17, -0.3, 0), Vector3(0.09, 0.4, 0.06), red)
	tail.rotation_degrees.z = -30.0
	b._box(p, Vector3(0.02, -0.22, 0), Vector3(0.42, 0.04, 0.04), _flat(b, Color(0.4, 0.26, 0.1)))
	return p


# --- the trades ----------------------------------------------------------------------------------

static func _tannery(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var wood: Material = _paint(b, Color(String(seg.get("paint", "#4A2E1C"))))
	var plank: Material = _paint(b, Color(0.24, 0.16, 0.10))
	_fascia(b, f, seg, w, wood, CREAM)
	# the cart doors, one leaf ajar on a lamp-lit yard passage
	var dx: float = w * 0.5 - 1.5
	b._pane(f, Vector3(dx, 1.3, 0.012), Vector2(1.9, 2.5), "dim", Vector2(1, 1))
	for i: int in 4:
		b._box(f, Vector3(dx - 0.95 + 0.12 + i * 0.25, 1.3, 0.07), Vector3(0.23, 2.5, 0.07), plank)
	for y: float in [0.45, 2.15]:
		b._box(f, Vector3(dx - 0.47, y, 0.12), Vector3(0.96, 0.1, 0.03), b._iron())
	for sx: float in [-1.0, 1.0]:
		b._box(f, Vector3(dx + sx * 1.05, 1.35, 0.1), Vector3(0.18, 2.7, 0.18), wood)
	# hides stretched on frames to dry
	var x: float = -w * 0.5 + 0.95
	for i: int in 3:
		var tone: Color = [Color(0.56, 0.38, 0.20), Color(0.40, 0.24, 0.13), Color(0.62, 0.50, 0.33)][i]
		var rack: Node3D = Node3D.new()
		rack.position = Vector3(x + i * 1.35, 1.5, 0.16)
		f.add_child(rack)
		for sx: float in [-1.0, 1.0]:
			b._box(rack, Vector3(sx * 0.55, -0.1, 0), Vector3(0.08, 2.0, 0.08), plank)
		for y: float in [-0.75, 0.78]:
			b._box(rack, Vector3(0, y, 0), Vector3(1.2, 0.08, 0.08), plank)
		var skin: Material = _flat(b, tone, 0.85)
		b._box(rack, Vector3(0, 0.02, 0.01), Vector3(0.68, 1.1, 0.025), skin)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var leg: MeshInstance3D = b._box(rack, Vector3(sx * 0.38, sy * 0.52, 0.012), Vector3(0.36, 0.17, 0.022), skin)
				leg.rotation_degrees.z = sx * sy * 36.0
				var cord: MeshInstance3D = b._box(rack, Vector3(sx * 0.5, sy * 0.68, 0.012), Vector3(0.2, 0.012, 0.012), wood)
				cord.rotation_degrees.z = sx * sy * 40.0
	_solid(b, f, Vector3(x + 1.35, 1.2, 0.14), Vector3(3.9, 2.4, 0.22))
	# tan pit tubs on the pavement
	for i: int in 2:
		var at: Vector3 = Vector3(x + 0.35 + i * 1.5, 0.28, 0.62)
		b._cyl(f, at, 0.36, 0.32, 0.46, plank, 14)
		b._cyl(f, at + Vector3(0, 0.235, 0), 0.31, 0.31, 0.02, _flat(b, Color(0.14, 0.06, 0.02), 0.08), 14)
		for y: float in [-0.12, 0.14]:
			b._cyl(f, at + Vector3(0, y, 0), 0.37, 0.37, 0.04, b._iron(), 14)
		_solid(b, f, at + Vector3(0, 0.2, 0), Vector3(0.74, 0.9, 0.74))
	b._lantern(f, Vector3(dx - 1.25, 2.45, 0.42), 1.2, 5.0)
	_glow(f, Vector3(-w * 0.2, 1.9, 1.3), Color("#FFA860"), 0.8, 4.2)
	_hanging(b, f, seg, -w * 0.5 + 0.35, Color(0.20, 0.10, 0.05))


static func _butcher(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#6E1F1C")))
	var wood: Material = _paint(b, paint)
	var door_x: float = -w * 0.5 + 0.95
	b._door(f, door_x, paint)
	var x0: float = door_x + 0.9
	var x1: float = w * 0.5 - 0.3
	var tile: Material = _flat(b, Color(0.55, 0.58, 0.55), 0.25)
	b._box(f, Vector3((x0 + x1) * 0.5, 0.4, 0.246), Vector3(x1 - x0 - 0.1, 0.56, 0.01), tile)
	_window(b, f, x0, x1, wood)
	_fascia(b, f, seg, w, wood)
	# joints and sausages on the rail
	var rail: Material = _flat(b, Color(0.7, 0.55, 0.2), 0.35, 0.8)
	b._box(f, Vector3((x0 + x1) * 0.5, 2.5, 0.34), Vector3(x1 - x0, 0.035, 0.035), rail)
	var meat: Material = _flat(b, Color(0.55, 0.12, 0.09), 0.55)
	var fat: Material = _flat(b, Color(0.82, 0.68, 0.55), 0.6)
	var x: float = x0 + 0.3
	var i: int = 0
	while x < x1 - 0.2:
		b._box(f, Vector3(x, 2.42, 0.34), Vector3(0.012, 0.16, 0.012), b._iron())
		if i % 3 == 2:  # a string of sausages
			for k: int in 7:
				var link: MeshInstance3D = _ball(b, f, Vector3(x + 0.04 * sin(k * 2.1), 2.28 - k * 0.11, 0.34), 0.045,
						Vector3(0.9, 1.5, 0.9), meat)
				link.rotation_degrees.z = 20.0 * sin(k * 1.7)
		else:  # a side of meat
			_ball(b, f, Vector3(x, 1.98, 0.32), 0.19, Vector3(0.85, 1.7, 0.55), meat)
			_ball(b, f, Vector3(x + 0.02, 2.0, 0.39), 0.1, Vector3(0.6, 2.2, 0.4), fat)
			b._cyl(f, Vector3(x, 1.55, 0.32), 0.05, 0.02, 0.3, fat, 6)
		x += 0.55
		i += 1
	for k: int in int((x1 - x0) / 0.5):
		_ball(b, f, Vector3(x0 + 0.3 + k * 0.5, 0.92, 0.22), 0.13, Vector3(1.3, 0.55, 0.8), meat if k % 2 == 0 else fat)
	# striped awning above the rail
	var stripes: int = int((x1 - x0 + 0.4) / 0.28)
	for k: int in stripes:
		var at: Vector3 = Vector3(x0 - 0.2 + (k + 0.5) * (x1 - x0 + 0.4) / stripes, 2.64, 0.55)
		var cloth: Material = _flat(b, Color(0.60, 0.07, 0.07) if k % 2 == 0 else Color(0.78, 0.74, 0.62), 0.9)
		var slat: MeshInstance3D = b._box(f, at, Vector3((x1 - x0 + 0.4) / stripes, 0.03, 0.66), cloth)
		slat.rotation_degrees.x = 16.0
		b._box(f, at + Vector3(0, -0.15, 0.32), Vector3((x1 - x0 + 0.4) / stripes - 0.02, 0.13, 0.015), cloth)
	# the chopping block
	var block: Vector3 = Vector3(x1 - 0.35, 0.35, 0.65)
	b._cyl(f, block, 0.28, 0.3, 0.7, _flat(b, Color(0.42, 0.27, 0.13), 0.85), 10)
	b._box(f, block + Vector3(0.05, 0.42, 0), Vector3(0.24, 0.14, 0.02), _flat(b, Color(0.6, 0.62, 0.66), 0.3, 0.8))
	_solid(b, f, block, Vector3(0.6, 0.7, 0.6))
	_glow(f, Vector3((x0 + x1) * 0.5, 1.9, 1.0), Color("#FFC890"), 0.9, 4.2)
	_hanging(b, f, seg, w * 0.5 - 0.35, Color(0.30, 0.05, 0.04))


static func _pub(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#5A2A2A")))
	var wood: Material = _paint(b, paint)
	var brass: Material = _flat(b, Color(0.72, 0.52, 0.16), 0.3, 0.85)
	b._box(f, Vector3(0, 1.35, 0.03), Vector3(w - 0.1, 2.7, 0.06), wood)
	# double doors in the middle, a great window each side
	for sx: float in [-1.0, 1.0]:
		var leaf: float = sx * 0.4
		b._box(f, Vector3(leaf, 1.2, 0.1), Vector3(0.76, 2.3, 0.07), _paint(b, paint.darkened(0.3)))
		b._pane(f, Vector3(leaf, 1.65, 0.142), Vector2(0.5, 0.8), "shop", Vector2(2, 3))
		b._box(f, Vector3(sx * 0.1, 1.1, 0.16), Vector3(0.05, 0.4, 0.04), brass)
		_window(b, f, 1.15 if sx > 0.0 else -w * 0.5 + 0.35, w * 0.5 - 0.35 if sx > 0.0 else -1.15, wood, "shop", 0.45)
		var cx: float = sx * (w * 0.25 + 0.4)
		var ww: float = w * 0.5 - 1.5
		b._box(f, Vector3(cx, 1.25, 0.09), Vector3(ww, 0.03, 0.03), brass)  # snob screen rail
		var x: float = cx - ww * 0.5 + 0.2
		while x < cx + ww * 0.5 - 0.15:  # bottles
			var col: Color = [Color(0.04, 0.22, 0.08), Color(0.35, 0.16, 0.03), Color(0.1, 0.1, 0.22)][b._rng.randi() % 3]
			b._cyl(f, Vector3(x, 0.97, 0.24), 0.05, 0.065, 0.26, _flat(b, col, 0.1), 8)
			b._cyl(f, Vector3(x, 1.16, 0.24), 0.018, 0.026, 0.13, _flat(b, col, 0.1), 6)
			x += b._rng.randf_range(0.24, 0.4)
		b._lantern(f, Vector3(sx * 0.98, 2.3, 0.45), 0.9, 3.8)
	b._box(f, Vector3(0, 0.07, 0.26), Vector3(2.0, 0.14, 0.45), _stone(b))
	_fascia(b, f, seg, w, wood)
	if "PARROT" in String(seg.get("sign", "")):
		# the bird himself, on a perch over the door, and his bottle
		var bird: Node3D = _parrot(b, f, Vector3(0.0, 3.93, 0.4), 1.5)
		bird.rotation_degrees.y = -35.0  # three-quarter view from the road
		bird.name = "PubParrot"
		var poison: Material = _flat(b, Color(0.08, 0.40, 0.14), 0.1)
		b._cyl(f, Vector3(0.75, 3.48, 0.3), 0.09, 0.11, 0.34, poison, 10)
		b._cyl(f, Vector3(0.75, 3.72, 0.3), 0.03, 0.04, 0.16, poison, 8)
		b._box(f, Vector3(0.75, 3.47, 0.42), Vector3(0.11, 0.14, 0.01), _flat(b, CREAM))
		var green: OmniLight3D = OmniLight3D.new()
		green.position = Vector3(0.1, 4.1, 1.0)
		green.light_color = Color("#B8FFB0")
		green.light_energy = 0.9
		green.omni_range = 2.4
		f.add_child(green)
	else:
		# a bench and a brace of casks by the door
		var plank: Material = _paint(b, Color(0.3, 0.2, 0.11))
		b._box(f, Vector3(-w * 0.25 - 0.4, 0.46, 0.55), Vector3(1.5, 0.07, 0.34), plank)
		for sx: float in [-1.0, 1.0]:
			b._box(f, Vector3(-w * 0.25 - 0.4 + sx * 0.6, 0.22, 0.55), Vector3(0.08, 0.44, 0.3), plank)
		_solid(b, f, Vector3(-w * 0.25 - 0.4, 0.3, 0.55), Vector3(1.5, 0.6, 0.36))
	_glow(f, Vector3(0, 1.8, 1.1), Color("#E8903C"), 1.3, 5.5)
	_hanging(b, f, seg, w * 0.5 - 0.35, paint.darkened(0.15))


static func _clothier(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#23304A")))
	var wood: Material = _paint(b, paint)
	b._door(f, 0.0, paint)
	for sx: float in [-1.0, 1.0]:
		var x0: float = 0.85 if sx > 0.0 else -w * 0.5 + 0.35
		var x1: float = w * 0.5 - 0.35 if sx > 0.0 else -0.85
		_window(b, f, x0, x1, wood, "shop", 1.0)
		var n: int = maxi(2, int((x1 - x0) / 0.8))
		for i: int in n:
			var x: float = x0 + (i + 0.5) * (x1 - x0) / n
			var cloth: Material = _flat(b, [Color(0.45, 0.06, 0.10), Color(0.08, 0.14, 0.35), Color(0.08, 0.28, 0.20),
					Color(0.55, 0.42, 0.16)][(i + (0 if sx > 0.0 else 2)) % 4], 0.85)
			b._cyl(f, Vector3(x, 0.95, 0.24), 0.02, 0.09, 0.2, b._iron(), 6)  # stand
			if sx < 0.0:  # gowns
				b._cyl(f, Vector3(x, 1.3, 0.22), 0.09, 0.27, 0.62, cloth, 10)
				_ball(b, f, Vector3(x, 1.75, 0.22), 0.13, Vector3(1.1, 1.4, 0.7), cloth)
			else:  # coats, with a shirt front and a hat
				_ball(b, f, Vector3(x, 1.52, 0.2), 0.19, Vector3(1.15, 1.7, 0.6), cloth)
				b._box(f, Vector3(x, 1.25, 0.2), Vector3(0.36, 0.46, 0.1), cloth)
				b._box(f, Vector3(x, 1.67, 0.32), Vector3(0.09, 0.22, 0.012), _flat(b, CREAM))
				b._cyl(f, Vector3(x, 2.03, 0.22), 0.09, 0.09, 0.2, _flat(b, Color(0.03, 0.03, 0.035), 0.5), 10)
				b._cyl(f, Vector3(x, 1.93, 0.22), 0.15, 0.15, 0.025, _flat(b, Color(0.03, 0.03, 0.035), 0.5), 12)
	# bolts of cloth in a rack by the window
	for i: int in 5:
		var bolt: MeshInstance3D = b._cyl(f, Vector3(-w * 0.5 + 0.75 + i * 0.2, 0.62, 0.55), 0.085, 0.085, 1.15,
				_flat(b, [Color(0.5, 0.1, 0.1), Color(0.6, 0.55, 0.4), Color(0.1, 0.2, 0.4), Color(0.15, 0.35, 0.2),
				Color(0.35, 0.18, 0.35)][i], 0.95), 8)
		bolt.rotation_degrees.z = -8.0 + i * 3.0
	_solid(b, f, Vector3(-w * 0.5 + 1.15, 0.6, 0.55), Vector3(1.1, 1.2, 0.24))
	_fascia(b, f, seg, w, wood)
	_glow(f, Vector3(0, 2.0, 1.1), Color("#FFD29A"), 0.9, 4.5)
	_hanging(b, f, seg, -w * 0.5 + 0.35, paint)


static func _bakery(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#2F5548")))
	var wood: Material = _paint(b, paint)
	var door_x: float = -w * 0.5 + 0.95
	b._door(f, door_x, paint)
	var x0: float = door_x + 0.9
	var x1: float = w * 0.5 - 0.3
	_window(b, f, x0, x1, wood, "shop", 0.55)
	# bread on the sill and two shelves
	var crust: Material = _flat(b, Color(0.66, 0.37, 0.11), 0.65)
	var pale: Material = _flat(b, Color(0.80, 0.56, 0.24), 0.7)
	for y: float in [0.86, 1.42, 1.96]:
		if y > 1.0:
			b._box(f, Vector3((x0 + x1) * 0.5, y, 0.17), Vector3(x1 - x0, 0.035, 0.22), wood)
		var x: float = x0 + 0.2
		while x < x1 - 0.15:
			var roll: int = b._rng.randi() % 3
			if roll == 0:  # cottage loaf
				_ball(b, f, Vector3(x, y + 0.1, 0.2), 0.11, Vector3(1.0, 0.75, 0.9), crust)
				_ball(b, f, Vector3(x, y + 0.2, 0.2), 0.065, Vector3(1.0, 0.8, 0.9), crust)
			elif roll == 1:  # long tin loaf
				_ball(b, f, Vector3(x, y + 0.08, 0.2), 0.1, Vector3(1.5, 0.75, 0.8), pale)
			else:  # rolls stacked
				for k: int in 3:
					_ball(b, f, Vector3(x + (k - 1) * 0.07 * (1 if k != 1 else 0), y + 0.055 + (0.085 if k == 1 else 0.0), 0.2),
							0.065, Vector3(1.0, 0.75, 1.0), pale)
			x += b._rng.randf_range(0.3, 0.42)
	# bread baskets on a trestle
	var wicker: Material = _flat(b, Color(0.38, 0.24, 0.09), 0.95)
	var tx: float = x1 - 0.8
	b._box(f, Vector3(tx, 0.45, 0.6), Vector3(1.3, 0.05, 0.44), _paint(b, Color(0.3, 0.2, 0.11)))
	for sx: float in [-1.0, 1.0]:
		b._box(f, Vector3(tx + sx * 0.55, 0.22, 0.6), Vector3(0.06, 0.45, 0.4), _paint(b, Color(0.3, 0.2, 0.11)))
		b._cyl(f, Vector3(tx + sx * 0.32, 0.57, 0.6), 0.23, 0.17, 0.18, wicker, 10)
		for k: int in 4:
			_ball(b, f, Vector3(tx + sx * 0.32 + (k - 1.5) * 0.09, 0.68 + 0.03 * (k % 2), 0.6 + 0.07 * (k % 2) - 0.03),
					0.075, Vector3(1.0, 0.75, 1.2), crust if k % 2 == 0 else pale)
	_solid(b, f, Vector3(tx, 0.4, 0.6), Vector3(1.35, 0.8, 0.48))
	_fascia(b, f, seg, w, wood)
	_glow(f, Vector3((x0 + x1) * 0.5, 1.8, 1.1), Color("#FFAE55"), 1.2, 4.8)
	_hanging(b, f, seg, -w * 0.5 + 0.3, paint)


static func _accountant(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#1E2A22")))
	var stone: Material = _stone(b)
	var wood: Material = _paint(b, paint)
	var brass: Material = _flat(b, Color(0.72, 0.52, 0.16), 0.3, 0.85)
	# rusticated ground floor: banded stone courses
	for i: int in 5:
		b._box(f, Vector3(0, 0.27 + i * 0.52, 0.035), Vector3(w - 0.06, 0.45, 0.07),
				b._worn("biz_rustic", 2, Color(0.46, 0.43, 0.36), 0.85, Color(0.2, 0.19, 0.17), 0.5))
	var door_x: float = w * 0.5 - 1.15
	b._door(f, door_x, paint)
	for sx: float in [-1.0, 1.0]:  # columns and a porch hood
		b._cyl(f, Vector3(door_x + sx * 0.78, 1.3, 0.3), 0.11, 0.13, 2.6, stone, 12)
		b._box(f, Vector3(door_x + sx * 0.78, 2.66, 0.3), Vector3(0.34, 0.12, 0.34), stone)
		_solid(b, f, Vector3(door_x + sx * 0.78, 1.3, 0.3), Vector3(0.28, 2.6, 0.28))
	b._box(f, Vector3(door_x + 0.62, 1.55, 0.09), Vector3(0.28, 0.18, 0.015), brass)  # plate
	# two tall round-headed windows with ledgers behind
	for i: int in 2:
		var x: float = -w * 0.5 + 0.95 + i * 1.45
		var head: MeshInstance3D = b._cyl(f, Vector3(x, 2.15, 0.06), 0.62, 0.62, 0.08, stone, 20)
		head.rotation_degrees.x = 90.0
		b._pane(f, Vector3(x, 1.6, 0.105), Vector2(0.92, 1.6), "warm", Vector2(3, 5))
		b._box(f, Vector3(x, 0.74, 0.14), Vector3(1.2, 0.12, 0.2), stone)
		var y: float = 0.82
		for k: int in 4:
			var col: Color = [Color(0.35, 0.05, 0.04), Color(0.05, 0.18, 0.08), Color(0.2, 0.12, 0.04)][(i + k) % 3]
			b._box(f, Vector3(x - 0.18 + 0.02 * k, y + 0.035, 0.19), Vector3(0.36 - 0.02 * k, 0.065, 0.14), _flat(b, col))
			y += 0.07
		b._cyl(f, Vector3(x + 0.25, 0.93, 0.19), 0.02, 0.05, 0.22, brass, 8)  # candlestick
	_fascia(b, f, seg, w, _paint(b, paint))
	b._lantern(f, Vector3(door_x, 2.45, 0.5), 0.8, 3.5)
	_glow(f, Vector3(-w * 0.2, 2.0, 1.2), Color("#E8D0A0"), 0.6, 3.8)
	_hanging(b, f, seg, -w * 0.5 + 0.3, paint)


static func _investigator(b: Node3D, f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#1C3438")))
	var wood: Material = _paint(b, paint)
	var brass: Material = _flat(b, Color(0.72, 0.52, 0.16), 0.3, 0.85)
	b._box(f, Vector3(0, 1.35, 0.025), Vector3(w - 0.1, 2.7, 0.05), wood)
	var door_x: float = -w * 0.5 + 0.95
	b._door(f, door_x, paint)
	b._box(f, Vector3(door_x + 0.78, 1.5, 0.08), Vector3(0.3, 0.22, 0.015), brass)
	var x0: float = door_x + 1.3
	var x1: float = w * 0.5 - 0.35
	var cx: float = (x0 + x1) * 0.5
	_window(b, f, x0, x1, wood, "warm", 1.4)
	# a half-drawn blind, the watching eye painted on it, and somebody standing behind the glass
	b._box(f, Vector3(cx, 2.25, 0.075), Vector3(x1 - x0 - 0.1, 0.56, 0.01), _flat(b, Color(0.72, 0.64, 0.44), 0.95))
	var white: MeshInstance3D = _ball(b, f, Vector3(cx, 2.26, 0.09), 0.17, Vector3(1.9, 1.0, 0.08), _flat(b, CREAM))
	white.name = "Eye"
	_ball(b, f, Vector3(cx, 2.26, 0.102), 0.11, Vector3(1.0, 1.0, 0.08), _flat(b, Color(0.08, 0.30, 0.35)))
	_ball(b, f, Vector3(cx, 2.26, 0.112), 0.048, Vector3(1.0, 1.0, 0.1), _flat(b, Color(0.01, 0.01, 0.01)))
	var shade: Material = _flat(b, Color(0.006, 0.005, 0.004), 1.0)
	var mx: float = x1 - 0.55
	b._box(f, Vector3(mx, 1.18, 0.07), Vector3(0.46, 0.66, 0.006), shade)
	_ball(b, f, Vector3(mx, 1.64, 0.07), 0.14, Vector3(1.0, 1.1, 0.05), shade)
	b._box(f, Vector3(mx, 1.76, 0.072), Vector3(0.42, 0.045, 0.006), shade)
	b._box(f, Vector3(mx, 1.85, 0.072), Vector3(0.25, 0.17, 0.006), shade)
	b._sign(f, "DISCRETION ASSURED", Vector3(cx - 0.4, 1.0, 0.085), x1 - x0 - 1.1, 0.15, CREAM)
	# a lamp on the sill
	b._cyl(f, Vector3(x0 + 0.3, 0.93, 0.22), 0.04, 0.08, 0.18, brass, 8)
	var globe: StandardMaterial3D = StandardMaterial3D.new()
	globe.albedo_color = Color("#3FA060")
	globe.emission_enabled = true
	globe.emission = Color("#3FA060")
	globe.emission_energy_multiplier = 1.6
	_ball(b, f, Vector3(x0 + 0.3, 1.1, 0.22), 0.09, Vector3(1.0, 0.85, 1.0), globe)
	_fascia(b, f, seg, w, wood)
	b._lantern(f, Vector3(door_x + 0.6, 2.4, 0.45), 0.9, 3.8)
	_glow(f, Vector3(cx, 1.8, 0.9), Color("#9FD8B0"), 0.6, 3.4)
	_hanging(b, f, seg, w * 0.5 - 0.35, paint)
