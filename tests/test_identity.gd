## Names from the store profile (Steam) and how every name is tidied.
extends "res://tests/test_base.gd"

const PlayerIdentity := preload("res://src/platform/player_identity.gd")
const WordFilter := preload("res://src/net/word_filter.gd")


## Stands in for the GodotSteam singleton.
class FakeSteam extends Object:
	var status := 0
	var persona := "Mona"
	var picture := 7
	var asked_app := -1

	func steamInitEx(app_id: int, _embed_callbacks: bool) -> Dictionary:
		asked_app = app_id
		return {"status": status, "verbal": "test"}

	func getPersonaName() -> String:
		return persona

	func getSteamID() -> int:
		return 1

	func getMediumFriendAvatar(_id: int) -> int:
		return picture

	func getImageSize(_handle: int) -> Dictionary:
		return {"width": 2, "height": 2}

	func getImageRGBA(_handle: int) -> Dictionary:
		var b := PackedByteArray()
		b.resize(16)
		return {"success": true, "buffer": b}


func test_without_steam_the_player_types_a_name() -> void:
	var id := PlayerIdentity.new()
	ok(not id.connect_steam(null), "no add-on")
	var steam := FakeSteam.new()
	steam.status = 2
	ok(not id.connect_steam(steam), "Steam is closed")
	eq(id.store(), "", "no store")
	eq(id.display_name(), "", "no name")
	ok(id.avatar() == null, "no picture")
	steam.free()


func test_steam_gives_name_and_picture() -> void:
	var id := PlayerIdentity.new()
	var steam := FakeSteam.new()
	steam.picture = -1
	ok(id.connect_steam(steam), "connected")
	eq(steam.asked_app, int(ProjectSettings.get_setting(PlayerIdentity.APP_ID_SETTING)), "the app from the settings")
	eq(id.store(), "Steam", "store")
	eq(id.display_name(), "Mona", "name")
	ok(id.avatar() == null, "still loading")
	steam.picture = 7
	eq(id.avatar().get_width(), 2, "loaded later")
	steam.persona = "Lisa"
	eq(id.display_name(), "Lisa", "renamed while playing")
	steam.free()


func test_names_are_tidied() -> void:
	eq(WordFilter.clean_name("Mona\n" + char(0x202E) + " Lisa"), "Mona Lisa", "one line")
	eq(WordFilter.clean_name("x".repeat(500)), "x".repeat(24), "short")
	eq(WordFilter.clean_name(" " + char(0x200B)), "Player", "never empty")
	eq(WordFilter.clean_name("Zoë 太郎 🎨"), "Zoë 太郎 🎨", "other scripts stay")
	eq(WordFilter.clean_name("a" + char(0x301).repeat(50) + "b"), "a" + char(0x301).repeat(2) + "b", "stacked accents")
