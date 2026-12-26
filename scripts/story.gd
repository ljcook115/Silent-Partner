class_name Story
extends RefCounted
## Everything anybody says. Between floors a voice on the lift phone reads out the next clause of an old
## partnership agreement. During play, guards and executives talk to each other and to you.
##
## The story: five people founded Ostrander Pike. Four of them wrote the fifth, the silent partner, out of the
## agreement and then out of a window. The voice in the lift belongs to that fifth partner, and every call was
## recorded before the fall: each signature crossed off plays the next tape. That is why it never answers a
## question. Whoever is still standing at the top inherits the firm.

const FIRM := "Ostrander Pike"

## Floor -> who has to die there and what they did, or which file is wanted. Floors past the end get acting managers.
const FLOORS := {
	1: {"name": "Mr. Halloway", "role": "Chief Financial Officer", "clause": "Clause 1. Introductions"},
	2: {"file": "the second set of books", "clause": "Clause 2. Full disclosure"},
	3: {"name": "Mr. Marchetti", "role": "Head of Acquisitions", "clause": "Clause 3. Hostile bids"},
	4: {"name": "Mr. Lindqvist", "role": "General Counsel", "clause": "Clause 4. Legal remedies"},
	5: {"file": "the settlement agreement", "clause": "Clause 5. Confidentiality"},
	6: {"name": "Mr. Rourke", "role": "Head of Compliance", "file": "the incident report", "clause": "Clause 6. Conduct"},
	7: {"name": "Mr. Whitlock", "role": "Founder", "file": "Whitlock's signature", "clause": "Clause 7. Founders"},
	8: {"name": "Mr. Delacroix", "role": "Founder", "file": "Delacroix's signature", "clause": "Clause 8. Founders, continued"},
	9: {"name": "Mr. Pike", "role": "Founder", "file": "Pike's signature", "clause": "Clause 9. Exit strategy"},
	10: {"name": "Mr. Ostrander", "role": "Chairman", "file": "the last signature", "clause": "Clause 10. Dissolution"},
}
const LATER_LAST := ["Castellan", "Pryce", "Okafor", "Sato", "Adeyemi", "Voss", "Brandt", "Farrow", "Kessler", "Moreau"]
const LATER_ROLE := ["Acting Chairman", "Interim Acting Chairman", "Head of Continuity", "Head of Not Being Next", "Chief Morale Officer", "Temporary Permanent Director"]

