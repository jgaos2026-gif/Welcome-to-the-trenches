class_name TrenchesMusicManager
extends RefCounted

























const STATIONS: = [
	{"id": "hiphop", "name": "Hip-Hop", "playlist": "RapCaviar", "spotify_id": "37i9dQZF1DX0XUsuxWHRQd"}, 
	{"id": "latin", "name": "Latin", "playlist": "Viva Latino", "spotify_id": "37i9dQZF1DX10zKzsJ2jva"}, 
	{"id": "oldies", "name": "Oldies", "playlist": "All Out 80s", "spotify_id": "37i9dQZF1DX4UtSsGT1Sbe"}, 
	{"id": "chill", "name": "Chill", "playlist": "Chill Hits", "spotify_id": "37i9dQZF1DX4WYpdgoIcn6"}, 
]
const FREE_TIER_NOTE: = "Free plays shuffle — on-demand picks need Premium."
const FULL_VERSION_NEEDS: = "Full in-game control needs a Spotify Developer app + client ID, a Premium account, and the Spotify app on the phone."

var current_station: = "hiphop"
var playing: = false
var dj_line: = ""

var spotify_available: = false

func station_by_id(sid: String) -> Dictionary:
	for s in STATIONS:
		if s["id"] == sid:
			return s
	return STATIONS[0]

func station_name() -> String:
	return String(station_by_id(current_station)["name"])

func playlist_url(sid: String = "") -> String:
	var s: = station_by_id(sid if sid != "" else current_station)
	return "https://open.spotify.com/playlist/" + String(s["spotify_id"])

func deep_link(sid: String = "") -> String:
	var s: = station_by_id(sid if sid != "" else current_station)
	return "spotify:playlist:" + String(s["spotify_id"])

func set_station(sid: String) -> Dictionary:
	if station_by_id(sid).is_empty():
		return {"ok": false, "msg": "No such station."}
	current_station = sid
	playing = false
	return {"ok": true, "msg": "Radio: %s (shuffle)." % station_name()}

func spotify_play() -> Dictionary:




	var err: = OS.shell_open(deep_link())
	if err != OK:
		err = OS.shell_open(playlist_url())
	if err != OK:
		playing = false
		return {"ok": false, "msg": "Could not open Spotify. Radio off."}
	playing = true
	return {"ok": true, "msg": "Opening %s on Spotify (shuffle). %s" % [station_name(), FREE_TIER_NOTE]}

func spotify_stop() -> Dictionary:


	playing = false
	return {"ok": true, "msg": "Radio off in-game. Stop playback in the Spotify app."}

func spotify_pause() -> Dictionary:

	playing = false
	return {"ok": false, "msg": "Pause needs the Spotify App Remote plugin. " + FULL_VERSION_NEEDS}

func spotify_skip() -> Dictionary:

	return {"ok": false, "msg": "Skip needs the Spotify App Remote plugin. " + FULL_VERSION_NEEDS}

func next_station() -> Dictionary:
	var idx: = 0
	for i in range(STATIONS.size()):
		if String(STATIONS[i]["id"]) == current_station:
			idx = i
			break
	var nxt: = String(STATIONS[(idx + 1) % STATIONS.size()]["id"])
	return set_station(nxt)

func toggle_play() -> Dictionary:
	if playing:
		return spotify_stop()
	return spotify_play()

func status_line() -> String:
	if playing:
		return "Radio: %s (shuffle) — playing in Spotify" % station_name()
	return "Radio: %s (shuffle) — off" % station_name()
