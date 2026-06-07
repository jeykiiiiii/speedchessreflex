extends Node
class_name ReflexDuelManager

var duel_audio: AudioStreamPlayer
var countdown_sound: AudioStream
var go_sound: AudioStream
var tap_sound: AudioStream
var result_sound: AudioStream

signal duel_finished(attacker_won: bool, attacker_time_ms: float, defender_time_ms: float)

enum DuelPhase { INACTIVE, COUNTDOWN, WINDUP, EXECUTE, RESOLVING }

var current_phase: DuelPhase = DuelPhase.INACTIVE

var attacker_piece: Dictionary = {}
var defender_piece: Dictionary = {}
var is_vs_ai: bool = true
var attacker_color: int = 1

var cue_shown_time: float = 0.0
var attacker_reaction: float = -1.0
var defender_reaction: float = -1.0

# Tuning
@export var windup_min: float = 1.0
@export var windup_max: float = 2.8
@export var fake_count: int   = 1
@export var fake_duration: float = 0.15
@export var ai_mean: float    = 0.28
@export var ai_stddev: float  = 0.07
@export var timeout_sec: float = 3.0

@onready var duel_ui: Node = $"../ReflexDuelUI"


func _ready() -> void:
	_setup_duel_audio()

func _setup_duel_audio() -> void:
	duel_audio = AudioStreamPlayer.new()
	add_child(duel_audio)
	
	countdown_sound = preload("res://assets/sounds/countdown_sound.mp3")
	go_sound = preload("res://assets/sounds/go.mp3")
	result_sound = preload("res://assets/sounds/result.mp3")

func play_duel_sound(sound: AudioStream) -> void:
	if sound and duel_audio:
		duel_audio.stream = sound
		duel_audio.play()

func start_duel(atk: Dictionary, def: Dictionary, vs_ai: bool, atk_color: int) -> void:
	attacker_piece = atk
	defender_piece = def
	is_vs_ai = vs_ai
	attacker_color = atk_color
	attacker_reaction = -1.0
	defender_reaction = -1.0
	current_phase = DuelPhase.COUNTDOWN

	duel_ui.show_duel(atk, def)
	duel_ui.set_tap_enabled(false)
	duel_ui.show_countdown(3, _begin_windup)

func _begin_windup() -> void:
	current_phase = DuelPhase.WINDUP
	duel_ui.set_status("Get Ready...")
	_schedule_fakes_then_go(fake_count)

func _schedule_fakes_then_go(fakes_left: int) -> void:
	var delay = randf_range(0.4, windup_max / (fake_count + 1))
	await get_tree().create_timer(delay).timeout

	if fakes_left > 0:
		duel_ui.trigger_flash(Color.RED, fake_duration)
		duel_ui.set_status("FAKE!")
		await get_tree().create_timer(fake_duration + 0.1).timeout
		duel_ui.set_status("Get Ready...")
		_schedule_fakes_then_go(fakes_left - 1)
	else:
		_trigger_go()

func _trigger_go() -> void:
	current_phase = DuelPhase.EXECUTE
	cue_shown_time = Time.get_ticks_msec() / 1000.0
	duel_ui.trigger_flash(Color.GREEN, 0.0)
	duel_ui.set_status("TAP!")
	duel_ui.set_tap_enabled(true)
	
	play_duel_sound(go_sound) 

	if is_vs_ai:
		var delay = clamp(_sample_normal(ai_mean, ai_stddev), 0.05, 2.0)
		get_tree().create_timer(delay).timeout.connect(_on_ai_tapped)

	get_tree().create_timer(timeout_sec).timeout.connect(_on_timeout)

func on_player_tapped() -> void:
	if current_phase == DuelPhase.WINDUP or current_phase == DuelPhase.COUNTDOWN:
		# Early tap — penalty
		_register("player", 99.0)
		duel_ui.set_status("Too early! Penalty!")
		play_duel_sound(tap_sound)
		return
	if current_phase != DuelPhase.EXECUTE:
		return
	var t = (Time.get_ticks_msec() / 1000.0) - cue_shown_time
	_register("player", t)
	duel_ui.show_player_time(t)
	play_duel_sound(tap_sound)

func _on_ai_tapped() -> void:
	if current_phase != DuelPhase.EXECUTE:
		return
	var t = (Time.get_ticks_msec() / 1000.0) - cue_shown_time
	_register("ai", t)

func _on_timeout() -> void:
	if current_phase != DuelPhase.EXECUTE:
		return
	if attacker_reaction < 0:
		_register("player", 99.0)
	if defender_reaction < 0:
		_register("ai", 99.0)

func _register(who: String, time_sec: float) -> void:
	if who == "player":
		if attacker_reaction >= 0:
			return
		attacker_reaction = time_sec
	else:
		if defender_reaction >= 0:
			return
		defender_reaction = time_sec

	if attacker_reaction >= 0 and defender_reaction >= 0:
		_resolve()

func _resolve() -> void:
	if current_phase == DuelPhase.RESOLVING:
		return
	current_phase = DuelPhase.RESOLVING

	var attacker_won = attacker_reaction < defender_reaction
	duel_ui.show_result(attacker_won, attacker_reaction, defender_reaction)

	play_duel_sound(result_sound)
	
	await get_tree().create_timer(2.2).timeout
	duel_ui.hide_duel()
	current_phase = DuelPhase.INACTIVE
	emit_signal("duel_finished", attacker_won, attacker_reaction, defender_reaction)

func _sample_normal(mean: float, stddev: float) -> float:
	var u1 = maxf(randf(), 0.0001)
	var u2 = randf()
	return mean + stddev * (sqrt(-2.0 * log(u1)) * cos(2.0 * PI * u2))
