-- ServerScriptService/Services/MiningService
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
local UIStyle = require(ReplicatedStorage.Shared.UI.UIStyle)

local MiningService = {}

local COOLDOWN_TOLERANCE = 0.85
local REACH_TOLERANCE = 6
local RARE_INDEX = 2

local PlayerData, Dig, Rewards, Sell, remotes
local lastHit = {}
local lastFullNotice = {}

local function notify(plr, text, color)
	remotes.Notify:FireClient(plr, text, color)
end

local function plural(amount, word)
	return amount .. " " .. word .. (amount == 1 and "" or "s")
end

function MiningService:Init(services)
	PlayerData = services.PlayerDataService
	Dig = services.DigService
	Rewards = services.RewardService
	Sell = services.SellService
	remotes = ReplicatedStorage.Remotes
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

function MiningService:PotionLuck(plr)
	local data = PlayerData:Get(plr)
	local luck = EventConfig.Value("Luck", 0)
	if data and data.LuckUntil > os.time() then
		luck += ShopConfig.Get("LuckPotion").Luck
	end
	return luck
end

function MiningService:DigSpeed(plr, data)
	local passSpeed = plr:GetAttribute("Pass_FastDig") and MonetizationConfig.Pass("FastDig").DigSpeed or 1
	local potionSpeed = ShopConfig.PotionDigSpeed(data.DigBoostUntil)
	return math.max(passSpeed, potionSpeed)
end

function MiningService:BagFull(plr)
	return PlayerData:Get(plr) == nil or PlayerData:BagCount(plr) >= PlayerData:BagCapacity(plr)
end

function MiningService:Hit(plr, x, y, z)
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return end
	x, y, z = math.floor(x), math.floor(y), math.floor(z)

	local data = PlayerData:Get(plr)
	if not data or not Dig:CanDig(plr, x, y, z) then return end
	local pickaxe = PickaxeConfig.List[data.Pickaxe]

	local now = os.clock()
	local cooldown = pickaxe.Cooldown / self:DigSpeed(plr, data) * COOLDOWN_TOLERANCE
	if lastHit[plr] and now - lastHit[plr] < cooldown then return end

	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	if (root.Position - DigConfig.CellCenter(x, y, z)).Magnitude > MiningConfig.Reach + REACH_TOLERANCE then return end
	lastHit[plr] = now

	local layer = DigConfig.LayerData(y, x, z)
	if pickaxe.Power < layer.MinPower then
		notify(plr, "Your pickaxe is too weak for " .. layer.Name .. "! Buy a better one at the Shop.", UIStyle.Bad)
		return
	end

	self:Apply(plr, x, y, z, pickaxe.Damage, 0)
end

function MiningService:Apply(plr, x, y, z, damage, extraLuck)
	local broken, hpFraction = Dig:Damage(plr, x, y, z, damage)
	remotes.BlockUpdate:FireClient(plr, x, y, z, hpFraction)
	if not broken then return false end

	local data = PlayerData:Get(plr)
	if data then
		data.BlocksDug += 1
	end

	Rewards:Track(plr, "BreakBlocks", 1)
	Rewards:Track(plr, "ReachDepth", y + 1)
	if SpecialBlockConfig.At(x, y, z) then
		Rewards:Track(plr, "TreasureBlocks", 1)
	end

	self:Reward(plr, x, y, z, extraLuck)
	return true
end

function MiningService:RollCoins(plr, layer, special)
	local coins = 0
	if math.random() < MiningConfig.CoinChance then
		local multiplier = MiningConfig.CoinMultiplier * (plr:GetAttribute("CoinMultiplier") or 1)
		coins = math.floor(layer.Coins * multiplier + 0.5)
	end

	if special and special.Coins then
		local bonus = layer.Coins * special.Coins
		coins += bonus
		notify(plr, special.Name .. "! +" .. bonus .. " Coins", special.Glow)
	end

	if coins > 0 then
		PlayerData:AddCoins(plr, coins)
		Rewards:Track(plr, "EarnCoins", coins)
	end
	return coins
end

function MiningService:RollDiamonds(plr, special, position)
	local diamonds = special and special.Diamonds or 0
	if math.random() < MiningConfig.DiamondChance then
		diamonds += 1
	end
	if diamonds <= 0 then return end

	PlayerData:AddDiamonds(plr, diamonds)
	remotes.MaterialDrop:FireClient(plr, position, nil, 0, diamonds)

	local prefix = special and special.Diamonds and special.Name .. "! " or ""
	notify(plr, prefix .. "+" .. plural(diamonds, "Diamond") .. "!", UIStyle.Diamond)
end

function MiningService:MakeRoomInBag(plr)
	if self:BagFull(plr) and plr:GetAttribute("Pass_AutoSell") then
		local sold, message = Sell:SellAllMaterials(plr)
		if sold then
			notify(plr, "Auto Sell: " .. message, UIStyle.Good)
		end
	end
	if not self:BagFull(plr) then return true end

	local now = os.clock()
	if not lastFullNotice[plr] or now - lastFullNotice[plr] > MiningConfig.BagFullNoticeSeconds then
		lastFullNotice[plr] = now
		notify(plr, "Bag full! Craft slimes at the Craft Table or upgrade your bag.", UIStyle.Bad)
	end
	return false
end

function MiningService:RollRarity(plr, layer, special, extraLuck)
	local rarity = RarityConfig.Roll(layer.Luck + self:PotionLuck(plr) + (extraLuck or 0))
	local minRarity = special and special.MinRarity
	if minRarity then
		local floor = RarityConfig.Get(minRarity)
		if rarity.Index < floor.Index then
			rarity = floor
		end
		notify(plr, special.Name .. "!", special.Glow)
	end
	return rarity
end

function MiningService:Reward(plr, x, y, z, extraLuck)
	if not PlayerData:Get(plr) then return end

	local layer = DigConfig.LayerData(y, x, z)
	local position = DigConfig.CellCenter(x, y, z)
	local special = SpecialBlockConfig.At(x, y, z)

	local coins = self:RollCoins(plr, layer, special)
	self:RollDiamonds(plr, special, position)

	local guaranteed = special and special.MinRarity
	if not guaranteed and math.random() >= MiningConfig.MaterialDropChance then
		remotes.MaterialDrop:FireClient(plr, position, nil, coins)
		return
	end

	if not self:MakeRoomInBag(plr) then
		remotes.MaterialDrop:FireClient(plr, position, nil, coins)
		return
	end

	local rarity = self:RollRarity(plr, layer, special, extraLuck)
	PlayerData:AddMaterial(plr, layer.Id .. ":" .. rarity.Id, 1)
	Rewards:Track(plr, "CollectMaterials", 1)
	if rarity.Index >= RARE_INDEX then
		Rewards:Track(plr, "FindRare", 1)
	end

	remotes.MaterialDrop:FireClient(plr, position, rarity.Id, coins)
	notify(plr, "+1 " .. layer.MaterialName .. " (" .. rarity.Name .. ")", rarity.Color)
	LogConfig.Info("Mining", plr.Name, "got", layer.Id, rarity.Id)
end

return MiningService
