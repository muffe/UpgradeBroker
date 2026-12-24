-- tests/run.lua: lua5.1 tests/run.lua (from the addon folder). Checks the rating on characters like yours.
package.path = "tests/?.lua;" .. package.path
local T = require("stubs")
local GL = T.Load(".")

local fails, n = 0, 0
local function check(name, cond, info)
	n = n + 1
	if not cond then fails = fails + 1 print("FAIL " .. name .. (info and ("  " .. info) or "")) else print("ok   " .. name .. (info and ("  " .. info) or "")) end
end
local function rate(link)
	GL.Character:Invalidate(); GL.Compare:ClearCache()
	return GL.Compare:Rate(link)
end
local function pct(r) return r and r.gain and ("%.2f%%"):format(r.gain.total) or tostring(r and r.reason) end

---------------------------------------------------------------------------
-- Warlock 35, Demonology, levelling
---------------------------------------------------------------------------
T.Reset({ level = 35, class = "WARLOCK", className = "Warlock", stats = { 30, 35, 80, 110, 105 }, hp = 1300, mana = 1800,
	spAll = 20, scrit = 6, armor = 420, regen = 14, regenIC = 0 })
GL.cdb.spec = "DEMO"
T.equipped[5] = T.Item("robe-old", { name = "Old Robe", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1,
	stats = { ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPIRIT_SHORT = 6, RESISTANCE0_NAME = 50 } })
T.equipped[18] = T.Item("wand-old", { name = "Old Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 22 }, lines = { { leftText = "", rightText = "Speed 1.50" } } })

local shadowRobe = T.Item("robe-shadow", { name = "Shadow Robe", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1,
	stats = { RESISTANCE0_NAME = 52 }, lines = { "Equip: Increases damage done by Shadow spells and effects by up to 12." } })
local staRobe = T.Item("robe-sta", { name = "Robe of Stamina", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1,
	stats = { ITEM_MOD_STAMINA_SHORT = 12, ITEM_MOD_INTELLECT_SHORT = 6, RESISTANCE0_NAME = 52 } })
local same = T.Item("robe-old", T.items["robe-old"])
local wand = T.Item("wand-new", { name = "New Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 28 } })
local leather = T.Item("leather", { name = "Leather Vest", equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 2,
	stats = { ITEM_MOD_STAMINA_SHORT = 30 } })
local future = T.Item("future", { name = "Future Robe", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1, reqLevel = 37,
	stats = { ITEM_MOD_STAMINA_SHORT = 15, ITEM_MOD_INTELLECT_SHORT = 10 } })

local r1, r2, r3, r4 = rate(shadowRobe), rate(staRobe), rate(wand), rate(same)
do
	local s, cycle = r1.snap, r1.gain.cycle0
	local x = GL.Model.Calibrate(s).x0
	local expected = GL.Model.Rot(s).mana * cycle.fight * (0.50 / 0.62)
		- x.REGEN_IC * cycle.fight - x.REGEN_OOC * GL.Model.TRAVEL
	check("demo: pet damage takes no casting time away from mana use", math.abs(cycle.manaSpent - expected) < 0.001)
end
check("warlock: shadow damage robe is an upgrade", r1.gain.total > 0.5, pct(r1))
check("warlock: stamina robe helps a little", r2.gain.total > 0, pct(r2))
check("warlock: +12 shadow damage beats +12 stamina while levelling (Forever cut base spell damage)", r1.gain.total > r2.gain.total)
check("warlock: wand 22 -> 28 dps is an upgrade", r3.gain.total > 0.5, pct(r3))
check("warlock: the robe you wear is +0%", math.abs(r4.gain.total) < 1e-9, pct(r4))
check("warlock: leather is not usable", not rate(leather).ok)
local rf = rate(future)
check("warlock: level 37 robe is usable later", rf.ok and rf.reason == "later", pct(rf))
-- gear a warlock can never wear is turned away before its tooltip is read
local plate = T.Item("plate", { name = "Plate Helm", equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 4, stats = {} })
local sword2h = T.Item("2h-sword", { name = "Greatsword", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8, stats = {} })
local far = T.Item("far", { name = "Far Robe", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1, reqLevel = 45, stats = {} })
local s35 = GL.Character:Get()
check("quick reject: plate for a warlock", GL.Compare.QuickReject(s35, plate) == "armor")
check("quick reject: a two-handed sword for a warlock", GL.Compare.QuickReject(s35, sword2h) == "weapon")
check("quick reject: level 45 at 35", GL.Compare.QuickReject(s35, far) == "level")
check("quick reject: a cloth robe takes the full look", GL.Compare.QuickReject(s35, staRobe) == nil)
check("quick reject: the level 37 robe takes the full look", GL.Compare.QuickReject(s35, future) == nil)
print(("     shadow robe: dmg %+.2f surv %+.2f mana %+.2f"):format(r1.gain.dmg, r1.gain.surv, r1.gain.sus))
print(("     stamina robe: dmg %+.2f surv %+.2f mana %+.2f"):format(r2.gain.dmg, r2.gain.surv, r2.gain.sus))

---------------------------------------------------------------------------
-- Paladin 25, Retribution, levelling: two-handers and rings
---------------------------------------------------------------------------
T.Reset({ level = 25, class = "PALADIN", className = "Paladin", stats = { 70, 40, 65, 45, 50 }, hp = 900, mana = 900,
	ap = 190, spAll = 0, crit = 6, scrit = 5, armor = 900, regen = 8, regenIC = 0 })
GL.cdb.spec = "RET"
T.equipped[16] = T.Item("2h-old", { name = "Old Greatsword", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 16, ITEM_MOD_STRENGTH_SHORT = 5 } })
T.equipped[11] = T.Item("ring-a", { name = "Ring A", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0, stats = { ITEM_MOD_STRENGTH_SHORT = 6 } })
T.equipped[12] = T.Item("ring-b", { name = "Ring B", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0, stats = { ITEM_MOD_STAMINA_SHORT = 2 } })
local bigSword = T.Item("2h-new", { name = "New Greatsword", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 21, ITEM_MOD_STRENGTH_SHORT = 5 } })
local ring = T.Item("ring-new", { name = "Ring of Strength", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0, stats = { ITEM_MOD_STRENGTH_SHORT = 5 } })
local plate = T.Item("plate", { name = "Plate Helm", equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
local dagger = T.Item("dagger", { name = "Dagger", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 30 } })

local p1, p2 = rate(bigSword), rate(ring)
check("paladin: 16 -> 21 dps two-hander is a big upgrade", p1.gain.total > 5, pct(p1))
check("paladin: ring replaces the weaker ring (Ring 2)", p2.label == "Ring 2", p2.label)
check("paladin: ring has a per-slot list", p2.perSlot and #p2.perSlot == 2)
check("paladin: plate below 40 is not usable", not rate(plate).ok)
check("paladin: daggers are not usable", not rate(dagger).ok)

---------------------------------------------------------------------------
-- Warrior 60, Arms, endgame: hit stops at the cap (8% for special attacks)
---------------------------------------------------------------------------
T.Reset({ level = 60, class = "WARRIOR", className = "Warrior", stats = { 300, 120, 250, 30, 60 }, hp = 5000,
	ap = 900, crit = 20, hit = 7, armor = 5000 })
GL.cdb.spec = "ARMS"; GL.cdb.mode = "endgame"
T.equipped[16] = T.Item("2h-60", { name = "Big Axe", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 1,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 60 } })
T.equipped[6] = T.Item("belt-old", { name = "Belt", equipLoc = "INVTYPE_WAIST", classID = 4, subclassID = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
local hit1 = T.Item("belt-hit1", { name = "Belt of Hit", equipLoc = "INVTYPE_WAIST", classID = 4, subclassID = 4,
	stats = { ITEM_MOD_STRENGTH_SHORT = 10 }, lines = { "Equip: Improves your chance to hit by 1%." } })
local hit3 = T.Item("belt-hit3", { name = "Belt of More Hit", equipLoc = "INVTYPE_WAIST", classID = 4, subclassID = 4,
	stats = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_HIT_RATING_SHORT = 30 }, lines = { "Equip: Improves your chance to hit by 3%." } })
local w1, w3 = rate(hit1), rate(hit3)
check("warrior: 1% hit below the cap is worth something", w1.gain.total > 0.3, pct(w1))
check("warrior: 3% hit is worth less than 3x 1% (cap at 8%)", w3.gain.total < 3 * w1.gain.total, pct(w3))
check("warrior: tooltip percent replaces the rating (3%, not 3% + 3%)", GL.Items.Get(hit3).stats.HIT == 3)
local undead = GL.Items.Get(T.Item("item:9001", { name = "Blessed Band", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0,
	stats = {}, lines = { "Equip: +15 Attack Power against Undead." } }))
check("attack power against Undead is an effect, not attack power", undead.stats.AP == nil and undead.effect)
local healer = GL.Items.Get(T.Item("item:9002", { name = "Healer's Robe", equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1,
	stats = {}, lines = { "Equip: Increases healing done by up to 11 and damage done by up to 4 for all magical spells and effects." } }))
check("healer wording: 11 healing and 4 spell damage, no effect", healer.stats.HEAL == 11 and healer.stats.SP == 4 and not healer.effect)

---------------------------------------------------------------------------
-- Every spec at levels 12, 35 and 60 in both modes: a finite rating, stamina never hurts, the main stat helps
---------------------------------------------------------------------------
local CLASSNAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local sta = T.Item("neck-sta", { name = "Neck", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_STAMINA_SHORT = 8 } })
local main = {
	T.Item("neck-str", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_STRENGTH_SHORT = 8 } }),
	T.Item("neck-agi", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_AGILITY_SHORT = 8 } }),
	T.Item("neck-sp", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 8 } }),
	T.Item("neck-heal", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_SPELL_HEALING_DONE_SHORT = 8 } }),
}
local bad = 0
for class, specs in pairs(GL.Specs.list) do
	for _, spec in ipairs(specs) do
		for _, level in ipairs({ 12, 35, 60 }) do
			for _, mode in ipairs({ "level", "endgame" }) do
				local f = level / 60
				T.Reset({ level = level, class = class, className = CLASSNAMES[class], stats = { 100 * f, 80 * f, 120 * f, 90 * f, 80 * f },
					hp = 3500 * f, mana = 2500 * f, ap = 600 * f, rap = 400 * f, spAll = 100 * f, heal = 150 * f, crit = 10, scrit = 8,
					armor = 2000 * f, regen = 10, regenIC = 2, dw = GL.Classes.dualWield[class] })
				T.equipped[16] = T.Item("w-" .. class, { name = "W", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10,
					stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 * f } })
				GL.cdb.spec, GL.cdb.mode = spec.key, mode
				local rs = rate(sta)
				local best = -1
				for _, l in ipairs(main) do local r = rate(l); if r.gain.total > best then best = r.gain.total end end
				local okNum = rs.gain.total == rs.gain.total and rs.gain.total >= 0 and best == best and best > 0
				if not okNum then bad = bad + 1; print(("     %s %s %d %s: sta %s main %.2f"):format(class, spec.key, level, mode, pct(rs), best)) end
			end
		end
	end
