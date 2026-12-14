-- Connected Discord-GitHub
-- ReplicatedStorage/Shared/Config/WeaponConfig
export type Weapon = {
	Name: string,
	Damage: number,
	HeadshotMultiplier: number,
	FireRate: number,
	MagSize: number,
	ReserveAmmo: number,
	ReloadTime: number,
	Range: number,
	FalloffStart: number,
	MinDamageScale: number,
	Spread: number,
	Automatic: boolean,
}

local WeaponConfig = {}

WeaponConfig.Weapons = {
	Rifle = {
		Name = "M4 Rifle",
		Damage = 24,
		HeadshotMultiplier = 1.8,
		FireRate = 10,
		MagSize = 30,
		ReserveAmmo = 120,
		ReloadTime = 2.2,
		Range = 600,
		FalloffStart = 150,
		MinDamageScale = 0.6,
		Spread = 1.2,
		Automatic = true,
	},
	SMG = {
		Name = "MP5",
		Damage = 17,
		HeadshotMultiplier = 1.5,
		FireRate = 14,
		MagSize = 32,
		ReserveAmmo = 160,
		ReloadTime = 1.8,
		Range = 300,
		FalloffStart = 60,
		MinDamageScale = 0.5,
		Spread = 2.5,
		Automatic = true,
	},
	Sniper = {
		Name = "Bolt Sniper",
		Damage = 90,
		HeadshotMultiplier = 2,
		FireRate = 0.8,
		MagSize = 5,
		ReserveAmmo = 25,
		ReloadTime = 3,
		Range = 1200,
		FalloffStart = 1200,
		MinDamageScale = 1,
		Spread = 0,
		Automatic = false,
	},
	Pistol = {
		Name = "Sidearm",
		Damage = 28,
		HeadshotMultiplier = 1.6,
		FireRate = 5,
		MagSize = 12,
		ReserveAmmo = 48,
		ReloadTime = 1.4,
		Range = 250,
		FalloffStart = 50,
		MinDamageScale = 0.55,
		Spread = 1.5,
		Automatic = false,
	},
} :: { [string]: Weapon }

WeaponConfig.Loadout = { "Rifle", "SMG", "Sniper", "Pistol" }

return WeaponConfig
