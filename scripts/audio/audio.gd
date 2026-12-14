class_name Audio
extends Node
## Música por capas (se suman según la fase) y efectos de sonido. Todo el audio es propio (tools/make_audio.py).

const STEM_FILES := {
	"base": preload("res://assets/audio/musica_base.wav"),
	"ritmo": preload("res://assets/audio/musica_ritmo.wav"),
	"arpa": preload("res://assets/audio/musica_arpa.wav"),
	"brillo": preload("res://assets/audio/musica_brillo.wav"),
}
const SFX_FILES := {
	"clic": preload("res://assets/audio/sfx_clic.wav"),
	"colocar": preload("res://assets/audio/sfx_colocar.wav"),
	"cinta": preload("res://assets/audio/sfx_cinta.wav"),
	"demoler": preload("res://assets/audio/sfx_demoler.wav"),
	"error": preload("res://assets/audio/sfx_error.wav"),
	"deshacer": preload("res://assets/audio/sfx_deshacer.wav"),
	"entrega": preload("res://assets/audio/sfx_entrega.wav"),
	"recoger": preload("res://assets/audio/sfx_recoger.wav"),
	"objetivo": preload("res://assets/audio/sfx_objetivo.wav"),
	"fase": preload("res://assets/audio/sfx_fase.wav"),
	"alerta": preload("res://assets/audio/sfx_alerta.wav"),
	"victoria": preload("res://assets/audio/sfx_victoria.wav"),
}
## Capa -> fase mínima en la que suena
const STEM_PHASE := {"base": 0, "ritmo": 1, "arpa": 2, "brillo": 4}

var music_vol: float = 0.7
var sfx_vol: float = 0.8
var phase: int = 0
var players: Dictionary = {}
var current: Dictionary = {}
var pool: Array = []
var last_play: Dictionary = {}
var playing_music: bool = false

func _ready() -> void:
	for k in STEM_FILES:
		var st: AudioStreamWAV = (STEM_FILES[k] as AudioStreamWAV).duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		players[k] = p
		current[k] = 0.0
	for i in range(8):
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		pool.append(p2)

func start_music() -> void:
	if playing_music:
		return
	playing_music = true
	for k in players:
		players[k].play()

func set_phase(p: int) -> void:
	phase = p

func set_volumes(m: float, s: float) -> void:
	music_vol = clampf(m, 0.0, 1.0)
	sfx_vol = clampf(s, 0.0, 1.0)

func sfx(name: String, pitch: float = 1.0, vol: float = 1.0) -> void:
	if sfx_vol <= 0.001 or not SFX_FILES.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(name, -1000)) < 45:
		return
	last_play[name] = now
	for p in pool:
		if not p.playing:
			p.stream = SFX_FILES[name]
			p.pitch_scale = pitch
			p.volume_db = linear_to_db(sfx_vol * vol * 0.8)
			p.play()
			return

func _process(delta: float) -> void:
	if not playing_music:
		return
	for k in players:
		var target := music_vol * 0.55 if phase >= int(STEM_PHASE[k]) else 0.0
		if k == "base":
			target = music_vol * 0.7
		current[k] = move_toward(float(current[k]), target, delta * 0.25)
		players[k].volume_db = linear_to_db(maxf(float(current[k]), 0.0001))
