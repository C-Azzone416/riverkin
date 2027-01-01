extends RefCounted
# Strict save JSON reader. Numeric tokens are checked as decimal text, before
# float conversion, so rounded fractions and duplicate object keys cannot pass.
var source := ""
var pos := 0
var valid := true

func parse(text: String) -> Dictionary:
	source = text
	pos = 0
	valid = true
	var value = _value(0)
	_space()
	return {"ok": valid and pos == source.length(), "value": value}

func _space() -> void:
	while pos < source.length() and source[pos] in [" ", "\t", "\r", "\n"]:
		pos += 1

func _value(depth: int):
	_space()
	if depth > 64 or pos >= source.length():
		valid = false
		return null
	var ch = source[pos]
	if ch == '"':
		return _string()
	if ch == "{" or ch == "[":
		var object = ch == "{"
		var out = {} if object else []
		var end = "}" if object else "]"
		pos += 1
		_space()
		if pos < source.length() and source[pos] == end:
			pos += 1
			return out
		while valid:
			var key = ""
			if object:
				if pos >= source.length() or source[pos] != '"':
					break
				key = _string()
				_space()
				if out.has(key) or pos >= source.length() or source[pos] != ":":
					break
				pos += 1
			var item = _value(depth + 1)
			if object:
				out[key] = item
			else:
				out.append(item)
			_space()
			if pos >= source.length():
				break
			if source[pos] == end:
				pos += 1
				return out
			if source[pos] != ",":
				break
			pos += 1
			_space()
		valid = false
		return null
	for word in ["true", "false", "null"]:
		if source.substr(pos, word.length()) == word:
			pos += word.length()
			return true if word == "true" else (false if word == "false" else null)
	return _number()

func _string() -> String:
	var start = pos
	pos += 1
	while pos < source.length():
		var code = source.unicode_at(pos)
		if code < 32:
			break
		if source[pos] == '"':
			pos += 1
			var parser = JSON.new()
			if parser.parse(source.substr(start, pos - start)) == OK and parser.data is String:
				return parser.data
			break
		if source[pos] == "\\":
			pos += 1
			if pos >= source.length() or not source[pos] in ['"', "\\", "/", "b", "f", "n", "r", "t", "u"]:
				break
			if source[pos] == "u":
				var hex = source.substr(pos + 1, 4)
				if hex.length() != 4 or not hex.is_valid_hex_number(false):
					break
				var unit = hex.hex_to_int()
				pos += 4
				if unit >= 0xd800 and unit <= 0xdbff:
					if source.substr(pos + 1, 2) != "\\u":
						break
					var low = source.substr(pos + 3, 4)
					if low.length() != 4 or not low.is_valid_hex_number(false) or low.hex_to_int() < 0xdc00 or low.hex_to_int() > 0xdfff:
						break
					pos += 6
				elif unit >= 0xdc00 and unit <= 0xdfff:
					break
		pos += 1
	valid = false
	return ""

func _number():
	var regex = RegEx.new()
	regex.compile("^-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?")
	var found = regex.search(source.substr(pos))
	if found == null:
		valid = false
		return null
	var token = found.get_string()
	pos += token.length()
	# All numeric fields in a save must be safe nonnegative integers.
	var parts = token.to_lower().split("e")
	var mantissa = parts[0]
	var negative = mantissa.begins_with("-")
	mantissa = mantissa.trim_prefix("-")
	var dot = mantissa.find(".")
	var fractional_digits = 0 if dot < 0 else mantissa.length() - dot - 1
	mantissa = mantissa.replace(".", "")
	while mantissa.begins_with("0") and mantissa.length() > 1:
		mantissa = mantissa.substr(1)
	if mantissa == "0":
		return 0
	if negative:
		valid = false
		return null
	var exponent = 0
	if parts.size() == 2:
		var digits = parts[1].trim_prefix("+").trim_prefix("-")
		while digits.begins_with("0") and digits.length() > 1:
			digits = digits.substr(1)
		# An exponent larger than this entire token cannot cancel to a safe
		# nonzero integer. Bound before conversion, without rounding the token.
		var limit = str(token.length() + 16)
		if digits.length() > limit.length() or (digits.length() == limit.length() and digits > limit):
			valid = false
			return null
		exponent = int(digits) * (-1 if parts[1].begins_with("-") else 1)
	exponent -= fractional_digits
	while exponent < 0 and mantissa.ends_with("0"):
		mantissa = mantissa.left(-1)
		exponent += 1
	if exponent < 0 or mantissa.length() + exponent > 16:
		valid = false
		return null
	mantissa += "0".repeat(exponent)
	if mantissa.length() == 16 and mantissa > "9007199254740991":
		valid = false
		return null
	return int(mantissa)
