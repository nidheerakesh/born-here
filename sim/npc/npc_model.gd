class_name NpcModel extends RefCounted
## The only file that talks to a language model over the network. Each question
## goes out on its own thread, so the town never waits.

var _d: Dictionary = Data.dict("ai")
var _threads: Dictionary = {}
var _done: Array[Dictionary] = []
var _lock: Mutex = Mutex.new()


func start(id: int, messages: Array[Dictionary]) -> void:
	var t: Thread = Thread.new()
	_threads[id] = t
	t.start(_work.bind(id, messages))


## The answers that have come in since the last look: [{id, text, error}].
func poll() -> Array[Dictionary]:
	_lock.lock()
	var out: Array[Dictionary] = _done
	_done = []
	_lock.unlock()
	for a: Dictionary in out:
		_threads[a.id].wait_to_finish()
		_threads.erase(a.id)
	return out


func _work(id: int, messages: Array[Dictionary]) -> void:
	var a: Dictionary = _ask(messages)
	a["id"] = id
	_lock.lock()
	_done.append(a)
	_lock.unlock()


func _ask(messages: Array[Dictionary]) -> Dictionary:
	var ollama: bool = _d.kind == "ollama"
	var body: Dictionary = {"model": _d.model, "messages": messages, "stream": false}
	if ollama:
		body.merge({"format": "json", "options": {"temperature": _d.temperature, "num_predict": int(_d.reply_tokens)}})
	else:
		body.merge({"temperature": _d.temperature, "max_tokens": int(_d.reply_tokens), "response_format": {"type": "json_object"}})
	var raw: String = _send(JSON.stringify(body))
	var json: JSON = JSON.new()
	if raw == "" or json.parse(raw) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"text": "", "error": "no answer"}
	var m: Variant = (json.data as Dictionary).get("message")
	var choices: Variant = (json.data as Dictionary).get("choices")
	if typeof(choices) == TYPE_ARRAY and not (choices as Array).is_empty() and typeof(choices[0]) == TYPE_DICTIONARY:
		m = choices[0].get("message")
	if typeof(m) != TYPE_DICTIONARY or typeof(m.get("content")) != TYPE_STRING:
		return {"text": "", "error": "strange answer"}
	return {"text": m.content, "error": ""}


## Posts and returns the body, or "" when anything goes wrong or takes too long.
func _send(body: String) -> String:
	var url: String = _d.url
	var tls: bool = url.begins_with("https://")
	var rest: String = url.get_slice("://", 1)
	var host: String = rest.get_slice("/", 0)
	var port: int = int(host.get_slice(":", 1)) if ":" in host else 443 if tls else 80
	var until: int = Time.get_ticks_msec() + int(_d.timeout_s) * 1000
	var http: HTTPClient = HTTPClient.new()
	if http.connect_to_host(host.get_slice(":", 0), port, TLSOptions.client() if tls else null) != OK:
		return ""
	if not _wait(http, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], until) or http.get_status() != HTTPClient.STATUS_CONNECTED:
		return ""
	var head: PackedStringArray = ["Content-Type: application/json"]
	var secret: String = OS.get_environment(_d.key_env)
	if secret != "":
		head.append("Authorization: Bearer " + secret)
	if http.request(HTTPClient.METHOD_POST, rest.substr(host.length()) if "/" in rest else "/", head, body) != OK:
		return ""
	if not _wait(http, [HTTPClient.STATUS_REQUESTING], until) or http.get_response_code() != 200:
		return ""
	var got: PackedByteArray = PackedByteArray()
	while http.get_status() == HTTPClient.STATUS_BODY:
		http.poll()
		got.append_array(http.read_response_body_chunk())
		if Time.get_ticks_msec() > until or got.size() > int(_d.answer_most_chars) * 16:
			return ""
		OS.delay_msec(5)
	return got.get_string_from_utf8()


func _wait(http: HTTPClient, while_in: Array, until: int) -> bool:
	while http.get_status() in while_in:
		if Time.get_ticks_msec() > until:
			return false
		http.poll()
		OS.delay_msec(10)
	return true


## No thread may outlive the game.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for id: int in _threads:
			_threads[id].wait_to_finish()
