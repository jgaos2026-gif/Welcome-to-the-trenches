class_name AvaLite
extends RefCounted
## AVA-Lite: game intelligence — judgment, NOT trust (GDD §29, locked Dec 3).
## Reads verified Ledger state and proposes dialogue/reactions. NEVER writes to
## the Ledger, never moves money, never sets Heat, never rules on jail.
## If AVA is unavailable or wrong, the deterministic base below still plays —
## NPCs get plainer, never broken.

static func greeting(npc_id: String, c: Dictionary) -> String:
	var rep := int(c["rep"])
	var heat := int(c["heat"])
	var rank := Game.rank_name(c["id"])
	if heat >= 3:
		return "Keep walking. The whole block saw what you did."
	if heat >= 1:
		return "I heard something. You keeping your nose clean?"
	match npc_id:
		"rosa":
			if rep >= 30:
				return "Mijo, you're family now. The store is yours too."
			if rep >= 15:
				return "You're doing good work. The regulars ask about you."
			return "You need work? I got dishes and a mop with your name on them."
		"don_mateo":
			return "Sit. The street talks, and I listen. You want to know something, you ask me."
		"mr_johnson":
			if int(c["shifts_worked"]) >= 5:
				return "Reliable. That's rare. Keep showing up and I'll put you on the good shifts."
			return "Warehouse work ain't easy, but it pays. You strong enough?"
		"marta":
			return "Fresh pan dulce, just out the oven. You working today?"
		"ellis":
			return "Bag's open, weights are waiting. You here to work or to watch?"
		"tony":
			return "Car trouble? Bring it by. I don't rob people — the dealer does that."
		"sal":
			return "Bond money? I know everybody's business. That's the job."
		"aunt":
			return "You eating? Your aunt worries. Rent's due Friday, mijo."
		"mother":
			return "Your brother asks about you. Come for dinner Sunday."
		"brother":
			return "When you get a car, can you take me to the park?"
	return "Hey. You from around here?"

static func reaction_to_crime(npc_id: String, crime: String) -> String:
	match npc_id:
		"rosa":
			return "Not in front of my store. Not ever again."
		"don_mateo":
			return "The whole block will know by supper. That's how it works here."
		_:
			return "I saw that. Don't bring that here."

static func gossip_line(c: Dictionary) -> String:
	# Gossip travels at walking speed and distorts a little each hop — the
	# Ledger decides what actually happened; NPCs only repeat what they heard.
	if int(c["record"]["arrests"]) > 0:
		return "They say you did time in County. People remember."
	if int(c["shifts_worked"]) >= 10:
		return "They say you're the reliable one. Bosses talk."
	if float(c["cash"]) >= 1000.0:
		return "They say you're holding real money now."
	if int(c["heat"]) >= 2:
		return "They say the police are asking about you."
	return "Quiet day on the block. For now."

static func schedule_note(npc_id: String, hour: int) -> String:
	if hour < 6:
		return "asleep"
	if hour < 9:
		return "opening up"
	if hour < 17:
		return "working"
	if hour < 21:
		return "out on the block"
	return "heading home"
