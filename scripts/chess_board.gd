extends Node2D
class_name ChessBoard

const TILE_SIZE: int = 72
const BOARD_OFFSET: Vector2 = Vector2(64, 64)

var start_button: Button
var start_menu: CanvasLayer
var game_title: Label
var is_duel_active: bool = false
var duel_blocker: ColorRect = null

var audio_player: AudioStreamPlayer
var move_sound: AudioStream
var capture_sound: AudioStream
var game_start_sound: AudioStream
var game_end_sound: AudioStream
var duel_sound: AudioStream


# Colors
const COLOR_LIGHT = Color(0.9, 0.9, 0.8)
const COLOR_DARK  = Color(0.36, 0.58, 0.36)
const COLOR_SELECT = Color(0.9, 0.9, 0.2, 0.6)
const COLOR_MOVE   = Color(0.2, 0.8, 0.4, 0.45)
const COLOR_CHECK  = Color(1.0, 0.2, 0.2, 0.55)

const DUEL_DAMAGE_MIN: int = 1
const DUEL_DAMAGE_MAX: int = 3
const FAKE_DUEL_CHANCE: float = 0.25 
const BYPASS_KING_DUELS: bool = true 

var current_duel_damage: int = 1
var current_duel_is_fake: bool = false

# Piece textures — populate these from your assets
# Key format: "type_color" e.g. "1_1" = white pawn, "1_-1" = black pawn
var piece_textures: Dictionary = {}

@onready var engine: ChessEngine = $ChessEngine
@onready var duel_manager: Node   = $"../ReflexDuelManager"
@onready var highlight_layer: Node2D = $HighlightLayer
@onready var pieces_layer: Node2D    = $PiecesLayer
@onready var game_ui: Node           = $"../GameUI"

var piece_nodes: Dictionary = {}   # Vector2i -> ChessPiece
var selected_pos: Vector2i = Vector2i(-1, -1)
var legal_moves: Array = []
var pending_capture_from: Vector2i = Vector2i(-1, -1)
var pending_capture_to: Vector2i   = Vector2i(-1, -1)
var player_color: int = ChessEngine.WHITE
var is_vs_ai: bool = true
var game_active: bool = false

# Move log for GameUI
var move_log: Array = []


func _setup_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	
	move_sound = preload("res://assets/sounds/move_sound.mp3")
	capture_sound = preload("res://assets/sounds/capture_sound.mp3")
	game_start_sound = preload("res://assets/sounds/game_start_sound.mp3")
	game_end_sound = preload("res://assets/sounds/game_end_sound.mp3")
	duel_sound = preload("res://assets/sounds/duel_sound.mp3")

func play_sound(sound: AudioStream) -> void:
	if sound and audio_player:
		audio_player.stream = sound
		audio_player.play()
		
func _ready() -> void:
	_setup_audio()  
	_load_textures()
	engine.capture_attempted.connect(_on_capture_attempted)
	engine.move_made.connect(_on_move_made)
	engine.turn_changed.connect(_on_turn_changed)
	engine.game_over.connect(_on_game_over)
	engine.promotion_needed.connect(_on_promotion_needed)
	duel_manager.duel_finished.connect(_on_duel_finished)
	
	_create_start_menu()
	
	
func _create_start_menu() -> void:
	start_menu = CanvasLayer.new()
	add_child(start_menu)
	
	var panel = Panel.new()
	panel.size = Vector2(400, 300)
	panel.position = Vector2(576, 384) - panel.size / 2 
	panel.theme = Theme.new()
	start_menu.add_child(panel)
	
	game_title = Label.new()
	game_title.text = "Speed Chess Reflex"
	game_title.add_theme_font_size_override("font_size", 32)
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.position = Vector2(0, 40)
	game_title.size = Vector2(400, 60)
	panel.add_child(game_title)
	
	start_button = Button.new()
	start_button.text = "Start Game"
	start_button.position = Vector2(100, 110)
	start_button.size = Vector2(200, 50)
	start_button.pressed.connect(_on_start_button_pressed)
	panel.add_child(start_button)
	
	var vs_ai_button = Button.new()
	vs_ai_button.text = "VS Computer"
	vs_ai_button.position = Vector2(100, 170)
	vs_ai_button.size = Vector2(200, 40)
	vs_ai_button.pressed.connect(_set_vs_ai.bind(true))
	panel.add_child(vs_ai_button)
	
	var vs_player_button = Button.new()
	vs_player_button.text = "2 Player"
	vs_player_button.position = Vector2(100, 220)
	vs_player_button.size = Vector2(200, 40)
	vs_player_button.pressed.connect(_set_vs_ai.bind(false))
	panel.add_child(vs_player_button)
	
	game_ui.visible = false

