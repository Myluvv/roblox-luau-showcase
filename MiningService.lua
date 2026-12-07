-- Connected Discord-GitHub
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local MonetizationConfig = require(Config.MonetizationConfig)
local LogConfig = require(Config.LogConfig)
local DigConfig = require(Config.DigConfig)
local MiningConfig = require(Config.MiningConfig)
local PickaxeConfig = require(Config.PickaxeConfig)
local RarityConfig = require(Config.RarityConfig)
local ShopConfig = require(Config.ShopConfig)
local EventConfig = require(Config.EventConfig)
local SpecialBlockConfig = require(Config.SpecialBlockConfig)
local WorldConfig = require(Config.WorldConfig)
local UIStyle = require(ReplicatedStorage.Shared.UI.UIStyle)

local MiningService = {}

local PlayerData, Dig, Rewards, Sell, remotes
local lastHit = {}
local lastFullNotice = {}

function MiningService:Init(services)
	PlayerData = services.PlayerDataService
	Dig = services.DigService
	Rewards = services.RewardService
	Sell = services.SellService
	remotes = ReplicatedStorage.Remotes
end

function MiningService:PotionLuck(plr)
	local data = PlayerData:Get(plr)
	local luck = EventConfig.Value("Luck", 0)
	if data and data.LuckUntil > os.time() then
		luck += ShopConfig.Get("LuckPotion").Luck
	end
	return luck
end

function MiningService:Hit(plr, x, y, z)
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return end
	x, y, z = math.floor(x), math.floor(y), math.floor(z)
	local data = PlayerData:Get(plr)
	if not data or not Dig:CanDig(plr, x, y, z) then return end
	local pickaxe = PickaxeConfig.List[data.Pickaxe]

	local now = os.clock()
	local speed = math.max(plr:GetAttribute("Pass_FastDig") and MonetizationConfig.Pass("FastDig").DigSpeed or 1, ShopConfig.PotionDigSpeed(data.DigBoostUntil))
	if lastHit[plr] and now - lastHit[plr] < pickaxe.Cooldown / speed * 0.85 then return end
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - DigConfig.CellCenter(x, y, z)).Magnitude > MiningConfig.Reach + 6 then return end
	lastHit[plr] = now

	local layer = DigConfig.LayerData(y, x, z)
	if pickaxe.Power < layer.MinPower then
		remotes.Notify:FireClient(plr, "Your pickaxe is too weak for " .. layer.Name .. "! Buy a better one at the Shop.", UIStyle.Bad)
		return
	end
	self:Apply(plr, x, y, z, pickaxe.Damage, 0)
end

function MiningService:BagFull(plr)
	local data = PlayerData:Get(plr)
	return data == nil or PlayerData:BagCount(plr) >= PlayerData:BagCapacity(plr)
end

function MiningService:Apply(plr, x, y, z, damage, extraLuck)
	local broken, hpFraction = Dig:Damage(plr, x, y, z, damage)
	remotes.BlockUpdate:FireClient(plr, x, y, z, hpFraction)
	if not broken then return false end
	Rewards:Track(plr, "BreakBlocks", 1)
	local data = PlayerData:Get(plr)
	if data then data.BlocksDug += 1 end
	Rewards:Track(plr, "ReachDepth", y + 1)
	if SpecialBlockConfig.At(x, y, z) then Rewards:Track(plr, "TreasureBlocks", 1) end
	self:Reward(plr, x, y, z, extraLuck)
	return true
end

function MiningService:Reward(plr, x, y, z, extraLuck)
	local data = PlayerData:Get(plr)
	if not data then return end
	local now = os.clock()
	local layer = DigConfig.LayerData(y, x, z)
	local position = DigConfig.CellCenter(x, y, z)
	local coins = 0
	if math.random() < MiningConfig.CoinChance then
		coins = math.floor(layer.Coins * MiningConfig.CoinMultiplier * (plr:GetAttribute("CoinMultiplier") or 1) + 0.5)
	end
	local special = SpecialBlockConfig.At(x, y, z)
	if special and special.Coins then
		local bonus = layer.Coins * special.Coins
		coins += bonus
		remotes.Notify:FireClient(plr, special.Name .. "! +" .. bonus .. " Coins", special.Glow)
	end
	if coins > 0 then
		PlayerData:AddCoins(plr, coins)
		Rewards:Track(plr, "EarnCoins", coins)
	end
	local diamonds = (special and special.Diamonds) or 0
	if math.random() < MiningConfig.DiamondChance then diamonds += 1 end
	if diamonds > 0 then
		PlayerData:AddDiamonds(plr, diamonds)
		remotes.MaterialDrop:FireClient(plr, position, nil, 0, diamonds)
		remotes.Notify:FireClient(plr, (special and special.Diamonds and (special.Name .. "! ") or "") .. "+" .. diamonds .. " Diamond" .. (diamonds > 1 and "s" or "") .. "!", UIStyle.Diamond)
	end
	local guaranteed = special and special.MinRarity
	if not guaranteed and math.random() >= MiningConfig.MaterialDropChance then
		remotes.MaterialDrop:FireClient(plr, position, nil, coins)
		return
	end
	if self:BagFull(plr) and plr:GetAttribute("Pass_AutoSell") then
		local sold, message = Sell:SellAllMaterials(plr)
		if sold then remotes.Notify:FireClient(plr, "Auto Sell: " .. message, UIStyle.Good) end
	end
	if self:BagFull(plr) then
		remotes.MaterialDrop:FireClient(plr, position, nil, coins)
		if not lastFullNotice[plr] or now - lastFullNotice[plr] > MiningConfig.BagFullNoticeSeconds then
			lastFullNotice[plr] = now
			remotes.Notify:FireClient(plr, "Bag full! Craft slimes at the Craft Table or upgrade your bag.", UIStyle.Bad)
		end
		return
	end
	local rarity = RarityConfig.Roll(layer.Luck + self:PotionLuck(plr) + (extraLuck or 0))
	if guaranteed then
		local floor = RarityConfig.Get(guaranteed)
		if rarity.Index < floor.Index then rarity = floor end
		remotes.Notify:FireClient(plr, special.Name .. "!", special.Glow)
	end
	PlayerData:AddMaterial(plr, layer.Id .. ":" .. rarity.Id, 1)
	Rewards:Track(plr, "CollectMaterials", 1)
	if rarity.Index >= 2 then Rewards:Track(plr, "FindRare", 1) end
	remotes.MaterialDrop:FireClient(plr, position, rarity.Id, coins)
	remotes.Notify:FireClient(plr, "+1 " .. layer.MaterialName .. " (" .. rarity.Name .. ")", rarity.Color)
	LogConfig.Info("Mining", plr.Name, "got", layer.Id, rarity.Id)
end

function MiningService:Start()
	remotes.MineBlock.OnServerEvent:Connect(function(plr, x, y, z)
		self:Hit(plr, x, y, z)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		lastHit[plr] = nil
		lastFullNotice[plr] = nil
	end)
end

return MiningService
