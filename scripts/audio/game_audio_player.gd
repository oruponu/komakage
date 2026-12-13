class_name GameAudioPlayer

extends AudioStreamPlayer


const SE_PLACE = preload("res://assets/audio/place.wav")
const SE_CHECK = preload("res://assets/audio/check.wav")
const PLACE_VOLUME_DB = -6.0
const CHECK_VOLUME_DB = -10.0


var _check_player: AudioStreamPlayer


func _ready() -> void:
	_check_player = AudioStreamPlayer.new()
	add_child(_check_player)

	volume_db = PLACE_VOLUME_DB
	_check_player.volume_db = CHECK_VOLUME_DB


func play_place() -> void:
	stream = SE_PLACE
	play()


func play_check() -> void:
	_check_player.stream = SE_CHECK
	_check_player.play()