func _set_vs_ai(ai_mode: bool) -> void:
	is_vs_ai = ai_mode

func _on_start_button_pressed() -> void:
	start_menu.queue_free()
	game_ui.visible = true
	start_game()
	
func _load_textures() -> void:
	piece_textures["1_1"]  = preload("res://assets/white_pawn.png")
	piece_textures["2_1"]  = preload("res://assets/white_knight.png")
	piece_textures["3_1"]  = preload("res://assets/white_bishop.png")
	piece_textures["4_1"]  = preload("res://assets/white_rook.png")
	piece_textures["5_1"]  = preload("res://assets/white_queen.png")
	piece_textures["6_1"]  = preload("res://assets/white_king.png")
	piece_textures["1_-1"] = preload("res://assets/black_pawn.png")
	piece_textures["2_-1"] = preload("res://assets/black_knight.png")
	piece_textures["3_-1"] = preload("res://assets/black_bishop.png")
	piece_textures["4_-1"] = preload("res://assets/black_rook.png")
	piece_textures["5_-1"] = preload("res://assets/black_queen.png")
	piece_textures["6_-1"] = preload("res://assets/black_king.png")

func start_game() -> void:
	engine.reset_board()
	_clear_pieces()
	_spawn_all_pieces()
	game_active = true
	move_log = []
	game_ui.clear_move_log()
	
	game_ui.current_turn_color = engine.current_turn
	game_ui.update_turn_label(engine.current_turn)
	
	game_ui.start_game_timer()

func _clear_pieces() -> void:
	for child in pieces_layer.get_children():
		child.queue_free()
	piece_nodes.clear()

func _spawn_all_pieces() -> void:
	for row in range(8):
		for col in range(8):
			var p = engine.board[row][col]
			if p.type != ChessEngine.EMPTY:
				_spawn_piece(Vector2i(col, row), p)

func _spawn_piece(board_pos: Vector2i, piece_data: Dictionary) -> void:
	var piece_node = Node2D.new()
	var sprite = Sprite2D.new()
	var key = "%d_%d" % [piece_data.type, piece_data.color]
	if piece_textures.has(key):
		sprite.texture = piece_textures[key]
	piece_node.add_child(sprite)
	
	sprite.scale = Vector2(0.2, 0.2)   
	
	piece_node.set_meta("type", piece_data.type)
	piece_node.set_meta("color", piece_data.color)
	piece_node.set_meta("board_pos", board_pos)
	piece_node.position = _board_to_world(board_pos)
	pieces_layer.add_child(piece_node)
	piece_nodes[board_pos] = piece_node


func _board_to_world(pos: Vector2i) -> Vector2:
	return Vector2(pos.x * TILE_SIZE + BOARD_OFFSET.x,
				   pos.y * TILE_SIZE + BOARD_OFFSET.y)

func _world_to_board(world_pos: Vector2) -> Vector2i:
	var x = int((world_pos.x - BOARD_OFFSET.x / 2) / TILE_SIZE)
	var y = int((world_pos.y - BOARD_OFFSET.y / 2) / TILE_SIZE)
	return Vector2i(x, y)


