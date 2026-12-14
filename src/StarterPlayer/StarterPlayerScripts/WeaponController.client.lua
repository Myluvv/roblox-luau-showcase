-- Connected Discord-GitHub
-- StarterPlayer/StarterPlayerScripts/WeaponController
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("WeaponConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AIM_DISTANCE = 1000
local TRACER_LIFETIME = 0.06
local TRACER_WIDTH = 0.08
local HITMARKER_SECONDS = 0.12

local SLOT_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
}

local triggerHeld = false
local lastShot = 0

local gui = Instance.new("ScreenGui")
gui.Name = "WeaponHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local ammoLabel = Instance.new("TextLabel")
ammoLabel.AnchorPoint = Vector2.new(1, 1)
ammoLabel.Position = UDim2.new(1, -24, 1, -24)
ammoLabel.Size = UDim2.fromOffset(260, 40)
ammoLabel.BackgroundTransparency = 1
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = 26
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
ammoLabel.Parent = gui

local hitmarker = Instance.new("TextLabel")
hitmarker.AnchorPoint = Vector2.new(0.5, 0.5)
hitmarker.Size = UDim2.fromOffset(40, 40)
hitmarker.BackgroundTransparency = 1
hitmarker.Font = Enum.Font.GothamBold
hitmarker.TextSize = 32
hitmarker.Text = "×"
hitmarker.Visible = false
hitmarker.Parent = gui

local function currentWeapon(): WeaponConfig.Weapon?
	return WeaponConfig.Weapons[player:GetAttribute("Weapon") or ""]
end

local function updateAmmo()
	local weapon = currentWeapon()
	if not weapon then
		ammoLabel.Text = ""
		return
	end
	local status = if player:GetAttribute("Reloading") then "Reloading..." else `{player:GetAttribute("Mag")} / {player:GetAttribute("Reserve")}`
	ammoLabel.Text = `{weapon.Name}  {status}`
end

local function aimPoint(character: Model): Vector3
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * AIM_DISTANCE, params)
	return if result then result.Position else ray.Origin + ray.Direction * AIM_DISTANCE
end

local function applySpread(direction: Vector3, degrees: number): Vector3
	if degrees <= 0 then return direction end
	local angle = math.rad(degrees) * math.sqrt(math.random())
	local spin = math.random() * math.pi * 2
	local aim = CFrame.lookAt(Vector3.zero, direction)
	return (aim * CFrame.Angles(0, 0, spin) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function tryFire()
	local weapon = currentWeapon()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not weapon or not character or not humanoid or humanoid.Health <= 0 or not head then return end
	if player:GetAttribute("Reloading") then return end

	if (player:GetAttribute("Mag") or 0) <= 0 then
		remotes.Reload:FireServer()
		return
	end

	local now = os.clock()
	if now - lastShot < 1 / weapon.FireRate then return end
	lastShot = now

	local origin = head.Position
	local direction = applySpread((aimPoint(character) - origin).Unit, weapon.Spread)
	remotes.Fire:FireServer(origin, direction)
end

local function shooterTeam(shooter: Instance?): Team?
	if shooter and shooter:IsA("Player") then
		return shooter.Team
	end
	local team = shooter and Teams:FindFirstChild(shooter:GetAttribute("Team") or "")
	return if team and team:IsA("Team") then team else nil
end

local function drawTracer(shooter: Instance?, origin: Vector3, hitPosition: Vector3)
	local length = (hitPosition - origin).Magnitude
	if length < 0.1 then return end

	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	local team = shooterTeam(shooter)
	tracer.Color = if team then team.TeamColor.Color else Color3.new(1, 0.85, 0.4)
	tracer.Size = Vector3.new(TRACER_WIDTH, TRACER_WIDTH, length)
	tracer.CFrame = CFrame.lookAt(origin, hitPosition) * CFrame.new(0, 0, -length / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, TRACER_LIFETIME)
end

local function showHitmarker(headshot: boolean, killed: boolean)
	local mouse = UserInputService:GetMouseLocation()
	hitmarker.Position = UDim2.fromOffset(mouse.X, mouse.Y)
	hitmarker.TextColor3 = if killed or headshot then Color3.fromRGB(255, 70, 70) else Color3.new(1, 1, 1)
	hitmarker.Visible = true
	task.delay(HITMARKER_SECONDS, function()
		hitmarker.Visible = false
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerHeld = true
		tryFire()
	elseif input.KeyCode == Enum.KeyCode.R then
		remotes.Reload:FireServer()
	elseif SLOT_KEYS[input.KeyCode] then
		local weaponId = WeaponConfig.Loadout[SLOT_KEYS[input.KeyCode]]
		if weaponId then
			remotes.Equip:FireServer(weaponId)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerHeld = false
	end
end)

RunService.RenderStepped:Connect(function()
	local weapon = currentWeapon()
	if triggerHeld and weapon and weapon.Automatic then
		tryFire()
	end
end)

for _, attribute in { "Weapon", "Mag", "Reserve", "Reloading" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateAmmo)
end
updateAmmo()

remotes.ShotFired.OnClientEvent:Connect(drawTracer)
remotes.HitConfirm.OnClientEvent:Connect(showHitmarker)
