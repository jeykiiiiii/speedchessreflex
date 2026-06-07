extends CanvasLayer
class_name ReflexDuelUI

@onready var root_panel:      Control     = $RootPanel
@onready var countdown_label: Label       = $RootPanel/CountdownLabel
@onready var status_label:    Label       = $RootPanel/StatusLabel
@onready var flash_overlay:   ColorRect   = $RootPanel/FlashOverlay
@onready var tap_button:      Button      = $RootPanel/TapButton
@onready var attacker_name:   Label       = $RootPanel/AttackerPanel/NameLabel
@onready var defender_name:   Label       = $RootPanel/DefenderPanel/NameLabel
@onready var attacker_time:   Label       = $RootPanel/AttackerPanel/TimeLabel
@onready var defender_time:   Label       = $RootPanel/DefenderPanel/TimeLabel
@onready var attacker_bar:    ProgressBar = $RootPanel/AttackerPanel/HealthBar
@onready var defender_bar:    ProgressBar = $RootPanel/DefenderPanel/HealthBar
@onready var result_label:    Label       = $RootPanel/ResultLabel
@onready var vs_label:        Label       = $RootPanel/VSLabel



@onready var duel_manager: Node = $"../ReflexDuelManager"

var ui_audio: AudioStreamPlayer
var countdown_beep: AudioStream
var go_sound: AudioStream
var tap_sound: AudioStream
var win_sound: AudioStream
var lose_sound: AudioStream

const PIECE_NAMES = {
	1: "Pawn", 2: "Knight", 3: "Bishop",
	4: "Rook", 5: "Queen",  6: "King"
}

func _setup_ui_audio() -> void:
	ui_audio = AudioStreamPlayer.new()
	add_child(ui_audio)
	
	# Load sounds - update paths to match your assets
	countdown_beep = preload("res://assets/sounds/countdown_sound.mp3")
	go_sound = preload("res://assets/sounds/go.mp3")
	tap_sound = preload("res://assets/sounds/go.mp3")
	win_sound = preload("res://assets/sounds/win.mp3")
	lose_sound = preload("res://assets/sounds/lose.mp3")

func play_ui_sound(sound: AudioStream) -> void:
	if sound and ui_audio:
		ui_audio.stream = sound
		ui_audio.play()
		
func _ready() -> void:
	_setup_ui_audio()
	root_panel.visible = false
	tap_button.pressed.connect(_on_tap_pressed)

func show_duel(attacker: Dictionary, defender: Dictionary) -> void:
	root_panel.visible = true
	result_label.visible = false
	flash_overlay.visible = false
	attacker_time.text = ""
	defender_time.text = ""
	countdown_label.visible = true
	status_label.text = ""
	vs_label.text = "VS"
	attacker_bar.value = 100
	defender_bar.value = 100

	var atk_name = PIECE_NAMES.get(attacker.type, "Piece")
	var def_name = PIECE_NAMES.get(defender.type, "Piece")
	var atk_color_str = "White" if attacker.color == 1 else "Black"
	var def_color_str = "White" if defender.color == 1 else "Black"
	attacker_name.text = "%s %s\n(Attacker)" % [atk_color_str, atk_name]
	defender_name.text = "%s %s\n(Defender)" % [def_color_str, def_name]

func hide_duel() -> void:
	root_panel.visible = false

func show_countdown(from: int, callback: Callable) -> void:
	countdown_label.visible = true
	_countdown_tick(from, callback)

func _countdown_tick(n: int, callback: Callable) -> void:
	if n <= 0:
		countdown_label.text = "GO!"
		play_ui_sound(go_sound)
		await get_tree().create_timer(0.4).timeout
		countdown_label.visible = false
		callback.call()
		return
	countdown_label.text = str(n)
	play_ui_sound(countdown_beep)
	_animate_countdown_label()
	await get_tree().create_timer(0.7).timeout
	_countdown_tick(n - 1, callback)

func _animate_countdown_label() -> void:
	countdown_label.scale = Vector2(1.4, 1.4)
	var tw = create_tween()
	tw.tween_property(countdown_label, "scale", Vector2(1.0, 1.0), 0.4).set_ease(Tween.EASE_OUT)

func set_status(text: String) -> void:
	status_label.text = text

func trigger_flash(color: Color, duration: float) -> void:
	flash_overlay.color = Color(color.r, color.g, color.b, 0.40)
	flash_overlay.visible = true
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		flash_overlay.visible = false

func set_tap_enabled(enabled: bool) -> void:
	tap_button.disabled = not enabled

func show_player_time(t: float) -> void:
	attacker_time.text = "%.0f ms" % (t * 1000.0)

func show_result(attacker_won: bool, atk_t: float, def_t: float) -> void:
	
	if attacker_won:
		play_ui_sound(win_sound)
	else:
		play_ui_sound(lose_sound)
		
	flash_overlay.visible = false
	tap_button.disabled = true
	attacker_time.text = "%.0f ms" % (atk_t * 1000.0) if atk_t < 90 else "MISS"
	defender_time.text = "%.0f ms" % (def_t * 1000.0) if def_t < 90 else "MISS"

	# Animate health bars
	var tw = create_tween()
	if attacker_won:
		tw.tween_property(defender_bar, "value", 0.0, 0.5)
		result_label.text = "ATTACKER WINS!\nCapture succeeds!"
		result_label.modulate = Color(0.3, 1.0, 0.4)
	else:
		tw.tween_property(attacker_bar, "value", 0.0, 0.5)
		result_label.text = "DEFENDER WINS!\nAttacker captured!"
		result_label.modulate = Color(1.0, 0.3, 0.3)

	result_label.visible = true
	status_label.text = ""

func _on_tap_pressed() -> void:
	play_ui_sound(tap_sound) 
	duel_manager.on_player_tapped()
