-- Results.lua: group, filter and sort upgrades and rate the combined loadout.
local _, GL = ...
local Scanner = GL.Scanner

-- Upgrade groups, in equipment order.
Scanner.GROUPS = {
	{ key = "HEAD", label = "Head", slots = { 1 } }, { key = "NECK", label = "Neck", slots = { 2 } },
	{ key = "SHOULDER", label = "Shoulder", slots = { 3 } }, { key = "BACK", label = "Back", slots = { 15 } },
	{ key = "CHEST", label = "Chest", slots = { 5 } }, { key = "WRIST", label = "Wrist", slots = { 9 } },
	{ key = "HANDS", label = "Hands", slots = { 10 } }, { key = "WAIST", label = "Waist", slots = { 6 } },
	{ key = "LEGS", label = "Legs", slots = { 7 } }, { key = "FEET", label = "Feet", slots = { 8 } },
	{ key = "RING", label = "Ring", slots = { 11, 12 } }, { key = "TRINKET", label = "Trinket", slots = { 13, 14 } },
	{ key = "MAINHAND", label = "Main Hand", slots = { 16 } }, { key = "OFFHAND", label = "Off Hand", slots = { 17 } },
	{ key = "RANGED", label = "Ranged", slots = { 18 } },
}
local GROUP_OF = {}
for _, g in ipairs(Scanner.GROUPS) do for _, s in ipairs(g.slots) do GROUP_OF[s] = g.key end end
Scanner.GROUP_OF = GROUP_OF

Scanner.results = nil -- [groupKey] = { entries sorted best first }

-- Value of an entry: percent per gold. Gear that needs a few more levels goes after what you can wear now.
local function Better(order)
	return function(a, b)
		if a.later ~= b.later then return not a.later end
		if order == "gain" then
			-- upgrades in the same 0.05 % step count as equal: the cheaper one first (steps, not "within 0.05 % of
			-- each other", so the order stays consistent and table.sort can't fail)
			local sa, sb = math.floor(a.gain * 20 + 0.5), math.floor(b.gain * 20 + 0.5)
			if sa ~= sb then return sa > sb end
			return a.price < b.price
		end
		if a.perGold ~= b.perGold then return a.perGold > b.perGold end
		return a.gain > b.gain
	end
end
Scanner.Better = Better

-- Every upgrade the slot list shows, worn together: { n, gain, price }. The model rates them as one set, so
-- the gain is not a sum. Gear that needs a higher level is left out; where two compete for the same hand
-- (a two-hander and an off hand), the bigger gain stays.
function Scanner:Total()
	local res = self.results
	if not res then return nil end
	local entries = {}
	for _, g in ipairs(Scanner.GROUPS) do
		local e = res[g.key] and res[g.key][1]
		if e and not e.later then entries[#entries + 1] = e end
	end
	if #entries == 0 then return { n = 0 } end
	table.sort(entries, function(a, b) return a.gain > b.gain end)
	local s = entries[1].res.snap
	local add, remove, weapons, used, price, n = {}, {}, {}, {}, 0, 0
	for _, e in ipairs(entries) do
		local r = e.res
		local with = r.with or { e.item }
		local clash = false
		for _, it in ipairs(r.replaced or {}) do if used[it] then clash = true end end
		for _, it in ipairs(with) do if used[it] then clash = true end end
		for k in pairs(r.weapons or {}) do if weapons[k] ~= nil then clash = true end end
		if not clash then
			for _, it in ipairs(r.replaced or {}) do used[it] = true; remove[#remove + 1] = it end
			for _, it in ipairs(with) do used[it] = true; add[#add + 1] = it end
			for k, v in pairs(r.weapons or {}) do weapons[k] = v end
			price, n = price + e.price, n + 1
		end
	end
	local Model = GL.Model
	local x = Model.Apply(s, Model.Calibrate(s).x0, add, remove, next(weapons) and weapons or nil)
	return { n = n, gain = Model.Gain(s, x).total, price = price }
end

function Scanner:Sort()
	if self.all and self.pairOrder ~= GL.db.order then return self:Split() end
	if not self.results then self.total = nil return end
	local cmp = Better(GL.db.order == "gain" and "gain" or "value")
	for _, list in pairs(self.results) do table.sort(list, cmp) end
	self.total = self:Total()
	GL:Fire("GL_RESULTS")
end

-- Splits the rated upgrades by your max price: within it they make the list; above it they only fill slots
-- with nothing within it, cheapest first. A new limit needs no new rating.
function Scanner:Split(paired)
	if not self.all then return end
	local maxPrice = GL.db.maxPrice
	local out, above = {}, {}
	for g, list in pairs(self.all) do
		for _, e in ipairs(list) do
			local into = e.price <= maxPrice and out or above
			into[g] = into[g] or {}
			into[g][#into[g] + 1] = e
		end
	end
	paired = paired or self:PairHands(maxPrice)
	for into, list in pairs({ [out] = paired.within, [above] = paired.above }) do
		for _, e in ipairs(list) do
			into.MAINHAND = into.MAINHAND or {}
			into.MAINHAND[#into.MAINHAND + 1] = e
		end
	end
	for g in pairs(above) do if out[g] then above[g] = nil end end
	for _, list in pairs(above) do
		table.sort(list, function(a, b)
			if a.later ~= b.later then return not a.later end
			if a.price ~= b.price then return a.price < b.price end
			return a.gain > b.gain
		end)
	end
	self.results, self.above, self.pairOrder = out, above, GL.db.order
	self:Sort()
end

-- The max price changed: split again when the last rating still holds, else rate.
function Scanner:SetMaxPrice()
	if self.all and not self.stale and self.state ~= "rating" and self.state ~= "loading" then self:Split() else self:Rate() end
end
