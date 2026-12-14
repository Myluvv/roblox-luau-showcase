-- Connected Discord-GitHub
-- ServerScriptService/Services/CaptureService
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local MatchConfig = require(Config.MatchConfig)
local LogConfig = require(Config.LogConfig)

local CaptureConfig = MatchConfig.Capture

type Zone = {
	Part: BasePart,
	Team: Team?,
	Owner: Team?,
	Progress: number,
}

local CaptureService = {}

local MAX_PROGRESS = 100

local Match, Bots
local zones: { Zone } = {}
local active = false
local scoreTimer = 0

local function isInside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X
		and math.abs(offset.Z) <= half.Z
		and offset.Y >= -half.Y
		and offset.Y <= half.Y + CaptureConfig.ZoneHeight
end

local function countInside(counts: { [Team]: number }, zone: Zone, team: Team?, character: Model?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if team and humanoid and humanoid.Health > 0 and root and isInside(zone.Part, root.Position) then
		counts[team] = (counts[team] or 0) + 1
	end
end

local function playersInZone(zone: Zone): { [Team]: number }
	local counts = {}
	for _, plr in Players:GetPlayers() do
		countInside(counts, zone, plr.Team, plr.Character)
	end
	for _, bot in Bots:GetActive() do
		countInside(counts, zone, bot.Team, bot.Model)
	end
	return counts
end

local function onlyTeam(counts: { [Team]: number }): (Team?, number)
	local found, amount = nil, 0
	for team, count in counts do
		if found then return nil, 0 end
		found, amount = team, count
	end
	return found, amount
end

local function syncZone(zone: Zone)
	local part = zone.Part
	part:SetAttribute("Owner", zone.Owner and zone.Owner.Name or "")
	part:SetAttribute("CapturingTeam", zone.Team and zone.Team.Name or "")
	part:SetAttribute("Progress", math.floor(zone.Progress))
	part.Color = if zone.Owner then zone.Owner.TeamColor.Color else CaptureConfig.NeutralColor
end

local function stepZone(zone: Zone, dt: number)
	local team, count = onlyTeam(playersInZone(zone))
	if not team then return end

	local rate = CaptureConfig.RatePerPlayer * math.min(count, CaptureConfig.MaxCapturers) * dt
	local before = zone.Owner

	if zone.Team == nil or zone.Team == team then
		zone.Team = team
		zone.Progress = math.min(zone.Progress + rate, MAX_PROGRESS)
		if zone.Progress >= MAX_PROGRESS then
			zone.Owner = team
		end
	else
		zone.Progress -= rate
		if zone.Progress <= 0 then
			zone.Progress = 0
			zone.Team = nil
			zone.Owner = nil
		end
	end

	if zone.Owner ~= before then
		LogConfig.Info("Capture", zone.Part.Name, "is now", zone.Owner and zone.Owner.Name or "neutral")
	end
	syncZone(zone)
end

function CaptureService:Init(services)
	Match = services.MatchService
	Bots = services.BotService
end

function CaptureService:Start()
	local folder = workspace:FindFirstChild(CaptureConfig.FolderName)
	if not folder then
		LogConfig.Warn("Capture", "No", CaptureConfig.FolderName, "folder in Workspace, capture points disabled")
		return
	end

	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(zones, { Part = part, Team = nil, Owner = nil, Progress = 0 })
		end
	end
	self:Reset()

	task.spawn(function()
		while true do
			local dt = task.wait(CaptureConfig.TickSeconds)
			if active then
				self:Step(dt)
			end
		end
	end)
end

function CaptureService:Step(dt: number)
	for _, zone in zones do
		stepZone(zone, dt)
	end

	scoreTimer += dt
	if scoreTimer < CaptureConfig.ScoreInterval then return end
	scoreTimer -= CaptureConfig.ScoreInterval

	for _, zone in zones do
		if zone.Owner then
			Match:AddScore(zone.Owner, CaptureConfig.ScorePerPoint)
		end
	end
end

function CaptureService:SetActive(value: boolean)
	active = value
end

function CaptureService:Reset()
	scoreTimer = 0
	for _, zone in zones do
		zone.Team = nil
		zone.Owner = nil
		zone.Progress = 0
		syncZone(zone)
	end
end

return CaptureService