func _handle_click(clicked: Vector2i) -> void:
	if not _in_bounds(clicked):
		_deselect()
		return

	var clicked_piece = engine.get_piece(clicked)

	if selected_pos == Vector2i(-1, -1):
		if clicked_piece.type != ChessEngine.EMPTY and clicked_piece.color == engine.current_turn:
			selected_pos = clicked
			legal_moves = engine.get_legal_moves(clicked)
			queue_redraw()
	else:
		if clicked in legal_moves:
			engine.try_move(selected_pos, clicked)
			_deselect()
		elif clicked_piece.type != ChessEngine.EMPTY and clicked_piece.color == engine.current_turn:
			selected_pos = clicked
			legal_moves = engine.get_legal_moves(clicked)
			queue_redraw()
		else:
			_deselect()

func _deselect() -> void:
	selected_pos = Vector2i(-1, -1)
	legal_moves = []
	queue_redraw()

func _in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < 8 and pos.y >= 0 and pos.y < 8

func _on_capture_attempted(from: Vector2i, to: Vector2i, attacker_color: int) -> void:
	play_sound(capture_sound)
	var defender_piece = engine.get_piece(to)
	
	if BYPASS_KING_DUELS and defender_piece.type == ChessEngine.KING:
		engine.execute_move(from, to)
		pending_capture_from = Vector2i(-1, -1)
		pending_capture_to = Vector2i(-1, -1)
		engine.game_over.emit(attacker_color, "King captured")
		return
		
	_show_duel_blocker()
	
	is_duel_active = true
	game_active = false
	
	current_duel_damage = randi_range(DUEL_DAMAGE_MIN, DUEL_DAMAGE_MAX)
	
	current_duel_is_fake = randf() < FAKE_DUEL_CHANCE
	
	pending_capture_from = from
	pending_capture_to = to
	var attacker_piece = engine.get_piece(from)
	
	duel_manager.set_meta("duel_damage", current_duel_damage)
	duel_manager.set_meta("duel_is_fake", current_duel_is_fake)
	
	if duel_manager.duel_ui and not current_duel_is_fake:
		pass
	
	duel_manager.start_duel(attacker_piece, defender_piece, is_vs_ai, attacker_color)


func _show_duel_blocker() -> void:
	duel_blocker = ColorRect.new()
	duel_blocker.color = Color(0, 0, 0, 0.8) 
	duel_blocker.size = get_viewport().get_visible_rect().size
	duel_blocker.mouse_filter = Control.MOUSE_FILTER_STOP 
	add_child(duel_blocker)
	
	var duel_text = Label.new()
	duel_text.text = "DUEL IN PROGRESS..."
	duel_text.add_theme_font_size_override("font_size", 48)
	duel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duel_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	duel_text.position = (duel_blocker.size - Vector2(400, 60)) / 2
	duel_text.size = Vector2(400, 60)
	duel_text.add_theme_color_override("font_color", Color.WHITE)
	duel_blocker.add_child(duel_text)
	
	# Also hide the game UI
	if game_ui:
		game_ui.visible = false
	
	# Hide highlight layer
	if highlight_layer:
		highlight_layer.visible = false
		
	game_ui.pause_clock()  # ADD THIS
func _hide_duel_blocker() -> void:
	# Remove the visual blocker
	if duel_blocker:
		duel_blocker.queue_free()
		duel_blocker = null
	
	# Show game UI again
	if game_ui:
		game_ui.visible = true
	
	# Show highlight layer
	if highlight_layer:
		highlight_layer.visible = true
		
	game_ui.resume_clock()

func _on_duel_finished(attacker_won: bool, atk_time: float, def_time: float) -> void:
	play_sound(duel_sound) 
	_hide_duel_blocker()
	
	# Re-enable game input
	is_duel_active = false
	game_active = true
	
	# Execute the move
	if attacker_won:
		engine.execute_move(pending_capture_from, pending_capture_to)
	else:
		engine.execute_move(pending_capture_to, pending_capture_from)
	
	pending_capture_from = Vector2i(-1, -1)
	pending_capture_to = Vector2i(-1, -1)


# Modify the input handler to check duel status
func _input(event: InputEvent) -> void:
	# Don't process input during duels
	if is_duel_active:
		return
	
	if not game_active:
		return
	if duel_manager.current_phase != ReflexDuelManager.DuelPhase.INACTIVE:
		return
	if engine.current_turn != player_color and is_vs_ai:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var clicked = _world_to_board(get_local_mouse_position())
		_handle_click(clicked)