end
check("all specs: finite ratings, stamina >= 0, main stat > 0", bad == 0, bad .. " bad")

---------------------------------------------------------------------------
-- Edge cases from council review 08
---------------------------------------------------------------------------
GL.cdb.mode = nil
-- a level 1 frost mage has Fireball, not Frostbolt yet
T.Reset({ level = 1, class = "MAGE", className = "Mage", stats = { 20, 20, 20, 25, 25 }, hp = 50, mana = 100, regen = 1 })
GL.cdb.spec = "FROST"
local mageNeck = T.Item("mage-neck", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_INTELLECT_SHORT = 1 } })
local rm = rate(mageNeck)
check("frost mage level 1 uses Fireball (short fights)", rm.gain.cycle0 and rm.gain.cycle0.fight < 30, rm.gain.cycle0 and ("%.1f s"):format(rm.gain.cycle0.fight))

-- a level 5 hunter: no pet yet, no bow: the first bow is a big upgrade
T.Reset({ level = 5, class = "HUNTER", className = "Hunter", stats = { 20, 25, 22, 20, 20 }, hp = 120, mana = 100, ap = 30, rap = 40, regen = 2 })
GL.cdb.spec = "BM"
local bow = T.Item("bow", { name = "Bow", equipLoc = "INVTYPE_RANGED", classID = 2, subclassID = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 5 } })
local rb = rate(bow)
check("hunter 5: first bow is a big upgrade", rb.gain.total > 10, pct(rb))
check("hunter 5: no pet share before level 10", not GL.Model.Comps(GL.Character:Get()).pet)

-- a first shield counts its block
T.Reset({ level = 30, class = "WARRIOR", className = "Warrior", stats = { 80, 50, 70, 20, 30 }, hp = 1000, ap = 250, crit = 6, armor = 1800, block = 5, blockval = 30 })
GL.cdb.spec = "PROT"
T.equipped[16] = T.Item("1h-war", { name = "Sword", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 } })
local shield = T.Item("shield", { name = "Shield", equipLoc = "INVTYPE_SHIELD", classID = 4, subclassID = 6, stats = { RESISTANCE0_NAME = 400 }, lines = { "Equip: Increases the block value of your shield by 10." } })
local rs = rate(shield)
check("prot warrior: a first shield is an upgrade", rs.gain.total > 1, pct(rs))
local shieldRows = {}
for _, e in ipairs(GL.Compare.Contributions(rs)) do shieldRows[e.text or e.key] = e.pct end
check("prot warrior: the shield's block gets its own line", (shieldRows["Shield block"] or 0) > 0.1,
	("shield %.2f armor %.2f block value %.2f"):format(shieldRows["Shield block"] or 0, shieldRows.ARMOR or 0, shieldRows.BLOCKVAL or 0))

