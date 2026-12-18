extends "res://src/Ui.gd"
# The web game's After Action Report (results()) for a race: prize by place (half for a Quick Race), wreck cash,
# bounty, clean sweep bonus, cash picked up, the shady job, track medals, driver XP and level, reputation,
# grudges, and scrap parts towards the next car's blueprint. compute() applies it to the save, as results() does.

var res
var shown = 0.0
const RETIRED = ["Brick", "Mule", "Thunder Bus", "Hook", "Stretch", "Garbage King", "Warhorse"]

func _enter_tree():
	G = get_parent()

static func compute(G, R, o):
	if o.get("city", false): return compute_city(G, R, o)
	var S = G.S; var me = R.me; var st = R.standings(); var place = st.find(me) + 1; var wreckd = R.endKind == "wreck"
	var T = G.R.TIERS[o.tier]
	var prize = 0 if wreckd else round(T.prize[min(place, 4) - 1] * G.R.WORLDS[o.get("world", 0)].pm * (0.5 if o.get("quick", 0) else 1.0) / 50) * 50
	var rep = 0 if (wreckd or o.get("quick", 0)) else T.rep[min(place, 4) - 1]
	var head = "Wrecked" if wreckd else ("Clean Sweep" if R.endKind == "sweep" else str(place) + ["st", "nd", "rd", "th"][min(place, 4) - 1] + " Place")
	var kb = R.kc; var bty = o.bountyCash if R.bountyHit else 0; var sw = 500 * (o.tier + 1) if R.endKind == "sweep" else 0
	var job = 0
	if o.get("job") != null:
		var j = o.job; var ok = false
		if j.k == "pac": ok = not R.fired and place <= 3 and not wreckd
		elif j.k == "cour": ok = me.alive and me.hp >= me.maxHp * 0.5 and (R.endKind == "fin" or R.endKind == "sweep")
		else: ok = R.kills >= 2
		job = j.pay if ok else -round(j.pay * 0.25)
	var med = 0; var medPay = 0; var ts = str(o.track)
	if int(G.D.tracks[o.track].get("laps", 3)) > 0:
		med = 0 if wreckd else ((3 if R.kills >= 2 and me.hp >= me.maxHp * 0.5 else 2) if place == 1 else (1 if place <= 3 else 0))
		var was = int(S.med.get(ts, 0))
		if med > was:
			for k in range(was + 1, med + 1): medPay += [0, 500, 1000, 2500][k]
			S.med[ts] = med
	var total = prize + kb + bty + sw + R.cash + job + medPay
	# grudges: rivals in this race cool off by one, cars you wrecked hold a grudge (+2, up to 3)
	for d in o.rivals:
		if S.grudge.get(str(d), 0) > 0: S.grudge[str(d)] -= 1
	for d in R.gr:
		if d >= 0: S.grudge[str(d)] = int(min(3, S.grudge.get(str(d), 0) + 2))
	S.money = max(0, S.money + total)
	var xp = 25 + R.kx + (0 if wreckd else (30 if place == 1 else (15 if place <= 3 else 0)))
	var lvUp = false
	S.xp += xp
	while S.xp >= 100 * S.lvl:
		S.xp -= 100 * S.lvl; S.lvl += 1; lvUp = true
	S.rep += rep; S.races += 1; S.wrecks += R.kills
	if place == 1 and not wreckd: S.wins += 1
	# scrap parts: bpGain() towards the cheapest car you do not own yet
	var bp = null
	if R.scrap > 0:
		var order = []
		for i in G.R.CARS.size():
			if not G.R.CARS[i].name in RETIRED: order.append(i)
		order.sort_custom(PriceSort.new(G.R.CARS), "lt")
		var tgt = -1
		for i in order:
			if i != 0 and not S.bpDone.has(str(i)) and G.R.CARS[i].price > 0:
				tgt = i; break
		if tgt >= 0:
			var need = int(max(5, min(30, round(G.R.CARS[tgt].price / 5000.0) + 4)))
			var from = int(S.bpN.get(str(tgt), 0)); var to = int(min(need, from + R.scrap))
			S.bpN[str(tgt)] = to
			if to >= need: S.bpDone[str(tgt)] = 1
			bp = {"i": tgt, "from": from, "to": to, "need": need, "done": to >= need}
	G.store()
	var rows = []
	for c in st: rows.append({"name": c.cname, "player": c.player, "drv": c.drv, "st": ("Finished" if c.fin else "Running") if c.alive else "Wrecked"})
	var earn = []
	for q in [["Prize Money", prize], ["Wrecks × %d" % R.kills, kb], ["Bounty", bty], ["Clean Sweep Bonus", sw], ["Cash Picked Up", R.cash]]:
		if q[1]: earn.append([q[0], G.fmt(q[1]), true])
	if job: earn.append(["Job: %s %s" % [{"pac": "Pacifist", "cour": "Courier", "carn": "Carnage"}[o.job.k], "Done" if job > 0 else "Failed"], G.fmt(job) if job > 0 else "-" + G.fmt(-job), job > 0])
	if med: earn.append([["", "🥉 Bronze", "🥈 Silver", "🥇 Gold"][med] + " Medal" + ("" if medPay else " (Already Earned)"), G.fmt(medPay) if medPay else "-", medPay > 0])
	earn.append(["Driver XP", "+%d" % xp, false])
	earn.append(["Reputation", "+%d" % rep, false])
	earn.append(["Total", ("-" if total < 0 else "") + G.fmt(abs(total)), total >= 0])
	return {"head": head, "total": total, "rows": rows, "earn": earn, "lvUp": lvUp, "bp": bp, "scrap": R.scrap, "win": place == 1 and not wreckd}

