class_name Notice
extends PanelContainer
## A short message at the top of the screen that goes away by itself.

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0


func say(words: String, seconds := 2.5) -> void:
	$Text.text = words
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)
