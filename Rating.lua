-- Rating.lua: rate scanned items in batches and retry missing item data.
local _, GL = ...
local Scanner = GL.Scanner

local SetState = Scanner.SetState
local ratingRun = 0

-- /ub why: what the last rating did with the scanned items
function Scanner:Explain()
	local st = self.lastStats
	if not st then return GL:Print("No rating yet. Scan the Auction House first.") end
	local unusable, parts = 0, {}
	for reason, n in pairs(st.unusable) do unusable = unusable + n; parts[#parts + 1] = ("%s %d"):format(reason, n) end
	GL:Print(("%d items under your max price: %d upgrades, %d below %s, %d can't be used (%s), %d still loading."):format(
		st.priced, st.upgrades, st.small, GL.Pct(GL.db.minGain), unusable, table.concat(parts, ", "), st.missing))
	table.sort(st.near, function(a, b) return a.gain > b.gain end)
	for k = 1, math.min(5, #st.near) do GL:Print(("  %s %s"):format(st.near[k].link, GL.Pct(st.near[k].gain))) end
end

-- stops a rating that is still running (its results would belong to another character)
function Scanner:CancelRating()
	if self.hands then self.hands.job = nil end
	ratingRun = ratingRun + 1
	if self.state == "rating" or self.state == "loading" then self.state = "idle" end
end

-- Rates every scanned item against your gear, a slice per frame. Runs again after gear changes.
function Scanner:Rate()
	-- a scan in progress rates when it is done; starting now would make it miss its answer
	if self.state == "waiting" or self.state == "reading" then self.rateAfter = true return end
	self.rateAfter = false
	-- only for the open window: a saved scan holds thousands of items, and gear changes all the time while
	-- you level (loot, durability). The window rates when it opens.
	local f = _G.UpgradeBrokerFrame
	if not (f and f:IsVisible()) then self.stale = true return end
	self.stale = false
	local data = self:Data()
	ratingRun = ratingRun + 1
	local run = ratingRun
	self.all = nil
	if not data then self.results = nil GL:Fire("GL_RESULTS") return end
	local who = GL.Character:Viewed()
	-- the gear to compare with is still loading: wait for it instead of rating against half of it
	if who and who.incomplete then
		self.results = nil
		SetState("loading")
		self.loadTries = (self.loadTries or 0) + 1
		if self.loadTries <= 20 then
			C_Timer.After(1.5, function() if run == ratingRun then GL.Character:Invalidate(); self:Rate() end end)
		else
			-- give up for now; the next change (item loaded, gear, a click) tries again
			self.loadTries, self.loadFailed = 0, who.altName or UnitName("player")
			SetState("idle")
			GL:Fire("GL_RESULTS")
		end
		return
	end
	self.loadTries, self.loadFailed = 0, nil
	local keys = {}
	for key in pairs(data.items) do keys[#keys + 1] = key end
	local total = #keys
	-- queue: items to rate now; waitingFor: those the game is still loading, by item ID
	local all, queue, qi, waitingFor, nWaiting = {}, keys, 0, {}, 0
	-- one-handers that would replace your two-hander, and off hands for them
	local hands = { snap = who, main = {}, off = {} }
	self.hands = hands
	local maxPrice = GL.db.maxPrice
	local twoHanded = who and who.equipped[16] and who.equipped[16].kind == "2h"
	local stats = { priced = 0, missing = 0, unusable = {}, small = 0, upgrades = 0, near = {} }
	-- false while the game is still loading the item
	local function RateOne(key)
		local entry = data.items[key] -- (gone when it sold meanwhile)
		local price, link
		if entry then price, link = entry:match("^(%d+)|(.+)$") end
		price = tonumber(price)
		if not price then return true end
		-- everything is rated; what costs more than your limit only fills slots that have nothing within it
		local within = price <= maxPrice
		-- gear this character can never wear is left out before its tooltip is read
		local reject = GL.Compare.QuickReject(who, link)
		local res = not reject and GL.Compare:Rate(link, who)
		if not reject and not res then return false end
		if within then stats.priced = stats.priced + 1 end
		if reject then
			if within then stats.unusable[reject] = (stats.unusable[reject] or 0) + 1 end
		elseif not within then
			-- (not counted in /ub why, which is about the items within your limit)
		elseif not res.ok then
			if res.reason ~= "hands" then stats.unusable[res.reason or "?"] = (stats.unusable[res.reason or "?"] or 0) + 1 end
		elseif not GL.Compare.IsUpgrade(res) then
			stats.small = stats.small + 1
			if res.gain and res.gain.total > 0 then
				table.insert(stats.near, { link = link, gain = res.gain.total })
			end
		end
		-- A bag pairing is an alternative to buying both pieces. Keep both options.
		if twoHanded and res and (res.ok or res.reason == "hands") and res.item.kind then
			local it = res.item
			hands.job = nil
			local c = { link = link, key = key, item = it, price = price, later = (it.reqLevel or 0) > who.level }
			if it.kind == "1h" or it.kind == "mh" then table.insert(hands.main, c) end
			if GL.Compare.IsOffHand(who, it) then table.insert(hands.off, c) end
		end
		if res and GL.Compare.IsUpgrade(res) then
			if within then stats.upgrades = stats.upgrades + 1 end
			local g = Scanner.GROUP_OF[res.slot]
			if g then
				all[g] = all[g] or {}
				table.insert(all[g], { link = link, key = key, item = res.item, res = res, price = price,
					gain = res.gain.total, perGold = res.gain.total / math.max(0.01, price / 10000),
					reqLevel = res.item.reqLevel, later = res.reason == "later" })
			end
		end
		return true
	end
	-- one bar for the whole run: the share of items rated so far
	local function Progress() return (total - nWaiting - (#queue - qi)) / math.max(1, total) end
	-- the game says it has loaded an item (or nothing came for a while): rate what waited for it, right away,
	-- before it drops the item again to make room for others
	local stepping, lastArrival, watch, lastSweep = false, GetTime(), 0, math.huge
	local step
	local function Kick()
		if stepping then return end
		stepping = true
		C_Timer.After(0, step)
	end
	local function Watch()
		watch = watch + 1
		local token, since = watch, lastArrival
		C_Timer.After(3, function()
			if run ~= ratingRun or token ~= watch or nWaiting == 0 or stepping then return end
			if lastArrival ~= since then return Watch() end
			-- quiet for a while: look over the rest once (some load without a word); stop when that finds nothing
			if nWaiting >= lastSweep then SetState("idle") return end
			lastSweep = nWaiting
			for _, list in pairs(waitingFor) do for _, k in ipairs(list) do queue[#queue + 1] = k end end
			waitingFor, nWaiting = {}, 0
			Kick()
		end)
	end
	step = function()
		if run ~= ratingRun then return end
		local stop = debugprofilestop() + Scanner.BATCH_MS
		while qi < #queue and debugprofilestop() < stop do
			qi = qi + 1
			local key = queue[qi]
			if not RateOne(key) then
				local id = tonumber(key:match("^(%d+)")) or 0
				waitingFor[id] = waitingFor[id] or {}
				table.insert(waitingFor[id], key)
				nWaiting = nWaiting + 1
			end
		end
		-- then the one-handers for your two-hander, each with an off hand: in slices too
		local paired = qi == #queue and self:PairHands(maxPrice, stop)
		if not paired then
			SetState("rating", Progress())
			C_Timer.After(0, step)
			return
		end
		stepping = false
		queue, qi = {}, 0
		-- what is rated so far shows right away
		self.all = all
		stats.missing = nWaiting
		self.lastStats = stats
		self:Split(paired)
		if nWaiting == 0 then SetState("idle") return end
		SetState("rating", Progress())
		Watch()
	end
	self.current = {
		run = run,
		Arrived = function(id)
			local list = waitingFor[id]
			if not list then return end
			waitingFor[id] = nil
			nWaiting = nWaiting - #list
			lastArrival = GetTime()
			for _, k in ipairs(list) do queue[#queue + 1] = k end
			Kick()
		end,
		-- new auctions (or cheaper ones of a kind already there) join this run
		Add = function(more)
			hands.job = nil
			local gone = {}
			for _, k in ipairs(more) do gone[k] = true end
			-- A queued or loading key already reads the newest price when its turn comes.
			for n = qi + 1, #queue do gone[queue[n]] = nil end
			for _, list in pairs(waitingFor) do
				for _, k in ipairs(list) do gone[k] = nil end
			end
			for _, list in pairs(all) do
				for n = #list, 1, -1 do if gone[list[n].key] then table.remove(list, n) end end
			end
			for _, list in pairs({ hands.main, hands.off }) do
				for n = #list, 1, -1 do if gone[list[n].key] then table.remove(list, n) end end
			end
			for k in pairs(gone) do queue[#queue + 1] = k; total = total + 1 end
			Kick()
		end,
	}
	SetState("rating", 0)
	stepping = true
	step()
end

-- Auctions that joined the scan after its rating: rated into the same list when it is open, else on opening.
function Scanner:RateMore(keys)
	local f = _G.UpgradeBrokerFrame
	if self.current and self.current.run == ratingRun and not self.stale and f and f:IsVisible() then
		self.current.Add(keys)
	else
		self:Rate()
	end
end
GL:On("GL_ITEM_LOADED", function(id)
	if Scanner.current and Scanner.current.run == ratingRun then Scanner.current.Arrived(id) end
end)

GL:On("GL_CHANGED", function() if Scanner:Data() then Scanner:Rate() end end)
GL:On("GL_LOADED", function() C_Timer.After(2, function() if Scanner:Data() then Scanner:Rate() end end) end)

-- gave up waiting for a character's gear: try again once the game delivers items
GL:On("GL_ITEM_LOADED", function()
	if Scanner.loadFailed and Scanner.state == "idle" then
		Scanner.loadFailed = nil
		C_Timer.After(0.5, function() GL.Character:Invalidate(); Scanner:Rate() end)
	end
end)
