-- ServerScriptService/Services/PlayerDataService
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Config = ReplicatedStorage.Shared.Config
local LogConfig = require(Config.LogConfig)
local MiningConfig = require(Config.MiningConfig)
local PickaxeConfig = require(Config.PickaxeConfig)
local ShopConfig = require(Config.ShopConfig)
local EventConfig = require(Config.EventConfig)
local MonetizationConfig = require(Config.MonetizationConfig)

local PlayerDataService = {}

local STORE_NAME = "PlayerProfile_v4"
local AUTOSAVE_SECONDS = 120
local LOAD_ATTEMPTS = 4
local LOCK_SECONDS = 180
local JOB_ID = game.JobId ~= "" and game.JobId or "Studio"

local WHITELIST = {
	Coins = "number",
	Diamonds = "number",
	Pickaxe = "string",
	BagCapacity = "number",
	BagUpgrades = "number",
	Bag = "table",
	Slimes = "table",
	Equipped = "table",
	Discovered = "table",
	Records = "table",
	Shiny = "table",
	Mined = "table",
	LuckUntil = "number",
	GoldenUntil = "number",
	CoinBoostUntil = "number",
	DigBoostUntil = "number",
	Snacks = "number",
	LastSeen = "number",
	BlocksDug = "number",
	ZooSpace = "number",
	ZooTickets = "number",
	Bait = "string",
	BaitUses = "number",
	Perks = "table",
	DailyStreak = "number",
	DailyLastDay = "number",
	QuestDay = "number",
	Quests = "table",
	WeeklyWeek = "number",
	WeeklyQuests = "table",
	UnlockedWorlds = "table",
	LastWorld = "number",
	Rebirths = "number",
	TutorialStep = "number",
	Receipts = "table",
	RedeemedCodes = "table",
	Settings = "table",
}

local store = DataStoreService:GetDataStore(STORE_NAME)
local profiles = {}
local loadedCallbacks = {}
local savingCallbacks = {}
local removedCallbacks = {}
local resetCallbacks = {}
local remotes

local function defaults()
	return {
		Coins = 0,
		Diamonds = 0,
		Pickaxe = PickaxeConfig.Starter,
		BagCapacity = MiningConfig.StartBagCapacity,
		BagUpgrades = 0,
		Bag = {},
		Slimes = {},
		Equipped = {},
		Discovered = {},
		Records = {},
		Shiny = {},
		Mined = {},
		LuckUntil = 0,
		GoldenUntil = 0,
		CoinBoostUntil = 0,
		DigBoostUntil = 0,
		Snacks = 0,
		LastSeen = 0,
		BlocksDug = 0,
		ZooSpace = 0,
		ZooTickets = 0,
		Bait = "",
		BaitUses = 0,
		Perks = {},
		DailyStreak = 0,
		DailyLastDay = -1,
		QuestDay = -1,
		Quests = {},
		WeeklyWeek = -1,
		WeeklyQuests = {},
		UnlockedWorlds = { 1 },
		LastWorld = 1,
		Rebirths = 0,
		TutorialStep = 0,
		Receipts = {},
		RedeemedCodes = {},
		Settings = {},
	}
end

local function sanitize(saved)
	local data = defaults()
	if type(saved) == "table" then
		for key, kind in WHITELIST do
			if type(saved[key]) == kind then
				data[key] = saved[key]
			end
		end
	end
	if not PickaxeConfig.List[data.Pickaxe] then
		data.Pickaxe = PickaxeConfig.Starter
	end
	return data
end

local function snapshot(data)
	local out = {}
	for key in WHITELIST do
		out[key] = data[key]
	end
	return out
end

local function bagCount(data)
	local total = 0
	for _, amount in data.Bag do
		total += amount
	end
	return total
end

function PlayerDataService:Init()
	remotes = ReplicatedStorage.Remotes
end

function PlayerDataService:OnLoaded(callback)
	table.insert(loadedCallbacks, callback)
end

function PlayerDataService:OnSaving(callback)
	table.insert(savingCallbacks, callback)
end

function PlayerDataService:OnRemoved(callback)
	table.insert(removedCallbacks, callback)
end

function PlayerDataService:OnReset(callback)
	table.insert(resetCallbacks, callback)
end

function PlayerDataService:Reset(plr)
	local profile = profiles[plr]
	if not profile then return false end
	profile.Data = defaults()
	for _, callback in resetCallbacks do
		local ok, err = pcall(callback, plr, profile.Data)
		if not ok then LogConfig.Warn("Data", "Reset callback error:", err) end
	end
	self:Refresh(plr)
	task.spawn(self.Save, self, plr)
	LogConfig.Info("Data", "Reset progress for", plr.Name)
	return true
