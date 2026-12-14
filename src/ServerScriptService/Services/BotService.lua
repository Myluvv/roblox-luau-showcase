-- Connected Discord-GitHub
-- ServerScriptService/Services/BotService
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")

local Config = ReplicatedStorage.Shared.Config
local BotConfig = require(Config.BotConfig)
local MatchConfig = require(Config.MatchConfig)
local WeaponConfig = require(Config.WeaponConfig)
local LogConfig = require(Config.LogConfig)

type Bot = {
	Name: string,
	Team: Team,
	Life: number,
	Model: Model?,
	Humanoid: Humanoid?,
	Weapon: string,
	Mag: number,
	Reloading: boolean,
	LastShot: number,
	Target: Model?,
	ReadyAt: number,
	GoalZone: BasePart?,
	Goal: Vector3,
	Waypoints: { PathWaypoint },
	WaypointIndex: number,
	Pathing: boolean,
	LastRepath: number,
	LastProgress: Vector3,
	LastProgressTime: number,
	Removed: boolean,
}

export type BotBody = {
	Model: Model,
	Team: Team,
}

local BotService = {}

local TEAM_ATTRIBUTE = "Team"
local ANIMATION_PRIORITY = {
	idle = Enum.AnimationPriority.Idle,
	run = Enum.AnimationPriority.Movement,
	toolnone = Enum.AnimationPriority.Action,
}