-- a two-hander replacing main and off hand: the swap gets its own line in the explanation
T.Reset({ level = 30, class = "WARRIOR", className = "Warrior", stats = { 80, 50, 70, 20, 30 }, hp = 1000, ap = 250, crit = 6, armor = 1800, dw = true })
GL.cdb.spec = "FURY"
T.equipped[16] = T.Item("mh18", { name = "MH", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 18 } })
T.equipped[17] = T.Item("oh15", { name = "OH", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 15 } })
local big = T.Item("2h33", { name = "2H", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 33 } })
local r2h = rate(big)
local rows = GL.Compare.Contributions(r2h)
local sum = 0
for _, e in ipairs(rows) do sum = sum + (e.pct or 0) end
check("2H vs MH+OH: the explanation has a line and adds up", #rows >= 1 and math.abs(sum - r2h.gain.total) < 0.15, ("%d rows, %.2f vs %.2f"):format(#rows, sum, r2h.gain.total))

-- an alt whose gear isn't loaded yet gets no rating instead of a wrong one
T.Reset({ level = 35, class = "WARLOCK", className = "Warlock", stats = { 30, 35, 80, 110, 105 }, hp = 1300, mana = 1800, spAll = 20, scrit = 6, armor = 420, regen = 14 })
GL.cdb.spec = "DEMO"
local fake = { class = "WARLOCK", classLocal = "Warlock", level = 35, name = "Alt", stats = { STR = 30, AGI = 35, STA = 80, INT = 110, SPI = 105, HP = 1300, MANA = 1800 },
	conv = { critAgi = 0.05, critInt = 0.03, dodgeAgi = 0.05, regenSpi = 0.125, icShare = 0, apStr = 1, apAgi = 0, rapAgi = 0 }, equipped = { [5] = "not-loaded-yet" } }
local alt = GL.Character.FromSaved(fake)
check("alt with gear still loading is not rated", alt.incomplete and GL.Compare:Rate(shadowRobe, alt) == nil)

-- an alt's learned weapon types decide, since its tooltips can't turn red for it
local dagger = T.Item("alt-dagger", { name = "Dagger", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } })
local staff = T.Item("alt-staff", { name = "Staff", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } })
fake.equipped, fake.weapons = {}, { [10] = true, [19] = true }
alt = GL.Character.FromSaved(fake)
local okD, whyD = GL.Compare.CanUse(alt, GL.Items.Get(dagger))
check("alt without daggers learned can't use a dagger", not okD and whyD == "untrained", tostring(whyD))
check("alt: an untrained weapon is rejected before its tooltip is read", GL.Compare.QuickReject(alt, dagger) == "untrained")
check("alt with staves learned can use a staff", (GL.Compare.CanUse(alt, GL.Items.Get(staff))))
fake.weapons = nil
alt = GL.Character.FromSaved(fake)
check("alt saved before weapons were read: only the class decides", (GL.Compare.CanUse(alt, GL.Items.Get(dagger))))

-- the weapon types come from the proficiency spells and are saved with the character
IsPlayerSpell = function(id) return id == 1180 or id == 5009 end
local learned = GL.Character.WeaponSkills()
check("learned weapon types read from proficiency spells", learned and learned[15] and learned[19] and not learned[10])
IsPlayerSpell = function() return false end
check("no proficiency known: no weapon check", GL.Character.WeaponSkills() == nil)
IsPlayerSpell = nil

-- casters spend mana while leveling, so Spirit shortens their rest
T.Reset({ level = 30, class = "MAGE", className = "Mage", stats = { 25, 30, 60, 120, 110 }, hp = 900, mana = 2000, spAll = 20, scrit = 6, armor = 300, regen = 12 })
GL.cdb.spec = "FROST"
local spiNeck = T.Item("spi-neck", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_SPIRIT_SHORT = 10 } })
local rsp = rate(spiNeck)
check("frost mage 30 spends mana per kill", rsp.gain.cycle0 and rsp.gain.cycle0.manaSpent > 100, rsp.gain.cycle0 and ("%.0f mana"):format(rsp.gain.cycle0.manaSpent))
check("frost mage 30: +10 Spirit shortens resting", rsp.gain.cycle and rsp.gain.cycle.rest < rsp.gain.cycle0.rest, pct(rsp))

-- a bowless hunter's weapon swap predicts what rebuilding with that weapon gives
T.Reset({ level = 20, class = "HUNTER", className = "Hunter", stats = { 40, 60, 50, 30, 30 }, hp = 500, mana = 400, ap = 80, rap = 100, regen = 5 })
GL.cdb.spec = "BM"
T.equipped[16] = T.Item("sw12", { name = "S12", equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 12 } })
local sw14 = T.Item("sw14", { name = "S14", equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 14 } })
local rh = rate(sw14)
local predicted = rh.gain.cycle.fight
T.equipped[16] = sw14
local rh2 = rate(spiNeck)
check("bowless hunter: predicted fight = rebuilt fight", math.abs(predicted - rh2.gain.cycle0.fight) < 0.05, ("%.2f vs %.2f"):format(predicted, rh2.gain.cycle0.fight))

-- a first wand is an upgrade for a caster; spell damage still counts for a melee hybrid
T.Reset({ level = 35, class = "WARLOCK", className = "Warlock", stats = { 30, 35, 80, 110, 105 }, hp = 1300, mana = 1800, spAll = 20, scrit = 6, armor = 420, regen = 14 })
GL.cdb.spec = "DEMO"
local firstWand = T.Item("first-wand", { name = "Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25 } })
local rw = rate(firstWand)
check("warlock 35 without a wand: a first wand is an upgrade", rw.gain.total > 1, pct(rw))
-- a dagger for the staff: never with an empty off hand; paired with an off hand it is a real choice
T.equipped[16] = T.Item("wl-staff", { name = "Staff", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10,
	stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 8 } })
local wlDagger = T.Item("wl-dagger", { name = "Dagger", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15,
	stats = { ITEM_MOD_INTELLECT_SHORT = 7, ITEM_MOD_SPIRIT_SHORT = 7 }, lines = { "Equip: Increases damage and healing done by magical spells and effects by up to 10." } })
local orb = T.Item("wl-orb", { name = "Orb", equipLoc = "INVTYPE_HOLDABLE", classID = 4, subclassID = 0, stats = { ITEM_MOD_INTELLECT_SHORT = 6 } })
local rd = rate(wlDagger)
check("warlock with a staff: a dagger alone needs an off hand", not rd.ok and rd.reason == "hands", pct(rd))
local ro = GL.Compare:Rate(orb)
check("warlock with a staff: an off hand alone needs a one-hander", not ro.ok and ro.reason == "hands", pct(ro))
local rp = GL.Compare:RatePair(GL.Items.Get(wlDagger), GL.Items.Get(orb), GL.Character:Get())
check("warlock with a staff: dagger + orb replace the staff", rp.ok and #rp.with == 2 and rp.replaced[1].name == "Staff"
	and rp.gain.total > 0.5, pct(rp))
T.Reset({ level = 35, class = "PALADIN", className = "Paladin", stats = { 90, 50, 80, 60, 60 }, hp = 1500, mana = 1200, ap = 260, crit = 6, scrit = 5, armor = 2000, regen = 9 })
GL.cdb.spec = "RET"
T.equipped[16] = T.Item("2h-ret", { name = "2H", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 30 } })
local spRet = T.Item("sp-ret", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 10 } })
local rr = rate(spRet)
check("ret paladin 35: +10 spell damage counts", rr.gain.total > 0.3, pct(rr))

-- a level 5 shadow priest still casts Smite: holy damage counts
T.Reset({ level = 5, class = "PRIEST", className = "Priest", stats = { 20, 20, 25, 30, 30 }, hp = 120, mana = 250, regen = 3 })
GL.cdb.spec = "SHADOW"
local holyN = T.Item("holy-n", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, lines = { "Equip: Increases damage done by Holy spells and effects by up to 5." } })
check("shadow priest 5: holy damage counts (Smite)", rate(holyN).gain.total > 0.3, pct(rate(holyN)))

