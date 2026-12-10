-- ServerScriptService/Services/DigService
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local DigConfig = require(Config.DigConfig)
local LogConfig = require(Config.LogConfig)

local DigService = {}

local MAX_DAMAGED_CELLS = 32
local TELEPORT_HEIGHT = 5

local NEIGHBORS = {
	Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0),
	Vector3.new(0, 1, 0), Vector3.new(0, -1, 0),
	Vector3.new(0, 0, 1), Vector3.new(0, 0, -1),
}

local PlayerData, remotes
local fields = {}
local lastTeleport = {}

local function newField(mined)
	return { Mined = mined or {}, Hp = {} }
end

local function countKeys(t)
	local count = 0
	for _ in t do
		count += 1
	end
	return count
end

function DigService:Init(services)
	PlayerData = services.PlayerDataService
	remotes = ReplicatedStorage.Remotes

	PlayerData:OnLoaded(function(plr, data)
		fields[plr] = newField(DigConfig.Deserialize(data.Mined[DigConfig.SaveKey]))
		plr:SetAttribute("FieldReady", true)
		LogConfig.Info("Dig", "Field ready for", plr.Name)
	end)

	PlayerData:OnSaving(function(plr, data)
		local field = fields[plr]
		if field then
			data.Mined[DigConfig.SaveKey] = DigConfig.Serialize(field.Mined)
		end
	end)

	PlayerData:OnReset(function(plr)
		self:ResetField(plr)
	end)

	PlayerData:OnRemoved(function(plr)
		fields[plr] = nil
		lastTeleport[plr] = nil
	end)
end

function DigService:Start()
	remotes.GetFieldState.OnServerInvoke = function(plr)
		local field = fields[plr]
		return field and DigConfig.Serialize(field.Mined)
	end

	remotes.TeleportUp.OnServerEvent:Connect(function(plr)
		self:TeleportUp(plr)
	end)
end

function DigService:ResetField(plr)
	fields[plr] = newField()
	remotes.FieldReset:FireClient(plr)
end

function DigService:IsMined(plr, x, y, z)
	local field = fields[plr]
	return field ~= nil and field.Mined[DigConfig.Index(x, y, z)] == true
end

function DigService:CanDig(plr, x, y, z)
	local field = fields[plr]
	if not field or not DigConfig.InField(x, z) then return false end
	if y < 0 or y >= DigConfig.Depth(x, z) then return false end
	if field.Mined[DigConfig.Index(x, y, z)] then return false end
	if y == 0 then return true end

	for _, offset in NEIGHBORS do
		local ny = y + offset.Y
		if ny >= 0 and field.Mined[DigConfig.Index(x + offset.X, ny, z + offset.Z)] then
			return true
		end
	end
	return false
end

function DigService:Damage(plr, x, y, z, amount)
	local field = fields[plr]
	if not field then return false, 1 end

	local index = DigConfig.Index(x, y, z)
	local layer = DigConfig.LayerData(y, x, z)
	local hp = (field.Hp[index] or layer.HP) - amount

	if hp <= 0 then
		field.Hp[index] = nil
		field.Mined[index] = true
		return true, 0
	end

	if field.Hp[index] == nil and countKeys(field.Hp) >= MAX_DAMAGED_CELLS then
		field.Hp = {}
	end
	field.Hp[index] = hp
	return false, hp / layer.HP
end

function DigService:SurfacePointNear(plr, position)
	local field = fields[plr]
	local cx, _, cz = DigConfig.CellAt(position)
	local radius = DigConfig.TeleportSearchRadius
	local bestX, bestZ, bestDistance

	for dx = -radius, radius do
		for dz = -radius, radius do
			local x, z = cx + dx, cz + dz
			local open = field and field.Mined[DigConfig.Index(x, 0, z)]
			local distance = dx * dx + dz * dz
			if DigConfig.InField(x, z) and not open and (not bestDistance or distance < bestDistance) then
				bestX, bestZ, bestDistance = x, z, distance
			end
		end
	end

	if not bestX then return nil end
	local center = DigConfig.CellCenter(bestX, 0, bestZ)
	return Vector3.new(center.X, DigConfig.SurfaceY + TELEPORT_HEIGHT, center.Z)
end

function DigService:TeleportUp(plr)
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root or root.Position.Y > DigConfig.SurfaceY then return end

	local now = os.clock()
	if lastTeleport[plr] and now - lastTeleport[plr] < DigConfig.TeleportCooldown then return end
	lastTeleport[plr] = now

	local point = self:SurfacePointNear(plr, root.Position)
	if not point then
		local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
		point = (spawn and spawn.Position or Vector3.zero) + Vector3.new(0, TELEPORT_HEIGHT, 0)
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(point) * root.CFrame.Rotation
end

return DigService
