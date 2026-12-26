extends RefCounted
## Decides from a request's head alone, before its body is even read, whether it may go on. Everything the original
## connector left open is closed here: no token, a web page's request, another host name (DNS rebinding), any other
## address or method. There is no CORS answer: a browser can never be allowed.

const MAX_HEAD := 8192
const MAX_BODY := 1048576
const PATH := "/command"
## Headers only a browser (or a proxy) sends. Node's plain http client, which our server uses, sends none.
const BROWSER_HEADERS: PackedStringArray = ["origin", "referer", "cookie", "x-forwarded-for", "x-forwarded-host", "forwarded", "via"]
const BROWSER_PREFIXES: PackedStringArray = ["sec-", "access-control-"]
const FORBIDDEN_FRAMING: PackedStringArray = ["transfer-encoding", "expect", "upgrade"]


## {"status": 0, "length": <body bytes>} to go on, else {"status": <HTTP code>, "error": <why>}.
static func check_head(head: PackedByteArray, port: int, token: String) -> Dictionary:
	if head.size() > MAX_HEAD:
		return _no(431, "head too long")
	for byte: int in head:
		if byte > 126 or (byte < 32 and byte != 13 and byte != 10 and byte != 9):
			return _no(400, "bad bytes in the head")
	var lines: PackedStringArray = head.get_string_from_ascii().split("\r\n")
	var headers: Dictionary[String, String] = {}
	for i: int in range(1, lines.size()):
		var colon: int = lines[i].find(":")
		var key: String = lines[i].substr(0, maxi(colon, 0)).to_lower()
		# No name, a folded or badly spaced line, or a stray line break: never guess what was meant.
		if colon < 1 or key != key.strip_edges() or "\n" in lines[i] or "\r" in lines[i]:
			return _no(400, "bad header")
		if headers.has(key):
			return _no(400, "header sent twice")
		headers[key] = lines[i].substr(colon + 1).strip_edges()
	if headers.get("host", "") != "127.0.0.1:%d" % port:
		return _no(403, "foreign host")
	for key: String in headers:
		if key in BROWSER_HEADERS:
			return _no(403, "requests from web pages are refused")
		for prefix: String in BROWSER_PREFIXES:
			if key.begins_with(prefix):
				return _no(403, "requests from web pages are refused")
		if key in FORBIDDEN_FRAMING:
			return _no(400, "unsupported header")
	if not _same(headers.get("authorization", ""), "Bearer " + token) or token.is_empty():
		return _no(401, "missing or wrong token")
	if lines[0] != "POST %s HTTP/1.1" % PATH:
		return _no(404, "only POST %s" % PATH)
	if headers.get("content-type", "") != "application/json":
		return _no(415, "only application/json")
	var length: String = headers.get("content-length", "")
	if length.is_empty() or length.length() > 9 or not length.is_valid_int() or length[0] in "+-":
		return _no(411, "bad content length")
	if int(length) > MAX_BODY:
		return _no(413, "body too large")
	return {"status": 0, "length": int(length)}


static func _no(status: int, why: String) -> Dictionary:
	return {"status": status, "error": why}


static func _same(a: String, b: String) -> bool:
	return Crypto.new().constant_time_compare(b.to_utf8_buffer(), a.to_utf8_buffer())
