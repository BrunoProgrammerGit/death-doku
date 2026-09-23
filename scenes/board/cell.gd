extends Node2D
class_name Cell

var is_occupied: bool = false
var occupant_id: String = ""


signal occupant_changed(new_occupant_id: String)

func set_occupant(suspect_id: String)-> void:
	occupant_id = suspect_id
	occupant_changed.emit(suspect_id)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
