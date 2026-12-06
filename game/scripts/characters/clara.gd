class_name Clara
extends Node3D
## Clara Vane (hero). Scene root of res://scenes/characters/clara.tscn: instances clara_vane.glb as `Model`
## and assembles animation, springs, colliders, sockets and materials at runtime (see ClaraRig).

@export var recipe_path: String = "res://data/characters/clara_vane.json"
@export var use_tree: bool = true
@export var use_springs: bool = true
@export var use_materials: bool = true
@export var manual_step: bool = false

var recipe: Dictionary = {}
var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var sims: Dictionary = {}
var sockets: Dictionary = {}


func _ready() -> void:
	recipe = ClaraRig.load_json(recipe_path)
	var model: Node3D = get_node("Model") as Node3D
	var r: Dictionary = ClaraRig.assemble(model, recipe, {"tree": use_tree, "springs": use_springs, "materials": use_materials, "manual": manual_step})
	skeleton = r.get("skeleton")
	player = r.get("player")
	tree = r.get("tree")
	sims = r.get("sims", {})
	sockets = r.get("sockets", {})


func set_viseme(viseme: String, weight: float) -> bool:
	return FaceShapes.set_viseme(self, viseme, weight)


func set_expression(expression: String, weight: float) -> bool:
	return FaceShapes.set_expression(self, expression, weight)


func travel(state: String) -> void:
	if tree != null:
		((tree.get("parameters/playback")) as AnimationNodeStateMachinePlayback).travel(state)


func set_speed(v: float) -> void:
	if tree != null:
		tree.set("parameters/locomotion/blend_position", v)
		tree.set("parameters/crouch/blend_position", minf(v, 1.5))
