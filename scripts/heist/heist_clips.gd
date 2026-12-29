class_name HeistClips
extends Resource
## Every movement of one figure: for each frame, where each bone is.

@export var bones := 0
## Name of a movement to its first frame and its number of frames.
@export var clips: Dictionary = {}
## Twelve numbers for each bone, row by row, frame after frame.
@export var numbers := PackedFloat32Array()

var _frames: Array[Transform3D] = []


## All bones of all frames. Made once, and shared by everyone who uses this figure.
func frames() -> Array[Transform3D]:
	if _frames.is_empty():
		var n := numbers
		_frames.resize(n.size() / 12)
		for i in _frames.size():
			var k := i * 12
			_frames[i] = Transform3D(
				Vector3(n[k], n[k + 4], n[k + 8]), Vector3(n[k + 1], n[k + 5], n[k + 9]),
				Vector3(n[k + 2], n[k + 6], n[k + 10]), Vector3(n[k + 3], n[k + 7], n[k + 11]))
	return _frames