end

function PlayerDataService:Get(plr)
	local profile = profiles[plr]
	return profile and profile.Data
end

function PlayerDataService:BagCount(plr)
	local data = self:Get(plr)
	return data and bagCount(data) or 0
end

function PlayerDataService:BagCapacity(plr)
	local data = self:Get(plr)
	if not data then return 0 end
	data.BagCapacity = MiningConfig.StartBagCapacity + (data.BagUpgrades or 0) * ShopConfig.BagUpgrade.Amount
	local pass = MonetizationConfig.Pass("BigBag")
	local multiplier = plr:GetAttribute("Pass_BigBag") and pass.BagMultiplier or 1
	return data.BagCapacity * multiplier
end

function PlayerDataService:Refresh(plr)
	local data = self:Get(plr)
	if not data then return end
	plr:SetAttribute("Coins", data.Coins)
	plr:SetAttribute("Diamonds", data.Diamonds)
	plr:SetAttribute("Pickaxe", data.Pickaxe)
	plr:SetAttribute("BagCount", bagCount(data))
	plr:SetAttribute("BagCapacity", self:BagCapacity(plr))
	plr:SetAttribute("BagUpgrades", data.BagUpgrades)
	plr:SetAttribute("LuckUntil", data.LuckUntil)
	plr:SetAttribute("GoldenUntil", data.GoldenUntil)
	plr:SetAttribute("CoinBoostUntil", data.CoinBoostUntil)
	plr:SetAttribute("DigBoostUntil", data.DigBoostUntil)
	plr:SetAttribute("Snacks", data.Snacks)
	plr:SetAttribute("Bait", data.BaitUses > 0 and data.Bait or "")
	plr:SetAttribute("BaitUses", data.BaitUses)
	plr:SetAttribute("Perk_StarterPack", data.Perks.StarterPack == true)
	plr:SetAttribute("Rebirths", data.Rebirths)
	plr:SetAttribute("TutorialStep", data.TutorialStep)
	local variants = HttpService:JSONEncode({ Records = data.Records, Shiny = data.Shiny })
	if plr:GetAttribute("Variants") ~= variants then plr:SetAttribute("Variants", variants) end
	local stats = plr:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = data.Coins
		stats.Diamonds.Value = data.Diamonds
		if stats:FindFirstChild("Rebirths") then stats.Rebirths.Value = data.Rebirths end
	end
	remotes.InventoryChanged:FireClient(plr, data.Bag, data.Slimes, data.Equipped, data.Discovered)
end

function PlayerDataService:AddCoins(plr, amount)
	local data = self:Get(plr)
	if not data then return end
	if data.CoinBoostUntil > os.time() then
		amount = math.floor(amount * ShopConfig.Get("CoinPotion").Multiplier)
	end
	amount = math.floor(amount * EventConfig.Value("CoinMultiplier", 1))
	data.Coins += amount
	self:Refresh(plr)
	return amount
end

function PlayerDataService:AddDiamonds(plr, amount)
	local data = self:Get(plr)
	if not data then return end
	data.Diamonds += amount
	self:Refresh(plr)
end

function PlayerDataService:Spend(plr, currency, amount)
	local data = self:Get(plr)
	if not data or (currency ~= "Coins" and currency ~= "Diamonds") then return false end
	if data[currency] < amount then return false end
	data[currency] -= amount
	self:Refresh(plr)
	return true
end

function PlayerDataService:AddMaterial(plr, key, amount)
	local data = self:Get(plr)
	if not data then return end
	data.Bag[key] = (data.Bag[key] or 0) + (amount or 1)
	self:Refresh(plr)
end

function PlayerDataService:TakeMaterials(plr, needed)
	local data = self:Get(plr)
	if not data then return false end
	for key, amount in needed do
		if (data.Bag[key] or 0) < amount then return false end
	end
	for key, amount in needed do
		data.Bag[key] -= amount
		if data.Bag[key] <= 0 then
			data.Bag[key] = nil
		end
	end
	self:Refresh(plr)
	return true
end

function PlayerDataService:AddSlime(plr, slimeId)
	local data = self:Get(plr)
	if not data then return end
	data.Slimes[slimeId] = (data.Slimes[slimeId] or 0) + 1
	data.Discovered[slimeId] = true
	self:Refresh(plr)
end