-- a bow slower than the melee weapon is no downgrade: the hunter keeps fighting in melee
T.Reset({ level = 20, class = "HUNTER", className = "Hunter", stats = { 40, 60, 50, 30, 30 }, hp = 500, mana = 400, ap = 80, rap = 100, regen = 5 })
GL.cdb.spec = "SV"
T.equipped[16] = T.Item("sw14", T.items["sw14"])
local weakBow = T.Item("weak-bow", { name = "Bow", equipLoc = "INVTYPE_RANGED", classID = 2, subclassID = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 2 } })
check("hunter 20: a weak first bow is not a downgrade", rate(weakBow).gain.total >= -0.05, pct(rate(weakBow)))

-- a healer's healing row is healing only
T.Reset({ level = 30, class = "PRIEST", className = "Priest", stats = { 25, 30, 60, 120, 110 }, hp = 900, mana = 2000, spAll = 20, heal = 40, scrit = 6, armor = 300, regen = 12 })
GL.cdb.spec = "HOLY"
local healerWand = T.Item("healer-wand", { name = "Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 } })
local rhw = rate(healerWand)
check("holy priest: a wand adds no healing", rhw.gain.heal and math.abs(rhw.gain.heal) < 0.05 and (rhw.gain.solo or 0) > 0, rhw.gain.heal and ("heal %.2f solo %.2f"):format(rhw.gain.heal, rhw.gain.solo or 0))

-- with a bow on, a better sword never makes a hunter slower
T.Reset({ level = 20, class = "HUNTER", className = "Hunter", stats = { 40, 60, 50, 30, 30 }, hp = 500, mana = 400, ap = 80, rap = 100, regen = 5 })
GL.cdb.spec = "SV"
T.equipped[16] = T.Item("sw14", T.items["sw14"])
T.equipped[18] = T.Item("bow11", { name = "Bow", equipLoc = "INVTYPE_RANGED", classID = 2, subclassID = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 11.2 } })
local sw15 = T.Item("sw15", { name = "S15", equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subclassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 15 } })
check("hunter 20 with a bow: a better sword is not worse", rate(sw15).gain.total >= 0, pct(rate(sw15)))

-- a level 1 shadow priest has no shadow spell yet
T.Reset({ level = 1, class = "PRIEST", className = "Priest", stats = { 20, 20, 20, 25, 25 }, hp = 60, mana = 120, regen = 1 })
GL.cdb.spec = "SHADOW"
local shadowN = T.Item("shadow-n", { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, lines = { "Equip: Increases damage done by Shadow spells and effects by up to 10." } })
check("shadow priest 1: shadow damage does nothing yet", math.abs(rate(shadowN).gain.total) < 0.05, pct(rate(shadowN)))

-- profession gear only with the profession
local goggles = T.Item("goggles", { name = "Goggles", equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 1,
	stats = { ITEM_MOD_STAMINA_SHORT = 20, ITEM_MOD_INTELLECT_SHORT = 20 }, lines = { "Requires Engineering (150)" } })
T.Reset({ level = 35, class = "WARLOCK", className = "Warlock", stats = { 30, 35, 80, 110, 105 }, hp = 1300, mana = 1800, spAll = 20, armor = 420, regen = 14 })
GL.cdb.spec = "DEMO"
check("engineering goggles: not for a character without Engineering", not rate(goggles).ok, tostring(rate(goggles).reason))
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Engineering", nil, 175 end
check("engineering goggles: fine with Engineering 175", rate(goggles).ok)
GetProfessions, GetProfessionInfo = nil, nil

-- the spec comes from the talents: a paladin with most points in Retribution is Retribution
T.Reset({ level = 25, class = "PALADIN", className = "Paladin", stats = { 70, 40, 65, 45, 50 }, hp = 900, mana = 900, ap = 190, armor = 900, regen = 8 })
GL.cdb.spec, GL.cdb.specFor = "HOLY", nil -- an old pick from before
C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end, GetCombatConfigIDForSpecGroup = function() return 7 end }
C_Traits = {
	GetConfigInfo = function() return { treeIDs = { 1 } } end,
	GetGroupDisplayInfoByTreeID = function() return { { groupID = 10, orderIndex = 0 }, { groupID = 11, orderIndex = 1 }, { groupID = 12, orderIndex = 2 } } end,
	GetGroupCurrencyInfo = function() return { { traitNodeGroupID = 10, currencyInfos = { { spent = 2 } } }, { traitNodeGroupID = 12, currencyInfos = { { spent = 14 } } } } end,
}
check("spec from talents: Retribution", GL.Character.SpecKey("PALADIN") == "RET", GL.Character.SpecKey("PALADIN"))
GL:SetSpec("PROT")
check("a pick for the current talents is kept", GL.Character.SpecKey("PALADIN") == "PROT")
C_SpecializationInfo, C_Traits = nil, nil

---------------------------------------------------------------------------
-- WoW Forever mechanics (wowsims/forever, 2026-11-25)
---------------------------------------------------------------------------
local function neck(id, stats, lines)
	return T.Item(id, { name = "N", equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0, stats = stats or {}, lines = lines })
end
-- talents as the classic API reports them: { [name] = rank }
local function talents(t)
	if not t then GetNumTalentTabs, GetNumTalents, GetTalentInfo = nil, nil, nil return end
	local list = {}
	for name, rank in pairs(t) do list[#list + 1] = { name, rank } end
	GetNumTalentTabs = function() return 1 end
	GetNumTalents = function() return #list end
	GetTalentInfo = function(_, i) return list[i][1], nil, 1, 1, list[i][2], 5 end
end

-- special attacks hit with one swing plus normalized attack power: a slow two-hander beats a fast one of the same dps
T.Reset({ level = 60, class = "WARRIOR", className = "Warrior", stats = { 300, 120, 250, 30, 60 }, hp = 5000, ap = 900, crit = 20, hit = 6, armor = 5000 })
GL.cdb.spec, GL.cdb.mode = "ARMS", "endgame"
T.equipped[16] = T.Item("2h-mid", { name = "Axe", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 1,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 55 }, lines = { { leftText = "", rightText = "Speed 3.30" } } })
local slow = T.Item("2h-slow", { name = "Slow", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 1,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 60 }, lines = { { leftText = "", rightText = "Speed 3.80" } } })
local fast = T.Item("2h-fast", { name = "Fast", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 1,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 60 }, lines = { { leftText = "", rightText = "Speed 2.90" } } })
local rSlow, rFast = rate(slow), rate(fast)
check("arms 60: a slow two-hander beats a fast one of the same dps", rSlow.gain.total > rFast.gain.total + 1, pct(rSlow) .. " vs " .. pct(rFast))
do
	talents({ ["Mortal Strike"] = 1 })
	local slowMS, fastMS = rate(slow), rate(fast)
	local p = slowMS.snap.calib.parts0
	local expected = p.white / (p.white / 0.5 + 0.5 * p.yellow / 6)
	check("Mortal Strike adds half a normalized hit per six seconds without changing untalented Arms",
		math.abs(slowMS.snap.comps.white - expected) < 1e-8 and rSlow.snap.comps.white == 0.5)
	check("Mortal Strike increases the advantage of the slower weapon",
		slowMS.gain.total - fastMS.gain.total > rSlow.gain.total - rFast.gain.total)
	GL.cdb.spec, GL.cdb.mode = "FURY", "level"
	talents(nil)
	local plain = rate(slow).gain.cycle0
	talents({ Enrage = 5 })
	local angry = rate(slow).gain.cycle0
	check("Enrage shortens solo fights and accounts for time before the first hit",
		angry.fight < plain.fight and angry.dps < plain.dps * 1.25)
	GL.cdb.mode = "endgame"
	local raid = rate(slow).gain.total
	talents(nil)
	check("Fury attacking from behind gets no Enrage from boss swings", raid == rate(slow).gain.total)
	GL.cdb.spec = "ARMS"
