-- Scanner.lua: reads the whole auction house (C_AuctionHouse.ReplicateItems, once per 15 minutes), keeps
-- the cheapest buyout of every piece of gear, and rates it all for the upgrade list.
local _, GL = ...

local Scanner = {}
GL.Scanner = Scanner

local AH = C_AuctionHouse
local COOLDOWN = 15 * 60
-- time per frame for reading and rating: small enough that a 144 Hz frame (7 ms) keeps its pace
Scanner.BATCH_MS = 2

Scanner.state = "idle" -- idle | waiting (for the AH) | reading | rating | loading (gear)
Scanner.progress = 0

local function RealmKey() return GL.RealmKey() end

function Scanner:Data()
	local key = RealmKey()
	return key and GL.db.scans[key]
end

function Scanner:Age()
	local d = self:Data()
	return d and (time() - (d.time or 0)) or nil
end

-- Auctionator's full scan, when it is installed: our Scan button starts that one, so a single scan fills
-- Auctionator's price database and Upgrade Broker's list alike. (Auctionator has no public API for this; its own
-- Scan button calls the same function, and everything here falls back to our own scan.)
local function AuctionatorScanner()
	local ref = _G.Auctionator and Auctionator.State and Auctionator.State.FullScanFrameRef
	if type(ref) == "table" and type(ref.InitiateScan) == "function" then return ref end
end

-- The last full scan by anyone we know of (the server allows one per 15 minutes per character).
local function LastScan()
	local last = GL.db.lastReplicate or 0
	local ref = AuctionatorScanner()
	local theirs = ref and type(ref.state) == "table" and tonumber(ref.state.TimeOfLastReplicateScan)
	return math.max(last, theirs or 0)
end

function Scanner:CanScan()
	if not (AH and AH.ReplicateItems) then return false, "unavailable" end
	if not self.ahOpen then return false, "closed" end
	if self.state ~= "idle" and self.state ~= "loading" then return false, "busy" end
	local last = LastScan()
	if time() - last < COOLDOWN then return false, "cooldown", COOLDOWN - (time() - last) end
	return true
end

