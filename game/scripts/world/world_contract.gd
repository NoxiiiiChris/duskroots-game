class_name WorldContract
extends RefCounted
## Shared strict scalar validators. No implicit JSON coercion at world boundaries.

static func integer(value: Variant, minimum: int, maximum: int) -> bool:
	return typeof(value)==TYPE_INT and value>=minimum and value<=maximum

static func token(value: Variant, limit: int = 64) -> bool:
	if typeof(value)!=TYPE_STRING or value.is_empty() or value.length()>limit:
		return false
	for index in range(value.length()):
		var byte: int = value.unicode_at(index)
		if not (byte>=97 and byte<=122 or byte>=48 and byte<=57 or byte in [45,46,95]):
			return false
	return true

static func exact_keys(data: Variant, names: Array) -> bool:
	if typeof(data)!=TYPE_DICTIONARY or data.size()!=names.size():
		return false
	for key in names:
		if not data.has(key): return false
	return true
