class_name WebPage
## Talks to the page around the web version, in web/shell.html. Does nothing elsewhere.


## Shows the full screen and install buttons, and links to the project.
static func offer() -> void:
	_call("offer", {
		fullscreen = TranslationServer.translate("WEB_FULLSCREEN"),
		install = TranslationServer.translate("WEB_INSTALL"),
		apple = TranslationServer.translate("WEB_INSTALL_APPLE"),
		downloads = TranslationServer.translate("WEB_DOWNLOADS"),
		source = TranslationServer.translate("WEB_SOURCE"),
		turn = TranslationServer.translate("WEB_TURN"),
	})


static func stop_offering() -> void:
	_call("stopOffering", {})


static func _call(function: String, words: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.swingBall && swingBall.%s(%s)" % [function, JSON.stringify(words)])
