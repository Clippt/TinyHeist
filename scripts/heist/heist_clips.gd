class_name HeistClips
extends Resource
## Every movement of one figure: for each frame, where each bone is.

@export var bones := 0
## Name of a movement to its first frame and its number of frames.
@export var clips: Dictionary = {}
## Twelve numbers for each bone, row by row, frame after frame.
@export var numbers := PackedFloat32Array()

var _frames: Array[Array] = []


## Where all bones are in one frame. Worked out the first time it is needed, and shared by
## everyone who uses this figure.
func frame(at: int) -> Array[Transform3D]:
	if _frames.is_empty():
		_frames.resize(numbers.size() / 12 / bones)
	if _frames[at].is_empty():
		var n := numbers
		var places: Array[Transform3D] = []
		places.resize(bones)
		for i in bones:
			var k := (at * bones + i) * 12
			places[i] = Transform3D(
				Vector3(n[k], n[k + 4], n[k + 8]), Vector3(n[k + 1], n[k + 5], n[k + 9]),
				Vector3(n[k + 2], n[k + 6], n[k + 10]), Vector3(n[k + 3], n[k + 7], n[k + 11]))
		_frames[at] = places
	return _frames[at]
