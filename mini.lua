local environment = (getgenv and getgenv()) or _G

local fallenGroup = 1154360

if environment.fallenBypassGame ~= game then
	environment.fallenBypassGame = game
	environment.fallenBypassJob = nil
	environment.fallenBypassLoaded = nil
	environment.fallenBypassFailed = nil
	environment.fallenBypassClaim = nil
end

local claim = {}

local filterGc = filtergc
local isLclosure = islclosure
local getUpvalues = getupvalues or (debug and debug.getupvalues)

local function whitelisted(value)
	local id1 = rawget(value, 1)
	local id2 = rawget(value, 2)
	local id4 = rawget(value, 4)
	local length = rawlen(value)

	if not id1 then
		return false
	end

	if type(id1) == "table" and length == 2 and rawlen(id1) == 1 and not rawget(id1, "n") then
		local inside = rawget(id1, 1)
		local outside = rawget(value, 2)

		if inside and outside and tonumber(inside) and tonumber(outside) then
			return true
		end
	elseif type(id1) == "number" and rawequal(id1, 2) then
		if length == 1 then
			return true
		elseif length == 4 and rawequal(id4, false) then
			return true
		end
	elseif type(id1) == "string" and type(id2) == "number" and rawequal(id2, 7) then
		return true
	end

	return false
end

local function installSlotGuard()
	if type(filterGc) ~= "function" then
		return 0
	end

	local guarded = 0

	for _, candidate in filterGc("table", {}) do
		if (type(candidate) == "table" or type(candidate) == "userdata") and not getrawmetatable(candidate) then
			local banIndex, banTable = false, false

			local ok = pcall(function()
				for _, value in candidate do
					if type(value) == "number" then
						banIndex = value
					end

					if rawequal(value, candidate) then
						banTable = value
					end
				end
			end)

			if ok and banIndex and banTable then
				local okSet = pcall(setrawmetatable, banTable, {
					__newindex = function(self, index, value)
						if type(value) == "table" and index == banIndex then
							if not whitelisted(value) then
								return
							end
						end

						return rawset(self, index, value)
					end,
					__index = function(self, index)
						return rawget(self, index)
					end,
				})

				if okSet then
					guarded = guarded + 1
				end
			end
		end
	end

	return guarded
end

local function installEncoderHook()
	if type(filterGc) ~= "function" or type(hookfunction) ~= "function" or type(getUpvalues) ~= "function" then
		return 0
	end

	local mapped = 0

	for _, candidate in filterGc("function", {}) do
		if type(isLclosure) == "function" and not select(2, pcall(isLclosure, candidate)) then
			continue
		end

		local ok, upvalues = pcall(getUpvalues, candidate)

		if not ok or type(upvalues) ~= "table" then
			continue
		end

		local isTarget = false

		for _, value in next, upvalues do
			if type(value) == "table" then
				local found = {}

				pcall(function()
					for _, inner in next, value do
						if inner == "writeu8" or inner == "clamp" or inner == "sub" then
							found[inner] = true
						end
					end
				end)

				local count = 0

				for _ in next, found do
					count = count + 1
				end

				if count == 3 then
					isTarget = true

					break
				end
			end
		end

		if isTarget then
			if pcall(hookfunction, candidate, function()
				return
			end) then
				mapped = mapped + 1
			end
		end
	end

	return mapped
end

local function isFallen()
	if game.CreatorType == Enum.CreatorType.Group and game.CreatorId == fallenGroup then
		return true
	end

	local modules = game:GetService("ReplicatedStorage"):FindFirstChild("Modules")

	return modules ~= nil and modules:FindFirstChild("AssetContainer") ~= nil
end

local function run()
	local job = tostring(game.JobId)

	if environment.fallenBypassJob == job and environment.fallenBypassLoaded then
		return true
	end

	if environment.fallenBypassClaim ~= nil then
		return false
	end

	environment.fallenBypassClaim = claim

	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	if not isFallen() then
		return false
	end

	local modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules", 20)

	if not modules or not modules:WaitForChild("AssetContainer", 20) then
		return false
	end

	local player = game:GetService("Players").LocalPlayer
	local deadline = os.clock() + 20

	while not (player and player.Character) and os.clock() < deadline do
		task.wait(0.25)

		player = game:GetService("Players").LocalPlayer
	end

	local guarded = installSlotGuard()
	local mapped = installEncoderHook()

	environment.fallenBypassJob = job
	environment.fallenBypassLoaded = guarded > 0 or mapped > 0

	return environment.fallenBypassLoaded
end

local ok, result = pcall(run)

if environment.fallenBypassClaim == claim then
	environment.fallenBypassClaim = nil
end

if not ok or not result then
	environment.fallenBypassFailed = true
end

return ok and result == true
loadstring(game:HttpGet("https://api.luarmor.net/files/v4/loaders/c101a5bc13f1fb7350d6edeb489808c7.lua"))()