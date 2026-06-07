extends Node
class_name ChessEngine

# Piece constants
const EMPTY = 0
const PAWN = 1
const KNIGHT = 2
const BISHOP = 3
const ROOK = 4
const QUEEN = 5
const KING = 6

const WHITE = 1
const BLACK = -1

# Board is an 8x8 array of dictionaries: {type, color}
var board: Array = []
var current_turn: int = WHITE
var en_passant_target: Vector2i = Vector2i(-1, -1)
var castling_rights: Dictionary = {
	"white_kingside": true,
	"white_queenside": true,
	"black_kingside": true,
	"black_queenside": true
}
var move_history: Array = []
var is_game_over: bool = false
var winner: int = 0  # 0 = none, WHITE or BLACK

signal turn_changed(color: int)
signal game_over(winner: int, reason: String)
signal capture_attempted(from: Vector2i, to: Vector2i, attacker_color: int)
signal move_made(from: Vector2i, to: Vector2i, piece: Dictionary)
signal promotion_needed(pos: Vector2i, color: int)

func _ready() -> void:
	reset_board()

func reset_board() -> void:
	board = []
	for row in range(8):
		board.append([])
		for col in range(8):
			board[row].append({"type": EMPTY, "color": 0})

	# Black pieces (row 7 = rank 8, row 0 = rank 1 in array terms)
	# We store row 0 = rank 8 (black back rank), row 7 = rank 1 (white back rank)
	var back_row = [ROOK, KNIGHT, BISHOP, QUEEN, KING, BISHOP, KNIGHT, ROOK]
	for col in range(8):
		board[0][col] = {"type": back_row[col], "color": BLACK}
		board[1][col] = {"type": PAWN, "color": BLACK}
		board[6][col] = {"type": PAWN, "color": WHITE}
		board[7][col] = {"type": back_row[col], "color": WHITE}

	current_turn = WHITE
	en_passant_target = Vector2i(-1, -1)
	castling_rights = {
		"white_kingside": true,
		"white_queenside": true,
		"black_kingside": true,
		"black_queenside": true
	}
	move_history = []
	is_game_over = false
	winner = 0

func get_piece(pos: Vector2i) -> Dictionary:
	if not _in_bounds(pos):
		return {"type": EMPTY, "color": 0}
	return board[pos.y][pos.x]

func set_piece(pos: Vector2i, piece: Dictionary) -> void:
	if _in_bounds(pos):
		board[pos.y][pos.x] = piece

func _in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < 8 and pos.y >= 0 and pos.y < 8

func is_empty(pos: Vector2i) -> bool:
	return get_piece(pos).type == EMPTY

func try_move(from: Vector2i, to: Vector2i) -> bool:
	if is_game_over:
		return false
	var piece = get_piece(from)
	if piece.type == EMPTY or piece.color != current_turn:
		return false
	var legal = get_legal_moves(from)
	if not to in legal:
		return false

	var target = get_piece(to)
	var is_capture = (target.type != EMPTY) or \
					 (piece.type == PAWN and to == en_passant_target)

	if is_capture:
		emit_signal("capture_attempted", from, to, piece.color)
		return true  # Duel will handle actual execution
	else:
		execute_move(from, to)
		return true

func execute_move(from: Vector2i, to: Vector2i, promotion_type: int = QUEEN) -> void:
	var piece = get_piece(from)
	var target = get_piece(to)

	# Record history
	move_history.append({
		"from": from,
		"to": to,
		"piece": piece.duplicate(),
		"captured": target.duplicate(),
		"ep_target": en_passant_target,
		"castling": castling_rights.duplicate()
	})

	# En passant capture
	if piece.type == PAWN and to == en_passant_target:
		var ep_capture_pos = Vector2i(to.x, from.y)
		set_piece(ep_capture_pos, {"type": EMPTY, "color": 0})

	# Castling
	if piece.type == KING and abs(to.x - from.x) == 2:
		var rook_from: Vector2i
		var rook_to: Vector2i
		if to.x > from.x:  # Kingside
			rook_from = Vector2i(7, from.y)
			rook_to = Vector2i(5, from.y)
		else:  # Queenside
			rook_from = Vector2i(0, from.y)
			rook_to = Vector2i(3, from.y)
		set_piece(rook_to, get_piece(rook_from))
		set_piece(rook_from, {"type": EMPTY, "color": 0})

	# Move the piece
	set_piece(to, piece)
	set_piece(from, {"type": EMPTY, "color": 0})

	# Pawn promotion
	if piece.type == PAWN and (to.y == 0 or to.y == 7):
		set_piece(to, {"type": promotion_type, "color": piece.color})
		emit_signal("promotion_needed", to, piece.color)

	# Update en passant target
	if piece.type == PAWN and abs(to.y - from.y) == 2:
		en_passant_target = Vector2i(from.x, (from.y + to.y) / 2)
	else:
		en_passant_target = Vector2i(-1, -1)

	# Update castling rights
	_update_castling_rights(from, piece)

	emit_signal("move_made", from, to, piece)
	current_turn = -current_turn

	_check_game_state()
	emit_signal("turn_changed", current_turn)

