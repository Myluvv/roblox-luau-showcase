-- Connected Discord-GitHub
-- ServerScriptService/Services/WeaponService
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local WeaponConfig = require(Config.WeaponConfig)
local LogConfig = require(Config.LogConfig)

type Weapon = WeaponConfig.Weapon

type AmmoState = {
	Mag: number,
	Reserve: number,
}

type PlayerState = {
	Equipped: string,
	Ammo: { [string]: AmmoState },
	LastShot: number,
	Reloading: boolean,
	ReloadToken: number,
}

type DamageRecord = {
	Attacker: Player,
	Weapon: string,
	Headshot: boolean,
	Time: number,
}

export type KillCallback = (killer: Player?, victim: Player, weaponId: string?, headshot: boolean) -> ()

local WeaponService = {}

local FIRE_RATE_TOLERANCE = 0.9
local MAX_ORIGIN_OFFSET = 6
local KILL_CREDIT_SECONDS = 10

local remotes: Folder
local states: { [Player]: PlayerState } = {}
local lastDamage: { [Player]: DamageRecord } = {}
local killCallbacks: { KillCallback } = {}

local function newState(): PlayerState
	local ammo = {}
	for _, weaponId in WeaponConfig.Loadout do
		local weapon = WeaponConfig.Weapons[weaponId]
		ammo[weaponId] = { Mag = weapon.MagSize, Reserve = weapon.ReserveAmmo }
	end
	return {
		Equipped = WeaponConfig.Loadout[1],
		Ammo = ammo,
		LastShot = 0,
		Reloading = false,
		ReloadToken = 0,
	}
end

local function syncAmmo(plr: Player, state: PlayerState)
	local ammo = state.Ammo[state.Equipped]
	plr:SetAttribute("Weapon", state.Equipped)
	plr:SetAttribute("Mag", ammo.Mag)
	plr:SetAttribute("Reserve", ammo.Reserve)
	plr:SetAttribute("Reloading", state.Reloading)
end

local function isFinite(vector: Vector3): boolean
	local size = vector.Magnitude
	return size == size and size < math.huge
end

local function aliveCharacter(plr: Player): (Model?, BasePart?)
	local character = plr.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not humanoid or humanoid.Health <= 0 or not head or not head:IsA("BasePart") then
		return nil, nil
	end
	return character, head
end

local function areEnemies(attacker: Player, victim: Player): boolean
	if attacker == victim then return false end
	return attacker.Team == nil or attacker.Team ~= victim.Team
end

local function falloff(weapon: Weapon, distance: number): number
	if distance <= weapon.FalloffStart then return 1 end
	local span = math.max(weapon.Range - weapon.FalloffStart, 1)
	local t = math.clamp((distance - weapon.FalloffStart) / span, 0, 1)
	return 1 + (weapon.MinDamageScale - 1) * t
end

local function creditedKiller(victim: Player): DamageRecord?
	local record = lastDamage[victim]
	if not record or os.clock() - record.Time > KILL_CREDIT_SECONDS then return nil end
	if record.Attacker.Parent ~= Players then return nil end
	return record
end

local function onCharacterAdded(plr: Player, character: Model)
	local state = newState()
	states[plr] = state
	lastDamage[plr] = nil
	syncAmmo(plr, state)

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		local record = creditedKiller(plr)
		lastDamage[plr] = nil
		local killer = record and record.Attacker
		local weaponId = record and record.Weapon
		local headshot = record ~= nil and record.Headshot
		for _, callback in killCallbacks do
			task.spawn(callback, killer, plr, weaponId, headshot)
		end
	end)
end

local function onPlayerAdded(plr: Player)
	plr.CharacterAdded:Connect(function(character)
		onCharacterAdded(plr, character)
	end)
	if plr.Character then
		onCharacterAdded(plr, plr.Character)
	end
end

function WeaponService:Init()
	remotes = ReplicatedStorage.Remotes
end

