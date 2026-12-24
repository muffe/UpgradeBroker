-- AuctionSearch.lua: search the Buy view and update prices in the scan.
local _, GL = ...
local Scanner = GL.Scanner

local AH = C_AuctionHouse

local pending
function Scanner.CancelFind() pending = nil end
local function OpenPending()
	if pending then pending.answered = true end
	if not pending or not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or GetTime() > pending.untilT then pending = nil return end
	local ok, results = pcall(AH.GetBrowseResults)
	if not ok or type(results) ~= "table" then return end
	local full = AH.HasFullBrowseResults and AH.HasFullBrowseResults()
	for _, r in ipairs(results) do
		local k = r.itemKey
		if k and k.itemID == pending.id and (pending.suffix == 0 or (k.itemSuffix or 0) == pending.suffix) then
			pending = nil
			pcall(AuctionHouseFrame.SelectBrowseResult, AuctionHouseFrame, r)
			return
		end
	end
	-- every result is in and ours isn't there: it sold meanwhile. Stop looking, so a later search isn't hijacked,
	-- and take it off the list so the next one moves up.
	if full then
		local gone = pending
		pending = nil
		Scanner:Drop(gone.key)
		GL:Print(("%s is no longer on the Auction House and was removed from the upgrade list."):format(gone.link))
	end
end

-- Removes one scanned item (sold) from the saved scan and the list.
function Scanner:Drop(key)
	local data = self:Data()
	if data and key then data.items[key] = nil end
	local lists = {}
	for _, list in pairs(self.all or {}) do lists[#lists + 1] = list end
	if self.hands then
		self.hands.job = nil
		lists[#lists + 1] = self.hands.main
		lists[#lists + 1] = self.hands.off
	end
	for _, list in ipairs(lists) do
		for k = #list, 1, -1 do if list[k].key == key then table.remove(list, k) end end
	end
	self:Split()
end
-- Every search in the auction house (yours, a shopping list, Search Auction House) brings fresh lowest prices
-- that replace the scan's. A browse price cannot identify an enchant or distinguish identical names.
-- itemID -> { [name] = key } of the saved scan, built again when the scan changes
local index
local function KeysById(data)
	if index and index.data == data and index.version == Scanner.version then return index.map end
	local map = {}
	for key, e in pairs(data.items) do
		local id = tonumber(key:match("^(%d+)"))
		local name = e:match("|h%[(.-)%]|h")
		if id and name then
			map[id] = map[id] or {}
			local enchant = tonumber(e:match("item:%d+:(%d+)")) or 0
			map[id][name] = enchant == 0 and map[id][name] == nil and key or false
		end
	end
	index = { data = data, version = Scanner.version, map = map }
	return map
end
local function TakeBrowsePrices()
	local data = Scanner:Data()
	if not data then return end
	local ok, results = pcall(AH.GetBrowseResults)
	if not ok or type(results) ~= "table" or #results == 0 then return end
	local keysOf = KeysById(data)
	-- results per item ID, for items whose name the game hasn't loaded yet
	local variants = {}
	for _, r in ipairs(results) do
		local id = r.itemKey and r.itemKey.itemID
		if id then variants[id] = (variants[id] or 0) + 1 end
	end
	local changed = {}
	for _, r in ipairs(results) do
		local k, price = r.itemKey, r.minPrice
		local names = k and keysOf[k.itemID]
		if names and price and price > 0 then
			local okInfo, info = pcall(AH.GetItemKeyInfo or function() end, k)
			local name = okInfo and type(info) == "table" and info.itemName
			local key = name and names[name]
			if not name and variants[k.itemID] == 1 then
				-- one kind in the scan and one in the results: the same, name or not
				local only, n = nil, 0
				for _, kk in pairs(names) do only, n = kk, n + 1 end
				if n == 1 then key = only end
			end
			local e = key and data.items[key]
			if e then
				local old, link = e:match("^(%d+)|(.+)$")
				if tonumber(old) ~= price then
					data.items[key] = price .. "|" .. link
					changed[#changed + 1] = key
				end
			end
		end
	end
	if #changed > 0 then Scanner:RateMore(changed) end
end
Scanner.TakeBrowsePrices = TakeBrowsePrices

-- results come a page at a time; their prices are taken at most every 0.3 s
local browseSoon
local function OnBrowse()
	OpenPending()
	if browseSoon then return end
	browseSoon = true
	C_Timer.After(0.3, function() browseSoon = false; TakeBrowsePrices() end)
end
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", OnBrowse)
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", OnBrowse)
-- a search the player starts by hand cancels ours
GL:On("AUCTION_HOUSE_SHOW", function()
	local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
	if bar and bar.StartSearch and not Scanner.searchHooked then
		Scanner.searchHooked = true
		local function cancel() if not Scanner.ownSearch then pending = nil end end
		hooksecurefunc(bar, "StartSearch", cancel)
		if bar.StartFavoritesSearch then hooksecurefunc(bar, "StartFavoritesSearch", cancel) end
	end
end)
GL:On("AUCTION_HOUSE_BROWSE_FAILURE", function()
	if pending then pending = nil; GL:Print("Auction House search failed. Try again.") end
end)

function Scanner:Find(link)
	if not (self.ahOpen and AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return false end
	local bar = AuctionHouseFrame.SearchBar
	if not (bar and bar.SearchBox and bar.StartSearch and AuctionHouseFrameDisplayMode) then return false end
	local item = GL.Items.Get(link)
	local key = Scanner.KeyOf(link)
	if not (item and key) then return false end
	local id, suffix = key:match("^(%d+):(%-?%d+)")
	local query = '"' .. item.name .. '"'
	local this = { id = tonumber(id), suffix = tonumber(suffix) or 0, untilT = GetTime() + 10, key = key, link = link }
	pending = nil
	local ok, err = pcall(function()
		AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
		bar.SearchBox:SetText(query)
		if bar.SearchBox:GetText() ~= query then error("couldn't fill the search box") end
		-- search everything: no category, no level or other filters that could hide the item
		local cats = AuctionHouseFrame.CategoriesList
		if type(cats) == "table" and cats.SetSelectedCategory then pcall(cats.SetSelectedCategory, cats, nil) end
		local fb = bar.FilterButton
		if type(fb) == "table" then
			for _, m in ipairs({ "Reset", "ResetFilters", "ClearFilters" }) do
				if type(fb[m]) == "function" then pcall(fb[m], fb) break end
			end
		end
		Scanner.ownSearch = true
		pending = this
		bar:StartSearch()
	end)
	Scanner.ownSearch = false
	if not ok then
		if pending == this then pending = nil end
		GL:Error("Couldn't search the Auction House: " .. tostring(err))
		return false
	end
	-- no answer from the auction house within a few seconds: say so instead of leaving you waiting
	C_Timer.After(4, function()
		if pending == this and not this.answered then
			pending = nil
			GL:Print("Auction House search timed out. Try again.")
		end
	end)
	return true
end