end
-- weapon skill counts for its own weapon type only
local axeSkill = neck("n-axes", {}, { "Equip: Increased Two-Handed Axes +5." })
local swordSkill = neck("n-swords", {}, { "Equip: Increased Two-Handed Swords +5." })
check("weapon skill is read per weapon type", GL.Items.Get(axeSkill).stats.WSKILL_1 == 5 and not GL.Items.Get(axeSkill).effect)
check("arms 60: +5 two-handed axes helps with an axe", rate(axeSkill).gain.total > 1, pct(rate(axeSkill)))
check("arms 60: +5 two-handed swords does nothing with an axe", math.abs(rate(swordSkill).gain.total) < 0.01, pct(rate(swordSkill)))
check("+1 Weapon Damage is read", GL.Items.Get(neck("n-wdmg", {}, { "Equip: +1 Weapon Damage." })).stats.WDMG == 1)
GL.cdb.mode = nil

-- Retribution: Champion of the Light turns Intellect into spell damage
T.Reset({ level = 40, class = "PALADIN", className = "Paladin", stats = { 120, 60, 110, 90, 70 }, hp = 2200, mana = 2000, ap = 400, spAll = 40, crit = 8, scrit = 6, armor = 2500, regen = 10 })
GL.cdb.spec = "RET"
T.equipped[16] = T.Item("2h-ret40", { name = "2H", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 } })
local intNeck = neck("n-int", { ITEM_MOD_INTELLECT_SHORT = 10 })
local plainInt = rate(intNeck).gain.total
talents({ ["Champion of the Light"] = 5 })
local cotlInt = rate(intNeck).gain.total
check("ret 40: Champion of the Light 5/5 makes Intellect worth much more", cotlInt > plainInt * 2, ("%.2f%% -> %.2f%%"):format(plainInt, cotlInt))
check("talents are read by name", (GL.Character:Get().talents["Champion of the Light"] or 0) == 5)
talents(nil)

-- feral: the paw hits with the weapon's dps, and Cat Form turns Agility into attack power
T.Reset({ level = 40, class = "DRUID", className = "Druid", stats = { 80, 110, 100, 80, 70 }, hp = 2000, mana = 1500, ap = 500, crit = 12, armor = 1800, regen = 8 })
GL.cdb.spec = "CAT"
T.equipped[16] = T.Item("staff-old", { name = "Staff", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 30 } })
local staff = T.Item("staff-new", { name = "Staff", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 38 } })
check("cat 40: a better staff is an upgrade in form", rate(staff).gain.total > 2, pct(rate(staff)))
local agiN, strN = neck("n-agi", { ITEM_MOD_AGILITY_SHORT = 10 }), neck("n-str", { ITEM_MOD_STRENGTH_SHORT = 10 })
check("cat 40: Agility beats Strength (attack power and crit)", rate(agiN).gain.total > rate(strN).gain.total, pct(rate(agiN)) .. " vs " .. pct(rate(strN)))

-- demonology: the demon grows with spell damage, more with Demonic Brand; Fire counts (Searing Pain, Immolate)
T.Reset({ level = 39, class = "WARLOCK", className = "Warlock", stats = { 35, 40, 95, 130, 120 }, hp = 1600, mana = 2200, spAll = 60, scrit = 6, armor = 450, regen = 15 })
GL.cdb.spec = "DEMO"
GL.Character:Invalidate(); GL.Compare:ClearCache()
local s39 = GL.Character:Get()
local x0 = GL.Model.Calibrate(s39).x0
local ctx = GL.Model.Context(s39)
local xMore = GL.Model.Apply(s39, x0, { { stats = { SP = 50 } } }, {})
check("demo: the demon gains from spell damage", GL.Model.PetDPS(s39, xMore, ctx) > GL.Model.PetDPS(s39, x0, ctx))
local spN = neck("n-sp", { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 10 })
local noBrand = rate(spN).gain.total
talents({ ["Demonic Brand"] = 3 })
local withBrand = rate(spN).gain.total
check("demo: Demonic Brand makes spell damage worth more", withBrand > noBrand, ("%.2f%% -> %.2f%%"):format(noBrand, withBrand))
talents(nil)
local fireN = neck("n-fire", {}, { "Equip: Increases damage done by Fire spells and effects by up to 10." })
local shadowN2 = neck("n-shadow", {}, { "Equip: Increases damage done by Shadow spells and effects by up to 10." })
check("demo: Fire damage counts (Searing Pain, Immolate)", rate(fireN).gain.total > 0.2 * rate(shadowN2).gain.total, pct(rate(fireN)) .. " vs " .. pct(rate(shadowN2)))
check("demo: Shadow damage beats Fire (Shadow Bolt, Corruption, Bane of Agony)", rate(shadowN2).gain.total > rate(fireN).gain.total)

-- damage over time: Corruption, Bane of Agony and Immolate go on each mob before Shadow Bolt, each counting the
-- ticks before the mob dies
GL.Character:Invalidate(); GL.Compare:ClearCache()
local sDot = GL.Character:Get()
GL.Model.Calibrate(sDot)
local function dotDamage(rot)
	local d = 0
	for _, t in ipairs(rot.terms) do d = d + t.base end
	return d
end
-- the filler's two schools (Shadow Bolt, Searing Pain) and three dots
check("demo 39: three dots before Shadow Bolt", #sDot.rot.terms == 5, #sDot.rot.terms .. " terms")
check("demo 39: dots do more per second of casting than Shadow Bolt alone",
	dotDamage(sDot.rot) > 1.3 * GL.Model.SpellRank("Shadow Bolt", 39) / 3, ("%.1f"):format(dotDamage(sDot.rot)))
check("demo 39: a mob that dies sooner gets fewer ticks", dotDamage(GL.Model.Rotation(sDot, 8)) < dotDamage(GL.Model.Rotation(sDot, 40)))
check("demo 39: the fight length settles near the kill cycle's", math.abs(sDot.rot.fight - GL.Model.LevelCycle(sDot, sDot.calib.x0, sDot.base).fight) < 2,
	("%.1f s"):format(sDot.rot.fight))
GL.cdb.spec = "AFFLI"
GL.Character:Invalidate(); GL.Compare:ClearCache()
local rotAffli = GL.Model.Rotation(GL.Character:Get(), 30)
local nAffli = #rotAffli.terms
talents({ ["Siphon Life"] = 1 })
GL.Character:Invalidate(); GL.Compare:ClearCache()
check("affliction 39: Siphon Life only with the talent", #GL.Model.Rotation(GL.Character:Get(), 30).terms == nAffli + 1)
talents({ ["Improved Corruption"] = 5 })
GL.Character:Invalidate(); GL.Compare:ClearCache()
check("affliction 39: Improved Corruption leaves more time to cast", dotDamage(GL.Model.Rotation(GL.Character:Get(), 30)) > dotDamage(rotAffli))
talents(nil)
GL.cdb.spec = "DEMO"
-- the staff from the screenshot: +36 spell damage and 9 Spirit for +34 Shadow and +34 Fire is a small upgrade
T.equipped[16] = T.Item("soranruk", { name = "Staff of Soran'ruk", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 15.7, ITEM_MOD_STAMINA_SHORT = 14 },
	lines = { "Equip: Increases damage done by Fire spells and effects by up to 34.", "Equip: Increases damage done by Shadow spells and effects by up to 34." } })
local channeler = T.Item("channeler", { name = "Spiritchaser Staff", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10,
	stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25, ITEM_MOD_STAMINA_SHORT = 14, ITEM_MOD_SPIRIT_SHORT = 9 },
	lines = { "Equip: Increases damage and healing done by magical spells and effects by up to 36." } })
