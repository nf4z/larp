-- LarpLite modular loader. BGSI_Lite_ScriptVersion = "@VERSION@"
-- Defaults are lower priority than saved settings. Config is an explicit override.
local supplied = ...
local globalEnv = (getgenv and getgenv()) or _G
local loaderTicket = {}
globalEnv._1rzHubLiteLoaderTicket = loaderTicket
local originalEnv = getfenv()
assert(type(setfenv) == "function", "[LarpLite] This executor must support setfenv")
local function copy(value, seen)
	if type(value) ~= "table" then return value end
	seen = seen or {}
	assert(not seen[value], "[LarpLite] Loader config cannot contain cyclic tables")
	seen[value] = true
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item, seen) end
	seen[value] = nil
	return result
end
local options = copy(type(supplied) == "table" and supplied or globalEnv._1rzHubLiteLoaderOptions or {})
local baseURL = "https://raw.githubusercontent.com/nf4z/larp/main/"
local modules = {
@MODULES@
}
local steps = {
@STEPS@
}
local declared = { @LOCALS@ }
-- Each run owns its helpers, so replaced functions do not accumulate in globals.
local environment = setmetatable({ _LarpLiteLoaderOptions = options, _loaderTicket = loaderTicket,
	_LarpLiteExternalEnvironment = originalEnv }, {
	__index = function(_, key)
		if declared[key] then return nil end
		return originalEnv[key]
	end,
})
local compiledModules = {}
local failures = {}
local function current() return globalEnv._1rzHubLiteLoaderTicket==loaderTicket end
local cacheRoot = "LarpLiteModules"
local useCache = options.Cache ~= false
	and type(isfile) == "function" and type(readfile) == "function"
	and type(writefile) == "function" and type(makefolder) == "function"
if useCache then
	local ok = pcall(function()
		if not isfolder or not isfolder(cacheRoot) then makefolder(cacheRoot) end
	end)
	useCache = ok
