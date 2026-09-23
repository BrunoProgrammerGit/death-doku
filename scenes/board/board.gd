extends Control
class_name Board



@onready var grid_container: GridContainer = $CenterContainer/GridContainer
var board_data = []
var starting_board= [
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
	0,0,0,0,0,0,0,0,0,
]

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	board_data.resize(81)
	board_data.fill(0)
	create_board()
	for cell in get_children():
		if cell is Cell:
			cell.occupant_changed.connect(_on_cell_occupant_changed)


func create_board():
	for i in range(81):
		var btn = Button.new()
		if(starting_board[i]!=0):
			btn.text = str(starting_board[i])
			btn.disabled= true
		board_data[i] = starting_board[i]
		btn.custom_minimum_size = Vector2(50,50)
		grid_container.add_child(btn)


func _on_cell_occupant_changed(new_occupant_id: String) -> void:
	print("Una celda cambió de ocupante: ", new_occupant_id)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