local rc = rate(channeler)
check("demo 39: +2 spell damage and 9 Spirit over Soran'ruk is a small upgrade", rc.gain.total > 0 and rc.gain.total < 2, pct(rc))

-- hunter pets take your crit, and a hawk takes the main hand's dps
T.Reset({ level = 40, class = "HUNTER", className = "Hunter", stats = { 60, 140, 100, 70, 60 }, hp = 2000, mana = 1500, ap = 300, rap = 500, crit = 10, armor = 1500, regen = 8 })
GL.cdb.spec = "BM"
GL.Character:Invalidate(); GL.Compare:ClearCache()
local sh = GL.Character:Get()
local xh0 = GL.Model.Calibrate(sh).x0
local ctxh = GL.Model.Context(sh)
check("hunter: the pet gains from your crit", GL.Model.PetDPS(sh, GL.Model.Apply(sh, xh0, { { stats = { CRIT = 3 } } }, {}), ctxh) > GL.Model.PetDPS(sh, xh0, ctxh))

do
	local function pet(stats)
		return GL.Model.PetDPS(sh, GL.Model.Apply(sh, xh0, { { stats = stats } }, {}), ctxh)
	end
	local ranged = GL.Items.Get(neck("ranged-hit", { ITEM_MOD_HIT_RANGED_RATING_SHORT = 10 }))
	local melee = GL.Items.Get(neck("melee-hit", { ITEM_MOD_HIT_MELEE_RATING_SHORT = 10 }))
	check("hunter: only ranged and shared hit reach the pet", pet(ranged.stats) == pet({ HIT = 1 })
		and pet(ranged.stats) > pet({}) and pet(melee.stats) == pet({}))
	local _, mob = GL.Model.Creature(40)
	check("December creature damage is included once", math.abs(mob - 39.1027) < 0.0001
		and GL.Model.HitSize({ attacker = 40 }) == 2 * mob)
	check("vendor rates use rounded game values", GL.LevelingData.food[1][2] == 4.2 and GL.LevelingData.drink[1][2] == 10.6)
	local hunter = { level = 40, class = "HUNTER", conv = {} }
	local x = { HIT = 5, EXP = 5, RAP = 560, mh = { dps = 10 } }
	local base = GL.Model.PetDPS(hunter, x, ctxh)
	check("pet swings use current creature damage and the pet scaling aura", math.abs(base - (1.25 * mob + 4) * 0.83) < 0.001)
	hunter.conv.hawk = true
	local hawks = GL.Model.PetDPS(hunter, x, ctxh) - base
	check("hawks: ranged AP plus main hand, separate from the pet scaling aura",
		math.abs(hawks - 3 * (0.125 * mob + 5) / (1.20 * 1.02)) < 0.001)
end

do
	local s = { level = 40, mode = "level", spec = { filler = "Lightning Bolt", comps = { level = { spell = 1 } } } }
	local before = GL.Model.Rotation(s, 20)
	s.talents = { ["Call of Thunder"] = 1 }
	check("Call of Thunder halves Lightning Bolt mana", GL.Model.Rotation(s, 20).mana == before.mana / 2)
	s.spec.filler = "Mind Flay"
	local base = GL.Model.Rotation(s, 20).terms[1]
	for rank, ramp in ipairs({ 1.18, 1.25 }) do
		s.talents = { ["Improved Mind Flay"] = rank }
		local term = GL.Model.Rotation(s, 20).terms[1]
		local expected = (1 + ramp + ramp ^ 2) / 3
		check("Improved Mind Flay rank " .. rank .. " scales all three ticks",
			math.abs(term.base / base.base - expected) < 0.0001 and math.abs(term.coef / base.coef - expected) < 0.0001)
	end
end

-- spell penetration: bonus damage even against mobs with no resistance
T.Reset({ level = 40, class = "MAGE", className = "Mage", stats = { 30, 35, 80, 160, 120 }, hp = 1500, mana = 3000, spAll = 60, scrit = 8, armor = 400, regen = 14 })
GL.cdb.spec = "FIRE"
local pen = neck("n-pen", {}, { "Equip: Your spells pierce 10 Magical Resistance." })
check("spell penetration is read, not an effect", GL.Items.Get(pen).stats.SPEN == 10 and not GL.Items.Get(pen).effect)
check("fire mage 40: 10 spell penetration is an upgrade", rate(pen).gain.total > 0.5, pct(rate(pen)))
-- wands roll the ranged table: spell hit does not help them
GL.Character:Invalidate(); GL.Compare:ClearCache()
local sm = GL.Character:Get()
local xm0 = GL.Model.Calibrate(sm).x0
local wandX = GL.Model.Apply(sm, xm0, nil, nil, { ranged = { dps = 30, speed = 1.5, sub = 19, kind = "ranged" } })
local p1 = GL.Model.Parts(sm, wandX, GL.Model.Context(sm)).wand
local p2 = GL.Model.Parts(sm, GL.Model.Apply(sm, wandX, { { stats = { SHIT = 3 } } }, {}), GL.Model.Context(sm)).wand
check("wands: spell hit does not change wand damage", math.abs(p1 - p2) < 1e-9)
-- arcane mages cast Arcane Wrath from level 25: arcane damage beats frost damage
GL.cdb.spec = "ARCANE"
local arcN = neck("n-arc", {}, { "Equip: Increases damage done by Arcane spells and effects by up to 10." })
local frostN = neck("n-frost", {}, { "Equip: Increases damage done by Frost spells and effects by up to 10." })
check("arcane mage 40: Arcane Wrath, arcane damage beats frost damage", rate(arcN).gain.total > 2 * math.max(0, rate(frostN).gain.total), pct(rate(arcN)) .. " vs " .. pct(rate(frostN)))
do
	local plain = rate(pen)
	check("December mage ranks use current base damage", GL.Model.SpellRank("Fireball", 60) == 510
		and GL.Model.SpellRank("Arcane Wrath", 60) == 537)
	talents({ ["Arcane Subtlety"] = 2 })
	local subtle = rate(pen)
	check("Arcane Subtlety adds 15 penetration before the item", subtle.gain.total < plain.gain.total
		and math.abs(subtle.snap.calib.parts0.spell / plain.snap.calib.parts0.spell - 1 - GL.Model.PenBonus(15, 40)) < 1e-8)
	local old = UnitRace
	UnitRace = function() return "Gnom", "Gnome" end
	local gnome = rate(pen)
	UnitRace = old
	check("Eureka raises Arcane Wrath damage and lowers mana use",
		gnome.snap.calib.parts0.spell > subtle.snap.calib.parts0.spell and gnome.snap.rot.mana < subtle.snap.rot.mana)
	talents(nil)
	check("Arcane Wrath gains damage from maximum mana", rate(neck("n-mana", { ITEM_MOD_MANA_SHORT = 200 })).gain.dmg > 0)
