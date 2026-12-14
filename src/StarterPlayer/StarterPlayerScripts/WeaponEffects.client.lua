-- Connected Discord-GitHub
-- StarterPlayer/StarterPlayerScripts/WeaponEffects
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")

local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("WeaponConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local FLASH_SECONDS = 0.05
local FLASH_SIZE = 0.6
local FLASH_LENGTH = 1.1
local FLASH_COLOR = Color3.fromRGB(255, 200, 110)
local LIGHT_RANGE = 12
local LIGHT_BRIGHTNESS = 5
local CROSSHAIR_BASE_GAP = 5
local CROSSHAIR_SPREAD_SCALE = 4
local CROSSHAIR_KICK = 5
local CROSSHAIR_MAX_KICK = 14
local CROSSHAIR_RECOVERY = 10

local kick = 0

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
UserInputService.MouseIconEnabled = false

local gui = Instance.new("ScreenGui")
gui.Name = "CrosshairHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local crosshair = Instance.new("Frame")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(0, 0)
crosshair.BackgroundTransparency = 1
crosshair.Parent = gui

local arms: { [Frame]: Vector2 } = {}
for _, direction in { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
	local arm = Instance.new("Frame")
	arm.AnchorPoint = Vector2.new(0.5, 0.5)
	arm.Size = if direction.X == 0 then UDim2.fromOffset(2, 8) else UDim2.fromOffset(8, 2)
	arm.BackgroundColor3 = Color3.new(1, 1, 1)
	arm.BorderSizePixel = 0
	arm.Parent = crosshair
	local stroke = Instance.new("UIStroke")
	stroke.Transparency = 0.5
	stroke.Parent = arm
	arms[arm] = direction
end

local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Size = UDim2.fromOffset(2, 2)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BorderSizePixel = 0
dot.Parent = crosshair

local function muzzleOf(shooter: Instance?): Attachment?
	local character = if shooter and shooter:IsA("Player") then shooter.Character elseif shooter and shooter:IsA("Model") then shooter else nil
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

local function flashPart(size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = FLASH_COLOR
	part.Size = size
	part.CFrame = cframe
	part.Parent = workspace
	Debris:AddItem(part, FLASH_SECONDS)
	return part
end

local function muzzleFlash(shooter: Instance?, _origin: Vector3, hitPosition: Vector3)
	if shooter == player then
		kick = math.min(kick + CROSSHAIR_KICK, CROSSHAIR_MAX_KICK)
	end

	local muzzle = muzzleOf(shooter)
	if not muzzle then return end

	local aim = CFrame.lookAt(muzzle.WorldPosition, hitPosition)
	local core = flashPart(Vector3.one * FLASH_SIZE, aim)
	core.Shape = Enum.PartType.Ball
	flashPart(Vector3.new(FLASH_SIZE / 2, FLASH_SIZE / 2, FLASH_LENGTH), aim * CFrame.new(0, 0, -FLASH_LENGTH / 2))

	local light = Instance.new("PointLight")
	light.Color = FLASH_COLOR
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHTNESS
	light.Parent = core
end

RunService.RenderStepped:Connect(function(dt: number)
	kick *= math.exp(-CROSSHAIR_RECOVERY * dt)

	local mouse = UserInputService:GetMouseLocation()
	crosshair.Position = UDim2.fromOffset(mouse.X, mouse.Y)

	local weapon = WeaponConfig.Weapons[player:GetAttribute("Weapon") or ""]
	local gap = CROSSHAIR_BASE_GAP + kick + (if weapon then weapon.Spread * CROSSHAIR_SPREAD_SCALE else 0)
	for arm, direction in arms do
		arm.Position = UDim2.fromOffset(direction.X * (gap + 4), direction.Y * (gap + 4))
	end
end)

remotes.ShotFired.OnClientEvent:Connect(muzzleFlash)
