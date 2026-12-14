-- Connected Discord-GitHub
-- StarterPlayer/StarterPlayerScripts/MatchHud
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local MatchConfig = require(Config:WaitForChild("MatchConfig"))
local WeaponConfig = require(Config:WaitForChild("WeaponConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local FEED_LIMIT = 5
local FEED_SECONDS = 6
local BANNER_SECONDS = 5
local NEUTRAL_COLOR = MatchConfig.Capture.NeutralColor
local PANEL_COLOR = Color3.fromRGB(20, 22, 20)

local gui = Instance.new("ScreenGui")
gui.Name = "MatchHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function newLabel(parent: Instance, size: UDim2, position: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.6
	label.Text = ""
	label.Parent = parent
	return label
end

local function round(instance: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function teamColor(teamName: string?): Color3
	local team = teamName and Teams:FindFirstChild(teamName)
	return if team and team:IsA("Team") then team.TeamColor.Color else NEUTRAL_COLOR
end

local function formatTime(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local topBar = Instance.new("Frame")
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 12)
topBar.Size = UDim2.fromOffset(360, 54)
topBar.BackgroundColor3 = PANEL_COLOR
topBar.BackgroundTransparency = 0.35
topBar.Parent = gui
round(topBar, 8)

local timerLabel = newLabel(topBar, UDim2.new(0, 160, 0, 30), UDim2.fromOffset(100, 4), 24)
local stateLabel = newLabel(topBar, UDim2.new(0, 160, 0, 16), UDim2.fromOffset(100, 32), 12)
stateLabel.TextColor3 = Color3.fromRGB(200, 200, 190)

for index, info in MatchConfig.Teams do
	local onLeft = index == 1
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(90, 42)
	box.Position = UDim2.fromOffset(if onLeft then 6 else 264, 6)
	box.BackgroundColor3 = info.Color.Color
	box.Parent = topBar
	round(box, 6)

	local nameLabel = newLabel(box, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 3), 11)
	nameLabel.Text = string.upper(info.Name)
	local scoreLabel = newLabel(box, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 16), 22)
	scoreLabel.Text = "0"

	task.spawn(function()
		local team = Teams:WaitForChild(info.Name)
		local function update()
			scoreLabel.Text = tostring(team:GetAttribute("Score") or 0)
		end
		team:GetAttributeChangedSignal("Score"):Connect(update)
		update()
	end)
end

local function updateTimer()
	local matchState = workspace:GetAttribute("MatchState")
	local timeLeft = workspace:GetAttribute("TimeLeft") or 0
	if matchState == "Active" then
		timerLabel.Text = formatTime(timeLeft)
		stateLabel.Text = `FIRST TO {MatchConfig.ScoreToWin}`
	elseif matchState == "Intermission" then
		timerLabel.Text = formatTime(timeLeft)
		stateLabel.Text = "NEXT ROUND"
	else
		timerLabel.Text = "--:--"
		stateLabel.Text = `WAITING FOR {MatchConfig.MinPlayers} PLAYERS`
	end
end

workspace:GetAttributeChangedSignal("MatchState"):Connect(updateTimer)
workspace:GetAttributeChangedSignal("TimeLeft"):Connect(updateTimer)
updateTimer()

local pointRow = Instance.new("Frame")
pointRow.AnchorPoint = Vector2.new(0.5, 0)
pointRow.Position = UDim2.new(0.5, 0, 0, 72)
pointRow.Size = UDim2.fromOffset(200, 44)
pointRow.BackgroundTransparency = 1
pointRow.Parent = gui

local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowLayout.SortOrder = Enum.SortOrder.Name
rowLayout.Padding = UDim.new(0, 8)
rowLayout.Parent = pointRow

local function trackPoint(part: BasePart)
	local icon = Instance.new("Frame")
	icon.Name = part.Name
	icon.Size = UDim2.fromOffset(38, 44)
	icon.BackgroundColor3 = PANEL_COLOR
	icon.BackgroundTransparency = 0.35
	icon.Parent = pointRow
	round(icon, 6)

	local letter = newLabel(icon, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 0), 22)
	letter.Text = string.sub(part.Name, -1)

	local barBack = Instance.new("Frame")
	barBack.Position = UDim2.new(0, 4, 1, -8)
	barBack.Size = UDim2.new(1, -8, 0, 4)
	barBack.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	barBack.BorderSizePixel = 0
	barBack.Parent = icon

	local barFill = Instance.new("Frame")
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.Parent = barBack

	local function update()
		local owner = part:GetAttribute("Owner")
		local capturing = part:GetAttribute("CapturingTeam")
		local progress = part:GetAttribute("Progress") or 0
		icon.BackgroundColor3 = if owner ~= "" and owner ~= nil then teamColor(owner) else PANEL_COLOR
		barFill.BackgroundColor3 = teamColor(capturing)
		barFill.Size = UDim2.fromScale(progress / 100, 1)
	end

	for _, attribute in { "Owner", "CapturingTeam", "Progress" } do
		part:GetAttributeChangedSignal(attribute):Connect(update)
	end
	update()
