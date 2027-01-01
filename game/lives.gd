class_name Lives extends RefCounted
## The kept lives, each in files of its own: <id>.dat, and <id>.bak, which is the one written before it.
## A file is a head {version, name, t, kept, sum} that a list can show, and then the life as bytes.

const VERSION: int = 1

var folder: String = "user://lives"


## An id that no kept life has.
func fresh() -> String:
	var n: int = int(Time.get_unix_time_from_system())
	while _there(str(n)):
		n += 1
	return str(n)


## [{id, name, t, kept, ok}], the last one played first. A life that cannot be read is in it too, with ok false.
func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: String in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var id: String = f.get_basename()
		if f.get_extension() not in ["dat", "bak"] or out.any(func(r: Dictionary) -> bool: return r.id == id):
			continue
		var row: Dictionary = {"id": id, "name": "", "t": 0.0, "kept": 0.0, "ok": false}
		for end: String in [".dat", ".bak"]:
			var got: Dictionary = _open(_path(id, end))
			if not got.is_empty():
				row.merge({"name": got.head.name, "t": got.head.t, "kept": got.head.kept, "ok": true}, true)
				break
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kept > b.kept)
	return out


## Writes a life down beside the old file and only then puts it in its place. False leaves the old files as they were.
func keep(id: String, called: String, sim: Sim, looks: Dictionary) -> bool:
	var life: PackedByteArray = var_to_bytes({"sim": sim.to_dict(), "looks": looks})
	var head: Dictionary = {"version": VERSION, "name": called, "t": sim.clock.t, "kept": Time.get_unix_time_from_system(), "sum": _sum(life)}
	DirAccess.make_dir_recursive_absolute(folder)
	var tmp: String = _path(id, ".tmp")
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(head)
	f.store_buffer(life)
	var bad: bool = f.get_error() != OK
	f.close()
	if bad or _open(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return false
	var now: String = _path(id, ".dat")
	if FileAccess.file_exists(now):
		# A damaged file does not take the place of a good one.
		var aside: String = _path(id, ".bak") if not _open(now).is_empty() else _path(id, ".bad")
		if DirAccess.rename_absolute(now, aside) != OK:
			return false
	return DirAccess.rename_absolute(tmp, now) == OK


## The life as {sim: Sim, looks}, or {} when neither of its files can be read. Nothing else is touched.
func wake(id: String, player_id: int) -> Dictionary:
	for end: String in [".dat", ".bak"]:
		var got: Dictionary = _open(_path(id, end))
		if got.is_empty():
			continue
		var life: Variant = bytes_to_var(got.life)
		if not (life is Dictionary and life.get("looks") is Dictionary and life.get("sim") is Dictionary):
			continue
		var sim: Sim = _fresh_sim(life.sim, player_id)
		if sim != null:
			return {"sim": sim, "looks": life.looks}
	return {}


func forget(id: String) -> void:
	for end: String in [".dat", ".bak", ".bad", ".tmp"]:
		if FileAccess.file_exists(_path(id, end)):
			DirAccess.remove_absolute(_path(id, end))
	# A browser stores its files when one has been written, and not when one has gone.
	var f: FileAccess = FileAccess.open(folder + "/gone", FileAccess.WRITE)
	if f != null:
		f.store_line(id)


# --- Inside ---

func _path(id: String, end: String) -> String:
	return "%s/%s%s" % [folder, id, end]


func _there(id: String) -> bool:
	return FileAccess.file_exists(_path(id, ".dat")) or FileAccess.file_exists(_path(id, ".bak"))


static func _sum(b: PackedByteArray) -> String:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().hex_encode()


## {head, life} of a whole, undamaged file of this version. Else {}.
func _open(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var size: int = f.get_32()
	if size <= 0 or size > f.get_length() - 4:
		return {}
	f.seek(0)
	var head: Variant = f.get_var()
	if not (head is Dictionary and head.get("version") is int and head.version == VERSION and head.has_all(["name", "t", "kept", "sum"])):
		return {}
	var life: PackedByteArray = f.get_buffer(f.get_length() - f.get_position())
	return {"head": head, "life": life} if _sum(life) == head.sum else {}


## Builds the simulation beside the running one. Null when anything of it is missing or does not come back the same.
func _fresh_sim(d: Dictionary, player_id: int) -> Sim:
	var model: Dictionary = Sim.new_game(1).to_dict()
	if not _like(model, d) or not _like(model.systems, d.systems):
		return null
	for list: String in ["people", "items"]:
		if (d[list] as Array).is_empty():
			return null
		for row: Variant in d[list]:
			if not (row is Dictionary and _like(model[list][0], row)):
				return null
	var s: Sim = Sim.new()
	s.from_dict(d)
	var back: Dictionary = s.to_dict()
	var same: bool = s.person(player_id) != null and var_to_bytes(back) == var_to_bytes(d)
	if not same:
		free_of(s)
		return null
	return s


static func _like(model: Dictionary, got: Dictionary) -> bool:
	for k: Variant in model:
		if not got.has(k):
			return false
		var a: int = typeof(model[k])
		var b: int = typeof(got[k])
		if a != b and not (a in [TYPE_INT, TYPE_FLOAT] and b in [TYPE_INT, TYPE_FLOAT]):
			return false
	return true


## A Sim and its people hold each other, so one that is done with has to let go of them.
static func free_of(s: Sim) -> void:
	if s != null:
		s.people.clear()
