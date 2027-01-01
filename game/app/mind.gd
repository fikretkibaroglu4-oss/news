class_name Mind
extends Node
## Runs the language model, away from the screen: everything here happens on a thread of its own, against a copy of the game.
##
## The model understands, the simulation decides. Study asks the model what a text orders, offers or implies, and gets short lines in a fixed form.
## Terms turns them into fields, and SimMade and SimPact work out costs, effects, votes and the other government's answer. Every figure and every
## word of a government comes from there. Questions and prepared decisions go through Reader, where the model only confirms a match.
##
## The model (Qwen3.5 0.8B, 4 bit, with a small adapter trained for this game by tools/mind) runs in llama.cpp, a program next to the game, on the
## processor alone. It is started when a page needs it and ended when nobody has written for a while, which gives its memory back. Without it the
## game reads with the network and the rules in Reader, and only prepared decisions can be written.
## Nothing the player writes leaves the computer: the program listens on this computer only, behind a key made up for each start.

const CONTEXT := 1024         ## tokens. The longest text and one decision fit twice
const REST := 90.0            ## seconds without a question before the memory is given back
const LOADING := 40.0         ## seconds a slow disk may take
const PATIENCE := 20.0        ## seconds for one question to the model
const NEEDS := 1200000000     ## bytes that must be free before it is started
const MODEL := "model.gguf"
const ADAPTER := "adapter.gguf"

var stage := ""               ## what is being done, for the page that waits
var used := false             ## whether the last text was read with the model
var trouble := ""             ## why the model is not used, or ""
var wanted := 0               ## pages open that may need it
var _pid := -1
var _port := 0
var _key := ""
var _thread: Thread
var _stop := false
var _idle := 0.0
var _http: HTTPClient
var _shared := ""             ## the opening the model has read last


## What the reading needs of the game. The same names as in Main, so that Reader and Advisor take either.
class Room extends RefCounted:
	var sim: Sim
	var names: Dictionary


# --- The program ---------------------------------------------------------------

## The folder with the program and the model, or "".
static func home() -> String:
	var at := OS.get_executable_path().get_base_dir()
	for d: String in [OS.get_environment("STATECRAFT_MIND"), at.path_join("mind"), at.path_join("../Resources/mind"), ProjectSettings.globalize_path("res://").path_join("../build/mind")]:
		if d != "" and FileAccess.file_exists(d.path_join(MODEL)) and FileAccess.file_exists(d.path_join(ADAPTER)) and FileAccess.file_exists(d.path_join(_program())): return d.simplify_path()
	return ""


static func _program() -> String:
	return "llama-server.exe" if OS.get_name() == "Windows" else "llama-server"


static func allowed() -> bool:
	return Prefs.values["mind"] == "on"


func running() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


## Starts the program if it is there, allowed, and fits into the memory that is free. Returns at once.
func warm() -> void:
	_idle = 0.0
	if running(): return
	trouble = ""
	var at := home()
	if not allowed(): trouble = "off"
	elif at == "": trouble = "missing"
	else:
		var free := int(OS.get_memory_info().get("available", -1))
		if free > 0 and free < NEEDS: trouble = "memory"
	if trouble != "": return
	var probe := TCPServer.new()
	if probe.listen(0, "127.0.0.1") != OK:
		trouble = "failed"
		return
	_port = probe.get_local_port()
	probe.stop()
	_key = Crypto.new().generate_random_bytes(16).hex_encode()
	_shared = ""
	OS.set_environment("LLAMA_API_KEY", _key)   # not on the command line, where others on this computer could read it
	_pid = OS.create_process(at.path_join(_program()), arguments(at))
	OS.unset_environment("LLAMA_API_KEY")
	if _pid <= 0: trouble = "failed"


## Each of these saves memory or keeps the game smooth. Measured with tools/memory.sh; the numbers are in docs/development.md.
func arguments(at: String) -> PackedStringArray:
	return PackedStringArray(["-m", at.path_join(MODEL), "--lora", at.path_join(ADAPTER), "--host", "127.0.0.1", "--port", str(_port), "-np", "1", "-c", str(CONTEXT),
		"-b", "128", "-ub", "128",            # read in small bites: small work buffers
		"--no-repack",                        # no second copy of the weights
		"-cram", "0", "-ctxcp", "3", "-cms", "256",   # no store of old conversations
		"-t", str(threads()), "--poll", "0", "--prio", "-1",   # leave room for the game, and do not spin while waiting
		"--no-webui", "--log-disable", "--sleep-idle-seconds", "300"])


static func threads() -> int:
	return clampi(OS.get_processor_count() / 2, 1, 4)


func rest() -> void:
	if _pid > 0: OS.kill(_pid)
	_pid = -1


func _process(dt: float) -> void:
	if _pid <= 0: return
	_idle = 0.0 if _thread != null else _idle + dt
	if _idle > REST: rest()


func _exit_tree() -> void:
	_stop = true
	if _thread != null and _thread.is_started(): _thread.wait_to_finish()
	rest()


# --- Reading ---------------------------------------------------------------------

