-- Connected Discord-GitHub
-- StarterPlayer/StarterPlayerScripts/WeaponHotbar
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("WeaponConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local SLOT_WIDTH = 110
local SLOT_HEIGHT = 46
local SLOT_GAP = 6
local SLOT_COLOR = Color3.fromRGB(20, 22, 20)
local KEY_COLOR = Color3.fromRGB(255, 200, 110)
local CONTROLS_HINT = "1-4 Switch  •  R Reload  •  Click Shoot"
local AMMO_LABEL_CLEARANCE = 296
local BOTTOM_OFFSET = 34
local RAISED_OFFSET = 56

local gui = Instance.new("ScreenGui")
gui.Name = "WeaponHotbar"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Size = UDim2.fromOffset(#WeaponConfig.Loadout * (SLOT_WIDTH + SLOT_GAP) - SLOT_GAP, SLOT_HEIGHT)
bar.BackgroundTransparency = 1
bar.Parent = gui

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, SLOT_GAP)
layout.Parent = bar

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Size = UDim2.fromOffset(bar.Size.X.Offset, 18)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamBold
hint.TextSize = 13
hint.TextColor3 = Color3.fromRGB(220, 220, 210)
hint.TextStrokeTransparency = 0.5
hint.Text = CONTROLS_HINT
hint.Parent = gui

local slots: { [string]: TextButton } = {}

local function createSlot(index: number, weaponId: string): TextButton
	local slot = Instance.new("TextButton")
	slot.Name = weaponId
	slot.LayoutOrder = index
	slot.Size = UDim2.fromOffset(SLOT_WIDTH, SLOT_HEIGHT)
	slot.BackgroundColor3 = SLOT_COLOR
	slot.AutoButtonColor = false
	slot.Font = Enum.Font.GothamBold
	slot.TextSize = 14
	slot.TextColor3 = Color3.new(1, 1, 1)
	slot.Text = WeaponConfig.Weapons[weaponId].Name
	slot.Parent = bar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = slot

	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = Color3.new(1, 1, 1)
	border.Thickness = 2
	border.Parent = slot

	local key = Instance.new("TextLabel")
	key.Position = UDim2.fromOffset(6, 3)
	key.Size = UDim2.fromOffset(14, 14)
	key.BackgroundTransparency = 1
	key.Font = Enum.Font.GothamBlack
	key.TextSize = 12
	key.TextColor3 = KEY_COLOR
	key.Text = tostring(index)
	key.Parent = slot

	slot.Activated:Connect(function()
		remotes.Equip:FireServer(weaponId)
	end)

	return slot
end

local function updateSlots()
	local equipped = player:GetAttribute("Weapon")
	for weaponId, slot in slots do
		local active = weaponId == equipped
		slot.BackgroundTransparency = if active then 0.1 else 0.5
		slot.TextTransparency = if active then 0 else 0.4
		local border = slot:FindFirstChildOfClass("UIStroke")
		if border then
			border.Enabled = active
		end
	end
end

local function placeBar()
	local width = workspace.CurrentCamera.ViewportSize.X
	local clear = (width - bar.Size.X.Offset) / 2 >= AMMO_LABEL_CLEARANCE
	local offset = if clear then BOTTOM_OFFSET else BOTTOM_OFFSET + RAISED_OFFSET
	bar.Position = UDim2.new(0.5, 0, 1, -offset)
	hint.Position = UDim2.new(0.5, 0, 1, -(offset - 24))
end

for index, weaponId in WeaponConfig.Loadout do
	slots[weaponId] = createSlot(index, weaponId)
end

workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeBar)
placeBar()

player:GetAttributeChangedSignal("Weapon"):Connect(updateSlots)
updateSlots()
