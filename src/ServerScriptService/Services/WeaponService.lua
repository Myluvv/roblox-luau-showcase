-- Connected Discord-GitHub
-- ServerScriptService/Services/WeaponService
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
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

export type Combatant = {
	Name: string,
	Team: Team?,
	Player: Player?,
}

type DamageRecord = {
	Attacker: Combatant,
	Weapon: string,
	Headshot: boolean,
	Time: number,
}

export type KillCallback = (killer: Combatant?, victim: Combatant, weaponId: string?, headshot: boolean) -> ()

local WeaponService = {}

local FIRE_RATE_TOLERANCE = 0.9
local MAX_ORIGIN_OFFSET = 6
local KILL_CREDIT_SECONDS = 10
local TEAM_ATTRIBUTE = "Team"

local remotes: Folder
local states: { [Player]: PlayerState } = {}
local lastDamage: { [Humanoid]: DamageRecord } = {}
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

local function combatantOf(model: Model): Combatant?
	local plr = Players:GetPlayerFromCharacter(model)
	if plr then
		return { Name = plr.Name, Team = plr.Team, Player = plr }
	end
	local teamName = model:GetAttribute(TEAM_ATTRIBUTE)
	if typeof(teamName) ~= "string" then return nil end
	local team = Teams:FindFirstChild(teamName)
	return { Name = model.Name, Team = if team and team:IsA("Team") then team else nil, Player = nil }
end

local function areEnemies(attacker: Combatant, victim: Combatant): boolean
	if attacker.Name == victim.Name and attacker.Player == victim.Player then return false end
	return attacker.Team == nil or attacker.Team ~= victim.Team
end

local function falloff(weapon: Weapon, distance: number): number
	if distance <= weapon.FalloffStart then return 1 end
	local span = math.max(weapon.Range - weapon.FalloffStart, 1)
	local t = math.clamp((distance - weapon.FalloffStart) / span, 0, 1)
	return 1 + (weapon.MinDamageScale - 1) * t
end

local function creditedKiller(humanoid: Humanoid): DamageRecord?
	local record = lastDamage[humanoid]
	if not record or os.clock() - record.Time > KILL_CREDIT_SECONDS then return nil end
	local attacker = record.Attacker.Player
	if attacker and attacker.Parent ~= Players then return nil end
	return record
end

local function watchDeath(model: Model, humanoid: Humanoid)
	humanoid.Destroying:Once(function()
		lastDamage[humanoid] = nil
	end)
	humanoid.Died:Once(function()
		local victim = combatantOf(model)
		local record = creditedKiller(humanoid)
		lastDamage[humanoid] = nil
		if not victim then return end

		local killer = record and record.Attacker
		local weaponId = record and record.Weapon
		local headshot = record ~= nil and record.Headshot
		for _, callback in killCallbacks do
			task.spawn(callback, killer, victim, weaponId, headshot)
		end
	end)
end

local function onCharacterAdded(plr: Player, character: Model)
	local state = newState()
	states[plr] = state
	syncAmmo(plr, state)

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	watchDeath(character, humanoid)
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
	end)
end

function WeaponService:OnKill(callback: KillCallback)
	table.insert(killCallbacks, callback)
end

function WeaponService:Track(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		watchDeath(model, humanoid)
	end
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

	self:Shoot(plr, character, state.Equipped, origin, direction)
end

function WeaponService:Shoot(shooter: Player | Model, character: Model, weaponId: string, origin: Vector3, direction: Vector3)
	local attacker = combatantOf(character)
	local weapon = WeaponConfig.Weapons[weaponId]
	if not attacker or not weapon then return end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local ray = direction.Unit * weapon.Range
	local result = workspace:Raycast(origin, ray, params)
	local hitPosition = if result then result.Position else origin + ray
	remotes.ShotFired:FireAllClients(shooter, origin, hitPosition)

	if result then
		self:ApplyHit(attacker, weaponId, result, (hitPosition - origin).Magnitude)
	end
end

function WeaponService:ApplyHit(attacker: Combatant, weaponId: string, result: RaycastResult, distance: number)
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not humanoid or humanoid.Health <= 0 then return end

	local victim = combatantOf(model)
	if victim and not areEnemies(attacker, victim) then return end

	local weapon = WeaponConfig.Weapons[weaponId]
	local headshot = result.Instance.Name == "Head"
	local damage = weapon.Damage * falloff(weapon, distance)
	if headshot then
		damage *= weapon.HeadshotMultiplier
	end

	if victim then
		lastDamage[humanoid] = { Attacker = attacker, Weapon = weaponId, Headshot = headshot, Time = os.clock() }
	end

	humanoid:TakeDamage(damage)
	if attacker.Player then
		remotes.HitConfirm:FireClient(attacker.Player, headshot, humanoid.Health <= 0)
	end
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
