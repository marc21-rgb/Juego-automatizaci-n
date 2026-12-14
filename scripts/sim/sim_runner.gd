class_name SimRunner
extends Node
## Hace avanzar el Sim a 10 ticks/s en un hilo de trabajo. Antes de editar el Sim hay que llamar a sync().

signal ticked

var sim: Sim
var speed: float = 1.0
var paused: bool = false
var use_thread: bool = true
var _acc: float = 0.0
var _task: int = -1
var _since_tick: float = 0.0
## Media móvil del tiempo real entre actualizaciones: la interpolación visual se ajusta a ella, no a 0,1 s fijos.
var avg_interval: float = 0.1

func setup(p_sim: Sim) -> void:
	sync()
	sim = p_sim
	sim.render_enabled = true
	_acc = 0.0

func busy() -> bool:
	return _task != -1

func time_since_tick() -> float:
	return _since_tick

func sync() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_since_tick = 0.0
		ticked.emit()

## Fracción de avance entre la última foto de la simulación y la siguiente (puede pasar de 1: extrapola).
func visual_alpha() -> float:
	return clampf(_since_tick / maxf(avg_interval, 0.03), 0.0, 1.35)

func _process(delta: float) -> void:
	if sim == null:
		return
	var _t0 := Time.get_ticks_usec()
	_process_body(delta)
	Prof.add("sim_hilo_principal", _t0)

func _process_body(delta: float) -> void:
	_since_tick += delta
	if paused:
		return
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _since_tick > 0.02 and _since_tick < 0.6:
			avg_interval = lerpf(avg_interval, _since_tick, 0.15)
		_since_tick = 0.0
		ticked.emit()
	_acc = minf(_acc + minf(delta, 0.25) * speed, 2.0 * maxf(speed, 1.0))
	if _task == -1 and _acc >= K.DT:
		var n := mini(int(_acc / K.DT), 40)
		_acc -= n * K.DT
		if use_thread:
			_task = WorkerThreadPool.add_task(_run.bind(n))
		else:
			_run(n)
			_since_tick = 0.0
			ticked.emit()

func _run(n: int) -> void:
	for i in range(n):
		sim.render_enabled = (i == n - 1)
		sim.step(K.DT)