function WeaponService:Start()
	remotes.Fire.OnServerEvent:Connect(function(plr, origin, direction)
		self:Fire(plr, origin, direction)
	end)
	remotes.Reload.OnServerEvent:Connect(function(plr)
		self:Reload(plr)
	end)
	remotes.Equip.OnServerEvent:Connect(function(plr, weaponId)
		self:Equip(plr, weaponId)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, plr in Players:GetPlayers() do
		task.spawn(onPlayerAdded, plr)
	end

	Players.PlayerRemoving:Connect(function(plr)
		states[plr] = nil
		lastDamage[plr] = nil
	end)
end

function WeaponService:OnKill(callback: KillCallback)
	table.insert(killCallbacks, callback)
end

function WeaponService:Fire(plr: Player, origin: unknown, direction: unknown)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return end
	if not isFinite(origin) or not isFinite(direction) or direction.Magnitude < 0.5 then return end

	local state = states[plr]
	local character, head = aliveCharacter(plr)
	if not state or not character or not head or state.Reloading then return end

	local weapon = WeaponConfig.Weapons[state.Equipped]
	local ammo = state.Ammo[state.Equipped]
	local now = os.clock()
	if ammo.Mag <= 0 then return end
	if now - state.LastShot < FIRE_RATE_TOLERANCE / weapon.FireRate then return end
	if (origin - head.Position).Magnitude > MAX_ORIGIN_OFFSET then return end

	state.LastShot = now
	ammo.Mag -= 1
	syncAmmo(plr, state)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local ray = direction.Unit * weapon.Range
	local result = workspace:Raycast(origin, ray, params)
	local hitPosition = if result then result.Position else origin + ray
	remotes.ShotFired:FireAllClients(plr, origin, hitPosition)

	if result then
		self:ApplyHit(plr, state.Equipped, result, (hitPosition - origin).Magnitude)
	end
end

function WeaponService:ApplyHit(attacker: Player, weaponId: string, result: RaycastResult, distance: number)
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not humanoid or humanoid.Health <= 0 then return end

	local victim = Players:GetPlayerFromCharacter(model)
	if victim and not areEnemies(attacker, victim) then return end

	local weapon = WeaponConfig.Weapons[weaponId]
	local headshot = result.Instance.Name == "Head"
	local damage = weapon.Damage * falloff(weapon, distance)
	if headshot then
		damage *= weapon.HeadshotMultiplier
	end

	if victim then
		lastDamage[victim] = { Attacker = attacker, Weapon = weaponId, Headshot = headshot, Time = os.clock() }
	end

	humanoid:TakeDamage(damage)
	remotes.HitConfirm:FireClient(attacker, headshot, humanoid.Health <= 0)
end

function WeaponService:Reload(plr: Player)
	local state = states[plr]
	if not state or state.Reloading then return end

	local weaponId = state.Equipped
	local weapon = WeaponConfig.Weapons[weaponId]
	local ammo = state.Ammo[weaponId]
	if ammo.Mag >= weapon.MagSize or ammo.Reserve <= 0 then return end

	state.Reloading = true
	state.ReloadToken += 1
	local token = state.ReloadToken
	syncAmmo(plr, state)

	task.delay(weapon.ReloadTime, function()
		if states[plr] ~= state or state.ReloadToken ~= token then return end
		local loaded = math.min(weapon.MagSize - ammo.Mag, ammo.Reserve)
		ammo.Mag += loaded
		ammo.Reserve -= loaded
		state.Reloading = false
		syncAmmo(plr, state)
		LogConfig.Info("Weapon", plr.Name, "reloaded", weaponId)
	end)
end

function WeaponService:Equip(plr: Player, weaponId: unknown)
	local state = states[plr]
	if not state or typeof(weaponId) ~= "string" or not state.Ammo[weaponId] then return end
	if state.Equipped == weaponId then return end

	state.Equipped = weaponId
	state.Reloading = false
	state.ReloadToken += 1
	state.LastShot = os.clock()
	syncAmmo(plr, state)
end

return WeaponService
