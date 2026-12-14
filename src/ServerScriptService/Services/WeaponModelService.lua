-- Connected Discord-GitHub
-- ServerScriptService/Services/WeaponModelService
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponModelConfig = require(ReplicatedStorage.Shared.Config.WeaponModelConfig)

local WeaponModelService = {}

local HAND_TIMEOUT = 5
local MODEL_ATTRIBUTE = "WeaponModel"

local function rightHand(character: Model): BasePart?
	local deadline = os.clock() + HAND_TIMEOUT
	while character.Parent and os.clock() < deadline do
		local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
		if hand and hand:IsA("BasePart") then
			return hand
		end
		task.wait(0.1)
	end
	return nil
end

local function buildTool(weaponId: string): Tool?
	local model = WeaponModelConfig.Models[weaponId]
	if not model then return nil end

	local tool = Instance.new("Tool")
	tool.Name = weaponId
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.RequiresHandle = true
	tool.Grip = model.Grip
	tool:SetAttribute(MODEL_ATTRIBUTE, true)

	local handle: BasePart? = nil
	for index, info in model.Parts do
		local part = Instance.new("Part")
		part.Name = if index == 1 then "Handle" else info.Name
		part.Size = info.Size
		part.Color = info.Color
		part.Material = info.Material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false

		if handle then
			part.CFrame = handle.CFrame * info.Offset
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		else
			part.CFrame = CFrame.new()
			handle = part
		end
		part.Parent = tool
	end

	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = model.Muzzle
	muzzle.Parent = handle

	return tool
end

local function equip(plr: Player)
	local character = plr.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then return end
	if not character:FindFirstChild("RightHand") and not character:FindFirstChild("Right Arm") then return end

	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute(MODEL_ATTRIBUTE) then
			child:Destroy()
		end
	end

	local tool = buildTool(plr:GetAttribute("Weapon") or "")
	if tool then
		tool.Parent = character
	end
end

local function onCharacterAdded(plr: Player, character: Model)
	if rightHand(character) and plr.Character == character then
		equip(plr)
	end
end

local function onPlayerAdded(plr: Player)
	plr:GetAttributeChangedSignal("Weapon"):Connect(function()
		equip(plr)
	end)
	plr.CharacterAdded:Connect(function(character)
		onCharacterAdded(plr, character)
	end)
	if plr.Character then
		task.spawn(onCharacterAdded, plr, plr.Character)
	end
end

function WeaponModelService:Build(weaponId: string): Tool?
	return buildTool(weaponId)
end

function WeaponModelService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, plr in Players:GetPlayers() do
		onPlayerAdded(plr)
	end
end

return WeaponModelService
