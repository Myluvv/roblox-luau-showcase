-- Connected Discord-GitHub
-- ServerScriptService/Services/MatchService
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local MatchConfig = require(Config.MatchConfig)
local LogConfig = require(Config.LogConfig)

type MatchState = "Waiting" | "Active" | "Intermission"

type Combatant = {
	Name: string,
	Team: Team?,
	Player: Player?,
}

local MatchService = {}

local STATS = { "Kills", "Deaths" }

local Weapons, Capture, Bots, remotes
local state: MatchState = "Waiting"
local teams: { Team } = {}
local scores: { [Team]: number } = {}
local roundOver = false
local winner: Team? = nil

local function setState(newState: MatchState, timeLeft: number)
	state = newState
	workspace:SetAttribute("MatchState", newState)
	workspace:SetAttribute("TimeLeft", timeLeft)
end

local function createTeams()
	for _, info in MatchConfig.Teams do
		local team = Teams:FindFirstChild(info.Name) or Instance.new("Team")
		team.Name = info.Name
		team.TeamColor = info.Color
		team.AutoAssignable = false
		team.Parent = Teams
		table.insert(teams, team)
	end
end

local function teamBySize(largest: boolean): Team
	local best, bestCount = teams[1], #teams[1]:GetPlayers()
	for _, team in teams do
		local count = #team:GetPlayers()
		if (largest and count > bestCount) or (not largest and count < bestCount) then
			best, bestCount = team, count
		end
	end
	return best
end

local function makeLeaderstats(plr: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in STATS do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = plr
end

local function addStat(plr: Player, name: string, amount: number)
	local stats = plr:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	if value then
		value.Value += amount
	end
end

local function resetStats(plr: Player)
	local stats = plr:FindFirstChild("leaderstats")
	if not stats then return end
	for _, name in STATS do
		stats[name].Value = 0
	end
end

local function enoughPlayers(): boolean
	local realPlayers = #Players:GetPlayers()
	return realPlayers > 0 and realPlayers + Bots:Count() >= MatchConfig.MinPlayers
end

local function onPlayerAdded(plr: Player)
	makeLeaderstats(plr)
	plr.Team = teamBySize(false)
end

function MatchService:Init(services)
	Weapons = services.WeaponService
	Capture = services.CaptureService
	Bots = services.BotService
	remotes = ReplicatedStorage.Remotes
end

function MatchService:Start()
	createTeams()
	Players.RespawnTime = MatchConfig.RespawnSeconds

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, plr in Players:GetPlayers() do
		onPlayerAdded(plr)
	end

	Weapons:OnKill(function(killer, victim, weaponId, headshot)
		self:RegisterKill(killer, victim, weaponId, headshot)
	end)

	task.spawn(function()
		while true do
			self:WaitForPlayers()
			self:RunRound()
			self:Intermission()
		end
	end)
end

function MatchService:GetState(): MatchState
	return state
end

function MatchService:AddScore(team: Team, amount: number)
	if state ~= "Active" or roundOver then return end
	scores[team] = (scores[team] or 0) + amount
	team:SetAttribute("Score", scores[team])
	if scores[team] >= MatchConfig.ScoreToWin then
		self:EndRound(team)
	end
end

function MatchService:RegisterKill(killer: Combatant?, victim: Combatant, weaponId: string?, headshot: boolean)
	if victim.Player then
		addStat(victim.Player, "Deaths", 1)
	end
	if killer and killer.Name ~= victim.Name then
		if killer.Player then
			addStat(killer.Player, "Kills", 1)
		end
		if killer.Team then
			self:AddScore(killer.Team, MatchConfig.KillPoints)
		end
	end
	local killerTeam = killer and killer.Team and killer.Team.Name
	local victimTeam = victim.Team and victim.Team.Name
	remotes.KillFeed:FireAllClients(killer and killer.Name, victim.Name, weaponId, headshot, killerTeam, victimTeam)
end

function MatchService:EndRound(team: Team?)
	roundOver = true
	winner = team
end

function MatchService:Leader(): Team?
	local best, bestScore, tied = nil, -1, false
	for _, team in teams do
		local score = scores[team] or 0
		if score > bestScore then
			best, bestScore, tied = team, score, false
		elseif score == bestScore then
			tied = true
		end
	end
	return if tied then nil else best
end

function MatchService:Rebalance()
	for _, plr in Players:GetPlayers() do
		if not plr.Team then
			plr.Team = teamBySize(false)
		end
	end

	while true do
		local largest, smallest = teamBySize(true), teamBySize(false)
		local members = largest:GetPlayers()
		if #members - #smallest:GetPlayers() <= 1 then break end
		members[math.random(#members)].Team = smallest
	end
end

function MatchService:WaitForPlayers()
	setState("Waiting", 0)
	while not enoughPlayers() do
		task.wait(1)
	end
end

function MatchService:RunRound()
	roundOver, winner = false, nil
	for _, team in teams do
		scores[team] = 0
		team:SetAttribute("Score", 0)
	end

	self:Rebalance()
	Capture:Reset()
	for _, plr in Players:GetPlayers() do
		resetStats(plr)
		task.spawn(plr.LoadCharacter, plr)
	end
	Bots:Reset()

	local endsAt = os.clock() + MatchConfig.RoundSeconds
	setState("Active", MatchConfig.RoundSeconds)
	Capture:SetActive(true)
	LogConfig.Info("Match", "Round started")

	while not roundOver do
		local timeLeft = math.max(0, math.ceil(endsAt - os.clock()))
		workspace:SetAttribute("TimeLeft", timeLeft)
		if timeLeft <= 0 then
			self:EndRound(self:Leader())
		elseif not enoughPlayers() then
			self:EndRound(nil)
		else
			task.wait(1)
		end
	end

	Capture:SetActive(false)
	LogConfig.Info("Match", "Round over, winner:", winner and winner.Name or "draw")
end

function MatchService:Intermission()
	setState("Intermission", MatchConfig.IntermissionSeconds)
	remotes.RoundEnded:FireAllClients(winner and winner.Name)

	for timeLeft = MatchConfig.IntermissionSeconds, 1, -1 do
		workspace:SetAttribute("TimeLeft", timeLeft)
		task.wait(1)
	end
end

return MatchService
