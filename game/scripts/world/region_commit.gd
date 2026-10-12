class_name RegionCommit
extends RefCounted
## One save of a world folder's region files as a whole (A4.8 tunnels, user
## 2026-10-10: saving has to hold in every case). The terrain edits, the
## structures and the hollows are separate files that only fit together (a
## hollow needs its roof): a save cut short between them must never leave a
## pair that does not fit. So a save is a commit in three steps:
##   1 every store writes its changed regions as temp files, read back and
##     compared (TerrainEdits.flush and the like with a `plan`);
##   2 the commit file MANIFEST lists every temp file's move and every
##     removal, with its SHA-256, and is itself written by temp file and
##     rename: from that rename on the save counts;
##   3 the moves and removals are carried out and the commit file goes.
## A save cut short before step 2 leaves the old files as they were (stray
## temp files are ignored); one cut short later is finished by `recover`
## before the next load reads the folder. A damaged commit file fails the
## load closed. Pure file logic, no scene dependencies.

const MANIFEST := "save.dkcommit"
const TEMP := ".tmp"
## The region files a commit may move or remove (nothing else in a folder).
const SUFFIXES: Array[String] = [".dked",".dkst",".dkhl"]
const MAX_BYTES := 1048576
const HASH_HEX := 64

## Saves every store's changed regions of `folder` as one commit. A store
## has flush(folder, plan) -> {ok, message} and flushed(). Returns {ok, message}.
static func save(folder: String, stores: Array) -> Dictionary:
	if folder.is_empty(): return {"ok":true,"message":""}
	var plan := stage(folder,stores)
	if not plan.ok: return {"ok":false,"message":plan.message}
	if not (plan.moves as Array).is_empty() or not (plan.removes as Array).is_empty():
		var sealed := seal(folder,plan)
		if not sealed.ok:
			discard(plan)
			return sealed
		var done := carry_out(folder,plan)
		if not done.ok: return done
	for store: Variant in stores: store.flushed()
	return {"ok":true,"message":""}

## Step 1: {ok, message, moves: [[temp path, final path], ...], removes: [path, ...]}.
static func stage(folder: String, stores: Array) -> Dictionary:
	var plan := {"ok":true,"message":"","moves":[],"removes":[]}
	for store: Variant in stores:
		var staged: Dictionary = store.flush(folder,plan)
		if not staged.ok:
			discard(plan)
			plan.ok = false
			plan.message = staged.message
			return plan
	return plan

## Drops a plan's temp files (a save that did not get as far as its commit).
static func discard(plan: Dictionary) -> void:
	for move: Array in plan.moves: DirAccess.remove_absolute(move[0])

## Step 2: writes the commit file. Returns {ok, message}.
static func seal(folder: String, plan: Dictionary) -> Dictionary:
	var moves := []
	for move: Array in plan.moves: moves.append([(move[0] as String).get_file(),(move[1] as String).get_file()])
	var removes := []
	for path: String in plan.removes: removes.append(path.get_file())
	var body := JSON.stringify({"moves":moves,"removes":removes})
	var text := body.sha256_text()+"\n"+body
	var path := folder+"/"+MANIFEST
	var file := FileAccess.open(path+TEMP,FileAccess.WRITE)
	if file==null: return {"ok":false,"message":"Cannot write "+path+TEMP}
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path+TEMP)!=text:
		DirAccess.remove_absolute(path+TEMP)
		return {"ok":false,"message":"Commit file verification failed"}
	var error := DirAccess.rename_absolute(path+TEMP,path)
	if error!=OK:
		DirAccess.remove_absolute(path+TEMP)
		return {"ok":false,"message":"Commit file rename: "+error_string(error)}
	return {"ok":true,"message":""}

## Step 3: moves and removals of a sealed plan, then the commit file goes.
## A move whose temp file is gone was carried out before. Returns {ok, message}.
static func carry_out(folder: String, plan: Dictionary) -> Dictionary:
	for move: Array in plan.moves:
		if not FileAccess.file_exists(move[0]): continue
		var error := DirAccess.rename_absolute(move[0],move[1])
		if error!=OK: return {"ok":false,"message":"Region file rename: "+error_string(error)}
	for path: String in plan.removes:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: return {"ok":false,"message":"Cannot remove "+path}
	if DirAccess.remove_absolute(folder+"/"+MANIFEST)!=OK: return {"ok":false,"message":"Cannot remove the commit file"}
	return {"ok":true,"message":""}

## Before a folder is read: finishes a save that was cut short after its
## commit. Returns {ok, message}; a damaged commit file fails closed.
static func recover(folder: String) -> Dictionary:
	var path := folder+"/"+MANIFEST
	if folder.is_empty() or not FileAccess.file_exists(path): return {"ok":true,"message":""}
	var plan := read(folder,FileAccess.get_file_as_string(path))
	if plan.is_empty(): return {"ok":false,"message":"Damaged commit file "+MANIFEST}
	return carry_out(folder,plan)

## The plan of a commit file's text, or {} when it is not a valid one: the
## checksum fits and every name is a plain region file name of this folder.
static func read(folder: String, text: String) -> Dictionary:
	if text.length()>MAX_BYTES or text.length()<=HASH_HEX or text[HASH_HEX]!="\n": return {}
	var body := text.substr(HASH_HEX+1)
	if body.sha256_text()!=text.substr(0,HASH_HEX): return {}
	var data: Variant = JSON.parse_string(body)
	if typeof(data)!=TYPE_DICTIONARY or typeof(data.get("moves"))!=TYPE_ARRAY or typeof(data.get("removes"))!=TYPE_ARRAY: return {}
	var plan := {"moves":[],"removes":[]}
	for move: Variant in data.moves:
		if typeof(move)!=TYPE_ARRAY or (move as Array).size()!=2 or not _region(move[1]) or move[0]!=str(move[1])+TEMP: return {}
		plan.moves.append([folder+"/"+str(move[0]),folder+"/"+str(move[1])])
	for name: Variant in data.removes:
		if not _region(name): return {}
		plan.removes.append(folder+"/"+str(name))
	return plan

## True for a plain region file name (no path in it).
static func _region(name: Variant) -> bool:
	if typeof(name)!=TYPE_STRING or (name as String).is_empty() or (name as String).get_file()!=name or (name as String).contains("..") or (name as String).contains("\\"): return false
	for suffix: String in SUFFIXES:
		if (name as String).ends_with(suffix): return true
	return false
