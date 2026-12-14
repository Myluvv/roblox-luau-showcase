-- Connected Discord-GitHub
-- ReplicatedStorage/Shared/Config/MatchConfig
local MatchConfig = {
	Teams = {
		{ Name = "Alpha", Color = BrickColor.new("Bright blue") },
		{ Name = "Bravo", Color = BrickColor.new("Bright red") },
	},

	MinPlayers = 2,
	RoundSeconds = 600,
	IntermissionSeconds = 15,
	RespawnSeconds = 5,
	ScoreToWin = 500,
	KillPoints = 5,

	Capture = {
		FolderName = "CapturePoints",
		TickSeconds = 0.5,
		ZoneHeight = 10,
		RatePerPlayer = 8,
		MaxCapturers = 3,
		ScoreInterval = 5,
		ScorePerPoint = 5,
		NeutralColor = Color3.fromRGB(170, 170, 170),
	},
}

return MatchConfig