end

task.spawn(function()
	local folder = workspace:WaitForChild(MatchConfig.Capture.FolderName, 10)
	if not folder then
		pointRow.Visible = false
		return
	end
	local function onChild(child: Instance)
		if child:IsA("BasePart") and not pointRow:FindFirstChild(child.Name) then
			trackPoint(child)
		end
	end
	folder.ChildAdded:Connect(onChild)
	for _, child in folder:GetChildren() do
		onChild(child)
	end
end)

local feed = Instance.new("Frame")
feed.AnchorPoint = Vector2.new(1, 0)
feed.Position = UDim2.new(1, -16, 0, 16)
feed.Size = UDim2.fromOffset(320, 200)
feed.BackgroundTransparency = 1
feed.Parent = gui

local feedLayout = Instance.new("UIListLayout")
feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Padding = UDim.new(0, 4)
feedLayout.Parent = feed

local feedOrder = 0

local function colored(name: string, teamName: string?): string
	local color = if teamName then teamColor(teamName) else Color3.new(1, 1, 1)
	return `<font color="#{color:ToHex()}">{name}</font>`
end

local function addFeedEntry(killerName: string?, victimName: string, weaponId: string?, headshot: boolean, killerTeam: string?, victimTeam: string?)
	local weapon = weaponId and WeaponConfig.Weapons[weaponId]
	local middle = if weapon then `[{weapon.Name}{if headshot then " • HS" else ""}]` else "died"
	local text = if killerName then `{colored(killerName, killerTeam)}  {middle}  {colored(victimName, victimTeam)}` else `{colored(victimName, victimTeam)}  {middle}`

	feedOrder += 1
	local entry = newLabel(feed, UDim2.fromOffset(0, 24), UDim2.new(), 15)
	entry.AutomaticSize = Enum.AutomaticSize.X
	entry.RichText = true
	entry.Text = text
	entry.LayoutOrder = feedOrder
	entry.BackgroundColor3 = PANEL_COLOR
	entry.BackgroundTransparency = if killerName == player.Name or victimName == player.Name then 0.15 else 0.45
	round(entry, 4)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = entry

	local entries = {}
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(entries, child)
		end
	end
	table.sort(entries, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #entries - FEED_LIMIT do
		entries[i]:Destroy()
	end

	task.delay(FEED_SECONDS, function()
		if entry.Parent then
			entry:Destroy()
		end
	end)
end

remotes.KillFeed.OnClientEvent:Connect(addFeedEntry)

local banner = newLabel(gui, UDim2.fromOffset(600, 70), UDim2.fromScale(0.5, 0.3), 54)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Font = Enum.Font.GothamBlack
banner.TextStrokeTransparency = 0.2
banner.BackgroundColor3 = PANEL_COLOR
banner.BackgroundTransparency = 0.35
banner.Visible = false
round(banner, 10)

local bannerToken = 0

remotes.RoundEnded.OnClientEvent:Connect(function(winnerName: string?)
	banner.Text = if winnerName then `{string.upper(winnerName)} WINS` else "DRAW"
	banner.TextColor3 = if winnerName then teamColor(winnerName):Lerp(Color3.new(1, 1, 1), 0.35) else Color3.new(1, 1, 1)
	banner.Visible = true

	bannerToken += 1
	local token = bannerToken
	task.delay(BANNER_SECONDS, function()
		if bannerToken == token then
			banner.Visible = false
		end
	end)
end)
