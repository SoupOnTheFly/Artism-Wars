## Who the player is according to the store the game runs under. With
## steam_party.gd this is the only file that knows about Steam: another store
## (Google Play) supplies its name and picture here later. The add-on
## (GodotSteam, addons/godotsteam) is reached through its singleton, so the
## game also runs without the add-on and without Steam; players then type a name.
extends RefCounted

const WordFilter := preload("res://src/net/word_filter.gd")

## The game's Steam App ID: 480 is Spacewar, Valve's public test app, until
## the game has its own. It lives in project.godot under the add-on's name.
const APP_ID_SETTING := "steam/initialization/app_data/app_id"

var _steam: Object = null
var _pictures: Dictionary = {}   # Steam id -> Texture2D


## `steam` is the add-on's singleton, or null when it is missing.
func connect_steam(steam: Object) -> bool:
	var app_id := int(ProjectSettings.get_setting(APP_ID_SETTING, 0))
	if steam == null:
		return false
	if app_id <= 0:
		push_warning("Steam is not used: %s is not set in project.godot." % APP_ID_SETTING)
		return false
	# Answers at once, also when Steam is closed or not installed.
	var answer: Dictionary = steam.call("steamInitEx", app_id, true)
	if int(answer.get("status", -1)) != 0:
		print("[steam] not used: %s" % answer.get("verbal", "no reason given"))
		return false
	_steam = steam
	return true


static func steam_singleton() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


## The store the name comes from, or "" when the player types it.
func store() -> String:
	return "Steam" if _steam != null else ""


## The profile name, fit to show to others, or "" without a store.
func display_name() -> String:
	return WordFilter.clean_name(str(_steam.call("getPersonaName"))) if _steam != null else ""


## The profile picture (64 x 64), or null without one. Steam may still be
## loading it, so ask again later.
func avatar() -> Texture2D:
	return picture(int(_steam.call("getSteamID"))) if _steam != null else null


## The picture of any player Steam knows, by their Steam id.
func picture(id: int) -> Texture2D:
	if _steam != null and not _pictures.has(id):
		var handle := int(_steam.call("getMediumFriendAvatar", id))
		if handle > 0:
			var size: Dictionary = _steam.call("getImageSize", handle)
			var image: Dictionary = _steam.call("getImageRGBA", handle)
			var w := int(size.get("width", 0))
			var h := int(size.get("height", 0))
			var pixels: PackedByteArray = image.get("buffer", PackedByteArray())
			if w > 0 and h > 0 and pixels.size() == w * h * 4:
				_pictures[id] = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, pixels))
	return _pictures.get(id)