end

do
	local M = GL.Model
	local function healer(class, key, t)
		T.Reset({ level = 60, class = class, className = CLASSNAMES[class], stats = { 80, 90, 120, 230, 180 },
			hp = 3000, mana = 5500, regen = 30, regenIC = 10, heal = 300, scrit = 10, armor = 3000 })
		GL.cdb.spec, GL.cdb.mode = key, "endgame"
		talents(t)
		return rate(main[4]).snap
	end
	local crit = neck("n-crit-heal", { ITEM_MOD_CRIT_SPELL_RATING_SHORT = 14 })
	local mp5 = neck("n-mp5-heal", { ITEM_MOD_MANA_REGENERATION_SHORT = 3 })
	healer("PALADIN", "HOLY")
	local plain = rate(crit).gain
	local si, traits = C_SpecializationInfo, C_Traits
	C_SpecializationInfo = { GetCombatConfigIDForSpecGroup = function() return 1 end }
	C_Traits = {
		GetConfigInfo = function() return { treeIDs = { 1 } } end, GetTreeNodes = function() return { 1 } end,
		GetNodeInfo = function() return { activeRank = 5, entryIDs = { 1 } } end,
		GetEntryInfo = function() return { definitionID = 134824 } end,
		GetDefinitionInfo = function() return { spellID = 20210, overrideName = "Illumination (localized)" } end,
	}
	local localized = rate(crit).gain
	C_SpecializationInfo, C_Traits = si, traits
	talents({ Illumination = 5 })
	local refund, regen = rate(crit).gain, rate(mp5).gain
	check("Illumination uses the same rank on localized clients", localized.sus == refund.sus)
	check("Illumination refunds 70% of base mana on critical heals",
		math.abs(refund.sus - (0.93 / 0.923 - 1) * 100) < 1e-8 and plain.sus == 0)
	check("Holy 60: 1% spell crit overtakes 3 mp5 with Illumination", plain.total < regen.total and refund.total > regen.total)
	local shock = healer("PALADIN", "HOLY", { ["Holy Shock"] = 1, ["Oath of Light"] = 1 })
	local light, _, cast, c = M.SpellRank("Holy Light", 60)
	local hps = ((768 + 600 + 0.429 * 300) / 10 + 0.85 * (light + 600 + c * 300) / cast) * 1.05
	check("Holy Shock and Holy Light both get Oath of Light", math.abs(shock.calib.parts0.heal - hps) < 1e-6)
	talents({ ["Holy Shock"] = 1, ["Infusion of Light"] = 2 })
	check("Infusion makes crit speed up Holy Light", rate(crit).gain.heal > plain.heal)
	local disc = healer("PRIEST", "DISC", { Penance = 1, ["Soul Warding"] = 1 })
	local heal, price, seconds, k = M.SpellRank("Greater Heal", 60)
	local left = 1 - 2 / 12 - 1.5 / 15
	local direct = (850 + 0.19 * 300) * 3 / 12 + left * (heal + k * 300) / seconds
	check("Penance heals three times and shields absorb without critting",
		math.abs(disc.calib.parts0.heal - direct * 1.05 - (928 + 30) / 15) < 1e-6)
	local spent = 385 / 12 + 500 / 15 + left * price / seconds
	check("Soul Warding saves 60% of only the shield cost", math.abs(disc.base.sus - 7300 * spent / (spent - 300 / 15)) < 1e-6)
	local shaman = healer("SHAMAN", "RESTO", { Riptide = 1, Purification = 5, ["Tidal Focus"] = 5, ["Mana Tide Totem"] = 1 })
	local wave, _, duration, coeff = M.SpellRank("Healing Wave", 60)
	local burst = 6 * (161 + 0.2 * 300) + 1.5 * (506 + 0.714 * 300) * 1.05
	local filler = (wave + coeff * 300) * 1.05 / (duration - 0.5)
	check("Riptide gets six ticks and boosts Chain Heal every eight seconds",
		math.abs(shaman.calib.parts0.heal - (burst + 4.5 * filler) / 8) < 1e-6)
	check("Tidal Focus and one net Mana Tide per raid fight", math.abs(shaman.base.sus - (7300 + 4 * 363 - 60) / 0.9) < 1e-6)
	check("talented spells respect their first rank", not M.SpellRank("Penance", 29) and not M.SpellRank("Riptide", 39)
		and not M.SpellRank("Holy Shock", 29))
	talents(nil)
end

-- endgame tanks: defense also lowers a boss's crits
T.Reset({ level = 60, class = "WARRIOR", className = "Warrior", stats = { 200, 100, 300, 30, 60 }, hp = 6000, ap = 600, crit = 8, armor = 8000, dodge = 10, parry = 10, block = 10, blockval = 100 })
GL.cdb.spec, GL.cdb.mode = "PROT", "endgame"
GL.Character:Invalidate(); GL.Compare:ClearCache()
local st60 = GL.Character:Get()
local xt0 = GL.Model.Calibrate(st60).x0
local ctxT = GL.Model.Context(st60)
local defX = GL.Model.Apply(st60, xt0, { { stats = { DEF = 20 } } }, {})
local ctxL = { d = 0, front = true, attacker = 60 }
check("prot 60: defense lowers boss crits on top of avoidance",
	GL.Model.Survival(st60, defX, ctxT) / GL.Model.Survival(st60, xt0, ctxT) > GL.Model.Survival(st60, defX, ctxL) / GL.Model.Survival(st60, xt0, ctxL) + 0.001)
GL.cdb.mode = nil

