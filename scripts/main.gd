extends Node

@onready var chess_board: ChessBoard = $ChessBoard
@onready var game_ui: GameUI = $GameUI
@onready var reflex_duel_ui: ReflexDuelUI = $ReflexDuelUI
@onready var reflex_duel_manager: ReflexDuelManager = $ReflexDuelManager

func _ready() -> void:
	
	_setup_game()
	
func _setup_game() -> void:
	if chess_board and game_ui:

		pass
	

func restart_game() -> void:
	if chess_board:
		chess_board.start_game()
		
func quit_game() -> void:
	get_tree().quit()
