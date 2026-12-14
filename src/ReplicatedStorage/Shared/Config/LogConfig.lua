-- Connected Discord-GitHub
-- ReplicatedStorage/Shared/Config/LogConfig
local LogConfig = {
	Enabled = true,
}

function LogConfig.Info(tag: string, ...: any)
	if LogConfig.Enabled then
		print("[" .. tag .. "]", ...)
	end
end

function LogConfig.Warn(tag: string, ...: any)
	warn("[" .. tag .. "]", ...)
end

return LogConfig