## Who is speaking: V is the voice on the phone. A line that starts with P is yours, and differs by character.
const CALLS := {
	1: [["V", "You found the envelope. Good. Pick up the pace, the lift is slow and I was never patient."],
		["V", "Five people signed the agreement that built Ostrander Pike. Four of them have corner offices."],
		["P", {"player_suit": "My wife audited this firm. She took the stairs down. All of them at once.", "player_red": "I did six years for these people. They sent a fruit basket.", "player_coat": "They financed my throat. Then they called in the loan.", "player_bull": "I was the mascot. Nobody ever asks the mascot how he's doing."}],
		["V", "Halloway signs the cheques. Start with him. Then the lift, and we'll talk again."]],
	2: [["V", "Halloway kept two sets of books. One for the regulator and one for himself."],
		["V", "The honest one is in the corner office. Copy it. Try to be the reason nobody notices."],
		["P", {"player_suit": "Ines found the second set. She told them she'd found it.", "player_red": "My signature's all over the first set. It's a good signature.", "player_coat": "Who are you?", "player_bull": "Is the market open?"}],
		["V", "I'm glad we understand each other."]],
	3: [["V", "Marchetti buys companies the way other men buy ties. He's never kept either."],
		["V", "Two thousand people used to make things in the building he's sitting on. Now it's a lobby."],
		["P", {"player_suit": "How do you know all this?", "player_red": "I sold those two thousand their pensions. I believed the brochure.", "player_coat": "I took the machines out of that factory. I carried them past the people who ran them.", "player_bull": "My mother had her pension in that one."}],
		["V", "Close him out."]],
	4: [["V", "Lindqvist drafted the paragraph that removed me. Forty words. It's rather well written."],
		["V", "He'll tell you he was only the lawyer. They always say only."],
		["P", {"player_suit": "What do you mean, removed you?", "player_red": "He was my lawyer too. That explains the six years.", "player_coat": "You didn't answer me the last time either.", "player_bull": "I can't sign anything. The gloves came with the costume."}],
		["V", "Mind the glass on this floor. Most of it is load-bearing for somebody's ego."]],
	5: [["V", "There's a settlement agreement in a drawer up there. It pays a family to stop asking questions."],
		["V", "I'd like it in my hand. Figuratively."],
		["P", {"player_suit": "It's addressed to me. I never signed it.", "player_red": "They offered me one of those. I took it. I'd take it back.", "player_coat": "Figuratively?", "player_bull": "What's figuratively?"}],
		["V", "You'll see what I mean when you're higher up."]],
	6: [["V", "Halfway. Rourke runs Compliance. He writes down what happened, and then he writes down what happened instead."],
		["V", "One of his reports is about a window on the fortieth floor. I would like you to read it."],
		["P", {"player_suit": "It says she fell. It says you fell too.", "player_red": "Hang on. The date on this report is nine years ago.", "player_coat": "You keep talking over me. Like you can't hear me.", "player_bull": "Somebody fell out of a window? I thought we only did that to numbers."}],
		["V", "Good. Then you know as much as Compliance. On to the founders."]],
	7: [["V", "Whitlock brought the money. Family money. He liked to say it was old. It was only slow."],
		["V", "He held the window open. Said it was stuffy."],
		["P", {"player_suit": "Are you alive?", "player_red": "This is a recording. Isn't it. You're a tape.", "player_coat": "If you're there, say my name.", "player_bull": "Hello? Hello? It's doing the thing again."}],
		["V", "Take your time with this one. I've got plenty."]],
	8: [["V", "Delacroix brought the clients. He cried at my funeral. Beautifully. He billed for it."],
		["V", "He'll offer you a job. Everybody I ever hired was offered a job by Delacroix."],
		["P", {"player_suit": "I'd have come without the envelope, you know.", "player_red": "He'll offer me my old desk. He'll have kept it.", "player_coat": "I believe I'd have liked you.", "player_bull": "Does it come with dental?"}],
		["V", "Decline."]],
	9: [["V", "Pike was my friend. I'll keep this one short."],
		["V", "He was the one who called me over to look at the view."],
		["P", {"player_suit": "I'm sorry.", "player_red": "I'm sorry, boss.", "player_coat": "I'm sorry.", "player_bull": "Sorry about your view."}],
		["V", "Thank you."]],
	10: [["V", "The top floor. Ostrander won't run. He's never had to learn how."],
		["V", "There are five chairs at the table up there. They never moved mine. They use it for coats."],
		["P", {"player_suit": "One more. Then I'm going home, Ines.", "player_red": "For the record, I'd have bought whatever you were selling.", "player_coat": "Consider the balance settled.", "player_bull": "Closing bell."}],
		["V", "Whatever happens up there: it was a pleasure doing business."]],
	11: [["V", "If this tape is playing, all four of them are dead, and I have been for nine years."],
		["V", "Read the last page of the agreement. On dissolution, the firm passes to whoever is left holding the pen."],
		["P", {"player_suit": "I don't want it.", "player_red": "I get the company? I get the COMPANY?", "player_coat": "Collected.", "player_bull": "I'm the market now."}],
		["V", "Congratulations, partner. I should warn you. The board has already started interviewing for your replacement."]],
}
const LATER_CALLS := [
	[["V", "End of messages."], ["P", {"player_suit": "Somebody has to stay and finish it.", "player_red": "New floor, new faces. I love this job.", "player_coat": "There is always a balance.", "player_bull": "Buy. Buy. Buy."}]],
	[["V", "End of messages. To hear them again, press one."], ["P", {"player_suit": "One.", "player_red": "They hired another one already?", "player_coat": "They never learn to read a contract.", "player_bull": "I pressed all of them."}]],
]

const NAMES := ["Reyes", "Dunn", "Kowalski", "Abbott", "Singh", "Mercer", "Okoro", "Tully", "Vance", "Brill", "Hatch", "Nakata", "Pell", "Sorensen", "Quist", "Darrow", "Ames", "Lyle", "Novak", "Figgis", "Tran", "Wells", "Roth", "Castro"]

