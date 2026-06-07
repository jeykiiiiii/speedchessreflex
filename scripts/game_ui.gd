extends CanvasLayer
class_name GameUI

@onready var player_timer_label: Label         = $Panel/TimerPanel/PlayerTimer
@onready var ai_timer_label:     Label         = $Panel/TimerPanel/AITimer
@onready var move_log_container: VBoxContainer = $Panel/MoveLog/ScrollContainer/VBox
@onready var turn_label:         Label         = $Panel/TurnLabel
@onready var start_button:       Button        = $Panel/ButtonRow/StartButton
@onready var draw_button:        Button        = $Panel/ButtonRow/DrawButton
@onready var resign_button:      Button        = $Panel/ButtonRow/ResignButton
@onready var game_over_panel:    Panel         = $GameOverPanel
@onready var game_over_label:    Label         = $GameOverPanel/Label
@onready var rematch_button:     Button        = $GameOverPanel/RematchButton


@onready var chess_board: Node = $"../ChessBoard"

# Clock
var player_seconds: float = 300.0
var ai_seconds: float     = 300.0
var clock_running: bool   = false
var current_turn_color: int = 1
var move_number: int = 1

func _ready() -> void:
	game_over_panel.visible = false
	draw_button.pressed.connect(_on_draw_pressed)
	resign_button.pressed.connect(_on_resign_pressed)
	rematch_button.pressed.connect(_on_rematch_pressed)
	start_button.pressed.connect(_on_start_pressed)
	clock_running = false
	draw_button.disabled = true
	resign_button.disabled = true
	
	await get_tree().process_frame
	if chess_board and chess_board.engine:
		chess_board.engine.turn_changed.connect(_on_turn_changed_from_engine)

func _process(delta: float) -> void:
	if not clock_running:
		return
	
	# Only count down the timer for the player whose turn it is
	if current_turn_color == chess_board.player_color:
		# It's the player's turn - count down player timer
		player_seconds = maxf(player_seconds - delta, 0.0)
		if player_seconds <= 0.0:
			player_seconds = 0.0
			chess_board._on_game_over(-chess_board.player_color, "timeout")
			clock_running = false
	else:
		# It's the opponent's turn
		if chess_board.is_vs_ai:
			# Against AI - count down AI timer
			ai_seconds = maxf(ai_seconds - delta, 0.0)
			if ai_seconds <= 0.0:
				ai_seconds = 0.0
				chess_board._on_game_over(chess_board.player_color, "timeout")
				clock_running = false
		else:
			# 2-player mode - both are human, count down opponent timer
			ai_seconds = maxf(ai_seconds - delta, 0.0)
			if ai_seconds <= 0.0:
				ai_seconds = 0.0
				chess_board._on_game_over(-chess_board.player_color, "timeout")
				clock_running = false
	
	_update_clock_labels()

func _on_turn_changed_from_engine(color: int) -> void:
	current_turn_color = color
	update_turn_label(color)
	
	# When turn changes, start the clock if it's the player's turn
	if not chess_board.engine.is_game_over:
		var is_players_turn = (current_turn_color == chess_board.player_color)
		clock_running = is_players_turn



func pause_clock() -> void:
	clock_running = false

func resume_clock() -> void:
	if not chess_board.engine.is_game_over:
		# Only resume if it's the player's turn
		var is_players_turn = (current_turn_color == chess_board.player_color)
		clock_running = is_players_turn

func _update_clock_labels() -> void:
	player_timer_label.text = _format_time(player_seconds)
	ai_timer_label.text     = _format_time(ai_seconds)

func _format_time(s: float) -> String:
	var m = int(s) / 60
	var sec = int(s) % 60
	return "%02d:%02d" % [m, sec]

func update_turn_label(color: int) -> void:
	current_turn_color = color
	turn_label.text = "White's Turn" if color == 1 else "Black's Turn"


func clear_move_log() -> void:
	if move_log_container == null:
		return
	for child in move_log_container.get_children():
		child.queue_free()
	move_number = 1


func add_move(notation: String, color: int) -> void:
	# Find the last row or create a new one
	var children = move_log_container.get_children()
	var row: HBoxContainer

	if color == 1 or children.size() == 0:
		# White move — new row
		row = HBoxContainer.new()
		var num_label = Label.new()
		num_label.text = "%d" % move_number
		num_label.custom_minimum_size = Vector2(28, 0)
		num_label.modulate = Color(0.7, 0.7, 0.7)
		row.add_child(num_label)
		var white_label = Label.new()
		white_label.text = notation
		white_label.custom_minimum_size = Vector2(70, 0)
		white_label.name = "WhiteMove"
		row.add_child(white_label)
		var black_placeholder = Label.new()
		black_placeholder.text = ""
		black_placeholder.custom_minimum_size = Vector2(70, 0)
		black_placeholder.name = "BlackMove"
		row.add_child(black_placeholder)
		move_log_container.add_child(row)
		if color == 1:
			move_number += 1
	else:
		# Black move — fill in the last row
		row = children[children.size() - 1]
		var black_label = row.get_node("BlackMove")
		if black_label:
			black_label.text = notation
		move_number += 1

func show_game_over(winner: int, reason: String) -> void:
	clock_running = false
	draw_button.disabled = true
	resign_button.disabled = true
	var msg: String
	match reason:
		"checkmate":
			msg = ("White wins by Checkmate!" if winner == 1 else "Black wins by Checkmate!")
		"stalemate":
			msg = "Draw by Stalemate!"
		"timeout":
			msg = ("White wins on Time!" if winner == 1 else "Black wins on Time!")
		_:
			msg = "Game Over!"
	game_over_label.text = msg
	game_over_panel.visible = true

func _on_draw_pressed() -> void:
	chess_board._on_game_over(0, "draw")

func _on_resign_pressed() -> void:
	chess_board._on_game_over(-chess_board.player_color, "resignation")

func _on_start_pressed() -> void:
	start_button.visible = false
	draw_button.disabled = false
	resign_button.disabled = false
	player_seconds = 300.0
	ai_seconds = 300.0
	clock_running = true 
	_update_clock_labels() 
	chess_board.start_game()

func start_game_timer() -> void:
	start_button.visible = false
	draw_button.disabled = false
	resign_button.disabled = false
	
	# Set initial times
	player_seconds = 300.0
	ai_seconds = 300.0
	
	# Determine whose turn it is
	var is_players_turn = (current_turn_color == chess_board.player_color)
	
	# Only start clock if it's the player's turn
	# If it's AI's turn, clock remains stopped until turn changes
	clock_running = is_players_turn
	
	_update_clock_labels()
	


func _on_rematch_pressed() -> void:
	game_over_panel.visible = false
	start_button.visible = false
	draw_button.disabled = false
	resign_button.disabled = false
	clock_running = true
	player_seconds = 300.0
	ai_seconds = 300.0
	chess_board.start_game()
