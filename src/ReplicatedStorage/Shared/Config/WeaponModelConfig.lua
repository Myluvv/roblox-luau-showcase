-- Connected Discord-GitHub
-- ReplicatedStorage/Shared/Config/WeaponModelConfig
export type ModelPart = {
	Name: string,
	Size: Vector3,
	Offset: CFrame,
	Color: Color3,
	Material: Enum.Material,
}

export type WeaponModel = {
	Grip: CFrame,
	Muzzle: Vector3,
	Parts: { ModelPart },
}

local METAL = Color3.fromRGB(45, 47, 45)
local DARK = Color3.fromRGB(28, 29, 28)
local OLIVE = Color3.fromRGB(88, 96, 62)
local TAN = Color3.fromRGB(160, 138, 98)
local WOOD = Color3.fromRGB(110, 72, 44)

local function part(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): ModelPart
	return {
		Name = name,
		Size = size,
		Offset = offset,
		Color = color,
		Material = material or Enum.Material.Metal,
	}
end

local WeaponModelConfig = {}

WeaponModelConfig.Models = {
	Rifle = {
		Grip = CFrame.new(0, -0.55, 0.45),
		Muzzle = Vector3.new(0, 0.1, -2.75),
		Parts = {
			part("Receiver", Vector3.new(0.35, 0.55, 2), CFrame.new(), OLIVE),
			part("Barrel", Vector3.new(0.16, 0.16, 1.6), CFrame.new(0, 0.1, -1.8), METAL),
			part("Handguard", Vector3.new(0.3, 0.35, 0.9), CFrame.new(0, 0.05, -1.3), DARK),
			part("Stock", Vector3.new(0.3, 0.5, 1), CFrame.new(0, -0.05, 1.45), OLIVE),
			part("Grip", Vector3.new(0.25, 0.6, 0.3), CFrame.new(0, -0.5, 0.45) * CFrame.Angles(math.rad(-15), 0, 0), DARK),
			part("Magazine", Vector3.new(0.22, 0.75, 0.38), CFrame.new(0, -0.6, -0.35) * CFrame.Angles(math.rad(10), 0, 0), DARK),
			part("Sight", Vector3.new(0.14, 0.2, 0.6), CFrame.new(0, 0.37, 0), METAL),
		},
	},
	SMG = {
		Grip = CFrame.new(0, -0.5, 0.3),
		Muzzle = Vector3.new(0, 0.08, -1.35),
		Parts = {
			part("Receiver", Vector3.new(0.35, 0.5, 1.4), CFrame.new(), DARK),
			part("Barrel", Vector3.new(0.18, 0.18, 0.65), CFrame.new(0, 0.08, -1.02), METAL),
			part("Grip", Vector3.new(0.25, 0.55, 0.3), CFrame.new(0, -0.45, 0.3) * CFrame.Angles(math.rad(-15), 0, 0), DARK),
			part("Magazine", Vector3.new(0.2, 1, 0.28), CFrame.new(0, -0.7, -0.35), METAL),
			part("Stock", Vector3.new(0.12, 0.35, 0.7), CFrame.new(0, 0, 1.05), METAL),
			part("Accent", Vector3.new(0.37, 0.1, 0.8), CFrame.new(0, 0.2, -0.1), TAN),
		},
	},
	Sniper = {
		Grip = CFrame.new(0, -0.5, 0.55),
		Muzzle = Vector3.new(0, 0.1, -3.85),
		Parts = {
			part("Receiver", Vector3.new(0.32, 0.45, 2.2), CFrame.new(), WOOD, Enum.Material.Wood),
			part("Barrel", Vector3.new(0.14, 0.14, 2.7), CFrame.new(0, 0.1, -2.5), METAL),
			part("Scope", Vector3.new(0.26, 0.26, 1.3), CFrame.new(0, 0.48, -0.1), DARK),
			part("ScopeMount", Vector3.new(0.12, 0.18, 0.5), CFrame.new(0, 0.3, -0.1), METAL),
			part("Stock", Vector3.new(0.32, 0.6, 1.3), CFrame.new(0, -0.1, 1.7), WOOD, Enum.Material.Wood),
			part("Grip", Vector3.new(0.24, 0.5, 0.3), CFrame.new(0, -0.42, 0.55) * CFrame.Angles(math.rad(-20), 0, 0), WOOD, Enum.Material.Wood),
			part("Bolt", Vector3.new(0.35, 0.08, 0.08), CFrame.new(0.2, 0.15, 0.4), METAL),
		},
	},
	Pistol = {
		Grip = CFrame.new(0, -0.45, 0.25),
		Muzzle = Vector3.new(0, 0.05, -0.55),
		Parts = {
			part("Slide", Vector3.new(0.24, 0.32, 1.05), CFrame.new(), METAL),
			part("Frame", Vector3.new(0.22, 0.12, 0.9), CFrame.new(0, -0.2, -0.05), DARK),
			part("Grip", Vector3.new(0.22, 0.65, 0.32), CFrame.new(0, -0.45, 0.25) * CFrame.Angles(math.rad(-15), 0, 0), DARK),
		},
	},
} :: { [string]: WeaponModel }

return WeaponModelConfig
