extends Node2D
class_name ChessPiece

var piece_type: int = 0
var piece_color: int = 0
var board_pos: Vector2i = Vector2i(0, 0)

@onready var sprite: Sprite2D = $Sprite2D

# Texture map: assign in ChessBoard after instancing
# sprite.texture = your_texture

var is_selected: bool = false
var tween: Tween

func setup(type: int, color: int, pos: Vector2i) -> void:
	piece_type = type
	piece_color = color
	board_pos = pos

func move_to(world_pos: Vector2, duration: float = 0.2) -> void:
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "position", world_pos, duration).set_ease(Tween.EASE_OUT)

func set_selected(selected: bool) -> void:
	is_selected = selected
	if selected:
		modulate = Color(1.4, 1.4, 0.6, 1.0)
	else:
		modulate = Color.WHITE