end
local function compileModule(name, spec, source)
	assert(type(source) == "string" and #source == spec.bytes, "Invalid size for module " .. name)
	local chunk, err = loadstring(source, "@LarpLite/" .. name)
	assert(type(chunk) == "function", tostring(err))
	setfenv(chunk, environment)
	local blocks = chunk()
	assert(type(blocks) == "table" and #blocks == spec.blocks, "Invalid module " .. name)
	for _, block in ipairs(blocks) do
		assert(type(block) == "function", "Invalid block in " .. name)
	end
	return blocks
end
local function fetchModule(name, spec)
	if not current() then return nil end
	local cachePath = cacheRoot .. "/" .. name .. "_" .. spec.path:match("([^/]+)$")
	if useCache then
		local ok, blocks = pcall(function()
			if isfile(cachePath) then return compileModule(name, spec, readfile(cachePath)) end
		end)
		if ok and blocks then return blocks end
	end
	local lastError
	for attempt = 1, 3 do
		if not current() then return nil end
		local ok, result = pcall(function()
			local source = game:HttpGet(baseURL .. spec.path, true)
			if not current() then return nil end
			local blocks = compileModule(name, spec, source)
			if useCache then pcall(writefile, cachePath, source) end
			return blocks
		end)
		if ok then return result end
		lastError = result
		if attempt < 3 then task.wait(0.25 * attempt) end
	end
	error("[LarpLite] Could not load " .. name .. ": " .. tostring(lastError))
end
-- Download/compile first: a failed request leaves the existing instance running.
local queue = {}
for name in pairs(modules) do table.insert(queue, name) end
table.sort(queue)
local cursor, workers = 0, 0
local moduleCount=#queue
local concurrency = math.clamp(math.floor(tonumber(options.DownloadConcurrency) or 4), 1, 8)
local budgetKB=tonumber(options.DownloadMemoryBudgetKB) or 512
if budgetKB~=budgetKB or budgetKB==math.huge or budgetKB==-math.huge then budgetKB=512 end
local budget=math.clamp(math.floor(budgetKB),128,8192)*1024
local inFlightBytes,peakBytes=0,0
local remaining={}
for name,spec in pairs(modules) do remaining[name]=spec.blocks end
local function discard()
	table.clear(compiledModules);table.clear(queue);table.clear(failures)
	table.clear(steps);table.clear(modules);table.clear(remaining)
end
for _ = 1, math.min(concurrency, #queue) do
	workers += 1
	task.spawn(function()
		while current() do
			cursor += 1
			local name = queue[cursor]
			if not name then break end
			local spec=modules[name]
			while current() and inFlightBytes>0 and inFlightBytes+spec.bytes>budget do task.wait() end
			if not current() then break end
			inFlightBytes+=spec.bytes;peakBytes=math.max(peakBytes,inFlightBytes)
			local ok, result = pcall(fetchModule, name, spec)
			inFlightBytes-=spec.bytes
			if current() then
				if ok then compiledModules[name] = result else table.insert(failures, tostring(result)) end
			end
			result=nil
		end
		workers -= 1
	end)
end
while workers > 0 do task.wait() end
-- Concurrent invocations may fetch together, but only the newest request starts.
if not current() then discard();return end
if #failures>0 then local reason=table.concat(failures,"\n");discard();error(reason,0) end
table.clear(queue)
globalEnv.BGSI_Lite_LoaderMetrics={SourceBudgetBytes=budget,PeakFetchBytes=peakBytes,Modules=moduleCount}
globalEnv._1rzHubLiteLoaderOptions = options
-- Autoexec sometimes starts this thread without access to CoreGui ("lacking capability
-- Plugin"), which killed the start in core block 2 on about half the accounts. Raise the
-- thread to the executor's normal level first; blocks and everything they spawn inherit it.
local function canUseCoreGui()
	return pcall(function() return game:GetService("CoreGui"):FindFirstChild("RobloxGui") end)
end
-- Always: Rayfield also needs the full level (seen: "cannot access 'Instance'" in its
-- locale setup) even on threads that can already reach CoreGui.
-- Loading a game module can also leave this thread at the game's lower level, so the next
-- block could not create UI (seen: Fishing right after Boss). The level is put back after
-- every require and raised again before every block.
local setIdentity, getIdentity
for _, candidate in ipairs({ rawget(originalEnv, "setthreadidentity") or setthreadidentity or false,
	rawget(originalEnv, "set_thread_identity") or set_thread_identity or false, rawget(originalEnv, "setidentity") or setidentity or false }) do
	if type(candidate) == "function" and pcall(candidate, 8) then setIdentity = candidate; break end
end
for _, candidate in ipairs({ rawget(originalEnv, "getthreadidentity") or getthreadidentity or false,
	rawget(originalEnv, "get_thread_identity") or get_thread_identity or false, rawget(originalEnv, "getidentity") or getidentity or false }) do
	if type(candidate) == "function" and pcall(candidate) then getIdentity = candidate; break end
end
if setIdentity then
	local gameRequire = originalEnv.require
	environment.require = function(module)
		local level = getIdentity and tonumber(getIdentity()) or 8
		local result = table.pack(pcall(gameRequire, module))
		pcall(setIdentity, level)
		if not result[1] then error(result[2], 0) end
		return table.unpack(result, 2, result.n)
	end
end
-- Startup progress in LarpLiteBoot_<UserId>.txt: shows which block a stalled start is stuck in.
local bootFile, bootStarted = nil, os.clock()
pcall(function() bootFile = "LarpLiteBoot_" .. tostring(game:GetService("Players").LocalPlayer.UserId) .. ".txt" end)
local function bootNote(text)
	if bootFile and type(writefile) == "function" then
		pcall(writefile, bootFile, os.date("%H:%M:%S") .. string.format(" +%.1fs ", os.clock() - bootStarted) .. text)
	end
end
if not canUseCoreGui() then bootNote("warning: no CoreGui access on this thread") end
for index, step in ipairs(steps) do
	if not current() then bootNote("replaced by a newer start");discard();return end
	local blocks = compiledModules[step[1]]
	local block = blocks[step[2]]
	blocks[step[2]] = nil
	bootNote("running " .. step[1] .. " block " .. step[2] .. " (" .. index .. "/" .. #steps .. ")")
	if setIdentity then pcall(setIdentity, 8) end
	local ok, err = xpcall(block, function(message) return tostring(message) .. string.char(10) .. debug.traceback() end)
	remaining[step[1]]-=1
	if remaining[step[1]]==0 then compiledModules[step[1]]=nil;modules[step[1]]=nil;remaining[step[1]]=nil end
	if not ok then
		bootNote("failed in " .. step[1] .. " block " .. step[2] .. ": " .. tostring(err))
		discard()
		error("[LarpLite] " .. step[1] .. " block " .. step[2] .. ": " .. tostring(err), 0)
	end
end
bootNote("started")
-- Drop manifest and initialization closures; running features retain their own closures.
discard()
return { Version = "@VERSION@" }