func execute_failed_capture(attacker_from: Vector2i, defender_to: Vector2i) -> void:
	var attacker_piece = get_piece(attacker_from)
	var defender_piece = get_piece(defender_to)

	move_history.append({
		"from": attacker_from,
		"to": defender_to,
		"piece": attacker_piece.duplicate(),
		"captured": defender_piece.duplicate(),
		"ep_target": en_passant_target,
		"castling": castling_rights.duplicate()
	})

	set_piece(attacker_from, {"type": EMPTY, "color": 0})

	# Clear any en passant target because the pawn was lost
	en_passant_target = Vector2i(-1, -1)

	emit_signal("move_made", attacker_from, defender_to, attacker_piece)
	current_turn = -current_turn

	_check_game_state()
	emit_signal("turn_changed", current_turn)

func _update_castling_rights(from: Vector2i, piece: Dictionary) -> void:
	if piece.type == KING:
		if piece.color == WHITE:
			castling_rights["white_kingside"] = false
			castling_rights["white_queenside"] = false
		else:
			castling_rights["black_kingside"] = false
			castling_rights["black_queenside"] = false
	if piece.type == ROOK:
		if from == Vector2i(7, 7): castling_rights["white_kingside"] = false
		if from == Vector2i(0, 7): castling_rights["white_queenside"] = false
		if from == Vector2i(7, 0): castling_rights["black_kingside"] = false
		if from == Vector2i(0, 0): castling_rights["black_queenside"] = false

func get_legal_moves(pos: Vector2i) -> Array:
	var piece = get_piece(pos)
	if piece.type == EMPTY:
		return []
	var pseudo = _get_pseudo_moves(pos)
	var legal = []
	for move in pseudo:
		if not _leaves_king_in_check(pos, move, piece.color):
			legal.append(move)
	return legal

func _get_pseudo_moves(pos: Vector2i, include_castling: bool = true) -> Array:
	var piece = get_piece(pos)
	var moves = []
	match piece.type:
		PAWN:   moves = _pawn_moves(pos, piece.color)
		KNIGHT: moves = _knight_moves(pos, piece.color)
		BISHOP: moves = _sliding_moves(pos, piece.color, [Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)])
		ROOK:   moves = _sliding_moves(pos, piece.color, [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)])
		QUEEN:  moves = _sliding_moves(pos, piece.color, [Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1),
														   Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)])
		KING:   moves = _king_moves(pos, piece.color, include_castling)
	return moves

func _pawn_moves(pos: Vector2i, color: int) -> Array:
	var moves = []
	var dir = -1 if color == WHITE else 1
	var start_row = 6 if color == WHITE else 1
	var fwd = Vector2i(pos.x, pos.y + dir)

	if _in_bounds(fwd) and is_empty(fwd):
		moves.append(fwd)
		var dbl = Vector2i(pos.x, pos.y + dir * 2)
		if pos.y == start_row and is_empty(dbl):
			moves.append(dbl)

	for dx in [-1, 1]:
		var cap = Vector2i(pos.x + dx, pos.y + dir)
		if _in_bounds(cap):
			var target = get_piece(cap)
			if (target.type != EMPTY and target.color != color) or cap == en_passant_target:
				moves.append(cap)
	return moves

func _knight_moves(pos: Vector2i, color: int) -> Array:
	var moves = []
	var offsets = [Vector2i(2,1), Vector2i(2,-1), Vector2i(-2,1), Vector2i(-2,-1),
				   Vector2i(1,2), Vector2i(1,-2), Vector2i(-1,2), Vector2i(-1,-2)]
	for off in offsets:
		var target = pos + off
		if _in_bounds(target):
			var piece = get_piece(target)
			if piece.type == EMPTY or piece.color != color:
				moves.append(target)
	return moves