func _on_move_made(from: Vector2i, to: Vector2i, piece: Dictionary) -> void:
	_refresh_board_visuals()
	_log_move(from, to, piece)
	play_sound(move_sound) 
	queue_redraw()

func _refresh_board_visuals() -> void:
	_clear_pieces()
	_spawn_all_pieces()

func _log_move(from: Vector2i, to: Vector2i, piece: Dictionary) -> void:
	var files = ["a","b","c","d","e","f","g","h"]
	var ranks = ["8","7","6","5","4","3","2","1"]
	var notation = "%s%s%s%s" % [files[from.x], ranks[from.y], files[to.x], ranks[to.y]]
	move_log.append({"notation": notation, "color": piece.color})
	game_ui.add_move(notation, piece.color)

func _do_ai_move() -> void:
	# Simple random legal move AI — replace with a real engine for better play
	var all_moves = []
	for row in range(8):
		for col in range(8):
			var p = engine.board[row][col]
			if p.type != ChessEngine.EMPTY and p.color == -player_color:
				var pos = Vector2i(col, row)
				var moves = engine.get_legal_moves(pos)
				for m in moves:
					all_moves.append({"from": pos, "to": m})

	if all_moves.size() > 0:
		# Prefer captures
		var captures = all_moves.filter(func(mv):
			return engine.get_piece(mv.to).type != ChessEngine.EMPTY)
		var chosen = captures[randi() % captures.size()] if captures.size() > 0 \
					 else all_moves[randi() % all_moves.size()]
		engine.try_move(chosen.from, chosen.to)

func _on_turn_changed(color: int) -> void:
	game_ui.update_turn_label(color)
	if is_vs_ai and color != player_color and not engine.is_game_over:
		await get_tree().create_timer(0.4).timeout
		if not engine.is_game_over:  
			_do_ai_move()

func _on_game_over(winner: int, reason: String) -> void:
	play_sound(game_end_sound)
	game_active = false
	game_ui.show_game_over(winner, reason)

func _on_promotion_needed(pos: Vector2i, color: int) -> void:
	# Auto-promote to queen for now; add UI for player choice if desired
	engine.set_piece(pos, {"type": ChessEngine.QUEEN, "color": color})
	_refresh_board_visuals()

func _draw() -> void:
	# Draw board tiles
	for row in range(8):
		for col in range(8):
			var rect = Rect2(col * TILE_SIZE + BOARD_OFFSET.x - TILE_SIZE / 2,
							 row * TILE_SIZE + BOARD_OFFSET.y - TILE_SIZE / 2,
							 TILE_SIZE, TILE_SIZE)
			var is_light = (row + col) % 2 == 0
			draw_rect(rect, COLOR_LIGHT if is_light else COLOR_DARK)

	# Highlight selected
	if selected_pos != Vector2i(-1, -1):
		var r = Rect2(selected_pos.x * TILE_SIZE + BOARD_OFFSET.x - TILE_SIZE / 2,
					  selected_pos.y * TILE_SIZE + BOARD_OFFSET.y - TILE_SIZE / 2,
					  TILE_SIZE, TILE_SIZE)
		draw_rect(r, COLOR_SELECT)

	# Highlight legal moves
	for move in legal_moves:
		var r = Rect2(move.x * TILE_SIZE + BOARD_OFFSET.x - TILE_SIZE / 2,
					  move.y * TILE_SIZE + BOARD_OFFSET.y - TILE_SIZE / 2,
					  TILE_SIZE, TILE_SIZE)
		draw_rect(r, COLOR_MOVE)

	# Highlight king in check
	if engine.is_in_check(engine.current_turn):
		var king_pos = engine._find_king(engine.current_turn)
		var r = Rect2(king_pos.x * TILE_SIZE + BOARD_OFFSET.x - TILE_SIZE / 2,
					  king_pos.y * TILE_SIZE + BOARD_OFFSET.y - TILE_SIZE / 2,
					  TILE_SIZE, TILE_SIZE)
		draw_rect(r, COLOR_CHECK)