do
	local M = GL.Model
	local function sword(id, enchant, speed, str)
		return T.Item("item:" .. id .. ":" .. (enchant or "") .. ":", {
			name = "Sword", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7,
			stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20, ITEM_MOD_STRENGTH_SHORT = str },
			lines = { { leftText = "", rightText = "Speed " .. (speed or "2.00") } },
		})
	end
	local bare, fiery, crusader = sword(2208), sword(2208, 803), sword(2208, 1900)
	local function warrior(main, off, mode)
		T.Reset({ level = 35, class = "WARRIOR", className = "Warrior", stats = { 90, 60, 80, 30, 40 },
			ap = 200, armor = 1200, hp = 1400, dw = off ~= nil })
		T.equipped[16], T.equipped[17] = main, off
		GL.cdb.spec, GL.cdb.mode = "ARMS", mode or "level"
		GL.Character:Invalidate()
		return GL.Character:Get()
	end
	warrior(bare)
	local fire = rate(fiery)
	local extra = fire.gain.cycle.dps - fire.gain.cycle0.dps
	check("Fiery Weapon adds 40 damage at 6 PPM on 85% landed swings", math.abs(extra - 3.4) < 1e-8)
	check("the breakdown names the proc separately", GL.Compare.Contributions(fire)[1].key == "PROCS")
	warrior(fiery)
	local lost = rate(bare)
	check("losing an equipped enchant reverses the DPS change", math.abs(lost.gain.cycle0.dps - lost.gain.cycle.dps - extra) < 1e-8)
	check("the same proc is neutral on both sides", math.abs(rate(fiery).gain.cycle.dps - fire.gain.cycle.dps) < 1e-8)
	local damage = GL.Items.Get(sword(2208, 805))
	check("flat damage stays on the enchanted hand", damage.stats.DPS == 22 and not damage.stats.WDMG
		and GL.Items.Get(bare).stats.DPS == 20 and damage.displayName:find("+4", 1, true))
	check("feral flat damage uses paw speed", GL.Character.Weapon(damage, 1).dps == 24
		and GL.Character.Weapon(damage, 2.5).dps == 21.6)
	sword(990001, nil, nil, 5)
	check("the client's enchanted strength is counted once", GL.Items.Get(sword(990001, 2563, nil, 20)).stats.STR == 20)
	warrior(bare)
	local unknown = rate(sword(2208, 7940))
	check("unknown enchants are flagged without an invented bonus", GL.Compare.EffectNote(unknown) and math.abs(unknown.gain.total) < 1e-8)
	local frost, winter = GL.Items.Get(sword(3854)), GL.Items.Get(sword(10623))
	check("a shared spell cannot lend its rate to another weapon", frost.unrated and not frost.proc
		and winter.proc.damage == 50 and winter.proc.ppm == 3 and winter.unrated)
	local dagger = rate(sword(6660))
	check("Julie's Dagger saves health without changing damage", dagger.gain.cycle.hpLost < dagger.gain.cycle0.hpLost
		and math.abs(dagger.gain.dmg) < 1e-8 and dagger.gain.total > 0)
	local blade = rate(sword(1982, 803))
	check("a weapon and its enchant can both proc", math.abs(blade.gain.cycle.dps - blade.gain.cycle0.dps
		- extra - 231 * 1.95 * 0.85 / 60) < 1e-8)
	local dot = rate(sword(809)).gain
	local dotDPS = dot.cycle.dps - dot.cycle0.dps
	check("a refreshed bleed cannot deal five full ticks on every proc", dotDPS > 0 and dotDPS < 31 * 5 * 0.85 / 60)
	check("Thrash Blade's extra attack helps", rate(sword(17705)).gain.total > 0)
	local s = warrior(crusader)
	local x = M.Calibrate(s).x0
	local short = s.base.buffed.STR - x.STR
	check("Crusader heals and grants temporary strength", s.base.procHPS > 0 and short > 0 and short < 100 and rate(bare).gain.total < 0)
	s = warrior(crusader, nil, "endgame")
	x = M.Calibrate(s).x0
	check("Crusader has more uptime over a boss fight", s.base.buffed.STR - x.STR > short and rate(bare).gain.total < 0)
	s = warrior(fiery, sword(990002, 803, "1.50"))
	x = M.Calibrate(s).x0
	check("dual wield applies its miss penalty to both proc rolls", math.abs(s.base.procDPS - 2 * 4 * 0.66) < 1e-8)
	local faster = M.Apply(s, x, { { stats = { HASTE = 10 } } })
	check("haste increases landed swings, not the chance per swing", math.abs(M.Evaluate(s, faster).procDPS - s.base.procDPS * 1.1) < 1e-8)
	local unique = GL.Items.Get(sword(990003))
	unique.unique = true
	check("enchant variants cannot bypass unique-equipped", not GL.Compare:RatePair(unique, GL.Items.Get(sword(990003, 803)), s))
	local pair = GL.Compare:RatePair(GL.Items.Get(bare), GL.Items.Get(fiery), s)
	check("swapping two hands only loses one enchant", math.abs(pair.gain.cycle0.dps - pair.gain.cycle.dps - 4 * 0.66) < 1e-8)
	T.Reset({ level = 35, class = "MAGE", className = "Mage", stats = { 30, 35, 80, 110, 105 },
		hp = 1300, mana = 1800, armor = 420 })
	GL.cdb.spec, GL.cdb.mode = "FROST", "level"
	T.equipped[16] = bare
	check("casting spells never rolls an idle sword", math.abs(rate(fiery).gain.total) < 1e-8)
	local function wand(id)
		return T.Item("item:" .. id .. ":", { name = "Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2,
			subclassID = 19, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 } })
	end
	T.equipped[18] = wand(990004)
	local shot = rate(wand(5243)).gain
	check("Firebelcher rolls only during wand time", math.abs(shot.cycle.dps - shot.cycle0.dps - 28 * 4.05 / 60 * 0.95 * 0.1) < 1e-8)
	check("Mana Channeling reduces mana spent per kill", rate(wand(18483)).gain.cycle.manaSpent < shot.cycle0.manaSpent)
	GL.cdb.mode = "endgame"
	check("a raid mage never rolls a wand proc", math.abs(rate(wand(5243)).gain.total) < 1e-8)
	T.Reset({ level = 60, class = "HUNTER", className = "Hunter", stats = { 90, 150, 100, 50, 60 },
		ap = 260, rap = 400, armor = 1700, hp = 2400, mana = 2200 })
	GL.cdb.spec = "BM"
	T.equipped[18] = T.Item("item:990005::", { name = "Bow", equipLoc = "INVTYPE_RANGED", classID = 2, subclassID = 2,
		stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 } })
	local scope = rate(T.Item("item:990005:8720:", T.items[T.equipped[18]]))
	check("a crit scope improves the hunter's ranged attacks", scope.item.stats.RCRIT == 2 and not scope.item.stats.CRIT and scope.gain.total > 0)
end

-- Hold base weapon stats fixed so each measured effect can be tested independently of gear requirements.
do
	local M, tested = GL.Model, 0
	T.Reset({ level = 35, class = "PALADIN", className = "Paladin", stats = { 90, 60, 80, 60, 40 },
		ap = 200, armor = 1200, hp = 1400, mana = 1200, parry = 5 })
	GL.cdb.spec = "RET"
	for _, mode in ipairs({ "level", "endgame" }) do
		GL.cdb.mode = mode
		local s = GL.Character:Build()
		s.mh = { speed = 2, dps = 20, sub = 7 }
		local x0 = M.Calibrate(s).x0
		for id, proc in pairs(GL.WeaponProcs) do
			local w = { speed = 2, dps = 20, sub = 7, proc = proc }
			local x = M.Apply(s, x0, {}, {}, { mh = w })
			local n, g = M.Evaluate(s, x), M.Gain(s, x)
			assert(proc.ppm > 0 and not GL.UnknownProcs[id] and g.total >= -1e-8 and g.total < math.huge, id)
			if proc.damage or proc.dot or proc.swings then assert(n.procDPS > 0, id) end
			if proc.heal or proc.hot then assert(n.procHPS > 0, id) end
			if proc.buff or proc.mana then assert(n.buffed, id) end
			assert(math.abs(M.Gain(s, x, true).total) < 1e-8, id)
			tested = tested + 1
		end
	end
	check("every measured proc in both modes", tested > 0, tested .. " cases")
end

print(("%d checks, %d failed"):format(n, fails))
os.exit(fails == 0 and 0 or 1)
