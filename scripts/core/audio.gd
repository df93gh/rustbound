extends Node
## Audio autoload: pooled SFX playback from res://assets/audio/sfx/<name>.wav.
## Missing sounds are ignored (the generators fill these in over time).

const SFX_DIR := "res://assets/audio/sfx/"
const POOL_SIZE := 12
const MUSIC_FADE := 0.6

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}       # name -> AudioStream or null
var _music: AudioStreamPlayer
var _music_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)


func play(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _stream(sfx_name)
	if stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func play_at(sfx_name: String, _pos: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	# Top-down camera is close and screens are small; panning is overkill for v1.
	play(sfx_name, volume_db, pitch)


func play_music(track: String) -> void:
	if track == _music_name:
		return
	var stream := _stream(track, "res://assets/audio/music/")
	_music_name = track
	_music.stop()
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -8.0
	_music.play()


func _stream(sfx_name: String, dir: String = SFX_DIR) -> AudioStream:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var path := dir + sfx_name + ".wav"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	_cache[sfx_name] = s
	return s
