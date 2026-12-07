-- Connected Discord-GitHub
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local DigConfig = require(Config.DigConfig)
local LogConfig = require(Config.LogConfig)
local WorldConfig = require(Config.WorldConfig)

local DigService = {}

local NEIGHBORS = {
	{ 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 },
}

local PlayerData, remotes
local states = {}
local lastTeleport = {}

function DigService:Init(services)
	PlayerData = services.PlayerDataService
	remotes = ReplicatedStorage.Remotes

	PlayerData:OnLoaded(function(plr, data)
		states[plr] = { Mined = DigConfig.Deserialize(data.Mined[DigConfig.SaveKey]), Hp = {} }
		plr:SetAttribute("FieldReady", true)
		LogConfig.Info("Dig", "Field ready for", plr.Name)
	end)
	PlayerData:OnSaving(function(plr, data)
		local state = states[plr]
		if state then
			data.Mined[DigConfig.SaveKey] = DigConfig.Serialize(state.Mined)
		end
	end)
	PlayerData:OnReset(function(plr)
		states[plr] = { Mined = {}, Hp = {} }
		remotes.FieldReset:FireClient(plr)
	end)
	PlayerData:OnRemoved(function(plr)
		states[plr] = nil
		lastTeleport[plr] = nil
	end)
end

function DigService:Start()
	remotes.GetFieldState.OnServerInvoke = function(plr)
		local state = states[plr]
		return state and DigConfig.Serialize(state.Mined) or nil
	end
	remotes.TeleportUp.OnServerEvent:Connect(function(plr)
		self:TeleportUp(plr)
	end)
end

function DigService:ResetField(plr)
	states[plr] = { Mined = {}, Hp = {} }
	remotes.FieldReset:FireClient(plr)
end

function DigService:IsMined(plr, x, y, z)
	local state = states[plr]
	return state ~= nil and state.Mined[DigConfig.Index(x, y, z)] == true
end

function DigService:CanDig(plr, x, y, z)
	local state = states[plr]
	if not state or not DigConfig.InField(x, z) then return false end
	if y < 0 or y >= DigConfig.Depth(x, z) then return false end
	if state.Mined[DigConfig.Index(x, y, z)] then return false end
	if y == 0 then return true end
	for _, offset in NEIGHBORS do
		local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
		if ny >= 0 and state.Mined[DigConfig.Index(nx, ny, nz)] then
			return true
		end
	end
	return false
end

function DigService:Damage(plr, x, y, z, amount)
	local state = states[plr]
	local index = DigConfig.Index(x, y, z)
	local layer = DigConfig.LayerData(y, x, z)
	local hp = (state.Hp[index] or layer.HP) - amount
	if hp > 0 then
		if state.Hp[index] == nil then
			local count = 0
			for _ in state.Hp do count += 1 end
			if count > 32 then state.Hp = {} end
		end
		state.Hp[index] = hp
		return false, hp / layer.HP
	end
	state.Hp[index] = nil
	state.Mined[index] = true
	return true, 0
end

function DigService:SurfacePointNear(plr, position)
	local state = states[plr]
	local cx, _, cz = DigConfig.CellAt(position)
	local best, bestDistance
	local radius = DigConfig.TeleportSearchRadius
	for dx = -radius, radius do
		for dz = -radius, radius do
			local x, z = cx + dx, cz + dz
			local solid = not DigConfig.InField(x, z) or not (state and state.Mined[DigConfig.Index(x, 0, z)])
			local distance = dx * dx + dz * dz
			if solid and DigConfig.InField(x, z) and (not bestDistance or distance < bestDistance) then
				best, bestDistance = Vector3.new(x, 0, z), distance
			end
		end
	end
	if not best then return nil end
	local center = DigConfig.CellCenter(best.X, 0, best.Z)
	return Vector3.new(center.X, DigConfig.SurfaceY + 5, center.Z)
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
		point = (spawn and spawn.Position or Vector3.zero) + Vector3.new(0, 5, 0)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(point) * root.CFrame.Rotation
end

Players.PlayerRemoving:Connect(function(plr)
	lastTeleport[plr] = nil
end)

return DigService