-- itemID:suffix:bonus IDs[:eEnchant]. On WoW Forever "of the Whale" and friends are bonus IDs in the link
-- (item:12030::::::::35:1490:::1:12719), so they are part of the key; otherwise every variant of an item would
-- collapse into its cheapest one.
local function KeyOf(link)
	local id, rest = link:match("item:(%d+):([^|]*)")
	if not id then return nil end
	local fields = {}
	for f in (rest .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = f end
	local suffix = fields[6] ~= "" and fields[6] or "0"
	local n = tonumber(fields[12] or "") or 0
	local bonus = {}
	for i = 1, n do bonus[#bonus + 1] = fields[12 + i] or "" end
	local enchant = tonumber(fields[1]) or 0
	return id .. ":" .. suffix .. (n > 0 and (":" .. table.concat(bonus, ".")) or "")
		.. (enchant > 0 and (":e" .. enchant) or "")
end
Scanner.KeyOf = KeyOf

-- the window follows the progress four times a second, not every frame
local lastFire = 0
function Scanner.SetState(state, progress)
	local changed = state ~= Scanner.state
	Scanner.state, Scanner.progress = state, progress or 0
	local now = GetTime()
	if changed or now - lastFire >= 0.25 then
		lastFire = now
		GL:Fire("GL_SCAN_STATE")
	end
end

local SetState = Scanner.SetState
function Scanner:Start()
	local ok, why, left = self:CanScan()
	if not ok then return false, why, left end
	SetState("waiting")
	local ref = AuctionatorScanner()
	local fine = false
	if ref then
		local okCan, can = true, true
		if type(ref.CanInitiate) == "function" then okCan, can = pcall(ref.CanInitiate, ref) end
		if okCan and can then fine = pcall(ref.InitiateScan, ref) end
	end
	if not fine then fine = pcall(AH.ReplicateItems) end
	if not fine then SetState("idle") return false, "error" end
	GL.db.lastReplicate = time()
	-- the answer can take a while; give up after a minute
	C_Timer.After(60, function()
		if Scanner.state == "waiting" then
			SetState("idle")
			if Scanner.rateAfter then Scanner:Rate() end
		end
	end)
	return true
end

-- Reads the replicate list in small slices so the game never stalls. Auctions whose item the game hasn't
-- loaded yet have no link; they join the scan later (ReadLate), so the list shows right after the first pass.
local lastRead -- GetTime() when our last read finished
local readRun = 0
local late -- { run, rows }: auctions still without a link, looked at again while the auction house is open
local ReadLate
local function Read()
	Scanner:CancelRating()
	readRun = readRun + 1
	local run = readRun
	local total = AH.GetNumReplicateItems() or 0
	local player = UnitName("player")
	local best = {}
	local i, later = 0, {}
	late = nil
	SetState("reading", 0)
	local function step()
		-- the auction house closed meanwhile: the list is gone, keep the last complete scan
		if run ~= readRun then return end
		local stop = debugprofilestop() + Scanner.BATCH_MS
		while i < total and debugprofilestop() < stop do
			local row = i
			i = i + 1
			local _, _, count, quality, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID, hasAll = AH.GetReplicateItemInfo(row)
			if buyout and buyout > 0 and (count or 1) == 1 and (quality or 0) >= 1 and owner ~= player and itemID then
				local _, _, _, equipLoc = GL.Items.GetItemInfoInstant(itemID)
				if equipLoc and GL.Items.EQUIP[equipLoc] then
					local link = hasAll and AH.GetReplicateItemLink(row)
					local key = link and KeyOf(link)
					if key then
						if not best[key] or buyout < best[key].price then best[key] = { price = buyout, link = link } end
					else
						later[#later + 1] = row
						if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
					end
				end
			end
		end
		if i < total then
			SetState("reading", i / math.max(1, total))
			C_Timer.After(0, step)
			return
		end
		local items = {}
		for key, e in pairs(best) do items[key] = e.price .. "|" .. e.link end
		GL.db.scans[RealmKey() or "unknown"] = { time = time(), items = items }
		lastRead = GetTime()
		Scanner.lastCount = total
		SetState("idle")
		Scanner:Rate()
		if #later > 0 then
			late = { run = run, rows = later }
			ReadLate()
		end
	end
	step()
end

-- The auctions that had no link yet: those whose item the game has loaded since join the scan (cheapest per
-- kind) and the rating. Runs when the game says it loaded more, and every few seconds while that finds some.
local lateBusy, lateSoon, lateAgain = false, false, false
ReadLate = function()
	if lateBusy then lateAgain = true return end
	if not late then return end
	if late.run ~= readRun or not Scanner.ahOpen then late = nil return end
	lateBusy = true
	local job, data = late, Scanner:Data()
	local rows, still, found, i = job.rows, {}, {}, 0
	local function step()
		if late ~= job or job.run ~= readRun or not Scanner.ahOpen or not data then
			lateBusy = false
			if late == job then late = nil end
			return
		end
		local stop = debugprofilestop() + Scanner.BATCH_MS
		while i < #rows and debugprofilestop() < stop do
			i = i + 1
			local row = rows[i]
			local _, _, _, _, _, _, _, _, _, buyout, _, _, _, _, _, _, _, hasAll = AH.GetReplicateItemInfo(row)
			local link = hasAll and AH.GetReplicateItemLink(row)
			local key = link and KeyOf(link)
			if not key then
				still[#still + 1] = row
			elseif buyout then
				local old = data.items[key] and tonumber(data.items[key]:match("^(%d+)"))
				if not old or buyout < old then
					data.items[key] = buyout .. "|" .. link
					found[#found + 1] = key
				end
			end
		end
		if i < #rows then C_Timer.After(0, step) return end
		lateBusy = false
		job.rows = still
		if #found > 0 then Scanner.version = (Scanner.version or 0) + 1; Scanner:RateMore(found) end
		if #still == 0 then late = nil return end
		-- the game may load items without telling; keep looking while that finds some
		if (#found > 0 or lateAgain) and not lateSoon then
			lateAgain = false
			lateSoon = true
			C_Timer.After(3, function() lateSoon = false; ReadLate() end)
		end
	end
	step()
end

-- The answer to our scan, or a full scan another addon (Auctionator) just made: that one is read as well,
-- once the list has stopped changing. While the game loads items after our read it fires this too: then the
-- auctions still without a link are looked at again (a new full scan can't come within 15 minutes of ours).
local SETTLE = 3
local settleToken = 0
local lateEvent = false
GL:On("REPLICATE_ITEM_LIST_UPDATE", function()
	if Scanner.state == "waiting" then Read() return end
	if not Scanner.ahOpen or Scanner.state == "reading" then return end
	if lastRead and GetTime() - lastRead < COOLDOWN then
		if late and not lateEvent then
			lateEvent = true
			C_Timer.After(1, function() lateEvent = false; ReadLate() end)
		end
		return
	end
	settleToken = settleToken + 1
	local token = settleToken
	C_Timer.After(SETTLE, function()
		if token ~= settleToken or not Scanner.ahOpen or Scanner.state == "reading" or Scanner.state == "waiting" then return end
		local n = AH.GetNumReplicateItems() or 0
		if n == 0 then return end
		GL.db.lastReplicate = time() -- the 15 minute limit started with their scan
		Read()
	end)
end)
GL:On("AUCTION_HOUSE_SHOW", function() Scanner.ahOpen = true; GL:Fire("GL_AH", true) end)
GL:On("AUCTION_HOUSE_CLOSED", function()
	Scanner.ahOpen = false
	Scanner.CancelFind()
	settleToken = settleToken + 1 -- a foreign scan waiting to settle is gone with the list
	if Scanner.state == "reading" or Scanner.state == "waiting" then
		readRun = readRun + 1
		Scanner.state = "idle"
		GL:Fire("GL_SCAN_STATE")
	end
	-- a rating that waited for the scan runs on the last complete one
	if Scanner.rateAfter then Scanner:Rate() end
	GL:Fire("GL_AH", false)
end)
