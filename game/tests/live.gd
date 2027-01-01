extends SceneTree
## Asks every approved source for real, through the game's own code, and says which ones answer. Needs a connection, so it is not part of the suites.
##   godot --headless --path . -s res://tests/live.gd [-- SOURCE ...]
## Behind a proxy it takes the address from HTTPS_PROXY and the certificates from SSL_CERT_FILE.
const COUNTRIES := ["DEU", "KEN", "BRA", "IND", "USA"]


func _initialize() -> void:
	var app := Node.new()
	root.add_child(app)
	var s := Sources.new()
	var p := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/").get_slice("@", OS.get_environment("HTTPS_PROXY").count("@"))
	if p != "": s.proxy = [p.get_slice(":", 0), int(p.get_slice(":", 1))]
	if OS.get_environment("SSL_CERT_FILE") != "":
		var c := X509Certificate.new()
		c.load(OS.get_environment("SSL_CERT_FILE"))
		s.trust = TLSOptions.client(c)
	app.add_child(s)
	await process_frame
	var only := OS.get_cmdline_user_args()
	for id: String in Sources.sources():
		if not only.is_empty() and not id in only: continue
		var found := 0
		var all := 0
		var unreached := 0
		for t: String in Sources.topics():
			for f: Array in Sources.topics()[t]["from"]:
				if f[0] != id: continue
				var line := "  %-16s" % t
				for land: String in COUNTRIES:
					if Sources.address(t, f, land) == "": continue
					all += 1
					var a := [0, 0, ""]
					for n in 2:
						a = await s._fetch(Sources.address(t, f, land), Sources.sources()[id])
						if int(a[0]) == HTTPRequest.RESULT_SUCCESS: break
					var got := Sources.read(a[2], t, f, land) if int(a[0]) == HTTPRequest.RESULT_SUCCESS and int(a[1]) == 200 else {}
					if int(a[0]) != HTTPRequest.RESULT_SUCCESS or int(a[1]) != 200:
						unreached += 1
						line += "  %s: no answer (%d, %d)" % [land, a[0], a[1]]
					elif got.is_empty(): line += "  %s: no figure" % land
					else:
						found += 1
						line += "  %s: %s (%s)%s" % [land, got["here"].get("fact", "") if got["here"].has("fact") else Sources.worded(t, got["here"]["v"]), got["here"]["date"], " world " + Sources.worded(t, got["world"]["v"]) if not got["world"].is_empty() and land == "DEU" else ""]
					if unreached >= 3 and found == 0: break
				print(line)
			if unreached >= 3 and found == 0: break
		print("%s: %d of %d lookups gave a figure, %d had no answer" % [id, found, all, unreached])
	quit()
