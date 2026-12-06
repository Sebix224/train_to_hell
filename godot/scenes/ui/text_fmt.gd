extends RefCounted
## Prompt 26: krótkie zdania, jedna myśl w jednym zdaniu, zdania oddzielone (nie zlepione w akapit).
## Tekst w nawiasie (informacja, że gracz musi coś zrobić później) pokazuje się mniejszą czcionką.

const ABBR := ["np.", "m.in.", "tzw.", "itp.", "itd.", "ok.", "pkt.", "św.", "ul.", "godz.", "str.", "nr.", "por.", "zob.", "wg.", "dr.", "prof."]


## Każde zdanie w osobnej linii. Nie łamie skrótów („np.”) ani liczb z kropką przed małą literą („lat 50.: grochy”).
static func lines(text: String) -> String:
	if text.length() < 2:
		return text
	var out := ""
	var i := 0
	var n := text.length()
	while i < n:
		var ch := text[i]
		out += ch
		if (ch == "." or ch == "!" or ch == "?" or ch == "…") and i + 2 < n and text[i + 1] == " ":
			# zamykający cudzysłów albo nawias zostaje przy zdaniu
			var nx := text[i + 2]
			if _starts_sentence(nx) and not _abbr_before(text, i):
				out += "\n"
				i += 2
				continue
		i += 1
	return out


static func _starts_sentence(c: String) -> bool:
	if c == "„" or c == "\"" or c == "(" or c == "–" or c == "—":
		return true
	return c != c.to_lower() and c == c.to_upper()


static func _abbr_before(text: String, dot: int) -> bool:
	var start := dot
	while start > 0 and text[start - 1] != " " and text[start - 1] != "\n":
		start -= 1
	var word := text.substr(start, dot - start + 1).to_lower()
	return ABBR.has(word)


## [główny tekst, drobny tekst]: wszystkie fragmenty w nawiasach okrągłych idą do drobnego tekstu (z nawiasami).
static func split_small(text: String) -> Array:
	var main := ""
	var small := PackedStringArray()
	var depth := 0
	var cur := ""
	for ch in text:
		if ch == "(":
			if depth == 0:
				cur = ""
			depth += 1
			cur += ch
		elif ch == ")" and depth > 0:
			depth -= 1
			cur += ch
			if depth == 0:
				small.append(cur)
		elif depth > 0:
			cur += ch
		else:
			main += ch
	if depth > 0:
		main += cur
	main = main.replace("  ", " ").replace(" .", ".").replace(" ,", ",").strip_edges()
	return [main, "\n".join(small)]