func _sliding_moves(pos: Vector2i, color: int, directions: Array) -> Array:
	var moves = []
	for dir in directions:
		var cur = pos + dir
		while _in_bounds(cur):
			var piece = get_piece(cur)
			if piece.type == EMPTY:
				moves.append(cur)
			elif piece.color != color:
				moves.append(cur)
				break
			else:
				break
			cur += dir
	return moves

func _king_moves(pos: Vector2i, color: int, include_castling: bool = true) -> Array:
	var moves = []
	var offsets = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1),
				   Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]
	for off in offsets:
		var target = pos + off
		if _in_bounds(target):
			var piece = get_piece(target)
			if piece.type == EMPTY or piece.color != color:
				moves.append(target)

	if not include_castling:
		return moves

	# Castling
	var back_row = 7 if color == WHITE else 0
	if pos == Vector2i(4, back_row):
		# Kingside
		var ks_key = "white_kingside" if color == WHITE else "black_kingside"
		if castling_rights[ks_key]:
			if is_empty(Vector2i(5, back_row)) and is_empty(Vector2i(6, back_row)):
				if not _is_square_attacked(Vector2i(4, back_row), -color) and \
				   not _is_square_attacked(Vector2i(5, back_row), -color) and \
				   not _is_square_attacked(Vector2i(6, back_row), -color):
					moves.append(Vector2i(6, back_row))
		# Queenside
		var qs_key = "white_queenside" if color == WHITE else "black_queenside"
		if castling_rights[qs_key]:
			if is_empty(Vector2i(3, back_row)) and is_empty(Vector2i(2, back_row)) and is_empty(Vector2i(1, back_row)):
				if not _is_square_attacked(Vector2i(4, back_row), -color) and \
				   not _is_square_attacked(Vector2i(3, back_row), -color) and \
				   not _is_square_attacked(Vector2i(2, back_row), -color):
					moves.append(Vector2i(2, back_row))
	return moves

func _leaves_king_in_check(from: Vector2i, to: Vector2i, color: int) -> bool:
	# Simulate move
	var saved_from = get_piece(from).duplicate()
	var saved_to = get_piece(to).duplicate()
	var saved_ep = en_passant_target

	set_piece(to, saved_from)
	set_piece(from, {"type": EMPTY, "color": 0})

	# En passant
	var ep_pos = Vector2i(-1, -1)
	if saved_from.type == PAWN and to == en_passant_target:
		ep_pos = Vector2i(to.x, from.y)
		set_piece(ep_pos, {"type": EMPTY, "color": 0})

	var king_pos = _find_king(color)
	var in_check = _is_square_attacked(king_pos, -color)

	# Restore
	set_piece(from, saved_from)
	set_piece(to, saved_to)
	if ep_pos != Vector2i(-1, -1):
		set_piece(ep_pos, {"type": PAWN, "color": -color})
	en_passant_target = saved_ep

	return in_check

func _find_king(color: int) -> Vector2i:
	for row in range(8):
		for col in range(8):
			var p = board[row][col]
			if p.type == KING and p.color == color:
				return Vector2i(col, row)
	return Vector2i(-1, -1)

func _is_square_attacked(pos: Vector2i, by_color: int) -> bool:
	for row in range(8):
		for col in range(8):
			var p = board[row][col]
			if p.type != EMPTY and p.color == by_color:
				var pseudo = _get_pseudo_moves(Vector2i(col, row), false)
				if pos in pseudo:
					return true
	return false

func is_in_check(color: int) -> bool:
	return _is_square_attacked(_find_king(color), -color)

func _check_game_state() -> void:
	var color = current_turn
	var has_moves = false
	for row in range(8):
		for col in range(8):
			var p = board[row][col]
			if p.type != EMPTY and p.color == color:
				if get_legal_moves(Vector2i(col, row)).size() > 0:
					has_moves = true
					break
		if has_moves:
			break

	if not has_moves:
		is_game_over = true
		if is_in_check(color):
			winner = -color
			emit_signal("game_over", winner, "checkmate")
		else:
			winner = 0
			emit_signal("game_over", 0, "stalemate")
