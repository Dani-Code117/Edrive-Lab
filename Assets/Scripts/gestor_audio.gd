class_name GestorAudio
extends Node

## Sintetizador de audio procedural en GDScript puro (AudioStreamWAV).
## Detecta entornos headless/Dummy automáticamente y mantiene un pool acotado.

const SAMPLE_RATE: int = 22050
const NUM_CANALES_SFX: int = 6

var _audio_deshabilitado: bool = false
var _silenciado: bool = false
var _pool_sfx: Array[AudioStreamPlayer] = []
var _indice_pool: int = 0
var _motor_player: AudioStreamPlayer = null

var _wav_clic: AudioStreamWAV = null
var _wav_checkpoint: AudioStreamWAV = null
var _wav_meta: AudioStreamWAV = null
var _wav_choque: AudioStreamWAV = null
var _wav_motor: AudioStreamWAV = null


func _ready() -> void:
	var driver := AudioServer.get_driver_name().to_lower()
	var disp := DisplayServer.get_name().to_lower()
	if disp == "headless" or driver == "dummy" or OS.has_feature("headless"):
		_audio_deshabilitado = true
		return

	var padre := get_parent()
	if padre != null and "audio_silenciado" in padre:
		_silenciado = bool(padre.get("audio_silenciado"))

	_inicializar_streams()
	_inicializar_reproductores()


func _exit_tree() -> void:
	if _motor_player != null and is_instance_valid(_motor_player):
		_motor_player.stop()
	for p in _pool_sfx:
		if p != null and is_instance_valid(p):
			p.stop()
	_pool_sfx.clear()
	_motor_player = null


func establecer_silenciado(silenciar: bool) -> void:
	_silenciado = silenciar
	var padre := get_parent()
	if padre != null and "audio_silenciado" in padre:
		padre.set("audio_silenciado", silenciar)
	if padre != null and padre.has_method("guardar_preferencias"):
		padre.call("guardar_preferencias")
	if silenciar and _motor_player != null and is_instance_valid(_motor_player):
		_motor_player.stop()


func esta_silenciado() -> bool:
	return _silenciado


func reproducir_clic() -> void:
	_reproducir_sfx(_wav_clic, -14.0)


func reproducir_checkpoint() -> void:
	_reproducir_sfx(_wav_checkpoint, -11.0)


func reproducir_meta() -> void:
	_reproducir_sfx(_wav_meta, -9.0)


func reproducir_choque() -> void:
	_reproducir_sfx(_wav_choque, -8.0)


func actualizar_motor(velocidad_ratio: float, activo: bool) -> void:
	if _audio_deshabilitado or _motor_player == null or not is_instance_valid(_motor_player):
		return
	if _silenciado or not activo:
		if _motor_player.playing:
			_motor_player.stop()
		return

	var ratio := clampf(velocidad_ratio, 0.0, 1.0)
	_motor_player.pitch_scale = lerpf(0.75, 2.05, ratio)
	_motor_player.volume_db = lerpf(-24.0, -14.0, ratio)
	if not _motor_player.playing:
		_motor_player.play()


func _reproducir_sfx(stream: AudioStreamWAV, volume_db: float) -> void:
	if _audio_deshabilitado or _silenciado or stream == null or _pool_sfx.is_empty():
		return
	var player := _pool_sfx[_indice_pool]
	_indice_pool = (_indice_pool + 1) % _pool_sfx.size()
	if player != null and is_instance_valid(player):
		player.stream = stream
		player.volume_db = volume_db
		player.play()


func _inicializar_reproductores() -> void:
	for i in range(NUM_CANALES_SFX):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_pool_sfx.append(p)

	_motor_player = AudioStreamPlayer.new()
	_motor_player.name = "MotorPlayer"
	_motor_player.stream = _wav_motor
	_motor_player.volume_db = -22.0
	add_child(_motor_player)


func _inicializar_streams() -> void:
	_wav_clic = _generar_clic()
	_wav_checkpoint = _generar_checkpoint()
	_wav_meta = _generar_meta()
	_wav_choque = _generar_choque()
	_wav_motor = _generar_motor()


func _crear_wav_desde_muestras(muestras: PackedFloat32Array, loop_mode: AudioStreamWAV.LoopMode = AudioStreamWAV.LOOP_DISABLED) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = loop_mode
	if loop_mode != AudioStreamWAV.LOOP_DISABLED:
		wav.loop_begin = 0
		wav.loop_end = muestras.size()

	var bytes := PackedByteArray()
	bytes.resize(muestras.size() * 2)
	for i in range(muestras.size()):
		var s := clampi(int(roundf(muestras[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	wav.data = bytes
	return wav


func _generar_clic() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.035)
	var m := PackedFloat32Array()
	m.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - float(i) / float(n), 2.5)
		var freq := lerpf(680.0, 960.0, float(i) / float(n))
		m[i] = sin(TAU * freq * t) * env * 0.45
	return _crear_wav_desde_muestras(m)


func _generar_checkpoint() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.14)
	var m := PackedFloat32Array()
	m.resize(n)
	var mitad := n / 2
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var freq := 587.33 if i < mitad else 880.0
		var local_env := 1.0 - float(i % mitad) / float(mitad)
		m[i] = sin(TAU * freq * t) * pow(local_env, 1.4) * 0.42
	return _crear_wav_desde_muestras(m)


func _generar_meta() -> AudioStreamWAV:
	var notas := [523.25, 659.25, 783.99, 1046.5]
	var dur_nota := int(SAMPLE_RATE * 0.09)
	var n := dur_nota * notas.size()
	var m := PackedFloat32Array()
	m.resize(n)
	for i in range(n):
		var idx_n := mini(i / dur_nota, notas.size() - 1)
		var pos_n := i % dur_nota
		var t := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - float(pos_n) / float(dur_nota), 1.2)
		var s := sin(TAU * notas[idx_n] * t) + 0.25 * sin(TAU * notas[idx_n] * 2.0 * t)
		m[i] = s * env * 0.38
	return _crear_wav_desde_muestras(m)


func _generar_choque() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.22)
	var m := PackedFloat32Array()
	m.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var progreso := float(i) / float(n)
		var env := pow(1.0 - progreso, 1.8)
		var thud := sin(TAU * lerpf(115.0, 42.0, progreso) * t) * 0.65
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		m[i] = (thud + lp * 0.45) * env * 0.75
	return _crear_wav_desde_muestras(m)


func _generar_motor() -> AudioStreamWAV:
	# 200 muestras exactas por ciclo -> 110.25 Hz a 22050 Hz, sin salto en el loop.
	var muestras_ciclo := 200
	var ciclos := 10
	var n := muestras_ciclo * ciclos
	var m := PackedFloat32Array()
	m.resize(n)
	for i in range(n):
		var fase := TAU * float(i % muestras_ciclo) / float(muestras_ciclo)
		var s := 0.55 * sin(fase) + 0.28 * sin(2.0 * fase) + 0.14 * sin(3.0 * fase)
		m[i] = s * 0.32
	return _crear_wav_desde_muestras(m, AudioStreamWAV.LOOP_FORWARD)
