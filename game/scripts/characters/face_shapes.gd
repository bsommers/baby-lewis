class_name FaceShapes
extends RefCounted
## Loader helper for the face morph targets exported with the Clara head mesh (glTF morph targets -> blend shapes).
## 15 visemes (Oculus set, names `viseme_*`), 8 expressions (`expr_*`) and two blinks (`blink_l`, `blink_r`).
## Usage: FaceShapes.set_viseme(clara_root, "aa", 0.8)  -- the `viseme_` prefix is optional.

const VISEMES: PackedStringArray = [
	"viseme_sil", "viseme_PP", "viseme_FF", "viseme_TH", "viseme_DD", "viseme_kk", "viseme_CH", "viseme_SS",
	"viseme_nn", "viseme_RR", "viseme_aa", "viseme_E", "viseme_ih", "viseme_oh", "viseme_ou",
]
const EXPRESSIONS: PackedStringArray = [
	"expr_smile_warm", "expr_smile_wry", "expr_curious", "expr_sceptical", "expr_shocked", "expr_determined",
	"expr_angry", "expr_worried",
]
const BLINKS: PackedStringArray = ["blink_l", "blink_r"]


static func face_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		if m.mesh != null and m.mesh.get_blend_shape_count() > 0:
			out.append(m)
	return out


static func shape_names(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for m: MeshInstance3D in face_meshes(root):
		for i: int in m.mesh.get_blend_shape_count():
			out.append(String(m.mesh.get_blend_shape_name(i)))
	return out


## Sets one named blend shape on every mesh that has it. Returns true when found.
static func set_shape(root: Node, shape: String, weight: float) -> bool:
	var found: bool = false
	for m: MeshInstance3D in face_meshes(root):
		var idx: int = m.find_blend_shape_by_name(shape)
		if idx >= 0:
			m.set_blend_shape_value(idx, weight)
			found = true
	return found


static func set_viseme(root: Node, viseme: String, weight: float) -> bool:
	return set_shape(root, viseme if viseme.begins_with("viseme_") else "viseme_" + viseme, weight)


static func set_expression(root: Node, expression: String, weight: float) -> bool:
	return set_shape(root, expression if expression.begins_with("expr_") else "expr_" + expression, weight)


static func clear_visemes(root: Node) -> void:
	for v: String in VISEMES:
		set_shape(root, v, 0.0)