local Weapons, WeaponModels, Match
local folder: Folder
local teams: { Team } = {}
local bots: { Bot } = {}
local templates: { [Team]: Model } = {}
local animations: { [string]: Animation } = {}
local spawns: { [Team]: { SpawnLocation } } = {}

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function applySpread(direction: Vector3, degrees: number): Vector3
	if degrees <= 0 then return direction end
	local angle = math.rad(degrees) * math.sqrt(math.random())
	local spin = math.random() * math.pi * 2
	local aim = CFrame.lookAt(Vector3.zero, direction)
	return (aim * CFrame.Angles(0, 0, spin) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function buildTemplate(team: Team): Model
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = BotConfig.SkinColor
	description.LeftArmColor = BotConfig.SkinColor
	description.RightArmColor = BotConfig.SkinColor
	description.TorsoColor = team.TeamColor.Color
	description.LeftLegColor = BotConfig.PantsColor
	description.RightLegColor = BotConfig.PantsColor

	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	local animate = model:FindFirstChild("Animate")
	if animate then
		for kind in ANIMATION_PRIORITY do
			local group = animate:FindFirstChild(kind)
			local animation = group and group:FindFirstChildOfClass("Animation")
			if animation and not animations[kind] then
				animations[kind] = animation:Clone()
			end
		end
		animate:Destroy()
	end
	return model
end

local function spawnPoint(team: Team): CFrame
	if not spawns[team] then
		local list = {}
		for _, instance in workspace:GetDescendants() do
			if instance:IsA("SpawnLocation") and not instance.Neutral and instance.TeamColor == team.TeamColor then
				table.insert(list, instance)
			end
		end
		spawns[team] = list
	end

	local list = spawns[team]
	if #list == 0 then
		return CFrame.new(0, 10, 0)
	end
	local spawn = list[math.random(#list)]
	local offset = Vector3.new(math.random(-2, 2), spawn.Size.Y / 2 + 3, math.random(-2, 2))
	return CFrame.new(spawn.Position + offset) * spawn.CFrame.Rotation
end

local function playAnimations(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then return end

	local tracks: { [string]: AnimationTrack } = {}
	for kind, animation in animations do
		local track = animator:LoadAnimation(animation)
		track.Priority = ANIMATION_PRIORITY[kind]
		track.Looped = true
		tracks[kind] = track
	end

	if tracks.idle then tracks.idle:Play() end
	if tracks.toolnone then tracks.toolnone:Play() end

	local run = tracks.run
	if run then
		humanoid.Running:Connect(function(speed: number)
			if speed > 0.5 and not run.IsPlaying then
				run:Play(0.2)
			elseif speed <= 0.5 and run.IsPlaying then
				run:Stop(0.2)
			end
		end)
	end
end

local spawnBody: (bot: Bot) -> ()

local function onDied(bot: Bot, model: Model)
	local life = bot.Life
	bot.Target = nil
	task.delay(MatchConfig.RespawnSeconds, function()
		if model.Parent then
			model:Destroy()
		end
		if bot.Life == life and not bot.Removed then
			spawnBody(bot)
		end
	end)
end

function spawnBody(bot: Bot)
	if bot.Model and bot.Model.Parent then
		bot.Model:Destroy()
	end
	bot.Life += 1

	templates[bot.Team] = templates[bot.Team] or buildTemplate(bot.Team)
	local model = templates[bot.Team]:Clone()
	model.Name = BotConfig.NamePrefix .. bot.Name
	model:SetAttribute(TEAM_ATTRIBUTE, bot.Team.Name)

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = model.Name
	humanoid.WalkSpeed = BotConfig.WalkSpeed

	bot.Weapon = BotConfig.Weapons[math.random(#BotConfig.Weapons)]
	bot.Mag = WeaponConfig.Weapons[bot.Weapon].MagSize
	bot.Reloading = false
	bot.Target = nil
	bot.GoalZone = nil
	bot.Waypoints = {}
	bot.Pathing = false

	model:PivotTo(spawnPoint(bot.Team))
	model.Parent = folder
	if model.PrimaryPart then
		model.PrimaryPart:SetNetworkOwner(nil)
		bot.LastProgress = model.PrimaryPart.Position
	end
	bot.LastProgressTime = os.clock()
	bot.Model, bot.Humanoid = model, humanoid

	local tool = WeaponModels:Build(bot.Weapon)
	if tool then
		tool.Parent = model
		humanoid:EquipTool(tool)
	end
	playAnimations(humanoid)

	Weapons:Track(model)
	humanoid.Died:Once(function()
		onDied(bot, model)
	end)
end

local function freeName(): string
	local used = {}
	for _, bot in bots do
		used[bot.Name] = true
	end
	for _, name in BotConfig.Names do
		if not used[name] then
			return name
		end
	end
	return `Unit{#bots + 1}`
end

local function addBot(team: Team)
	local bot: Bot = {
		Name = freeName(),
		Team = team,
		Life = 0,
		Model = nil,
		Humanoid = nil,
		Weapon = BotConfig.Weapons[1],
		Mag = 0,
		Reloading = false,
		LastShot = 0,
		Target = nil,
		ReadyAt = 0,
		GoalZone = nil,
		Goal = Vector3.zero,
		Waypoints = {},
		WaypointIndex = 1,
		Pathing = false,
		LastRepath = 0,
		LastProgress = Vector3.zero,
		LastProgressTime = 0,
		Removed = false,
	}
	table.insert(bots, bot)
	spawnBody(bot)
	LogConfig.Info("Bots", bot.Name, "joined", team.Name)
end

local function removeBot(bot: Bot)
	bot.Removed = true
	bot.Life += 1
	if bot.Model then
		bot.Model:Destroy()
	end
	table.remove(bots, table.find(bots, bot))
	LogConfig.Info("Bots", bot.Name, "left", bot.Team.Name)
end

local function syncTeams()
	local realPlayers = #Players:GetPlayers()
	for _, team in teams do
		local wanted = if BotConfig.Enabled and realPlayers > 0 then math.max(0, BotConfig.PerTeam - #team:GetPlayers()) else 0
		local current = {}
		for _, bot in bots do
			if bot.Team == team then
				table.insert(current, bot)
			end
		end
		for _ = #current + 1, wanted do
			addBot(team)
		end
		for index = #current, wanted + 1, -1 do
			removeBot(current[index])
		end
	end
end

local function enemiesOf(bot: Bot): { Model }
	local list = {}
	for _, plr in Players:GetPlayers() do
		if plr.Team ~= bot.Team and plr.Character then
			table.insert(list, plr.Character)
		end
	end
	for _, other in bots do
		if other.Team ~= bot.Team and other.Model then
			table.insert(list, other.Model)
		end
	end
	return list
end

local function canSee(bot: Bot, head: BasePart, target: Model): boolean
	local targetHead = target:FindFirstChild("Head")
	if not targetHead or not targetHead:IsA("BasePart") then return false end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { bot.Model :: Model }
	local result = workspace:Raycast(head.Position, targetHead.Position - head.Position, params)
	return result ~= nil and result.Instance:IsDescendantOf(target)
end

local function findTarget(bot: Bot, head: BasePart): Model?
	local best, bestDistance = nil, BotConfig.SightRange
	for _, enemy in enemiesOf(bot) do
		local humanoid = enemy:FindFirstChildOfClass("Humanoid")
		local root = enemy:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - head.Position).Magnitude
			if distance < bestDistance and canSee(bot, head, enemy) then
				best, bestDistance = enemy, distance
			end
		end
	end
	return best
end

local function pickZone(bot: Bot, position: Vector3): BasePart?
	local zones = workspace:FindFirstChild(MatchConfig.Capture.FolderName)
	if not zones then return nil end

	local best, bestDistance, fallback, fallbackDistance = nil, math.huge, nil, math.huge
	for _, zone in zones:GetChildren() do
		if zone:IsA("BasePart") then
			local distance = flatDistance(zone.Position, position)
			if zone:GetAttribute("Owner") ~= bot.Team.Name then
				if distance < bestDistance then
					best, bestDistance = zone, distance
				end
			elseif distance < fallbackDistance then
				fallback, fallbackDistance = zone, distance
			end
		end
	end
	return best or fallback
end

local function stop(bot: Bot, root: BasePart)
	(bot.Humanoid :: Humanoid):MoveTo(root.Position)
end

local function requestPath(bot: Bot, from: Vector3, now: number)
	if bot.Pathing or now - bot.LastRepath < BotConfig.RepathCooldown then return end
	bot.Pathing = true
	bot.LastRepath = now

	local life, goal = bot.Life, bot.Goal
	task.spawn(function()
		local path = PathfindingService:CreatePath(BotConfig.Agent)
		local ok = pcall(path.ComputeAsync, path, from, goal)
		if bot.Life ~= life then return end
		bot.Pathing = false

		if ok and path.Status == Enum.PathStatus.Success then
			bot.Waypoints = path:GetWaypoints()
			bot.WaypointIndex = math.min(2, #bot.Waypoints)
		else
			bot.Waypoints = { PathWaypoint.new(goal, Enum.PathWaypointAction.Walk) }
			bot.WaypointIndex = 1
		end
		bot.LastProgress = from
		bot.LastProgressTime = os.clock()
	end)
end

local function followObjective(bot: Bot, root: BasePart, now: number)
	local humanoid = bot.Humanoid :: Humanoid
	local zone = bot.GoalZone
	local candidate = pickZone(bot, root.Position)
	if not zone or not zone.Parent or (candidate ~= zone and zone:GetAttribute("Owner") == bot.Team.Name) then
		zone = candidate
		bot.GoalZone = zone
		bot.Waypoints = {}
		if not zone then return end
		local spread = BotConfig.ZoneSpread
		bot.Goal = zone.Position + Vector3.new(math.random(-spread, spread), 0, math.random(-spread, spread))
	end

	local waypoint = bot.Waypoints[bot.WaypointIndex]
	if not waypoint then
		bot.Waypoints = {}
		if flatDistance(root.Position, bot.Goal) <= BotConfig.ArriveDistance then
			stop(bot, root)
			bot.LastProgressTime = now
		else
			requestPath(bot, root.Position, now)
		end
		return
	end

	if flatDistance(root.Position, waypoint.Position) <= BotConfig.WaypointReach then
		bot.WaypointIndex += 1
		waypoint = bot.Waypoints[bot.WaypointIndex]
		if not waypoint then return end
	end

	if waypoint.Action == Enum.PathWaypointAction.Jump then
		humanoid.Jump = true
	end
	humanoid:MoveTo(waypoint.Position)

	if (root.Position - bot.LastProgress).Magnitude > BotConfig.StuckDistance then
		bot.LastProgress = root.Position
		bot.LastProgressTime = now
	elseif now - bot.LastProgressTime > BotConfig.StuckSeconds then
		bot.Waypoints = {}
		bot.LastProgressTime = now
		humanoid.Jump = true
	end
end

local function think(bot: Bot, now: number)
	local model, humanoid = bot.Model, bot.Humanoid
	if not model or not humanoid or humanoid.Health <= 0 then return end
	local root = model.PrimaryPart
	local head = model:FindFirstChild("Head")
	if not root or not head or not head:IsA("BasePart") then return end

	if Match:GetState() ~= "Active" then
		bot.Target = nil
		humanoid.AutoRotate = true
		stop(bot, root)
		return
	end

	local target = findTarget(bot, head)
	if target then
		if target ~= bot.Target then
			bot.Target = target
			bot.ReadyAt = now + BotConfig.ReactionSeconds
		end
		local look = target:GetPivot().Position
		humanoid.AutoRotate = false
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(look.X, root.Position.Y, look.Z))
		if (look - root.Position).Magnitude <= BotConfig.HoldRange then
			stop(bot, root)
			bot.LastProgressTime = now
		else
			followObjective(bot, root, now)
		end
		return
	end

	bot.Target = nil
	humanoid.AutoRotate = true
	followObjective(bot, root, now)
end

local function reload(bot: Bot)
	local life = bot.Life
	local weapon = WeaponConfig.Weapons[bot.Weapon]
	bot.Reloading = true
	task.delay(weapon.ReloadTime, function()
		if bot.Life ~= life then return end
		bot.Mag = weapon.MagSize
		bot.Reloading = false
	end)
end

local function shoot(bot: Bot, now: number)
	local model, target = bot.Model, bot.Target
	if not model or not target or bot.Reloading or now < bot.ReadyAt then return end

	local weapon = WeaponConfig.Weapons[bot.Weapon]
	if now - bot.LastShot < 1 / (weapon.FireRate * BotConfig.FireRateScale) then return end

	local head = model:FindFirstChild("Head")
	local aim = target:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
	if not head or not head:IsA("BasePart") or not aim or not aim:IsA("BasePart") then return end
	if not targetHumanoid or targetHumanoid.Health <= 0 then return end

	bot.LastShot = now
	local aimPoint = aim.Position + Vector3.new(0, BotConfig.AimHeight, 0)
	local moving = bot.Humanoid ~= nil and bot.Humanoid.MoveDirection.Magnitude > 0.1
	local spread = BotConfig.BaseSpread + weapon.Spread + (aimPoint - head.Position).Magnitude * BotConfig.SpreadPerStud
	if moving then
		spread += BotConfig.MoveSpread
	end
	Weapons:Shoot(model, model, bot.Weapon, head.Position, applySpread((aimPoint - head.Position).Unit, spread))

	bot.Mag -= 1
	if bot.Mag <= 0 then
		reload(bot)
	end
end

function BotService:Init(services)
	Weapons = services.WeaponService
	WeaponModels = services.WeaponModelService
	Match = services.MatchService
end

function BotService:Start()
	folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = workspace

	for _, info in MatchConfig.Teams do
		table.insert(teams, Teams:WaitForChild(info.Name) :: Team)
	end

	task.spawn(function()
		while true do
			syncTeams()
			task.wait(BotConfig.SyncSeconds)
		end
	end)

	task.spawn(function()
		while true do
			local now = os.clock()
			for _, bot in bots do
				think(bot, now)
			end
			task.wait(BotConfig.ThinkSeconds)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, bot in bots do
			shoot(bot, now)
		end
	end)
end

function BotService:Count(): number
	return #bots
end

function BotService:GetActive(): { BotBody }
	local list = {}
	for _, bot in bots do
		local humanoid = bot.Humanoid
		if bot.Model and humanoid and humanoid.Health > 0 then
			table.insert(list, { Model = bot.Model, Team = bot.Team })
		end
	end
	return list
end

function BotService:Reset()
	for _, bot in bots do
		spawnBody(bot)
	end
end

return BotService
