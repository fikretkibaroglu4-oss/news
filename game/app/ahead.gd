class_name Ahead
extends Node
## Works out the forecast on other processor cores, so that the page opens at once. `ready_now` follows when it is done.

signal ready_now

var _key := ""
var _result := {}
var _task := -1
var _rows := []
var _sim: Sim


## The forecast for the game as it stands, or {} while it is being worked out.
func look(sim: Sim) -> Dictionary:
	var key := "%s %d %s %d" % [sim.s["seed"], int(sim.s["month"]), sim.s["player"], hash(JSON.stringify(sim.s["chosen"]))]
	if key == _key: return _result
	if _task >= 0: return {}   # the one under way first; its end brings the page back here
	_key = key
	_result = {}
	_sim = sim
	_rows = range(SimForecast.RUNS).map(func(_n: int) -> Dictionary: return {})
	var shots := range(SimForecast.RUNS).map(func(_n: int) -> Dictionary: return sim.snapshot())
	var rows := _rows
	var data := sim.data
	var content := sim.content
	_task = WorkerThreadPool.add_group_task(func(n: int) -> void: rows[n] = SimForecast.one(data, content, shots[n], n), SimForecast.RUNS)
	return {}


func _process(_d: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		_finish()
		ready_now.emit()


func _finish() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	_result = SimForecast.together(_sim, _rows)


func _exit_tree() -> void:
	if _task >= 0: _finish()
