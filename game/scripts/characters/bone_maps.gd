class_name CharacterBoneMaps
extends RefCounted
## BoneMaps from the two rigs we use (MPFB "game_engine" characters and the Quaternius UAL clips)
## to Godot's SkeletonProfileHumanoid. Both rigs use the UE-style naming, only a few names differ.
## The same table feeds the import-time retarget (assets/characters/*.glb.import) and the tests.

const MPFB_RES: String = "res://data/characters/mpfb_game_engine.bonemap.tres"
const UAL_RES: String = "res://data/characters/ual.bonemap.tres"

## Bones the humanoid profile needs for retargeting to work (fingers are optional).
const REQUIRED: PackedStringArray = [
	"Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
]


## src: name overrides for this rig, e.g. {"Head": "Head", "Root": "root"}.
static func build(src_root: String, src_head: String) -> BoneMap:
	var m: Dictionary = {
		"Root": src_root, "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03",
		"Neck": "neck_01", "Head": src_head,
	}
	for side: Array in [["Left", "l"], ["Right", "r"]]:
		var s: String = side[0]
		var x: String = side[1]
		m[s + "Shoulder"] = "clavicle_" + x
		m[s + "UpperArm"] = "upperarm_" + x
		m[s + "LowerArm"] = "lowerarm_" + x
		m[s + "Hand"] = "hand_" + x
		m[s + "UpperLeg"] = "thigh_" + x
		m[s + "LowerLeg"] = "calf_" + x
		m[s + "Foot"] = "foot_" + x
		m[s + "Toes"] = "ball_" + x
		m[s + "ThumbMetacarpal"] = "thumb_01_" + x
		m[s + "ThumbProximal"] = "thumb_02_" + x
		m[s + "ThumbDistal"] = "thumb_03_" + x
		for pair: Array in [["Index", "index"], ["Middle", "middle"], ["Ring", "ring"], ["Little", "pinky"]]:
			m[s + pair[0] + "Proximal"] = "%s_01_%s" % [pair[1], x]
			m[s + pair[0] + "Intermediate"] = "%s_02_%s" % [pair[1], x]
			m[s + pair[0] + "Distal"] = "%s_03_%s" % [pair[1], x]
	var bm: BoneMap = BoneMap.new()
	bm.profile = SkeletonProfileHumanoid.new()
	for k: String in m:
		bm.set_skeleton_bone_name(k, m[k])
	return bm


static func mpfb() -> BoneMap:
	return build("Root", "head")


static func ual() -> BoneMap:
	return build("root", "Head")