## Reads a text as Reader.read does, without holding up the screen. {results, option} or {} if it was stopped. `option` is the closest of `labels`.
func read(app: Main, text: String, labels := []) -> Dictionary:
	return await _run(app, _work.bind(text, labels))


## What a text makes of a draft law, as Study.law gives it, or {} if it was stopped or the model is not there (see `trouble`).
## Questions, and single orders that a prepared decision may cover, are read by Reader as well: `results`.
func law(app: Main, text: String, draft := [], situation := "") -> Dictionary:
	return await _run(app, func(room: Room) -> Dictionary:
		used = _ready_to_ask()
		if not used: return {"kind": "", "results": Reader.read(room, text)}
		var out := Study.law(room.sim, tell, _plain(text), draft, situation)
		if situation == "" and (out["kind"] in ["", "question"] or out["kind"] == "law" and draft.is_empty() and (out["lines"] as Array).size() == 1 and (out["ends"] as Array).is_empty()):
			stage = "Comparing it with what your government has prepared"
			Reader.ask = _ask
			out["results"] = Reader.read(room, text)
			Reader.ask = Callable()
		return out)


## What a text does to the talks with a country, as Study.deal gives it, or {}.
func deal(app: Main, id: String, lines: Array, last: String, text: String) -> Dictionary:
	return await _run(app, func(room: Room) -> Dictionary:
		used = _ready_to_ask()
		return Study.deal(room.sim, tell, id, lines, last, _plain(text)) if used else {"move": ""})


func _run(app: Main, work: Callable) -> Dictionary:
	stop()
	while _thread != null: await get_tree().process_frame
	warm()
	_stop = false
	var room := Room.new()
	room.names = app.names
	room.sim = Sim.new(app.sim.data, app.sim.content)
	room.sim.restore(app.sim.snapshot())
	var at := [app.sim, int(app.sim.s["month"])]
	stage = "Reading your text"
	Sources.topics()   # loaded here, so that the thread finds it
	_thread = Thread.new()
	_thread.start(func() -> Dictionary: return work.call(room), Thread.PRIORITY_LOW)
	while _thread.is_alive(): await get_tree().process_frame
	var out: Dictionary = _thread.wait_to_finish()
	_thread = null
	_idle = 0.0
	if _stop or app.sim != at[0] or int(app.sim.s["month"]) != at[1]: return {}
	for k: String in ["talk", "advised"]:   # what the conversation is about belongs to the game
		if room.sim.s.has(k): app.sim.s[k] = room.sim.s[k]
	return out


func stop() -> void:
	_stop = true


func busy() -> bool:
	return _thread != null


func _work(room: Room, text: String, labels: Array) -> Dictionary:
	used = _ready_to_ask()
	Reader.ask = _ask if used else Callable()
	var out := {"results": Reader.read(room, text), "option": Reader.option(text, labels) if not labels.is_empty() else -1}
	Reader.ask = Callable()
	_http = null
	return out


func _ready_to_ask() -> bool:
	if trouble != "" or _pid <= 0: return false
	var until := Time.get_ticks_msec() + int(LOADING * 1000.0)
	while Time.get_ticks_msec() < until and not _stop and OS.is_process_running(_pid):
		if _call("/health", {}).get("status", "") == "ok": return true
		OS.delay_msec(100)
	return false


# --- Asking the model --------------------------------------------------------------

const DOING := {Study.LAW: "Reading your text", Study.DEAL: "Reading your text", Study.PLACE: "Looking up who and what it concerns", Study.MEAN: "Working out what follows from it", Study.STAKE: "Weighing what it means to them", Study.IDEAS: "Thinking of ways to get there"}


## The model's answer to one task it was trained for, or "". Called from the thread. See Study for the tasks.
## `trained` off and `hints` ({task: text added to it}) are there to compare with the model as it was published (tests/trace.gd).
var trained := 1.0
var hints := {}

func tell(task: String, text: String) -> String:
	if _stop: return ""
	stage = DOING.get(task, stage)
	var body := {"prompt": "<|im_start|>system\n%s<|im_end|>\n<|im_start|>user\n%s%s" % [task + String(hints.get(task, "")), text.replace("<|", "").replace("|>", ""), TURN], "n_predict": 220, "temperature": 0, "cache_prompt": true, "stop": ["<|im_end|>"], "lora": [{"id": 0, "scale": trained}]}
	if FORMS.has(task): body["grammar"] = FORMS[task]
	return String(_call("/completion", body).get("content", "")).strip_edges()


## Where an answer has a closed form, the model can give no other.
static var FORMS := {Study.STAKE: "root ::= \"why: \" [^|\\n]+ \" | give: \" how \" | get: \" how\nhow ::= \"light\" | \"serious\" | \"great\"",
	Study.MEAN: "root ::= \"why: \" [^|\\n]+ \" | reach: \" reach \" | felt: \" felt \" | better: \" areas \" | worse: \" areas \" | for: \" [^|\\n]+ \" | against: \" [^|\\n]+\nareas ::= \"-\" | area (\", \" area)? (\", \" area)?\nreach ::= %s\nfelt ::= %s\narea ::= %s" % [_or(SimMade.REACH.keys()), _or(SimMade.FELT.keys()), _or(SimMade.AREAS.keys())]}
