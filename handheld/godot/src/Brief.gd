extends "res://src/Ui.gd"
# The web game's Mission Briefing (preRace / drawPre / briefHTML): operation name, track and laps, cash,
# the track map, threat level, objectives, a dossier on each rival, the shady job and the pre-race market.
# Launch pays for the market items, takes the job if accepted, and starts the race.

var o
var job = 0
var focus = 0      # items: job, 4 market tiles, Back, Launch
var items = []
var B = {}
const THR = ["Low", "Moderate", "High", "Severe", "Extreme"]
const THC = ["#3fbf5f", "#ffd23f", "#ff8a2a", "#ff4a3a", "#ff2a6a"]
const OPA = ["Damp", "Furious", "Gentle", "Oily", "Screaming", "Beige", "Haunted", "Soggy", "Polite", "Volcanic", "Lukewarm", "Forbidden", "Crunchy", "Sweaty"]
const OPN = ["Lasagna", "Mailbox", "Uncle", "Hubcap", "Casserole", "Trombone", "Minivan", "Gazebo", "Pancake", "Sweater", "Muffler", "Raccoon", "Birthday", "Doorbell"]
const STY = {"block": "Blocker", "snipe": "Sniper", "tank": "Tank", "speed": "Speed Freak", "ram": "Rammer", "gun": "Gunner", "mine": "Mine Layer"}
const MK = [["sab", "Sabotage", "The favourite starts at half health", 500], ["fuel", "Rocket Fuel", "12% more speed and pull this race", 400],
	["mines", "Crate Of Mines", "Four extra mines", 300], ["ram", "Ram Spikes", "Ramming hits much harder", 400]]
const JOB = {"pac": ["Pacifist", "Finish top three without firing a shot"], "cour": ["Courier", "Finish with at least half health"], "carn": ["Carnage", "Wreck two or more cars"]}

func _enter_tree():
	G = get_parent()

func _ready():
	o = o.duplicate(true); o.mk = {}; o.job = null
	var t = o.tier; var w = o.get("world", 0)
	var thr = int(min(4, t + (1 if w >= 2 else 0)))
	var seed_ = o.track * 7 + t * 3 + int(G.S.races)
	var prize = round(G.R.TIERS[t].prize[0] * G.R.WORLDS[w].pm * (0.5 if o.get("quick", 0) else 1.0) / 50) * 50
	var med = int(G.S.med.get(str(o.track), 0))
	var obj = [["Finish 1st · ", G.fmt(prize) + ("" if o.get("quick", 0) else " · +%d Rep" % G.R.TIERS[t].rep[0])]]
	if o.bounty != null: obj.append(["Bounty: wreck %s · " % G.R.DRV[o.bounty][0], G.fmt(o.bountyCash)])
	obj.append(["Medal: " + ["None yet", "🥉 Bronze", "🥈 Silver", "🥇 Gold"][med] + (" · Gold needs a win, 2 wrecks, over half health" if med < 3 else ""), ""])
	B = {"op": "Operation " + OPA[seed_ % OPA.size()] + " " + OPN[(seed_ * 5 + 3) % OPN.size()], "thr": thr, "obj": obj}
	focus = 6

func cost():
	var c = 0
	for m in MK:
		if o.mk.get(m[0], 0): c += m[3] * (o.tier + 1)
	return c

func _process(_d):
	var n = nav()
	if n == -1 or n == -2: focus = (focus + 6) % 7
	elif n == 1 or n == 2: focus = (focus + 1) % 7
	elif n == 3:
		if focus == 0:
			job = 0 if job else 1
		elif focus <= 4:
			var m = MK[focus - 1]; var pr = m[3] * (o.tier + 1)
			if o.mk.get(m[0], 0): o.mk[m[0]] = 0
			elif G.S.money - cost() >= pr: o.mk[m[0]] = 1
		elif focus == 5:
			G.sfx("click", -6.0); G.show_quick(); return
		else:
			G.S.money -= cost(); o.job = o.jobOffer if job else null; G.store()
			G.sfx("pick", -4.0); G.start_race(o); return
	elif n == 4:
		G.sfx("click", -6.0); G.show_quick(); return
	if n != 0: G.sfx("click", -6.0)
	update()

