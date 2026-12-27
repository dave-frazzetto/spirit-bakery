extends RefCounted
## Decides from a request's head alone, before its body is even read, whether it may go on. Everything the original
## connector left open is closed here: no signature, a web page's request, another host name (DNS rebinding), any other
## address or method. There is no CORS answer: a browser can never be allowed.

const MAX_HEAD := 8192
const MAX_BODY := 1048576
const PATH := "/command"
## Headers only a browser (or a proxy) sends. Node's plain http client, which our server uses, sends none.
const BROWSER_HEADERS: PackedStringArray = ["origin", "referer", "cookie", "x-forwarded-for", "x-forwarded-host", "forwarded", "via"]
const BROWSER_PREFIXES: PackedStringArray = ["sec-", "access-control-"]
## The secret itself never travels: whatever program sits on the port would learn it. A request carries the time, a
## random number used once, the SHA-256 of its body and a signature of all three made with the secret.
const AUTHORIZATION := "\\ASigned ([0-9]{13})\\.([0-9a-f]{32})\\.([0-9a-f]{64})\\.([0-9a-f]{64})\\z"
const MAX_AGE_MSEC := 30000
const FORBIDDEN_FRAMING: PackedStringArray = ["transfer-encoding", "expect", "upgrade"]


## {"status": 0, "length": <body bytes>, "nonce", "body_hash"} to go on, else {"status": <HTTP code>, "error": <why>}.
## The caller still refuses a nonce seen before and a body with another hash. [param since_msec] is when the listener
## started: an older request was caught by another program on the port, and is not to be repeated here.
static func check_head(head: PackedByteArray, port: int, token: String, since_msec: int) -> Dictionary:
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
	var signed: RegExMatch = RegEx.create_from_string(AUTHORIZATION).search(headers.get("authorization", ""))
	if signed == null or token.is_empty():
		return _no(401, "missing or wrong signature")
	var claim: String = "request %d %s %s %s" % [port, signed.get_string(1), signed.get_string(2), signed.get_string(3)]
	if not _same(signed.get_string(4), sign_text(token, claim)):
		return _no(401, "missing or wrong signature")
	var sent_msec: int = int(signed.get_string(1))
	if sent_msec < since_msec or absi(now_msec() - sent_msec) > MAX_AGE_MSEC:
		return _no(401, "signed at another time")
	if lines[0] != "POST %s HTTP/1.1" % PATH:
		return _no(404, "only POST %s" % PATH)
	if headers.get("content-type", "") != "application/json":
		return _no(415, "only application/json")
	var length: String = headers.get("content-length", "")
	if length.is_empty() or length.length() > 9 or not length.is_valid_int() or length[0] in "+-":
		return _no(411, "bad content length")
	if int(length) > MAX_BODY:
		return _no(413, "body too large")
	return {"status": 0, "length": int(length), "nonce": signed.get_string(2), "body_hash": signed.get_string(3)}


static func now_msec() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


static func sign_text(token: String, text: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, token.to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()


## The proof that an answer comes from this extension: signed for that one request.
static func sign_answer(token: String, nonce: String, body: PackedByteArray) -> String:
	return sign_text(token, "answer %s %s" % [nonce, hash_of(body)])


static func hash_of(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


static func _no(status: int, why: String) -> Dictionary:
	return {"status": status, "error": why}


static func _same(a: String, b: String) -> bool:
	return Crypto.new().constant_time_compare(b.to_utf8_buffer(), a.to_utf8_buffer())
