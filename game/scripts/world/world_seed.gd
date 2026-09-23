class_name WorldSeed
extends RefCounted
## Canonical unsigned 64-bit decimal string avoids JSON/float conversion loss.

const MAXIMUM := "18446744073709551615"
var value := "0"

static func create(text: Variant) -> WorldSeed:
	if typeof(text)!=TYPE_STRING or text.is_empty() or text.length()>20: return null
	if text.length()>1 and text.begins_with("0"): return null
	for index in range(text.length()):
		var byte: int = text.unicode_at(index)
		if byte<48 or byte>57: return null
	if text.length()==20 and text>MAXIMUM: return null
	var seed := WorldSeed.new()
	seed.value = text
	return seed

func domain_hash(domain: String, identity: String) -> String:
	if create(value)==null or not WorldContract.token(domain) or identity.length()>2048: return ""
	return (value+"|"+domain+"|"+identity).sha256_text()