func _draw():
	var t = o.tier
	draw_rect(Rect2(0, 0, 640, 480), BG)
	draw_rect(Rect2(0, 0, 640, 50), Color(0, 0, 0, 0.35))
	txt(f("body", 12), Vector2(12, 17), "MISSION BRIEFING", RED)
	txt(f("title", 19), Vector2(12, 40), B.op, INK)
	var x = 382.0
	x += chip(Vector2(x, 6), "%s · %d Laps" % [G.D.tracks[o.track].name, G.raceLaps(o.track)]) + 6
	chip(Vector2(x, 6), G.fmt(G.S.money - cost()), CASH)
	button(Rect2(470, 30, 72, 18), "Back", focus == 5)
	button(Rect2(548, 30, 84, 18), "Launch", focus == 6, true)
	# left: map, threat, objectives
	panel(Rect2(8, 58, 228, 414))
	track_map(Rect2(14, 64, 216, 150), o.track)
	txt(f("body", 13), Vector2(16, 234), "THREAT", MUT)
	for k in 5: draw_rect(Rect2(70 + k * 18, 224, 14, 10), Color(THC[B.thr]) if k <= B.thr else Color(1, 1, 1, 0.12))
	txt(f("title", 14), Vector2(164, 235), THR[B.thr], Color(THC[B.thr]))
	var y = 258.0; var fo = f("body", 14)
	for i in B.obj.size():
		var ob = B.obj[i]
		var lines = wrap(fo, ob[0] + ob[1], 200)
		draw_rect(Rect2(14, y - 10, 4, 4), GOLD if i == 0 else MUT)
		for li in lines.size():
			txt(fo, Vector2(24, y + li * 16), lines[li], INK if i == 0 else MUT)
		y += lines.size() * 16 + 8
	# right: dossiers
	var dy = 58.0; var fq = f("body", 13); var nr = o.rivals.size(); var h = min(64.0, 232.0 / nr)
	for d in o.rivals:
		panel(Rect2(242, dy, 390, h - 4))
		face(Vector2(250, dy + 6), d, 26)
		txt(f("title", 13), Vector2(286, dy + 17), G.R.DRV[d][0], INK)
		var sx = 286 + f("title", 13).get_string_size(G.R.DRV[d][0]).x + 8
		sx += txt(f("body", 13), Vector2(sx, dy + 17), STY.get(G.R.DX[d].st, ""), MUT) + 8
		if G.S.grudge.get(str(d), 0) > 0: sx += chip(Vector2(sx, dy + 4), "Grudge", Color("#ff7a6a")) + 4
		if d == o.bounty: chip(Vector2(sx, dy + 4), "Bounty", GOLD)
		var q = wrap(fq, "\"" + G.R.DX[d].q + "\"", 336)
		for li in min(q.size(), int((h - 26) / 14)): txt(fq, Vector2(286, dy + 32 + li * 14), q[li], MUT)
		dy += h
	# shady job
	var j = o.jobOffer
	panel(Rect2(242, dy, 390, 54))
	txt(f("title", 13), Vector2(252, dy + 18), "Shady Job: " + JOB[j.k][0], INK)
	var jl = wrap(f("body", 13), "%s. Pays %s, failing costs %s." % [JOB[j.k][1], G.fmt(j.pay), G.fmt(j.pay * 0.25)], 288)
	for li in min(2, jl.size()): txt(f("body", 13), Vector2(252, dy + 34 + li * 14), jl[li], MUT)
	button(Rect2(548, dy + 8, 76, 22), "Accepted" if job else "Accept", focus == 0, job == 1)
	dy += 60
	# market
	var tw = 94.0
	for i in 4:
		var m = MK[i]; var pr = m[3] * (t + 1); var on = o.mk.get(m[0], 0); var dis = not on and G.S.money - cost() < pr
		var r = Rect2(242 + i * (tw + 4), dy, tw, 472 - dy)
		draw_rect(r, Color("#3a2a12") if on else PAN)
		if focus == i + 1: draw_rect(r, GOLD, false, 2.0)
		txt(f("title", 12), Vector2(r.position.x + 6, dy + 16), m[1], MUT if dis else INK)
		var dl = wrap(f("body", 12), m[2], tw - 12)
		for li in min(dl.size(), 3): txt(f("body", 12), Vector2(r.position.x + 6, dy + 31 + li * 13), dl[li], MUT)
		txt(f("title", 12), Vector2(r.position.x + 6, r.end.y - 8), "Bought" if on else G.fmt(pr), CASH if not dis else MUT)