static func _or(list: Array) -> String: return " | ".join(list.map(func(x: String) -> String: return "\"%s\"" % x))


## What the model is asked, with a few examples of each. Short on purpose: it reads this once and keeps it.
const TASKS := {
	"order": {"head": "You check whether a government decision carries out an order, in the right direction. Answer Yes or No.", "a": "Order", "b": "Decision", "like": [
		["Make beer more expensive", "Limits on tobacco, alcohol and gambling", "Yes"], ["Make beer more expensive", "Fewer limits on tobacco and alcohol", "No"],
		["Leave pensions alone", "More money for pensions", "No"], ["Hire more firefighters", "Preparation for disasters", "Yes"], ["Move the embassy", "Make a state visit", "No"]]},
	"past": {"head": "You check whether a text speaks of an earlier government decision. Answer Yes or No.", "a": "Text", "b": "Earlier decision", "like": [
		["Did the new trains pay off?", "Cheaper and better public transport", "Yes"], ["Did the new trains pay off?", "Higher income tax", "No"],
		["Take back what we did to smokers", "Limits on tobacco, alcohol and gambling", "Yes"], ["Was it right to help the farmers?", "Support for families", "No"]]}}
const PLAIN := [{"id": 0, "scale": 0.0}]   ## these questions are answered by the model as it was published
const TURN := "<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"


## How likely the answer is yes, for each of the options, or [] if the model does not answer. Called from the thread.
func _ask(task: String, text: String, options: Array) -> Array:
	var t: Dictionary = TASKS[task]
	var head := "<|im_start|>system\n%s<|im_end|>\n" % t["head"]
	for x: Array in t["like"]: head += "<|im_start|>user\n%s: %s\n%s: %s%s%s<|im_end|>\n" % [t["a"], x[0], t["b"], x[1], TURN, x[2]]
	head += "<|im_start|>user\n%s: %s\n%s:" % [t["a"], _plain(text), t["b"]]
	if head != _shared:   # what all options have in common is read once
		_shared = head
		_call("/completion", {"prompt": head, "n_predict": 0, "cache_prompt": true, "lora": PLAIN})
	var out := []
	for i in options.size():
		if _stop: return []
		stage = "Weighing what you could mean, %d of %d" % [i + 1, options.size()]
		var got := _call("/completion", {"prompt": "%s %s%s" % [head, _plain(options[i]), TURN], "n_predict": 1, "temperature": 0, "n_probs": 8, "cache_prompt": true, "lora": PLAIN})
		var p := _yes(got)
		if p < 0.0: return []
		out.append(p)
	stage = "Trying it out in a copy of your country"
	return out


## Nobody can speak for the model by writing its marks into a text.
static func _plain(t: String) -> String:
	return t.replace("<|", "").replace("|>", "").replace("<think>", "").replace("</think>", "").replace("\n", " ").strip_edges()


static func _yes(got: Dictionary) -> float:
	var list: Variant = got.get("completion_probabilities")
	if not (list is Array) or (list as Array).is_empty(): return -1.0
	var yes := 1e-6
	var no := 1e-6
	for x: Dictionary in list[0].get("top_logprobs", []):
		match String(x["token"]).strip_edges():
			"Yes": yes = maxf(yes, exp(float(x["logprob"])))
			"No": no = maxf(no, exp(float(x["logprob"])))
	return yes / (yes + no)


## One request to the program on this computer. Waits, so it is only for the thread.
func _call(path: String, body: Dictionary) -> Dictionary:
	var until := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	if _http == null or _http.get_status() != HTTPClient.STATUS_CONNECTED:
		_http = HTTPClient.new()
		if _http.connect_to_host("127.0.0.1", _port) != OK: return {}
		while _http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING] and Time.get_ticks_msec() < until:
			_http.poll()
			OS.delay_msec(2)
		if _http.get_status() != HTTPClient.STATUS_CONNECTED: return {}
	var head := PackedStringArray(["Authorization: Bearer " + _key, "Content-Type: application/json"])
	if _http.request(HTTPClient.METHOD_GET if body.is_empty() else HTTPClient.METHOD_POST, path, head, "" if body.is_empty() else JSON.stringify(body)) != OK: return {}
	var raw := PackedByteArray()
	while Time.get_ticks_msec() < until:
		_http.poll()
		match _http.get_status():
			HTTPClient.STATUS_REQUESTING: OS.delay_msec(3)
			HTTPClient.STATUS_BODY:
				var bit := _http.read_response_body_chunk()
				if bit.is_empty(): OS.delay_msec(2)
				else: raw.append_array(bit)
			_: break
	if _http.get_status() != HTTPClient.STATUS_CONNECTED: _http = null
	var j := JSON.new()
	return j.data if j.parse(raw.get_string_from_utf8()) == OK and j.data is Dictionary else {}
