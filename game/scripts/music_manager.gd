class_name TrenchesMusicManager
extends RefCounted
## Radio / Spotify (v1.1): in-game radio with stations that fit the game.
## Each station maps to a real, public, official Spotify playlist — every
## URL below was verified to resolve (open.spotify.com) on 2026-12-06:
##   Hip-Hop — RapCaviar        37i9dQZF1DX0XUsuxWHRQd
##   Latin  — Viva Latino       37i9dQZF1DX10zKzsJ2jva
##   Oldies — All Out 80s       37i9dQZF1DX4UtSsGT1Sbe
##   Chill  — Chill Hits        37i9dQZF1DX4WYpdgoIcn6
## HONEST FREE TIER: John has Spotify FREE, so the radio plays SHUFFLE,
## not on-demand picks. No Premium-only features exist in this flow.
## The settings text says so plainly ("Free plays shuffle").
##
## How it plays: the game opens the station in the Spotify app on the
## phone via OS.shell_open (spotify: deep link, falling back to the web
## link). When Spotify is not available, the radio falls back gracefully
## to an ambient/off state with a plain message — it never shows
## "Connected" unless Spotify actually responds, and never fakes playback.
##
## FULL IN-GAME CONTROL (play/pause/skip without leaving the game) is OUT
## OF SCOPE: it needs the Spotify App Remote native Android plugin plus a
## Spotify Developer app client ID from John, and Spotify playback cannot
## be tested on this VM at all. The seam is here: spotify_play/pause/skip
## route to the deep link now and to the plugin later. What John needs
## for the full version: a Spotify Developer app + client ID, a Premium
## account (for on-demand), and the Spotify app installed on the phone.

const STATIONS := [
	{"id": "hiphop", "name": "Hip-Hop", "playlist": "RapCaviar", "spotify_id": "37i9dQZF1DX0XUsuxWHRQd"},
	{"id": "latin", "name": "Latin", "playlist": "Viva Latino", "spotify_id": "37i9dQZF1DX10zKzsJ2jva"},
	{"id": "oldies", "name": "Oldies", "playlist": "All Out 80s", "spotify_id": "37i9dQZF1DX4UtSsGT1Sbe"},
	{"id": "chill", "name": "Chill", "playlist": "Chill Hits", "spotify_id": "37i9dQZF1DX4WYpdgoIcn6"},
]
const FREE_TIER_NOTE := "Free plays shuffle — on-demand picks need Premium."
const FULL_VERSION_NEEDS := "Full in-game control needs a Spotify Developer app + client ID, a Premium account, and the Spotify app on the phone."

var current_station := "hiphop"
var playing := false
var dj_line := ""  # the latest DJ line (radio that talks about you);
# main sets it from Game.dj_line() and the HUD shows it.
var spotify_available := false  # never true unless Spotify answers

func station_by_id(sid: String) -> Dictionary:
	for s in STATIONS:
		if s["id"] == sid:
			return s
	return STATIONS[0]

func station_name() -> String:
	return String(station_by_id(current_station)["name"])

func playlist_url(sid: String = "") -> String:
	var s := station_by_id(sid if sid != "" else current_station)
	return "https://open.spotify.com/playlist/" + String(s["spotify_id"])

func deep_link(sid: String = "") -> String:
	var s := station_by_id(sid if sid != "" else current_station)
	return "spotify:playlist:" + String(s["spotify_id"])

func set_station(sid: String) -> Dictionary:
	if station_by_id(sid).is_empty():
		return {"ok": false, "msg": "No such station."}
	current_station = sid
	playing = false
	return {"ok": true, "msg": "Radio: %s (shuffle)." % station_name()}

func spotify_play() -> Dictionary:
	# Opens the station in the Spotify app (deep link). On a phone with
	# Spotify installed this starts shuffle play of the playlist; on a
	# phone without it, the OS falls back to the web link. We cannot
	# verify playback here, so we never claim "Connected".
	var err := OS.shell_open(deep_link())
	if err != OK:
		err = OS.shell_open(playlist_url())
	if err != OK:
		playing = false
		return {"ok": false, "msg": "Could not open Spotify. Radio off."}
	playing = true
	return {"ok": true, "msg": "Opening %s on Spotify (shuffle). %s" % [station_name(), FREE_TIER_NOTE]}

func spotify_stop() -> Dictionary:
	# Seam for the future App Remote plugin: today the game cannot stop
	# Spotify from inside — the player stops it in the Spotify app.
	playing = false
	return {"ok": true, "msg": "Radio off in-game. Stop playback in the Spotify app."}

func spotify_pause() -> Dictionary:
	# Seam: no in-game pause until the App Remote plugin lands.
	playing = false
	return {"ok": false, "msg": "Pause needs the Spotify App Remote plugin. " + FULL_VERSION_NEEDS}

func spotify_skip() -> Dictionary:
	# Seam: no in-game skip until the App Remote plugin lands.
	return {"ok": false, "msg": "Skip needs the Spotify App Remote plugin. " + FULL_VERSION_NEEDS}

func next_station() -> Dictionary:
	var idx := 0
	for i in range(STATIONS.size()):
		if String(STATIONS[i]["id"]) == current_station:
			idx = i
			break
	var nxt := String(STATIONS[(idx + 1) % STATIONS.size()]["id"])
	return set_station(nxt)

func toggle_play() -> Dictionary:
	if playing:
		return spotify_stop()
	return spotify_play()

func status_line() -> String:
	if playing:
		return "Radio: %s (shuffle) — playing in Spotify" % station_name()
	return "Radio: %s (shuffle) — off" % station_name()