function PlayerDataService:RemoveSlime(plr, slimeId, amount)
	local data = self:Get(plr)
	if not data or (data.Slimes[slimeId] or 0) < amount then return false end
	data.Slimes[slimeId] -= amount
	if data.Slimes[slimeId] <= 0 then
		data.Slimes[slimeId] = nil
		local index = table.find(data.Equipped, slimeId)
		if index then table.remove(data.Equipped, index) end
	end
	self:Refresh(plr)
	return true
end

local function makeLeaderstats(plr)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	local diamonds = Instance.new("IntValue")
	diamonds.Name = "Diamonds"
	diamonds.Parent = stats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = stats
	stats.Parent = plr
end

local function lockIsOther(record)
	local lock = type(record) == "table" and record._lock
	return type(lock) == "table" and lock.Job ~= JOB_ID and os.time() - (tonumber(lock.Time) or 0) < LOCK_SECONDS
end

local function acquire(plr)
	local lockedElsewhere = false
	for attempt = 1, LOAD_ATTEMPTS do
		lockedElsewhere = false
		local ok, result = pcall(store.UpdateAsync, store, "p_" .. plr.UserId, function(old)
			if lockIsOther(old) then
				lockedElsewhere = true
				return nil
			end
			local record = type(old) == "table" and old or {}
			record._lock = { Job = JOB_ID, Time = os.time() }
			return record
		end)
		if ok and not lockedElsewhere then return true, result end
		LogConfig.Warn("Data", "Load attempt", attempt, "failed for", plr.Name, lockedElsewhere and "(locked by another server)" or result)
		if not plr.Parent then return false end
		task.wait(lockedElsewhere and 6 or attempt)
	end
	return false, nil, lockedElsewhere
end

local function load(plr)
	if profiles[plr] then return end
	local ok, saved, lockedElsewhere = acquire(plr)
	if not plr.Parent then return end
	local studioOffline = not ok and not lockedElsewhere and game:GetService("RunService"):IsStudio()
	if studioOffline then
		LogConfig.Warn("Data", "Studio API access is off, using a temporary profile for", plr.Name)
	elseif not ok then
		LogConfig.Warn("Data", "Could not load", plr.Name, lockedElsewhere and "(still locked)" or "")
		plr:Kick(lockedElsewhere
			and "Your Slime Zoo progress is still saving from another server. Please wait a minute and rejoin."
			or "We couldn't load your Slime Zoo progress right now. Please rejoin in a minute so nothing gets lost.")
		return
	end
	profiles[plr] = { Data = sanitize(saved), CanSave = not studioOffline }
	makeLeaderstats(plr)
	PlayerDataService:Refresh(plr)
	plr:SetAttribute("DataLoaded", true)
	LogConfig.Info("Data", "Loaded", plr.Name)
	for _, callback in loadedCallbacks do
		task.spawn(callback, plr, profiles[plr].Data)
	end
end

function PlayerDataService:Save(plr, release)
	local profile = profiles[plr]
	if not profile or not profile.CanSave then return end
	for _, callback in savingCallbacks do
		local ok, err = pcall(callback, plr, profile.Data)
		if not ok then LogConfig.Warn("Data", "Saving callback error:", err) end
	end
	profile.Data.LastSeen = os.time()
	local record = snapshot(profile.Data)
	record._lock = not release and { Job = JOB_ID, Time = os.time() } or nil
	local ok, err
	local stolen = false
	for attempt = 1, 3 do
		ok, err = pcall(store.UpdateAsync, store, "p_" .. plr.UserId, function(old)
			if lockIsOther(old) then
				stolen = true
				return nil
			end
			return record
		end)
		if ok then break end
		task.wait(attempt)
	end
	if stolen then
		profile.CanSave = false
		LogConfig.Warn("Data", "Another server owns", plr.Name, "- saving stopped here")
		return false
	end
	if ok then
		LogConfig.Info("Data", "Saved", plr.Name)
	else
		LogConfig.Warn("Data", "Save failed for", plr.Name, err)
	end
	return ok
end

local function remove(plr)
	if not profiles[plr] then return end
	PlayerDataService:Save(plr, true)
	for _, callback in removedCallbacks do
		local ok, err = pcall(callback, plr)
		if not ok then LogConfig.Warn("Data", "Removed callback error:", err) end
	end
	profiles[plr] = nil
end

function PlayerDataService:Start()
	Players.PlayerAdded:Connect(load)
	for _, plr in Players:GetPlayers() do
		task.spawn(load, plr)
	end
	Players.PlayerRemoving:Connect(remove)

	game:BindToClose(function()
		local pending = 0
		for _, plr in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				remove(plr)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
	end)

	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, plr in Players:GetPlayers() do
			task.spawn(PlayerDataService.Save, PlayerDataService, plr)
		end
	end
end

return PlayerDataService
