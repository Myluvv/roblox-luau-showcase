-- Connected Discord-GitHub
-- ReplicatedStorage/Shared/Config/BotConfig
local BotConfig = {
	Enabled = true,
	PerTeam = 3,
	NamePrefix = "[BOT] ",
	Names = { "Viper", "Ghost", "Hawk", "Raven", "Bishop", "Nomad", "Sable", "Kilo", "Atlas", "Rook" },
	Weapons = { "Rifle", "SMG", "Pistol" },

	ThinkSeconds = 0.2,
	SyncSeconds = 1,

	SightRange = 160,
	HoldRange = 70,
	ReactionSeconds = 0.5,
	FireRateScale = 0.6,
	BaseSpread = 2,
	MoveSpread = 3,
	SpreadPerStud = 0.015,
	AimHeight = 0.5,

	WalkSpeed = 14,
	WaypointReach = 3,
	ArriveDistance = 4,
	ZoneSpread = 6,
	RepathCooldown = 1,
	StuckSeconds = 2,
	StuckDistance = 1.5,
	Agent = {
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 6,
	},

	SkinColor = Color3.fromRGB(204, 142, 105),
	PantsColor = Color3.fromRGB(60, 62, 55),
}

return BotConfig
