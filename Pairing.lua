-- Pairing.lua: compare one-handers and off hands from the auction house.
local _, GL = ...
local Scanner = GL.Scanner

-- Bound the number of full loadout calculations per main hand. Also consider the
-- cheapest and best value off hands, which a shortlist by strength alone misses.
local function Candidates(off, limit)
	local list = {}
	for _, c in ipairs(off) do
		if c.price <= limit then list[#list + 1] = c end
	end
	if #list <= 3 then return list end
	table.sort(list, function(a, b)
		if a.later ~= b.later then return not a.later end
		if a.solo ~= b.solo then return a.solo > b.solo end
		return a.price < b.price
	end)
	local cheapest, value = list[1], list[1]
	for _, c in ipairs(list) do
		if c.later ~= cheapest.later then break end
		if c.price < cheapest.price then cheapest = c end
		if c.solo / c.price > value.solo / value.price then value = c end
	end
	local keep = {}
	for i, c in ipairs(list) do
		if i <= 3 or c == cheapest or c == value then keep[#keep + 1] = c end
	end
	return keep
end

-- Resume at the next calculation, even when a single rating takes the whole frame.
-- An item arrival or a price change discards the cursor. Compare caches completed pairs.
function Scanner:PairHands(maxPrice, stop)
	local h = self.hands
	if not (h and #h.main > 0 and #h.off > 0) then return { within = {}, above = {} } end
	local s, Model = h.snap, GL.Model
	local job = h.job
	if not job or job.limit ~= maxPrice or job.order ~= GL.db.order then
		job = { limit = maxPrice, order = GL.db.order, solo = 1, main = 1, off = 1, within = {}, above = {} }
		h.job = job
	end
	local worked = false
	local function late()
		if not worked then worked = true return false end
		return stop and debugprofilestop() > stop
	end
	local x0 = Model.Calibrate(s).x0
	while job.solo <= #h.off do
		local c = h.off[job.solo]
		if not c.solo then
			if late() then return nil end
			local it = c.item
			local oh = (it.kind == "1h" or it.kind == "ohw") and GL.Character.Weapon(it) or false
			c.solo = Model.Gain(s, Model.Apply(s, x0, { it }, {}, { oh = oh })).total
		end
		job.solo = job.solo + 1
	end
	if not job.any then
		job.any = Candidates(h.off, math.huge)
		job.affordable = Candidates(h.off, maxPrice)
	end
	local better = Scanner.Better(job.order)
	while job.main <= #h.main do
		local m = h.main[job.main]
		local within = m.price <= maxPrice
		local options = within and #job.affordable > 0 and job.affordable or job.any
		while job.off <= #options do
			local o = options[job.off]
			if o.key ~= m.key then
				if late() then return nil end
				local res = GL.Compare:RatePair(m.item, o.item, s)
				if GL.Compare.IsUpgrade(res) then
					local price = m.price + o.price
					local entry = { link = m.link, key = m.key, item = m.item, res = res, price = price,
						gain = res.gain.total, perGold = res.gain.total / math.max(0.01, price / 10000),
						later = m.later or o.later, offLink = o.link, offPrice = o.price,
						reqLevel = math.max(m.item.reqLevel or 0, o.item.reqLevel or 0) }
					if not job.best or better(entry, job.best) then job.best = entry end
				end
			end
			job.off = job.off + 1
		end
		if job.best then
			local into = (within and job.best.offPrice <= maxPrice) and job.within or job.above
			into[#into + 1] = job.best
		end
		job.main, job.off, job.best = job.main + 1, 1, nil
	end
	h.job = nil
	return job
end
