-- Connected Discord-GitHub
-- ServerScriptService/Bootstrap
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LogConfig = require(ReplicatedStorage.Shared.Config.LogConfig)

local REMOTE_EVENTS = { "Fire", "Reload", "Equip", "ShotFired", "HitConfirm", "KillFeed", "RoundEnded" }

local function createRemotes()
	local folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in REMOTE_EVENTS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

createRemotes()

local services = {}
local count = 0
for _, module in script.Parent.Services:GetChildren() do
	if module:IsA("ModuleScript") then
		services[module.Name] = require(module)
		count += 1
	end
end

for _, service in services do
	if service.Init then
		service:Init(services)
	end
end

for name, service in services do
	if service.Start then
		task.spawn(function()
			local ok, err = pcall(service.Start, service)
			if not ok then
				LogConfig.Warn("Bootstrap", name, "failed to start:", err)
			end
		end)
	end
end

LogConfig.Info("Bootstrap", "Started", count, "services")
