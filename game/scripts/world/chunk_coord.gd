class_name ChunkCoord
extends RefCounted
## Engine int64 fields, never Vector2i (int32) or global Vector2 floats.

const LIMIT: int = 1099511627775
var x: int = 0
var y: int = 0

static func create(horizontal_x: Variant, horizontal_y: Variant) -> ChunkCoord:
	if not WorldContract.integer(horizontal_x,-LIMIT,LIMIT) or not WorldContract.integer(horizontal_y,-LIMIT,LIMIT): return null
	var coord := ChunkCoord.new()
	coord.x = horizontal_x
	coord.y = horizontal_y
	return coord

static func floor_div(value: int, divisor: int) -> int:
	assert(divisor>0,"Positive divisor required")
	@warning_ignore("integer_division")
	var result: int = value/divisor
	return result-1 if value<0 and value%divisor!=0 else result

static func from_strings(horizontal_x: Variant, horizontal_y: Variant) -> ChunkCoord:
	var values: Array[int] = []
	for text: Variant in [horizontal_x,horizontal_y]:
		if typeof(text)!=TYPE_STRING or text.is_empty() or text.length()>14: return null
		var magnitude: String = text.trim_prefix("-")
		if magnitude.is_empty() or (magnitude.length()>1 and magnitude.begins_with("0")) or text=="-0": return null
		for index in range(magnitude.length()):
			var code: int = magnitude.unicode_at(index)
			if code<48 or code>57: return null
		var value: int = text.to_int()
		if value< -LIMIT or value>LIMIT: return null
		values.append(value)
	return create(values[0],values[1])

func valid() -> bool:
	return x>=-LIMIT and x<=LIMIT and y>=-LIMIT and y<=LIMIT

func key() -> String:
	return str(x)+","+str(y) if valid() else ""