# web results() city branch: earnings by key, wreck bounties, the city payout cap, then XP and banking
static func compute_city(G, R, o):
	var S = G.S; var wreckd = R.endKind == "wreck"
	var kb = R.kc; var raw = R.cash + kb; var C = R.cityCap()
	var pay = round((C + (raw - C) * 0.25) / 10) * 10 if raw > C else raw
	var capCut = raw - pay
	var netV = pay + R.bank - R.sm
	var earn = []
	for k in R.gainK:
		if R.gain[k]: earn.append([k, G.fmt(R.gain[k]), true])
	if kb: earn.append(["Wreck Bounties × %d" % R.kills, G.fmt(kb), true])
	if capCut > 0: earn.append(["City Payout Cap (Over %s Pays 25%%)" % G.fmt(C), "-" + G.fmt(capCut), false])
	var xp = 25 + R.kx + int(R.dist / 4000)
	var lvUp = false
	S.xp += xp
	while S.xp >= 100 * S.lvl:
		S.xp -= 100 * S.lvl; S.lvl += 1; lvUp = true
	earn.push_front(["Driver XP" + (" · Level %d" % S.lvl if lvUp else ""), "+%d" % xp, false])
	earn.append(["Total This Visit", ("-" if netV < 0 else "") + G.fmt(abs(netV)), true])
	S.money += pay; S.races += 1; S.wrecks += R.kills
	G.store()
	return {"head": "Wrecked" if wreckd else "Left Town", "total": netV, "rows": [], "earn": earn, "lvUp": lvUp, "bp": null, "scrap": 0, "win": false, "city": true}

class PriceSort:
	var C
	func _init(c): C = c
	func lt(a, b): return C[a].price < C[b].price

func _ready():
	G.stop_music()
	if res.win: G.pfx("sting", 0.85, 1, 0.3)
	if res.lvUp: G.pfx("rank", 0.8, 1, 0.3)

func _process(dt):
	shown += dt
	if shown > 0.4 and (Input.is_action_just_pressed("accept") or Input.is_action_just_pressed("back")):
		G.sfx("click", -6.0)
		if res.get("city", false): G.show_title()
		else: G.show_quick()
		return
	update()

func _draw():
	var S = G.S
	draw_rect(Rect2(0, 0, 640, 480), BG)
	draw_rect(Rect2(0, 0, 640, 50), Color(0, 0, 0, 0.35))
	txt(f("body", 12), Vector2(12, 17), "AFTER ACTION REPORT", RED)
	txt(f("title", 22), Vector2(12, 42), res.head, INK)
	var k = clamp((shown - 0.5) / 0.9, 0, 1)   # countUp over 900 ms
	if res.lvUp: chip(Vector2(360, 14), "Level %d" % S.lvl, GOLD)
	chip(Vector2(446, 14), G.fmt(res.total * k), CASH)
	button(Rect2(540, 12, 90, 26), "Continue", true, true)
	# driver panel (aarSide)
	panel(Rect2(8, 58, 150, 414))
	draw_texture_rect(tex("res://assets/faces/portrait.png"), Rect2(14, 64, 138, 161), false)
	txt(f("title", 14), Vector2(14, 246), G.player_name(), INK)
	txt(f("body", 13), Vector2(14, 264), "Level %d · %s" % [S.lvl, G.R.CARS[S.car].name], MUT)
	draw_rect(Rect2(14, 272, 138, 6), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(14, 272, 138 * min(1, float(S.xp) / (100 * S.lvl)), 6), GOLD)
	# standings
	var y = 58.0
	for i in res.rows.size():
		var r = res.rows[i]
		panel(Rect2(164, y, 196, 34), Color("#3a1a16") if r.player else PAN)
		face(Vector2(170, y + 5), "me" if r.player else r.drv, 24)
		txt(f("title", 12), Vector2(202, y + 15), "%d. %s" % [i + 1, r.name], INK)
		txt(f("body", 12), Vector2(202, y + 29), r.st, MUT)
		y += 38
	# earnings
	var ex = 164.0 if res.rows.empty() else 366.0   # the city report has no standings column
	panel(Rect2(ex, 58, 632 - ex, 414))
	var ey = 80.0; var fe = f("body", 15)
	for e in res.earn:
		var last = e[0] == "Total" or e[0] == "Total This Visit"
		if last: draw_line(Vector2(ex + 8, ey - 16), Vector2(624, ey - 16), Color(1, 1, 1, 0.15), 1.0)
		txt(f("title", 15) if last else fe, Vector2(ex + 10, ey), e[0], INK if last else MUT)
		txt(f("title", 15) if last else fe, Vector2(622, ey), e[1], CASH if e[2] else INK, 1.0)
		ey += 24
	if res.bp != null:
		var b = res.bp; var c = G.R.CARS[b.i]
		ey += 6
		txt(f("title", 13), Vector2(376, ey), "Scrap Parts +%d" % res.scrap, GOLD)
		txt(f("body", 13), Vector2(376, ey + 18), "%s Blueprint" % c.name, MUT)
		txt(f("title", 13), Vector2(622, ey + 18), "%d/%d" % [b.to, b.need], INK, 1.0)
		var bk = clamp((shown - 0.7) / 0.5, 0, 1)
		draw_rect(Rect2(376, ey + 26, 246, 8), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(376, ey + 26, 246 * lerp(float(b.from), float(b.to), bk) / b.need, 8), GOLD)
		if b.done:
			var dl = wrap(f("body", 13), "Blueprint complete! The %s is now 40%% off." % c.name, 246)
			for li in dl.size(): txt(f("body", 13), Vector2(376, ey + 50 + li * 15), dl[li], CASH)
