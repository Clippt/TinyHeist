class_name RoomCard
extends Control
## Shows which room the heist is in, with the button that changes it.

signal clicked

var button := "Y":
	set(value):
		button = value
		queue_redraw()
## False during the countdown, when the choice is made.
var can_change := true:
	set(value):
		can_change = value
		queue_redraw()

## Kept, because a picture is only drawn after this has finished.
var _photo: Texture2D


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


func _draw() -> void:
	var map := HeistFloor.map
	Paint.pill(self, Rect2(Vector2.ZERO, size), Color.WHITE, 30)
	Paint.pill(self, Rect2(Vector2.ZERO, size).grow(-5), Palette.INK, 26)
	var photo := Rect2(16, 16, (size.y - 32) * 16.0 / 9.0, size.y - 32)
	_photo = load(map.small_picture)
	draw_texture_rect(_photo, photo, false)
	draw_rect(photo, Color.WHITE, false, 4)
	var left := photo.end.x + 18
	Paint.text(self, Rect2(left, 14, size.x - left - 12, 54), map.title, 38, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	if can_change:
		Paint.button(self, Vector2(left, size.y - 44), button, 21)
		Paint.text(self, Rect2(left + Paint.button_width(button, 21) + 12, size.y - 68, 200, 48), "Change", 32, Color("aab2f0"), HORIZONTAL_ALIGNMENT_LEFT)