## What guards say, by what just happened. {name} is the colleague it is about, {floor} the floor number.
const BARKS := {
	"huh": ["Hello?", "Somebody there?", "Did you hear that?", "If that's maintenance, you have to sign in.", "I swear this building breathes.", "...I'm not paid enough to check that. Fine.", "Who's there?", "Cleaning crew? That you?", "That wasn't the pipes."],
	"alert": ["There! Right there!", "Intruder! Floor {floor}!", "Gun! GUN!", "You're not on the visitor list!", "Drop it! Drop it NOW!", "Contact! Contact!", "Hey! HEY!", "Got you!", "That's the one from the list!"],
	"alert_player_suit": ["It's the undertaker!", "Black suit! Black suit!", "You came back for more?"],
	"alert_player_red": ["Red jacket! Red jacket!", "It's that guy from the ads!", "Who WEARS that?"],
	"alert_player_coat": ["Big one in the coat!", "What's wrong with his neck?", "It's the repo man!"],
	"alert_player_bull": ["Is that a BULL?", "What the hell is on his head?", "He's got a bat! He's got a BAT!", "Why is it a cow?!"],
	"body": ["{name}? ...{name}!", "Man down! {name} is down!", "Oh God. It's {name}.", "{name}'s dead! Somebody killed {name}!", "He's still warm. They're close.", "No, no, no. We had lunch.", "We've got a body on {floor}!"],
	"body_answer": ["Where? Talk to me!", "Lock the lifts! Nobody leaves!", "Weapons up. Nobody goes anywhere alone.", "Find them. FIND them!", "How long ago?", "Check every office!"],
	"witness": ["They got {name}!", "{name}! NO!", "You killed {name}!", "He just... {name}'s head just..."],
	"lost": ["Where did he go?", "Lost him! Check the desks!", "He's here somewhere.", "Eyes open. Spread out.", "Come out and we'll talk about it!"],
	"calm": ["Must have been the pipes.", "Nothing. Reset.", "I need a holiday.", "All clear. I think.", "I'm not writing that up."],
	"radio": ["Control, he's on {floor}! Send everyone!", "All units to {floor}! Now!", "Control, we need more people up here!"],
	"leg": ["My leg! My LEG!", "Aagh, my knee!", "I can't stand up!"],
	"arm": ["My arm!", "I dropped it, I dropped it!", "Aagh! My hand!"],
	"daze": ["Whuh...", "I can't see straight...", "Stop... stop hitting me..."],
	"rearm": ["Got a gun! I've got a gun!", "Okay. Okay. Round two."],
	"recover": ["That all you've got?", "You'll pay for that.", "I'm up! I'm up!"],
}
const HEAVY := {
	"huh": ["Hm.", "Noise.", "I heard that."],
	"alert": ["Found you.", "CONTACT.", "Stay there. I'm slow."],
	"body": ["{name}. Hm. That's a shame.", "Body."],
	"body_answer": ["On my way.", "I'll handle it."],
	"witness": ["I liked {name}.", "That was {name}."],
	"lost": ["Hide. Go on.", "Walls don't bother me."],
	"calm": ["Nothing."],
	"leg": ["Ow.", "That was my good leg."],
	"daze": ["Hrgh.", "Lucky."],
}
const ELITE := {
	"huh": ["Hold. Movement.", "Checking."],
	"alert": ["Eyes on. Engaging.", "Target acquired.", "Weapons free."],
	"body": ["{name} is KIA. Seal the floor.", "We have a casualty. Professional work."],
	"body_answer": ["Copy. Moving.", "Copy. Sweep and clear."],
	"witness": ["{name} is down! Return fire!", "Lost {name}. Adjusting."],
	"lost": ["Lost visual. Sweep.", "Hold your angles."],
	"calm": ["Clear. Resume."],
	"leg": ["I'm hit!", "Leg! Cover me!"],
}
## Executives, once they realise the meeting is about them.
const TARGET := {
	"huh": ["Is this about the bonuses?", "Who let you in?", "I have a two o'clock."],
	"alert": ["SECURITY!", "Whatever they're paying you, it's deductible! I'll double it!", "Do you know who I AM?", "We can restructure this! Let's restructure!", "Take my assistant!", "I have a family! Two, actually!"],
	"body": ["Is that... is he ASLEEP?", "Oh, that's going to be paperwork.", "Get me out of this building!"],
	"witness": ["He's killing people! In MY office!", "I don't pay you to die! Shoot him!"],
	"leg": ["My trousers! These are bespoke!", "Name a number! Any number!"],
	"arm": ["That's my signing hand!"],
	"daze": ["Let's... circle back to this..."],
}
const MOOD := {"huh": 0, "calm": 0, "lost": 1, "body_answer": 1, "rearm": 1, "recover": 1, "body": 2, "witness": 2, "alert": 2, "radio": 2, "leg": 2, "arm": 2, "daze": 1}

static var said := {}                    # lines used lately, so nobody repeats the last one


static func floor_info(n: int, seed_value: int) -> Dictionary:
	if FLOORS.has(n):
		return FLOORS[n]
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return {"name": "Mr. %s" % LATER_LAST[r.randi() % LATER_LAST.size()], "role": LATER_ROLE[r.randi() % LATER_ROLE.size()], "file": "the new org chart", "clause": "Overtime. Week %d" % (n - 10)}


## The call taken in the lift on the way to floor n: [[who, text], ...] with who as "V" or "P".
static func call_for(n: int, model: String) -> Array:
	var out := []
	for l: Array in CALLS.get(n, LATER_CALLS[n % LATER_CALLS.size()]):
		out.append([l[0], l[1] if l[1] is String else l[1][model]])
	return out


static func name_of(id: int, seed_value: int) -> String:
	return NAMES[posmod(id * 7 + seed_value, NAMES.size())]


## Something for this kind of person to say about it, or "" if they would keep quiet.
static func bark(what: String, type: String, model: String, who: String, floor_no: int) -> String:
	var own: Dictionary = {"heavy": HEAVY, "elite": ELITE, "target": TARGET}.get(type, {})
	if type == "target" and not own.has(what):
		return ""
	var pool: Array = own.get(what, BARKS.get(what, []))
	if type == "guard" and what == "alert" and randf() < 0.45:
		pool = BARKS["alert_" + model]
	if pool.is_empty():
		return ""
	var key := what + type
	var line: String = pool[randi() % pool.size()]
	for i in 4:
		if line != said.get(key, ""):
			break
		line = pool[randi() % pool.size()]
	said[key] = line
	return line.replace("{name}", who).replace("{floor}", str(floor_no))
