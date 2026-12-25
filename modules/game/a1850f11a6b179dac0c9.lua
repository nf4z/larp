-- Generated from larplite.lua; rebuild with tools/build_modules.py.
return {
function(...)
gameTab = scriptStateOG:AddTab({
	Title = "Game",
	Icon = "gamepad",
})
end,
function(...)
do
	local scriptStateBY = {
		"Pets",
		"Buffs",
		"Shops",
		"Rift",
	}
	local prizesData, prizesUtil, fragmentUtil
	pcall(function()
		fragmentUtil = require(ReplicatedStorage.Shared.Utils.FragmentUtil)
	end)
	local fragmentTypes = type(fragmentUtil) == "table" and fragmentUtil.FRAGMENT_TYPES
		or { "Green", "Blue", "Purple", "Rainbow" }
	local maximumIndividualFragmentCount = type(fragmentUtil) == "table"
		and tonumber(fragmentUtil.MAX_INDIVIDUAL_FRAGMENT_COUNT)
		or 250
	-- The summoned egg carries generic labels ("4x Luck Egg") alongside its real name
	-- ("4x Luck Northern Egg"). The real names are keys in the game's Eggs data, so the
	-- egg is matched against those: by full name, then by its image, then by its theme
	-- word ("NORTHERN"). A generic "4x Luck ... Egg" match is only the last resort.
	local luckEggData
	local function getLuckEggData()
		if luckEggData then
			return luckEggData
		end
		local entries = {}
		for name, info in pairs(type(eggDataModule) == "table" and eggDataModule or {}) do
			local lower = type(name) == "string" and string.lower(name) or ""
			if lower:match("^%d+x%s+luck") then
				local theme = lower:gsub("^%d+x%s+luck%s+", ""):gsub("%s*egg$", "")
				local image = type(info) == "table" and tostring(info.Image or ""):match("(%d+)") or nil
				table.insert(entries, { name = name, lower = lower, theme = theme, image = image })
			end
		end
		-- Longest first, so "4x Luck Northern Egg Golden" isn't read as "4x Luck Northern Egg".
		table.sort(entries, function(left, right)
			return #left.name > #right.name
		end)
		if #entries > 0 then
			luckEggData = entries
		end
		return entries
	end
	activeStates.BGSI_Lite_FindLuckEggName = function()
		local now = tick()
		if now - (activeStates.BGSI_Lite_LuckEggCacheTime or 0) < 1 then
			return activeStates.BGSI_Lite_LuckEggName
		end
		local function remember(eggName)
			activeStates.BGSI_Lite_LuckEggName = eggName
			activeStates.BGSI_Lite_LuckEggCacheTime = now
			return eggName
		end
		local entries = getLuckEggData()
		local texts, images = {}, {}
		local function addText(value)
			if type(value) == "string" and value ~= "" then
				table.insert(texts, string.lower((value:gsub("<[^>]->", ""))))
			end
		end
		local summonedEgg = workspace:FindFirstChild("SummonedEgg")
		if summonedEgg then
			local eggInstances = summonedEgg:GetDescendants()
			table.insert(eggInstances, 1, summonedEgg)
			for _, eggInstance in ipairs(eggInstances) do
				addText(eggInstance.Name)
				if eggInstance:IsA("StringValue") then
					addText(eggInstance.Value)
				elseif eggInstance:IsA("TextLabel") or eggInstance:IsA("TextButton") or eggInstance:IsA("TextBox") then
					addText(eggInstance.Text)
				elseif eggInstance:IsA("ImageLabel") or eggInstance:IsA("ImageButton") then
					images[tostring(eggInstance.Image):match("(%d+)") or ""] = true
				elseif eggInstance:IsA("Decal") or eggInstance:IsA("Texture") then
					images[tostring(eggInstance.Texture):match("(%d+)") or ""] = true
				end
				for _, attributeValue in pairs(eggInstance:GetAttributes()) do
					addText(attributeValue)
				end
			end
		end
		local function anyText(needle)
			for _, text in ipairs(texts) do
				if string.find(text, needle, 1, true) then
					return true
				end
			end
			return false
		end
		for _, entry in ipairs(entries) do
			if anyText(entry.lower) then
				return remember(entry.name)
			end
		end
		local generic
		for _, text in ipairs(texts) do
			local nameStart = string.find(text, "4x luck", 1, true)
			if nameStart then
				generic = text
				break
			end
		end
		if summonedEgg and (generic or next(images)) then
			for _, entry in ipairs(entries) do
				if entry.image and images[entry.image] then
					return remember(entry.name)
				end
			end
			for _, entry in ipairs(entries) do
				if entry.theme ~= "" and anyText(entry.theme) then
					return remember(entry.name)
				end
			end
		end
		for _, eggName in ipairs(safeGetChildren(true)) do
			local lower = type(eggName) == "string" and string.lower(eggName) or ""
			for _, entry in ipairs(entries) do
				if lower == entry.lower then
					return remember(entry.name)
				end
			end
		end
		if generic then
			local nameStart = string.find(generic, "4x luck", 1, true)
			local nameEnd = string.find(generic, "egg", nameStart, true)
			if nameEnd then
				-- Title case, as the game writes egg names.
				local name = generic:sub(nameStart, nameEnd + 2):gsub("(%a)([%w']*)", function(first, rest)
					return first:upper() .. rest
				end)
				return remember((name:gsub("^4X", "4x")))
			end
		end
		activeStates.BGSI_Lite_LuckEggName = nil
		activeStates.BGSI_Lite_LuckEggCacheTime = now
		return nil
	end
	local luckEggServerHistoryFile = "1rzHubLiteLuckEggServers.json"
	local luckEggServerHistory = {}

	pcall(function()
		if isfile and isfile(luckEggServerHistoryFile) then
			local savedHistory = HttpService:JSONDecode(readfile(luckEggServerHistoryFile))
			if
				type(savedHistory) == "table"
				and tostring(savedHistory.PlaceId or "") == tostring(game.PlaceId)
				and type(savedHistory.Servers) == "table"
			then
				for savedJobId, rejectedAt in pairs(savedHistory.Servers) do
					local rejectedTimestamp = tonumber(rejectedAt)
					if type(savedJobId) == "string" and savedJobId ~= "" and rejectedTimestamp then
						luckEggServerHistory[savedJobId] = rejectedTimestamp
					end
				end
			end
		end
	end)

	local function saveLuckEggServerHistory()
		if not writefile then
			return
		end
		pcall(function()
			writefile(
				luckEggServerHistoryFile,
				HttpService:JSONEncode({
					PlaceId = tostring(game.PlaceId),
					Servers = luckEggServerHistory,
					UpdatedAt = os.time(),
				})
			)
		end)
	end

	local function rejectLuckEggServer(jobId)
		jobId = tostring(jobId or "")
		if jobId == "" or luckEggServerHistory[jobId] then
			return
		end
		luckEggServerHistory[jobId] = os.time()
		saveLuckEggServerHistory()
		print("[" .. LocalPlayer.Name .. "] Saved no-egg JobId = " .. jobId)
	end

	local function fetchLuckEggServerPage(cursor)
		local serverURL = "https://games.roblox.com/v1/games/"
			.. game.PlaceId
			.. "/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true"
		if type(cursor) == "string" and cursor ~= "" then
			serverURL = serverURL .. "&cursor=" .. HttpService:UrlEncode(cursor)
		end
		local requestOk, responseBody = pcall(function()
			return game:HttpGet(serverURL)
		end)
		if not requestOk or type(responseBody) ~= "string" or responseBody == "" then
			local requestFunction = request
				or http_request
				or (type(syn) == "table" and rawget(syn, "request"))
				or rawget(activeStates, "http_request")
			if type(requestFunction) ~= "function" then
				local httpTable = rawget(activeStates, "http")
				requestFunction = type(httpTable) == "table" and rawget(httpTable, "request") or nil
			end
			if type(requestFunction) == "function" then
				local executorOk, executorResponse = pcall(requestFunction, {
					Url = serverURL,
					Method = "GET",
					Headers = {
						["Accept"] = "application/json",
					},
				})
				local statusCode = executorOk
						and type(executorResponse) == "table"
						and tonumber(executorResponse.StatusCode or executorResponse.Status)
					or nil
				if
					executorOk
					and type(executorResponse) == "table"
					and statusCode
					and statusCode >= 200
					and statusCode < 300
				then
					responseBody = executorResponse.Body
					requestOk = type(responseBody) == "string" and responseBody ~= ""
				end
			end
		end
		if not requestOk or type(responseBody) ~= "string" or responseBody == "" then
			return nil, "request failed"
		end
		local decodeOk, serverPage = pcall(HttpService.JSONDecode, HttpService, responseBody)
		if not decodeOk or type(serverPage) ~= "table" then
			return nil, "invalid response"
		end
		return serverPage
	end

	local function getUnvisitedLuckEggServers()
		local serverIds = {}
		local cursor
		local pageCount = 0
		local lastError
		local seenCursors = {}
		repeat
			pageCount = pageCount + 1
			local serverPage, pageError = fetchLuckEggServerPage(cursor)
			if not serverPage then
				lastError = pageError
				break
			end
			for _, serverInfo in ipairs(serverPage.data or {}) do
				local serverId = type(serverInfo) == "table" and tostring(serverInfo.id or "") or ""
				local playing = type(serverInfo) == "table" and tonumber(serverInfo.playing) or 0
				local maximumPlayers = type(serverInfo) == "table" and tonumber(serverInfo.maxPlayers) or 0
				if
					serverId ~= ""
					and serverId ~= game.JobId
					and not luckEggServerHistory[serverId]
					and playing < maximumPlayers
				then
					table.insert(serverIds, serverId)
				end
			end
			local nextCursor = serverPage.nextPageCursor
			if type(nextCursor) == "string" and nextCursor ~= "" and not seenCursors[nextCursor] then
				seenCursors[nextCursor] = true
				cursor = nextCursor
			else
				cursor = nil
			end
		until cursor == nil or pageCount >= 100
		return serverIds, pageCount, lastError
	end

	local targetRiftServerHistoryFile = "1rzHubLiteTargetRiftServers.json"
	local targetRiftServerHistory = {}
	local function getTargetRiftSelectionKey()
		if type(activeStates.BGSI_Lite_GetTargetRiftSelectionKey) == "function" then
			return activeStates.BGSI_Lite_GetTargetRiftSelectionKey()
		end
		return ""
	end
	pcall(function()
		if isfile and isfile(targetRiftServerHistoryFile) then
			local savedHistory = HttpService:JSONDecode(readfile(targetRiftServerHistoryFile))
			if
				type(savedHistory) == "table"
				and tostring(savedHistory.PlaceId or "") == tostring(game.PlaceId)
				and tostring(savedHistory.TargetKey or "") == getTargetRiftSelectionKey()
				and type(savedHistory.Servers) == "table"
			then
				for savedJobId, rejectedAt in pairs(savedHistory.Servers) do
					local rejectedTimestamp = tonumber(rejectedAt)
					if type(savedJobId) == "string" and savedJobId ~= "" and rejectedTimestamp then
						targetRiftServerHistory[savedJobId] = rejectedTimestamp
					end
				end
			end
		end
	end)
	local function saveTargetRiftServerHistory()
		if not writefile then
			return
		end
		pcall(function()
			writefile(
				targetRiftServerHistoryFile,
				HttpService:JSONEncode({
					PlaceId = tostring(game.PlaceId),
					TargetKey = getTargetRiftSelectionKey(),
					Servers = targetRiftServerHistory,
					UpdatedAt = os.time(),
				})
			)
		end)
	end
	activeStates.BGSI_Lite_ResetTargetRiftServerHistory = function()
		for jobId in pairs(targetRiftServerHistory) do
			targetRiftServerHistory[jobId] = nil
		end
		saveTargetRiftServerHistory()
	end
	local function rejectTargetRiftServer(jobId)
		jobId = tostring(jobId or "")
		if jobId == "" or targetRiftServerHistory[jobId] then
			return
		end
		targetRiftServerHistory[jobId] = os.time()
		saveTargetRiftServerHistory()
		print("[" .. LocalPlayer.Name .. "] Saved no-target-rift JobId = " .. jobId)
	end
	local function getUnvisitedTargetRiftServers()
		local serverIds = {}
		local cursor
		local pageCount = 0
		local lastError
		local seenCursors = {}
		repeat
			pageCount += 1
			local serverPage, pageError = fetchLuckEggServerPage(cursor)
			if not serverPage then
				lastError = pageError
				break
			end
			for _, serverInfo in ipairs(serverPage.data or {}) do
				local serverId = type(serverInfo) == "table" and tostring(serverInfo.id or "") or ""
				local playing = type(serverInfo) == "table" and tonumber(serverInfo.playing) or 0
				local maximumPlayers = type(serverInfo) == "table" and tonumber(serverInfo.maxPlayers) or 0
				if serverId ~= "" and serverId ~= game.JobId and not targetRiftServerHistory[serverId] and playing < maximumPlayers then
					table.insert(serverIds, serverId)
				end
			end
			local nextCursor = serverPage.nextPageCursor
			if type(nextCursor) == "string" and nextCursor ~= "" and not seenCursors[nextCursor] then
				seenCursors[nextCursor] = true
				cursor = nextCursor
			else
				cursor = nil
			end
		until cursor == nil or pageCount >= 100
		return serverIds, pageCount, lastError
	end

	activeStates.BGSI_Lite_HopForTargetRift = function()
		if
			not isCurrentRun()
			or Config.autoHopTargetRifts ~= true
			or Config.autoHopLuckEgg == true
			or activeStates.BGSI_Lite_TargetRiftHopInProgress
		then
			return
		end
		if getTargetRiftSelectionKey() == "" then
			return
		end
		activeStates.BGSI_Lite_TargetRiftHopInProgress = true
		rejectTargetRiftServer(game.JobId)
		print("[" .. LocalPlayer.Name .. "] No selected rift found. Searching for another server...")
		if tostring(game.PrivateServerId or "") ~= "" then
			print("[" .. LocalPlayer.Name .. "] Current server is private. Target-rift hop only checks public servers.")
		end
		local serverIds, scannedPages, serverListError = getUnvisitedTargetRiftServers()
		local rejectedCount = 0
		for _ in pairs(targetRiftServerHistory) do
			rejectedCount += 1
		end
		if #serverIds == 0 and not serverListError and rejectedCount > 0 then
			print("[" .. LocalPlayer.Name .. "] All known public servers were checked for the selected rifts. Clearing target-rift history and rescanning.")
			activeStates.BGSI_Lite_ResetTargetRiftServerHistory()
			serverIds, scannedPages, serverListError = getUnvisitedTargetRiftServers()
		end
		task.delay(10, function()
			if isCurrentRun() then
				activeStates.BGSI_Lite_TargetRiftHopInProgress = false
			end
		end)
		if #serverIds > 0 then
			local serverId = serverIds[math.random(1, #serverIds)]
			activeStates.BGSI_Lite_TargetRiftHopTarget = serverId
			print("[" .. LocalPlayer.Name .. "] Target-rift scan pages = " .. tostring(scannedPages) .. ", unvisited servers = " .. tostring(#serverIds))
			print("[" .. LocalPlayer.Name .. "] Target-rift hop JobId = " .. serverId)
			local teleportOk, teleportError = pcall(function()
				if isAutomationBlocked() then
					return
				end
				TeleportService:TeleportToPlaceInstance(game.PlaceId, serverId, LocalPlayer)
			end)
			if not teleportOk then
				print("[" .. LocalPlayer.Name .. "] Target-rift hop failed = " .. tostring(teleportError))
				activeStates.BGSI_Lite_TargetRiftHopInProgress = false
			end
		else
			if serverListError then
				print("[" .. LocalPlayer.Name .. "] Target-rift server list unavailable (" .. tostring(serverListError) .. "). Staying here and retrying.")
			else
				print("[" .. LocalPlayer.Name .. "] No unvisited public servers found for the selected rifts after " .. tostring(scannedPages) .. " pages.")
			end
			activeStates.BGSI_Lite_TargetRiftHopInProgress = false
		end
	end

	activeStates.BGSI_Lite_HopForLuckEgg = function()
		if isAutomationBlocked() or Config.autoHopLuckEgg ~= true or activeStates.BGSI_Lite_LuckEggHopInProgress then
			return
		end
		activeStates.BGSI_Lite_LuckEggHopInProgress = true
		rejectLuckEggServer(game.JobId)
		print("[" .. LocalPlayer.Name .. "] No matching 4x egg found. Searching for another server...")
		if tostring(game.PrivateServerId or "") ~= "" then
			print("[" .. LocalPlayer.Name .. "] Current server is private. Public-server-only hop is active.")
		end
		local serverIds, scannedPages, serverListError = getUnvisitedLuckEggServers()
		local rejectedCount = 0
		for _ in pairs(luckEggServerHistory) do
			rejectedCount = rejectedCount + 1
		end
		if #serverIds == 0 and not serverListError and rejectedCount > 0 then
			print(
				"["
					.. LocalPlayer.Name
					.. "] All known public servers were rejected. Clearing "
					.. tostring(rejectedCount)
					.. " saved JobIds and rechecking every server."
			)
			for rejectedJobId in pairs(luckEggServerHistory) do
				luckEggServerHistory[rejectedJobId] = nil
			end
			saveLuckEggServerHistory()
			serverIds, scannedPages, serverListError = getUnvisitedLuckEggServers()
			rejectedCount = 0
		end
		task.delay(10, function()
			if isCurrentRun() then
				activeStates.BGSI_Lite_LuckEggHopInProgress = false
			end
		end)
		if #serverIds > 0 then
			local serverId = serverIds[math.random(1, #serverIds)]
			activeStates.BGSI_Lite_LuckEggHopTarget = serverId
			print(
				"["
					.. LocalPlayer.Name
					.. "] Server scan pages = "
					.. tostring(scannedPages)
					.. ", unvisited servers = "
					.. tostring(#serverIds)
			)
			print("[" .. LocalPlayer.Name .. "] Server hop target JobId = " .. serverId)
			local teleportOk, teleportError = pcall(function()
				if isAutomationBlocked() then
					return
				end
				TeleportService:TeleportToPlaceInstance(game.PlaceId, serverId, LocalPlayer)
			end)
			if not teleportOk then
				print("[" .. LocalPlayer.Name .. "] Server hop failed = " .. tostring(teleportError))
				activeStates.BGSI_Lite_LuckEggHopInProgress = false
			end
		else
			if serverListError then
				print(
					"["
						.. LocalPlayer.Name
						.. "] Server list unavailable ("
						.. tostring(serverListError)
						.. "). Staying here and retrying; same-server fallback is disabled."
				)
			else
				print(
					"["
						.. LocalPlayer.Name
						.. "] No unvisited public servers found after "
						.. tostring(scannedPages)
						.. " pages. Rejected JobIds = "
						.. tostring(rejectedCount)
						.. ". Waiting for a new server."
				)
			end
			activeStates.BGSI_Lite_LuckEggHopInProgress = false
		end
	end
	local function getInventoryItemAmount(itemName)
		if type(itemName) ~= "string" or itemName == "" then
			return 0
		end
		local ok, playerData = pcall(function()
			return profileStore:IsReady() and profileStore:Get() or nil
		end)
		if not ok or type(playerData) ~= "table" then
			return 0
		end
		local function amountFromValue(value, depth)
			depth = tonumber(depth) or 0
			if depth > 4 or value == nil then
				return 0
			end
			if type(value) == "number" then
				return value
			end
			if type(value) ~= "table" then
				return 0
			end
			local directAmount =
				tonumber(value.Amount or value.amount or value.Count or value.count or value.Quantity or value.quantity)
			if directAmount then
				return directAmount
			end
			local totalAmount = 0
			for _, childValue in pairs(value) do
				if type(childValue) == "table" then
					local childName = childValue.Name
						or childValue.name
						or childValue.Item
						or childValue.item
						or childValue.Type
						or childValue.type
					if childName == itemName then
						totalAmount = totalAmount + amountFromValue(childValue, depth + 1)
					end
				end
			end
			return totalAmount
		end
		local highestAmount = 0
		for _, containerName in ipairs({
			"Powerups",
			"Items",
			"Gifts",
			"Inventory",
			"Currencies",
		}) do
			local container = playerData[containerName]
			if type(container) == "table" then
				highestAmount = math.max(highestAmount, amountFromValue(container[itemName], 0))
			end
		end
		if itemUtil and type(itemUtil.GetOwnedAmount) == "function" then
			for _, itemPayload in ipairs({
				itemName,
				{
					Type = "Fragment",
					Name = itemName,
				},
				{
					Type = "Powerup",
					Name = itemName,
				},
				{
					Type = "Item",
					Name = itemName,
				},
			}) do
				local itemOk, ownedAmount = pcall(function()
					return itemUtil:GetOwnedAmount(playerData, itemPayload)
				end)
				if itemOk and type(ownedAmount) == "number" then
					highestAmount = math.max(highestAmount, ownedAmount)
				end
			end
		end
		return math.max(0, math.floor(highestAmount))
	end
	activeStates.BGSI_Lite_GetInventoryItemAmount = getInventoryItemAmount
	local function claimAvailablePrizes()
		if not prizesData or not prizesUtil then
			pcall(function()
				prizesData = require(ReplicatedStorage.Shared.Data.Prizes)
				prizesUtil = require(ReplicatedStorage.Shared.Utils.PrizesUtil)
			end)
		end
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local claimedPrizes = playerData and playerData.ClaimedPrizes
		local prizes = prizesData and prizesData.data
		if
			type(playerData) ~= "table"
			or type(claimedPrizes) ~= "table"
			or type(prizes) ~= "table"
			or type(prizesUtil) ~= "table"
		then
			return
		end
		for prizeIndex, prize in ipairs(prizes) do
			if not Config.autoClaimPrizes then
				break
			end
			local progressOk, progress = pcall(prizesUtil.GetProgress, prizesUtil, playerData, prize.Type)
			if
				progressOk
				and type(progress) == "number"
				and claimedPrizes[prize.Key] == nil
				and progress >= prize.Requirement
			then
				remoteEvent:FireServer("ClaimPrize", prizeIndex)
				task.wait(0.15)
			end
		end
	end
	activeStates.BGSI_Lite_ClaimIndexRewards = function()
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local indexUtil = activeStates.BGSI_Lite_IndexUtil
		if type(playerData) ~= "table" or type(indexUtil) ~= "table" then
			return
		end
		local claimedEggPrizes = type(playerData.EggPrizesClaimed) == "table" and playerData.EggPrizesClaimed
			or {}
		local openedEggs = type(playerData.EggsOpened) == "table" and playerData.EggsOpened or {}
		for eggName, eggInfo in pairs(type(eggDataModule) == "table" and eggDataModule or {}) do
			if openedEggs[eggName] ~= nil and type(eggInfo) == "table" and eggInfo.World and eggInfo.Reward then
				for _, indexMode in ipairs({ "Normal", "Shiny" }) do
					local claimKey = (indexMode == "Shiny" and "S" or "") .. tostring(eggName)
					if claimedEggPrizes[claimKey] == nil then
						local completedOk, completed = pcall(
							indexUtil.GetEggCompleted,
							indexUtil,
							playerData,
							eggInfo.World,
							indexMode,
							eggName
						)
						if
							completedOk
							and type(completed) == "table"
							and math.max(0, (tonumber(completed.Total) or 0) - (tonumber(completed.Found) or 0)) == 0
						then
							remoteEvent:FireServer("EggPrizeClaim", eggName, indexMode == "Shiny")
							task.wait(0.1)
						end
					end
				end
			end
		end
		local discoveredXL = {}
		pcall(function()
			discoveredXL = indexUtil:GetXLDiscovered(playerData)
		end)
		for taskName, taskInfo in pairs(
			type(activeStates.BGSI_Lite_XLIndexTasks) == "table" and activeStates.BGSI_Lite_XLIndexTasks or {}
		) do
			if
				type(taskInfo) == "table"
				and not table.find(type(playerData.XLIndexClaimed) == "table" and playerData.XLIndexClaimed or {}, taskName)
			then
				local progressOk, progress = pcall(indexUtil.GetXLTaskProgress, indexUtil, discoveredXL, taskName)
				if progressOk and (tonumber(progress) or 0) >= (tonumber(taskInfo.Amount) or math.huge) then
					remoteEvent:FireServer("ClaimXLIndexRewards", taskName)
					task.wait(0.1)
				end
			end
		end
		activeStates.BGSI_Lite_IndexClaimAttempts = activeStates.BGSI_Lite_IndexClaimAttempts or {}
		for worldName, worldInfo in pairs(
			type(activeStates.BGSI_Lite_WorldData) == "table" and activeStates.BGSI_Lite_WorldData or {}
		) do
			if
				type(worldInfo) == "table"
				and worldInfo.IndexLocked == nil
				and type(playerData.WorldsUnlocked) == "table"
				and playerData.WorldsUnlocked[worldName] ~= nil
			then
				for _, indexMode in ipairs({ "Normal", "Shiny" }) do
					local claimKey = (indexMode == "Shiny" and "Shiny" or "") .. tostring(worldName)
					if
						type(playerData.ClaimedIndex) == "table"
						and playerData.ClaimedIndex[claimKey] == nil
						and tick() - (activeStates.BGSI_Lite_IndexClaimAttempts[claimKey] or 0) >= 60
					then
						activeStates.BGSI_Lite_IndexClaimAttempts[claimKey] = tick()
						remoteEvent:FireServer("ClaimIndex", worldName, indexMode)
						task.wait(0.1)
					end
				end
			end
		end
	end
	activeStates.BGSI_Lite_TryUpgradeMastery = function()
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local masteryData = activeStates.BGSI_Lite_MasteryData
		if
			type(playerData) ~= "table"
			or type(masteryData) ~= "table"
			or type(masteryData.Upgrades) ~= "table"
			or type(itemUtil) ~= "table"
			or type(itemUtil.CanAfford) ~= "function"
		then
			return false
		end
		for _, masteryName in ipairs(scriptStateBY) do
			local masteryInfo = masteryData.Upgrades[masteryName]
			local currentLevel = type(playerData.MasteryLevels) == "table"
					and math.max(0, math.floor(tonumber(playerData.MasteryLevels[masteryName]) or 0))
				or 0
			local nextLevel = type(masteryInfo) == "table"
				and type(masteryInfo.Levels) == "table"
				and masteryInfo.Levels[currentLevel + 1]
				or nil
			if type(nextLevel) == "table" and type(nextLevel.Cost) == "table" then
				local canAffordOk, canAfford = pcall(itemUtil.CanAfford, itemUtil, playerData, nextLevel.Cost)
				if canAffordOk and canAfford then
					remoteEvent:FireServer("UpgradeMastery", masteryName)
					local updateDeadline = tick() + 2
					repeat
						task.wait(0.1)
						playerData = profileStore:IsReady() and profileStore:Get() or nil
					until not Config.autoUpgradeMastery
						or type(playerData) ~= "table"
						or (
							type(playerData.MasteryLevels) == "table"
							and (tonumber(playerData.MasteryLevels[masteryName]) or 0) > currentLevel
						)
						or tick() >= updateDeadline
					return true
				end
			end
		end
		return false
	end
	activeStates.BGSI_Lite_ClaimDailyAndWheelRewards = function()
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		if type(playerData) ~= "table" then
			return
		end
		if Config.autoDailyRewards == true then
			local dailyRewards = type(playerData.DailyRewards) == "table" and playerData.DailyRewards or nil
			local absoluteDay
			pcall(function()
				absoluteDay = timeModule.getAbsoluteDay()
			end)
			if
				dailyRewards
				and dailyRewards.Claimed ~= true
				and (
					absoluteDay == nil
					or (tonumber(dailyRewards.LastDay) or -1) >= absoluteDay
				)
				and tick() - (tonumber(activeStates.BGSI_Lite_LastDailyRewardAttempt) or 0) >= 30
			then
				activeStates.BGSI_Lite_LastDailyRewardAttempt = tick()
				remoteEvent:FireServer("DailyRewardClaimStars")
			end
		end
		if Config.autoWheelSpin == true then
			if tick() - (tonumber(activeStates.BGSI_Lite_LastFreeWheelAttempt) or 0) >= 60 then
				activeStates.BGSI_Lite_LastFreeWheelAttempt = tick()
				remoteEvent:FireServer("ClaimFreeWheelSpin")
			end
			local spinTickets = getInventoryItemAmount("Spin Ticket")
			local nextFreeSpinAt = tonumber(playerData.NextWheelSpin) or math.huge
			if
				(spinTickets > 0 or nextFreeSpinAt <= getCurrentTimestamp())
				and tick() - (tonumber(activeStates.BGSI_Lite_LastWheelSpinAttempt) or 0) >= 8
			then
				activeStates.BGSI_Lite_LastWheelSpinAttempt = tick()
				local spinOk, spinResult = pcall(remoteFunction.InvokeServer, remoteFunction, "WheelSpin")
				if spinOk and spinResult ~= nil then
					task.wait(0.2)
					remoteEvent:FireServer("ClaimWheelSpinQueue")
				end
			end
		end
	end
	local function useFragment(fragmentType)
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local usedFragments = playerData and playerData.Fragments or {}
		local usedBefore = tonumber(usedFragments[fragmentType]) or 0
		local ownedBefore = getInventoryItemAmount(fragmentType .. " Fragment")
		if ownedBefore <= 0 or usedBefore >= maximumIndividualFragmentCount then
			return false
		end
		local remoteOk = pcall(function()
			remoteEvent:FireServer("UseFragment", fragmentType)
		end)
		if not remoteOk then
			return false
		end
		local updateDeadline = tick() + 1.5
		repeat
			task.wait(0.1)
			playerData = profileStore:IsReady() and profileStore:Get() or nil
			usedFragments = playerData and playerData.Fragments or {}
			if
				(tonumber(usedFragments[fragmentType]) or 0) > usedBefore
				or getInventoryItemAmount(fragmentType .. " Fragment") < ownedBefore
			then
				return true
			end
		until tick() >= updateDeadline
		return false
	end
	gameTab:AddSection("Thangs")
	gameTab:AddToggle("AutoPlaytime", {
		Title = "Claim Playtime",
		Default = Config.autoPlaytime,
		Callback = function(scriptStateFS)
			Config.autoPlaytime = scriptStateFS
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoClaimPrizes", {
		Title = "Auto Claim Prizes",
		Default = Config.autoClaimPrizes,
		Callback = function(isEnabled)
			Config.autoClaimPrizes = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoDailyRewards", {
		Title = "Auto Daily Rewards",
		Default = Config.autoDailyRewards,
		Callback = function(isEnabled)
			Config.autoDailyRewards = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoWheelSpin", {
		Title = "Auto Wheel Spins",
		Default = Config.autoWheelSpin,
		Callback = function(isEnabled)
			Config.autoWheelSpin = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoInventoryCleanup", {
		Title = "Safe Inventory Cleanup",
		Default = Config.autoInventoryCleanup,
		Callback = function(isEnabled)
			Config.autoInventoryCleanup = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddSlider("InventoryCleanupMinCopies", {
		Title = "Cleanup Minimum Copies",
		Description = "Keeps at least this many copies of each disposable pet.",
		Min = 2,
		Max = 100,
		Default = Config.inventoryCleanupMinCopies,
		Rounding = 0,
		Callback = function(amount)
			Config.inventoryCleanupMinCopies = math.clamp(math.floor(tonumber(amount) or 10), 2, 100)
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoDeleteLowRarityEggPets", {
		Title = "Auto Delete Low Pets",
		Description = "Auto deletes Common, Unique, Rare, Epic and Tier 1-2 Legendaries from the egg being hatched. Tier 3 and Supers are never selected.",
		Default = Config.autoDeleteLowRarityEggPets ~= false,
		Callback = function(isEnabled)
			Config.autoDeleteLowRarityEggPets = isEnabled == true
			activeStates.BGSI_Lite_LastAutoDeleteEggAt = 0
			saveConfig()
		end,
	})
	gameTab:AddToggle("HealthRecoveryEnabled", {
		Title = "Client Recovery",
		Default = Config.healthRecoveryEnabled,
		Callback = function(isEnabled)
			Config.healthRecoveryEnabled = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddDropdown("AccountRole", {
		Title = "Account Role",
		Values = { "Balanced", "Hatcher", "Quest", "Farmer" },
		Default = Config.accountRole,
		Multi = false,
		Callback = function(role)
			Config.accountRole = role
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoUpgradeMastery", {
		Title = "Auto Upgrade Mastery",
		Default = Config.autoUpgradeMastery,
		Callback = function(autoUpgradeMasteryToggle)
			Config.autoUpgradeMastery = autoUpgradeMasteryToggle
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoPowerOrbEquipped", {
		Title = "Auto Power Orb",
		Default = Config.autoPowerOrbEquipped,
		Callback = function(scriptStateAER)
			Config.autoPowerOrbEquipped = scriptStateAER
			saveConfig()
		end,
	})
	gameTab:AddSection("Coins and Bubbles")
	gameTab:AddToggle("AutoCollectCoins", {
		Title = "Auto Collect Coins/Pickups",
		Default = Config.autoCollectCoins,
		Callback = function(autoCollectCoinsToggle)
			Config.autoCollectCoins = autoCollectCoinsToggle
			pcall(installPickupRangeHook)
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoBubble", {
		Title = "Auto Bubble",
		Default = Config.autoBubble,
		Callback = function(scriptStateTF)
			Config.autoBubble = scriptStateTF
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoSellBubble", {
		Title = "Auto Sell Bubble",
		Default = Config.autoSell,
		Callback = function(scriptStateAEL)
			Config.autoSell = scriptStateAEL
			saveConfig()
		end,
	})
	gameTab:AddSection("Classic Island Obbys")
	gameTab:AddToggle("AutoObbyCycle", {
		Title = "Hard to Easy Obby Cycle",
		Description = "Runs the hardest available course, skips active cooldowns, opens every matching key, and continues automatically.",
		Default = Config.autoObbyCycle,
		Callback = function(isEnabled)
			Config.autoObbyCycle = isEnabled == true
			if Config.autoObbyCycle then
				activeStates.BGSI_Lite_ObbyCycleIndex = 1
			end
			saveConfig()
		end,
	})
	gameTab:AddDropdown("SelectedObby", {
		Title = "Selected Obby",
		Description = "Choose the course used when the automatic Hard-to-Easy cycle is disabled.",
		Values = activeStates.BGSI_Lite_ObbyDifficultyOptions,
		Default = Config.selectedObby,
		Multi = false,
		Callback = function(selectedObby)
			Config.selectedObby = selectedObby
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoObby", {
		Title = "Auto Complete Obby",
		Description = "Runs the full Hard-to-Easy cycle, or only the selected course when automatic cycling is disabled.",
		Default = Config.autoObby,
		Callback = function(isEnabled)
			Config.autoObby = isEnabled == true
			if not Config.autoObby then
				activeStates.BGSI_Lite_ObbyActive = false
				if Config.autoObbyChest ~= true then
					activeStates.BGSI_Lite_ObbyChestActive = false
					resumeNormalAutomation()
				end
			end
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoObbyChest", {
		Title = "Auto Open Obby Chest",
		Description = "Immediately uses owned keys on the chest for the active Classic Island course.",
		Default = Config.autoObbyChest,
		Callback = function(isEnabled)
			Config.autoObbyChest = isEnabled == true
			if not activeStates.BGSI_Lite_ShouldOpenObbyChest() then
				activeStates.BGSI_Lite_ObbyChestActive = false
				resumeNormalAutomation()
			end
			saveConfig()
		end,
	})
	gameTab:AddToggle("ObbyChestUseThreeKeys", {
		Title = "Use 3 Obby Keys",
		Description = "Uses the chest's three-key option whenever at least three matching keys are owned.",
		Default = Config.obbyChestUseThreeKeys,
		Callback = function(isEnabled)
			Config.obbyChestUseThreeKeys = isEnabled == true
			saveConfig()
		end,
	})
	activeStates.BGSI_Lite_GetObbyCourse = function(difficulty)
		local obbyFolder = Workspace:FindFirstChild("Obbys")
		return obbyFolder and obbyFolder:FindFirstChild(tostring(difficulty or "")) or nil
	end
	activeStates.BGSI_Lite_GetObbyDifficulty = function()
		if Config.autoObbyCycle == true then
			local cycleIndex = math.clamp(tonumber(activeStates.BGSI_Lite_ObbyCycleIndex) or 1, 1, 3)
			local playerData = profileStore:IsReady() and profileStore:Get() or nil
			local cooldowns = type(playerData) == "table" and playerData.ObbyCooldowns or nil
			local currentTimestamp = getCurrentTimestamp()
			for offset = 0, 2 do
				local availableIndex = (cycleIndex + offset - 1) % 3 + 1
				local difficulty = ({ "Hard", "Medium", "Easy" })[availableIndex]
				local availableAt = type(cooldowns) == "table" and tonumber(cooldowns[difficulty]) or nil
				if not availableAt or currentTimestamp >= availableAt then
					activeStates.BGSI_Lite_ObbyCycleIndex = availableIndex
					return difficulty
				end
			end
			return nil
		end
		return table.find({ "Easy", "Medium", "Hard" }, Config.selectedObby) and Config.selectedObby or "Easy"
	end
	activeStates.BGSI_Lite_ShouldOpenObbyChest = function()
		return Config.autoObbyChest == true or Config.autoObby == true and Config.autoObbyCycle == true
	end
	activeStates.BGSI_Lite_IsInObby = function()
		local controllerOk, obbyController = pcall(function()
			return require(ReplicatedStorage.Client.Gui.Frames.Obbys)
		end)
		if not controllerOk or type(obbyController) ~= "table" or type(obbyController.IsInObby) ~= "function" then
			return false
		end
		local stateOk, isInObby = pcall(obbyController.IsInObby, obbyController)
		return stateOk and isInObby == true
	end
	activeStates.BGSI_Lite_GetObbyKeyAmount = function(difficulty)
		return getInventoryItemAmount(tostring(difficulty or "") .. " Obby Key")
	end
	activeStates.BGSI_Lite_OpenObbyChest = function(difficulty, course)
		if
			not activeStates.BGSI_Lite_ShouldOpenObbyChest()
			or type(course) ~= "userdata" and typeof(course) ~= "Instance"
		then
			return false
		end
		if not activeStates.BGSI_Lite_IsInObby() then
			return false
		end
		local chest = course:FindFirstChild("Chest")
		local promptPart = chest and chest:FindFirstChild("Prompt")
		if not promptPart or not promptPart:IsA("BasePart") then
			return false
		end
		local keyAmount = activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty)
		if keyAmount <= 0 then
			return false
		end
		activeStates.BGSI_Lite_ObbyChestActive = true
		activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
		pauseNormalAutomation()
		teleportToCFrame(promptPart.CFrame + Vector3.new(0, 3, 0))
		local character = LocalPlayer.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local proximityDeadline = tick() + 1
		while rootPart and (rootPart.Position - promptPart.Position).Magnitude > 15 and tick() < proximityDeadline do
			teleportToCFrame(promptPart.CFrame + Vector3.new(0, 3, 0))
			task.wait(0.1)
			character = LocalPlayer.Character
			rootPart = character and character:FindFirstChild("HumanoidRootPart")
		end
		task.wait(0.3)
		local useThreeKeys =
			keyAmount >= 3 and (Config.obbyChestUseThreeKeys == true or Config.autoObbyCycle == true)
		local claimAmount = useThreeKeys and 3 or 1
		local expectedAmount = keyAmount - claimAmount
		pcall(remoteEvent.FireServer, remoteEvent, "ClaimObbyChest", useThreeKeys)
		local replicationDeadline = tick() + 0.6
		repeat
			task.wait(0.05)
		until activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty) <= expectedAmount
			or tick() >= replicationDeadline
		if activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty) >= keyAmount then
			pcall(function()
				local lootPoolViewer = require(ReplicatedStorage.Client.Gui.LootPoolViewer)
				if lootPoolViewer and lootPoolViewer.Activated and type(lootPoolViewer.Activated.Fire) == "function" then
					lootPoolViewer.Activated:Fire(claimAmount)
				end
			end)
			replicationDeadline = tick() + 1
			repeat
				task.wait(0.05)
			until activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty) <= expectedAmount
				or tick() >= replicationDeadline
		end
		return activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty) < keyAmount
	end
	activeStates.BGSI_Lite_LeaveObby = function()
		if not activeStates.BGSI_Lite_IsInObby() then
			return true
		end
		local worlds = Workspace:FindFirstChild("Worlds")
		local sevenSeas = worlds and worlds:FindFirstChild("Seven Seas")
		local areas = sevenSeas and sevenSeas:FindFirstChild("Areas")
		local classicIsland = areas and areas:FindFirstChild("Classic Island")
		local houseSpawn = classicIsland and classicIsland:FindFirstChild("HouseSpawn")
		if not houseSpawn then
			return false
		end
		activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
		pcall(remoteEvent.FireServer, remoteEvent, "Teleport", houseSpawn:GetFullName())
		local leaveDeadline = tick() + 5
		repeat
			task.wait(0.1)
		until not activeStates.BGSI_Lite_IsInObby() or tick() >= leaveDeadline
		if activeStates.BGSI_Lite_IsInObby() then
			return false
		end
		activeStates.BGSI_Lite_CurrentObbyDifficulty = nil
		activeStates.BGSI_Lite_ObbyCompletedAt = 0
		activeStates.BGSI_Lite_ObbyChestActive = false
		if Config.autoObbyCycle == true then
			local cycleIndex = math.clamp(tonumber(activeStates.BGSI_Lite_ObbyCycleIndex) or 1, 1, 3)
			activeStates.BGSI_Lite_ObbyCycleIndex = cycleIndex % 3 + 1
		end
		resumeNormalAutomation()
		return true
	end
	activeStates.BGSI_Lite_RunSelectedObby = function()
		if activeStates.BGSI_Lite_ObbyActive or Config.autoObby ~= true then
			return false
		end
		local isInObby = activeStates.BGSI_Lite_IsInObby()
		if not isInObby and activeStates.BGSI_Lite_CurrentObbyDifficulty then
			activeStates.BGSI_Lite_CurrentObbyDifficulty = nil
			activeStates.BGSI_Lite_ObbyCompletedAt = 0
			activeStates.BGSI_Lite_ObbyChestActive = false
			resumeNormalAutomation()
		end
		local difficulty = activeStates.BGSI_Lite_CurrentObbyDifficulty
			or activeStates.BGSI_Lite_GetObbyDifficulty()
		if not table.find({ "Easy", "Medium", "Hard" }, difficulty) then
			return false
		end
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local cooldowns = type(playerData) == "table" and playerData.ObbyCooldowns or nil
		local availableAt = type(cooldowns) == "table" and tonumber(cooldowns[difficulty]) or nil
		if not isInObby and availableAt and getCurrentTimestamp() < availableAt then
			return false
		end
		if
			isInObby
			and activeStates.BGSI_Lite_CurrentObbyDifficulty == difficulty
			and activeStates.BGSI_Lite_ObbyCompletedAt > 0
		then
			return false
		end
		activeStates.BGSI_Lite_ObbyActive = true
		activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
		pauseNormalAutomation()
		local course = activeStates.BGSI_Lite_GetObbyCourse(difficulty)
		if not isInObby then
			local worlds = Workspace:FindFirstChild("Worlds")
			local sevenSeas = worlds and worlds:FindFirstChild("Seven Seas")
			local areas = sevenSeas and sevenSeas:FindFirstChild("Areas")
			local classicIsland = areas and areas:FindFirstChild("Classic Island")
			local activations = classicIsland and classicIsland:FindFirstChild("Obbys")
			local activationFolder = activations and activations:FindFirstChild(difficulty)
			local activationRoot = activationFolder and activationFolder:FindFirstChild("Root", true)
			if activationRoot and activationRoot:IsA("BasePart") then
				teleportToCFrame(activationRoot.CFrame + Vector3.new(0, 3, 0))
				task.wait(0.35)
			end
			pcall(remoteEvent.FireServer, remoteEvent, "StartObby", difficulty)
			local startDeadline = tick() + 6
			repeat
				task.wait(0.1)
			until activeStates.BGSI_Lite_IsInObby()
				or Config.autoObby ~= true
				or tick() >= startDeadline
		end
		if not activeStates.BGSI_Lite_IsInObby() then
			activeStates.BGSI_Lite_ObbyActive = false
			resumeNormalAutomation()
			return false
		end
		activeStates.BGSI_Lite_CurrentObbyDifficulty = difficulty
		local completePart = course and course:FindFirstChild("Complete")
		if course and completePart and completePart:IsA("BasePart") and Config.autoObby == true then
			activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
			teleportToCFrame(completePart.CFrame + Vector3.new(0, 3, 0))
			task.wait(0.12)
			teleportToCFrame(completePart.CFrame)
			local character = LocalPlayer.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			local touchInterest = firetouchinterest or activeStates.firetouchinterest
			if rootPart and type(touchInterest) == "function" then
				pcall(touchInterest, rootPart, completePart, 0)
				pcall(touchInterest, rootPart, completePart, 1)
			end
			pcall(remoteEvent.FireServer, remoteEvent, "CompleteObby")
			local completionDeadline = tick() + 3
			repeat
				task.wait(0.1)
				playerData = profileStore:IsReady() and profileStore:Get() or nil
				cooldowns = type(playerData) == "table" and playerData.ObbyCooldowns or nil
				availableAt = type(cooldowns) == "table" and tonumber(cooldowns[difficulty]) or nil
			until availableAt and availableAt > getCurrentTimestamp()
				or Config.autoObby ~= true
				or tick() >= completionDeadline
			if availableAt and availableAt > getCurrentTimestamp() then
				activeStates.BGSI_Lite_ObbyCompletedAt = tick()
			end
			if activeStates.BGSI_Lite_ShouldOpenObbyChest() then
				activeStates.BGSI_Lite_ObbyChestActive = true
				activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
				pauseNormalAutomation()
				local chestDeadline = tick() + 4
				repeat
					if not activeStates.BGSI_Lite_OpenObbyChest(difficulty, course) then
						task.wait(0.15)
					end
				until activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty) <= 0
					or not activeStates.BGSI_Lite_ShouldOpenObbyChest()
					or tick() >= chestDeadline
			end
		end
		activeStates.BGSI_Lite_ObbyActive = false
		if not activeStates.BGSI_Lite_ObbyChestActive then
			resumeNormalAutomation()
		end
		return availableAt and availableAt > getCurrentTimestamp() or false
	end
	task.spawn(function()
		while isCurrentRun() do
			task.wait((Config.autoObby or activeStates.BGSI_Lite_ShouldOpenObbyChest()) and 0.25 or 0.85)
			if Config.autoObby and not isPriorityAutomationActive() then
				local runOk = pcall(activeStates.BGSI_Lite_RunSelectedObby)
				if not runOk then
					activeStates.BGSI_Lite_ObbyActive = false
					if not activeStates.BGSI_Lite_ObbyChestActive then
						resumeNormalAutomation()
					end
				end
			end
			if
				activeStates.BGSI_Lite_ShouldOpenObbyChest()
				and not activeStates.BGSI_Lite_ObbyActive
				and activeStates.BGSI_Lite_IsInObby()
			then
				local difficulty = activeStates.BGSI_Lite_CurrentObbyDifficulty
					or activeStates.BGSI_Lite_GetObbyDifficulty()
				local course = activeStates.BGSI_Lite_GetObbyCourse(difficulty)
				local keyAmount = activeStates.BGSI_Lite_GetObbyKeyAmount(difficulty)
				if course and keyAmount > 0 then
					pcall(activeStates.BGSI_Lite_OpenObbyChest, difficulty, course)
				elseif
					Config.autoObby == true
					and Config.autoObbyCycle == true
					and activeStates.BGSI_Lite_ObbyCompletedAt > 0
					and tick() - activeStates.BGSI_Lite_ObbyCompletedAt >= 2
				then
					pcall(activeStates.BGSI_Lite_LeaveObby)
				elseif
					Config.autoObbyCycle ~= true
					and activeStates.BGSI_Lite_ObbyCompletedAt > 0
					and tick() - activeStates.BGSI_Lite_ObbyCompletedAt >= 2
				then
					activeStates.BGSI_Lite_ObbyChestActive = false
					resumeNormalAutomation()
				end
			end
		end
	end)
	gameTab:AddToggle("AutoUseFragments", {
		Title = "Auto Use Fragments",
		Default = Config.autoUseFragments,
		Callback = function(isEnabled)
			Config.autoUseFragments = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddSection("4x Egg Server Hop")
	gameTab:AddToggle("AutoHopLuckEgg", {
		Title = "Server Hop for 4x Egg (AA)",
		Default = Config.autoHopLuckEgg,
		Callback = function(isEnabled)
			Config.autoHopLuckEgg = isEnabled
			saveConfig()
		end,
	})
	gameTab:AddSection("Targeted Rift Server Hop")
	local targetRiftHopOptions = type(activeStates.BGSI_Lite_GetTargetRiftHopOptions) == "function"
			and activeStates.BGSI_Lite_GetTargetRiftHopOptions()
		or {}
	gameTab:AddDropdown("TargetRiftHopIds", {
		Title = "Target Rifts",
		Description = "Stay when any selected egg rift is present; otherwise keep hopping public servers.",
		Values = targetRiftHopOptions,
		Default = Config.targetRiftIds,
		Multi = true,
		Search = true,
		Callback = function(selectedRifts)
			local selectedSet = {}
			for riftKey, riftValue in pairs(type(selectedRifts) == "table" and selectedRifts or {}) do
				if type(riftKey) == "number" and type(riftValue) == "string" then
					selectedSet[riftValue] = true
				elseif type(riftKey) == "string" and riftValue == true then
					selectedSet[riftKey] = true
				elseif type(riftValue) == "string" then
					selectedSet[riftValue] = true
				end
			end
			Config.targetRiftIds = {}
			for _, riftId in ipairs(targetRiftHopOptions) do
				if selectedSet[riftId] then
					table.insert(Config.targetRiftIds, riftId)
				end
			end
			if type(activeStates.BGSI_Lite_ResetTargetRiftServerHistory) == "function" then
				activeStates.BGSI_Lite_ResetTargetRiftServerHistory()
			end
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoHopTargetRifts", {
		Title = "Server Hop for Selected Rifts",
		Description = "The 4x Egg server hopper takes priority when both hop options are enabled.",
		Default = Config.autoHopTargetRifts,
		Callback = function(isEnabled)
			Config.autoHopTargetRifts = isEnabled == true
			if not isEnabled then
				activeStates.BGSI_Lite_TargetRiftHopTarget = nil
				activeStates.BGSI_Lite_TargetRiftHopInProgress = false
			end
			saveConfig()
		end,
	})
	gameTab:AddSection("Account Dashboard")
	gameTab:AddToggle("DashboardSyncEnabled", {
		Title = "Connect to Account Dashboard",
		Description = "Sends this account's live game status and pet inventory to your private Account Grid.",
		Default = Config.dashboardSyncEnabled,
		Callback = function(isEnabled)
			Config.dashboardSyncEnabled = isEnabled
			saveConfig()
		end,
	})
	-- The key used to live only on the Leader tab, which an account running on its own
	-- never gets. Every account can see and copy it here.
	local soloKeyParagraph = gameTab:AddParagraph({ Title = "Your connection key", Content = "Getting a key..." })
	gameTab:AddButton({
		Title = "Copy Connection Key",
		Description = "On larplite.xyz choose 'Open with a connection key' and paste it to see this account.",
		Callback = function()
			local key = activeStates.BGSI_Lite_ValidDashboardKey
				and activeStates.BGSI_Lite_ValidDashboardKey(Config.dashboardIngestToken)
			if not key then
				Interface:Notify({
					Title = "Account Dashboard",
					Content = "No key yet. Turn on Connect to Account Dashboard and wait a few seconds.",
					Duration = 5,
				})
				return
			end
			local copyFunction = setclipboard or toclipboard or (type(Clipboard) == "table" and Clipboard.set)
			if type(copyFunction) == "function" and pcall(copyFunction, key) then
				Interface:Notify({
					Title = "Account Dashboard",
					Content = "Key copied. On larplite.xyz choose 'Open with a connection key' and paste it.",
					Duration = 6,
				})
			else
				Interface:Notify({ Title = "Account Dashboard", Content = "This executor cannot copy. Key: " .. key, Duration = 20 })
			end
		end,
	})
	task.spawn(function()
		local lastText
		while isCurrentRun() do
			local key = activeStates.BGSI_Lite_ValidDashboardKey
				and activeStates.BGSI_Lite_ValidDashboardKey(Config.dashboardIngestToken)
			local text
			if Config.dashboardSyncEnabled ~= true then
				text = "Turn on Connect to Account Dashboard above to get a key."
			elseif key then
				text = "Key ending " .. string.sub(key, -6) .. ". Copy it and open larplite.xyz with it."
			else
				text = "Getting a key..."
			end
			if text ~= lastText then
				lastText = text
				pcall(function()
					soloKeyParagraph:SetDesc(text)
				end)
			end
			task.wait(2)
		end
	end)
	gameTab:AddInput("DashboardConnectionKey", {
		Title = "Connection Key",
		Description = "Paste the 64-character key from larplite.xyz. Saved for this account only.",
		Default = "",
		Placeholder = (tostring(Config.dashboardIngestToken or "") ~= "" and "Key ending " .. string.sub(
			tostring(Config.dashboardIngestToken),
			-6
		)) or "Paste key",
		Callback = function(value)
			local key = string.lower(tostring(value or ""):match("^%s*(.-)%s*$") or "")
			if key == "" then
				return
			end
			if not key:match("^%x+$") or #key ~= 64 then
				Interface:Notify({
					Title = "Account Dashboard",
					Content = "A connection key is 64 letters and numbers. Copy the whole key from the dashboard.",
					Duration = 6,
				})
				return
			end
			Config.dashboardIngestToken = key
			Config.dashboardSyncEnabled = true
			saveConfig()
			-- The whole fleet follows a pasted key.
			activeStates.BGSI_Lite_ShareDashboardKey(key)
			Interface:Notify({ Title = "Account Dashboard", Content = "Connection key saved.", Duration = 4 })
		end,
	})

	gameTab:AddSection("Shops")

	local cachedShopData = nil

	local function getShopData()
		if type(cachedShopData) == "table" then
			return cachedShopData
		end

		local ok, shops = pcall(function()
			return require(ReplicatedStorage.Shared.Data.Shops)
		end)

		if ok and type(shops) == "table" then
			cachedShopData = shops
		else
			cachedShopData = {}
		end

		return cachedShopData
	end

	local function refreshShopData()
		cachedShopData = nil
		return getShopData()
	end

	function getSelectedValues(selectionTable)
		local selectedValues = {}

		if type(selectionTable) ~= "table" then
			return selectedValues
		end

		local hasArrayValues = false
		for _, selectedName in ipairs(selectionTable) do
			hasArrayValues = true
			if type(selectedName) == "string" and selectedName ~= "" then
				table.insert(selectedValues, selectedName)
			end
		end

		if hasArrayValues then
			return selectedValues
		end

		for selectedName, isSelected in pairs(selectionTable) do
			if isSelected and type(selectedName) == "string" and selectedName ~= "" then
				table.insert(selectedValues, selectedName)
			end
		end

		table.sort(selectedValues)
		return selectedValues
	end

	local function getSortedShopNames()
		local shopNames = {}
		local shops = getShopData()

		for shopName in pairs(shops) do
			if type(shopName) == "string" and shopName ~= "" then
				table.insert(shopNames, shopName)
			end
		end

		table.sort(shopNames)
		return shopNames
	end

	local function getShopItemName(shopItem, depth)
		depth = depth or 0
		if depth > 4 or shopItem == nil then
			return nil
		end

		if type(shopItem) == "string" then
			return shopItem
		end

		if type(shopItem) ~= "table" then
			return tostring(shopItem)
		end

		local itemData = shopItem.Item
		if type(itemData) == "string" then
			return itemData
		elseif type(itemData) == "table" then
			local productData = itemData.Product
			if type(productData) == "string" then
				return productData
			elseif type(productData) == "table" then
				local nestedProductName = getShopItemName(productData, depth + 1)
				if nestedProductName then
					return nestedProductName
				end
			end

			local directItemName = itemData.Name or itemData.Item or itemData.ItemName or itemData.Id
			if type(directItemName) == "string" then
				return directItemName
			elseif directItemName ~= nil then
				return tostring(directItemName)
			end

			if itemData[1] ~= nil then
				return getShopItemName(itemData[1], depth + 1)
			end
		end

		local directProduct = shopItem.Product
		if type(directProduct) == "string" then
			return directProduct
		elseif type(directProduct) == "table" then
			local directProductName = getShopItemName(directProduct, depth + 1)
			if directProductName then
				return directProductName
			end
		end

		local directName = shopItem.Name or shopItem.ItemName or shopItem.Id
		if type(directName) == "string" then
			return directName
		elseif directName ~= nil then
			return tostring(directName)
		end

		if shopItem[1] ~= nil then
			return getShopItemName(shopItem[1], depth + 1)
		end

		return nil
	end

	local function eachShopSlot(shopName, shopData, callback)
		if type(shopData) ~= "table" then
			return
		end

		for _, listName in ipairs({ "PermanentItems", "RandomItems", "Items" }) do
			local itemList = shopData[listName]
			if type(itemList) == "table" then
				for slotIndex, shopItem in ipairs(itemList) do
					callback(shopName, slotIndex, shopItem)
				end

				for slotIndex, shopItem in pairs(itemList) do
					if type(slotIndex) ~= "number" or slotIndex > #itemList then
						callback(shopName, slotIndex, shopItem)
					end
				end
			end
		end

		if type(shopData.Slots) == "table" then
			for slotIndex, shopItem in pairs(shopData.Slots) do
				callback(shopName, tonumber(slotIndex) or slotIndex, shopItem)
			end
		end
	end

	local function getSortedShopItemNames()
		local itemNames = {}
		local seenItems = {}
		local shops = getShopData()

		for shopName, shopData in pairs(shops) do
			if type(shopName) == "string" then
				eachShopSlot(shopName, shopData, function(_, _, shopItem)
					local itemName = getShopItemName(shopItem)
					if type(itemName) == "string" and itemName ~= "" and not seenItems[itemName] then
						seenItems[itemName] = true
						table.insert(itemNames, itemName)
					end
				end)
			end
		end

		table.sort(itemNames)
		return itemNames
	end

	local function resolveShopItemSelection(selectedItemName)
		if type(selectedItemName) ~= "string" or selectedItemName == "" then
			return nil, nil
		end

		local directShopName, directSlot = selectedItemName:match("^(.-)%s*|%s*Slot%s*#?(%d+)$")
		if directShopName and directSlot then
			return directShopName, tonumber(directSlot)
		end

		local selectedLower = string.lower(selectedItemName)
		local shops = getShopData()

		for shopName, shopData in pairs(shops) do
			if type(shopName) == "string" then
				local foundShop, foundSlot = nil, nil
				eachShopSlot(shopName, shopData, function(currentShopName, slotIndex, shopItem)
					if foundShop then
						return
					end

					local itemName = getShopItemName(shopItem)
					if type(itemName) == "string" and string.lower(itemName) == selectedLower then
						foundShop = currentShopName
						foundSlot = slotIndex
					end
				end)

				if foundShop and foundSlot ~= nil then
					return foundShop, foundSlot
				end
			end
		end

		return nil, nil
	end

	local function resolveAllShopItemSelections(selectedItemNames)
		local selectedLookup = {}
		for _, selectedItemName in ipairs(selectedItemNames) do
			if type(selectedItemName) == "string" and selectedItemName ~= "" then
				selectedLookup[string.lower(selectedItemName)] = true
			end
		end

		local matches = {}
		for shopName, shopData in pairs(getShopData()) do
			if type(shopName) == "string" then
				eachShopSlot(shopName, shopData, function(currentShopName, slotIndex, shopItem)
					local itemName = getShopItemName(shopItem)
					if type(itemName) == "string" and selectedLookup[string.lower(itemName)] then
						table.insert(matches, {
							shop = currentShopName,
							slot = slotIndex,
							item = itemName,
						})
					end
				end)
			end
		end
		table.sort(matches, function(left, right)
			return tostring(left.shop) .. "|" .. tostring(left.slot)
				< tostring(right.shop) .. "|" .. tostring(right.slot)
		end)
		return matches
	end

	local function getShopSlotCount(shopName)
		local shopData = getShopData()[shopName]
		if type(shopData) ~= "table" then
			return 3
		end

		local slotCount = tonumber(shopData.SlotCount)
		if slotCount and slotCount >= 1 then
			return math.floor(slotCount)
		end

		for _, listName in ipairs({ "RandomItems", "PermanentItems", "Items" }) do
			if type(shopData[listName]) == "table" and #shopData[listName] > 0 then
				return #shopData[listName]
			end
		end

		if type(shopData.Slots) == "table" then
			local highestSlot = 0
			for slotIndex in pairs(shopData.Slots) do
				highestSlot = math.max(highestSlot, tonumber(slotIndex) or 0)
			end
			if highestSlot > 0 then
				return highestSlot
			end
		end

		return 3
	end

	local shopDropdown
	local shopItemDropdown
	local fragmentShopDropdown

	local function getSortedFragmentNames()
		local fragmentNames = {}
		local seenFragments = {}
		local function addFragment(fragmentName)
			if type(fragmentName) ~= "string" or fragmentName == "" then
				return
			end
			if not string.find(string.lower(fragmentName), "fragment", 1, true) then
				fragmentName ..= " Fragment"
			end
			local fragmentKey = string.lower(fragmentName)
			if not seenFragments[fragmentKey] then
				seenFragments[fragmentKey] = true
				table.insert(fragmentNames, fragmentName)
			end
		end

		for fragmentKey, fragmentType in pairs(fragmentTypes) do
			addFragment(type(fragmentType) == "string" and fragmentType or fragmentKey)
		end
		for _, itemName in ipairs(getSortedShopItemNames()) do
			if string.find(string.lower(itemName), "fragment", 1, true) then
				addFragment(itemName)
			end
		end

		table.sort(fragmentNames)
		return fragmentNames
	end
	-- Shops through the game's own shop window, for the same reason as potions: some
	-- executors' script requests are ignored by the server, while a real press of the
	-- window's Buy All button runs the game's handler. The remote stays as a fallback.
	local shopWindowOpenedByScript = false
	local function pressGameButton(button)
		-- Return alone doesn't trigger the shop's buttons; Return then ButtonA (gamepad
		-- confirm) is what was verified to buy.
		local GuiService = game:GetService("GuiService")
		GuiService.SelectedObject = button
		task.wait(0.1)
		for _, key in ipairs({ Enum.KeyCode.Return, Enum.KeyCode.ButtonA }) do
			VirtualInputManager:SendKeyEvent(true, key, false, game)
			task.wait(0.05)
			VirtualInputManager:SendKeyEvent(false, key, false, game)
			task.wait(0.1)
		end
		if GuiService.SelectedObject == button then GuiService.SelectedObject = nil end
	end
	local function openShopWindow(shopName)
		if activeStates.BGSI_Lite_InventoryUseActive or not VirtualInputManager then return nil end
		local screenGui = LocalPlayer.PlayerGui:FindFirstChild("ScreenGui")
		local shopGui = screenGui and screenGui:FindFirstChild("ItemShop")
		if not shopGui then return nil end
		local ok = pcall(function()
			local guiFrame = require(ReplicatedStorage.Client.Gui.GuiFrame)
			local shopModule = require(ReplicatedStorage.Client.Gui.Frames.ItemShop)
			if shopModule:GetShopId() ~= shopName or not guiFrame:IsOpen("ItemShop") then
				shopModule:SetShopId(shopName)
				guiFrame:Open("ItemShop")
				shopWindowOpenedByScript = true
				task.wait(0.4)
			end
		end)
		return ok and shopGui or nil
	end
	-- The server only sells to players standing at the shop (the game opens the window
	-- from the shop's own proximity prompt), so step over to it for the purchase and
	-- come back afterwards. Shops that aren't loaded in this world are skipped.
	local shopReturnCFrame
	local shopVisitOwner, shopVisitSince = nil, 0
	local function claimShopVisit()
		local me = coroutine.running()
		local deadline = tick() + 12
		while shopVisitOwner and shopVisitOwner ~= me and tick() < deadline and tick() - shopVisitSince < 30 do
			task.wait(0.1)
		end
		if shopVisitOwner and shopVisitOwner ~= me and tick() - shopVisitSince < 30 then return false end
		if shopVisitOwner ~= me then shopVisitSince = tick() end
		shopVisitOwner = me
		return true
	end
	-- Egg/rift automation teleports back to its spot every few moments, which pulled the
	-- player off the shop before the purchase landed (seen live: pressed from 25 studs
	-- away). Hold those teleports while standing at a shop.
	if type(teleportToCFrame) == "function" then
		local originalTeleportToCFrame = teleportToCFrame
		teleportToCFrame = function(...)
			if shopReturnCFrame or activeStates.BGSI_Lite_HoldPosition then return false end
			return originalTeleportToCFrame(...)
		end
	end
	local function standAtShop(shopName)
		local character = LocalPlayer.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not rootPart then return false end
		local shopInstance
		for _, tagged in ipairs(game:GetService("CollectionService"):GetTagged("Shop")) do
			-- Rift shops also keep an unplaced copy in ReplicatedStorage; only use the world one.
			if tagged:GetAttribute("ShopId") == shopName and tagged:IsDescendantOf(workspace) then shopInstance = tagged; break end
		end
		if not shopInstance then return false end
		local okPivot, shopCFrame = pcall(function() return shopInstance:GetPivot() end)
		if not okPivot or typeof(shopCFrame) ~= "CFrame" then return false end
		if (rootPart.Position - shopCFrame.Position).Magnitude > 12 then
			shopReturnCFrame = shopReturnCFrame or rootPart.CFrame
			rootPart.CFrame = shopCFrame + Vector3.new(0, 4, 0)
			-- Give the server a moment to see the new position before buying.
			task.wait(2)
		end
		return true
	end
	local function closeShopWindow()
		if shopVisitOwner ~= coroutine.running() then return end
		shopVisitOwner = nil
		if shopReturnCFrame then
			local character = LocalPlayer.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			task.wait(0.6)
			if rootPart then rootPart.CFrame = shopReturnCFrame end
			shopReturnCFrame = nil
		end
		if not shopWindowOpenedByScript then return end
		shopWindowOpenedByScript = false
		pcall(function() require(ReplicatedStorage.Client.Gui.GuiFrame):Close("ItemShop") end)
	end
	-- Purely remote: stand at the shop (the server only sells there), send BuyShopItem and
	-- check the slot's bought count went up. Buy All falls back to single buys when the
	-- whole stack costs more than you have.
	local function buyShopSlot(shopName, slotIndex, buyAll, stayPut)
		if not claimShopVisit() then return false end
		local nearShop = stayPut or standAtShop(shopName)
		activeStates.BGSI_Lite_LastShopBuyNote = shopName .. " slot " .. tostring(slotIndex) .. (nearShop and " at shop" or " shop not loaded")
		if not nearShop then return false end
		activeStates.BGSI_Lite_ActivityDetail = { text = "Buying from " .. tostring(shopName), level = "collect", at = tick() }
		local function boughtCount()
			local data = profileStore:IsReady() and profileStore:Get() or nil
			local state = type(data) == "table" and type(data.Shops) == "table" and data.Shops[shopName] or nil
			return type(state) == "table" and type(state.Bought) == "table" and tonumber(state.Bought[slotIndex]) or 0
		end
		local before = boughtCount()
		for attempt = 1, 4 do
			pcall(remoteEvent.FireServer, remoteEvent, "BuyShopItem", shopName, slotIndex, buyAll == true)
			local deadline = tick() + 1
			repeat task.wait(0.1) until boughtCount() > before or tick() >= deadline
			if boughtCount() > before then
				activeStates.BGSI_Lite_LastShopBuyNote ..= " | bought"
				return true
			end
			if attempt == 2 then buyAll = false end
		end
		activeStates.BGSI_Lite_LastShopBuyNote ..= " | not bought"
		return false
	end
	activeStates.BGSI_Lite_BuyShopSlot = buyShopSlot
	activeStates.BGSI_Lite_CloseShopWindow = closeShopWindow
	local function getLiveShopSlots(shopName, playerData)
		local shopUtil = activeStates.BGSI_Lite_ShopUtil
		if not shopUtil then
			local ok, loaded = pcall(require, ReplicatedStorage.Shared.Utils.ShopUtil)
			if ok then shopUtil = loaded; activeStates.BGSI_Lite_ShopUtil = loaded end
		end
		local shopState = type(playerData) == "table" and type(playerData.Shops) == "table"
			and playerData.Shops[shopName] or nil
		if type(shopUtil) ~= "table" or type(shopState) ~= "table" then return {} end
		local ok, items, stocks = pcall(shopUtil.GetItemsData, shopUtil, shopName, LocalPlayer, playerData)
		if not ok or type(items) ~= "table" or type(stocks) ~= "table" then return {} end
		local unlockOk, unlocked = pcall(shopUtil.GetUnlockedSlots, shopUtil, playerData, #items)
		unlocked = unlockOk and tonumber(unlocked) or #items
		local slots = {}
		for slot, item in ipairs(items) do
			local bought = type(shopState.Bought) == "table" and tonumber(shopState.Bought[slot]) or 0
			local available = math.max(0, (tonumber(stocks[slot]) or 0) - (bought or 0))
			if slot <= unlocked and available > 0 and type(item) == "table" then
				table.insert(slots, { Shop = shopName, Slot = slot, Item = item,
					Name = getShopItemName(item.Product), Available = available })
			end
		end
		return slots, true
	end
	local function tryFreeShopReroll(shopName, playerData)
		local shopData = getShopData()[shopName]
		local shopUtil = activeStates.BGSI_Lite_ShopUtil
		if type(shopData) ~= "table" or shopData.Rerollable ~= true
			or type(shopUtil) ~= "table" or type(playerData) ~= "table" then return false end
		local oldState = type(playerData.Shops) == "table" and playerData.Shops[shopName] or nil
		if type(oldState) ~= "table" then return false end
		local ok, maxRerolls = pcall(shopUtil.GetMaxFreeRerolls, shopUtil, playerData)
		local used = type(playerData.ShopFreeRerolls) == "table"
			and tonumber(playerData.ShopFreeRerolls.Used) or 0
		if not ok or used >= (tonumber(maxRerolls) or 0) then return false end
		local previousPeriod, previousBegan = oldState.Period, oldState.Began
		if not (claimShopVisit() and standAtShop(shopName)) then return false end
		if not pcall(function() remoteEvent:FireServer("ShopFreeReroll", shopName) end) then return false end
		local deadline = tick() + 2
		repeat
			task.wait(0.1)
			local updated = profileStore:IsReady() and profileStore:Get() or nil
			local state = type(updated) == "table" and type(updated.Shops) == "table"
				and updated.Shops[shopName] or nil
			local newUsed = type(updated) == "table" and type(updated.ShopFreeRerolls) == "table"
				and tonumber(updated.ShopFreeRerolls.Used) or used
			if type(state) == "table" and (state.Period ~= previousPeriod
				or state.Began ~= previousBegan or newUsed > used) then return true end
		until tick() >= deadline or not isCurrentRun()
		return false
	end
	activeStates.BGSI_Lite_SmartShopRestock = function(itemType, itemName, itemLevel, allowFreeReroll)
		if type(itemName) ~= "string" or itemName == "" then
			return 0
		end
		if not activeStates.BGSI_Lite_ShopUtil then
			pcall(function()
				activeStates.BGSI_Lite_ShopUtil = require(ReplicatedStorage.Shared.Utils.ShopUtil)
			end)
		end
		local shopUtil = activeStates.BGSI_Lite_ShopUtil
		local shops = getShopData()
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		if type(shopUtil) ~= "table" or type(shops) ~= "table" or type(playerData) ~= "table" then
			return 0
		end
		local function matchesProduct(product)
			return type(product) == "table"
				and tostring(product.Type or "") == tostring(itemType or product.Type or "")
				and tostring(product.Name or "") == itemName
				and (itemLevel == nil or tonumber(product.Level) == tonumber(itemLevel))
		end
		local function getOwnedAmount()
			local amountOk, ownedAmount = pcall(itemUtil.GetOwnedAmount, itemUtil, playerData, {
				Type = itemType,
				Name = itemName,
				Level = itemLevel,
			})
			return amountOk and math.max(0, math.floor(tonumber(ownedAmount) or 0)) or 0
		end
		local targetShopNames = {}
		for shopName, shopData in pairs(shops) do
			if
				type(shopName) == "string"
				and type(shopData) == "table"
				and type(playerData.Shops) == "table"
				and type(playerData.Shops[shopName]) == "table"
			then
				local canStockTarget = false
				eachShopSlot(shopName, shopData, function(_, _, shopItem)
					if getShopItemName(shopItem) == itemName then
						canStockTarget = true
					end
				end)
				if canStockTarget then
					table.insert(targetShopNames, shopName)
				end
			end
		end
		local function buyCurrentStock()
			local purchasedAmount = 0
			local targetVisible = false
			for _, shopName in ipairs(targetShopNames) do
				playerData = profileStore:IsReady() and profileStore:Get() or playerData
				local shopState = type(playerData.Shops) == "table" and playerData.Shops[shopName] or nil
				local itemsOk, itemsData, itemStocks = pcall(
					shopUtil.GetItemsData,
					shopUtil,
					shopName,
					LocalPlayer,
					playerData
				)
				local unlockedOk, unlockedSlots = pcall(
					shopUtil.GetUnlockedSlots,
					shopUtil,
					playerData,
					type(itemsData) == "table" and #itemsData or 0
				)
				if itemsOk and type(itemsData) == "table" and type(itemStocks) == "table" then
					for slotIndex, shopItem in pairs(itemsData) do
						local product = type(shopItem) == "table" and shopItem.Product or nil
						local boughtAmount = type(shopState) == "table"
								and type(shopState.Bought) == "table"
								and tonumber(shopState.Bought[slotIndex])
							or 0
						local availableStock = math.max(0, (tonumber(itemStocks[slotIndex]) or 0) - boughtAmount)
						if
							matchesProduct(product)
							and availableStock > 0
							and (not unlockedOk or (tonumber(slotIndex) or math.huge) <= unlockedSlots)
						then
							targetVisible = true
							local canAffordOk, canAfford = pcall(
								itemUtil.CanAfford,
								itemUtil,
								playerData,
								shopItem.Cost
							)
							if not canAffordOk or canAfford then
								local amountBefore = getOwnedAmount()
								buyShopSlot(shopName, slotIndex, false)
								task.wait(0.35)
								playerData = profileStore:IsReady() and profileStore:Get() or playerData
								purchasedAmount += math.max(0, getOwnedAmount() - amountBefore)
							end
						end
					end
				end
			end
			closeShopWindow()
			return purchasedAmount, targetVisible
		end
		local purchasedAmount, targetVisible = buyCurrentStock()
		if purchasedAmount > 0 or targetVisible or allowFreeReroll ~= true then
			return purchasedAmount
		end
		local maxRerollsOk, maxFreeRerolls =
			pcall(shopUtil.GetMaxFreeRerolls, shopUtil, playerData)
		maxFreeRerolls = maxRerollsOk and math.max(0, math.floor(tonumber(maxFreeRerolls) or 0)) or 0
		for _, shopName in ipairs(targetShopNames) do
			playerData = profileStore:IsReady() and profileStore:Get() or playerData
			local usedFreeRerolls = type(playerData.ShopFreeRerolls) == "table"
					and math.max(0, math.floor(tonumber(playerData.ShopFreeRerolls.Used) or 0))
				or 0
			if
				usedFreeRerolls >= maxFreeRerolls
				or type(shops[shopName]) ~= "table"
				or shops[shopName].Rerollable ~= true
			then
				continue
			end
			if not tryFreeShopReroll(shopName, playerData) then
				continue
			end
			local rerollPurchases, rerollTargetVisible = buyCurrentStock()
			purchasedAmount += rerollPurchases
			if rerollPurchases > 0 or rerollTargetVisible then
				break
			end
		end
		return purchasedAmount
	end

	local function refreshShopDropdowns()
		refreshShopData()

		local shopNames = getSortedShopNames()
		local shopItemNames = getSortedShopItemNames()
		local fragmentNames = getSortedFragmentNames()

		if #shopNames == 0 then
			shopNames = { "No shops found" }
		end
		if #shopItemNames == 0 then
			shopItemNames = { "No shop items found" }
		end
		if #fragmentNames == 0 then
			fragmentNames = { "No fragments found" }
		end

		fireRemoteEventRepeatedly(shopDropdown, shopNames)
		fireRemoteEventRepeatedly(shopItemDropdown, shopItemNames)
		fireRemoteEventRepeatedly(fragmentShopDropdown, fragmentNames)
	end

	gameTab:AddButton({
		Title = "Load Shop Lists",
		Description = "Loads shop names and item names into the dropdowns below.",
		Callback = function()
			refreshShopDropdowns()
		end,
	})

	shopDropdown = gameTab:AddDropdown("SelectedShops", {
		Title = "Select Shops - leave empty for all",
		Values = { "Click Load Shop Lists" },
		Default = Config.selectedShops or {},
		Multi = true,
		Search = true,
		Callback = function(selectedShops)
			Config.selectedShops = selectedShops or {}
			saveConfig()
		end,
	})

	shopItemDropdown = gameTab:AddDropdown("SelectedShopItems", {
		Title = "Select Shop Items - optional",
		Values = { "Click Load Shop Lists" },
		Default = Config.selectedShopItems or {},
		Multi = true,
		Search = true,
		Callback = function(selectedShopItems)
			Config.selectedShopItems = selectedShopItems or {}
			saveConfig()
		end,
	})

	fragmentShopDropdown = gameTab:AddDropdown("SelectedFragments", {
		Title = "Fragments to Buy",
		Description = "Select one or more fragments. Leave empty to buy every fragment sold by a shop.",
		Values = getSortedFragmentNames(),
		Default = Config.selectedFragments or {},
		Multi = true,
		Search = true,
		Callback = function(selectedFragments)
			Config.selectedFragments = selectedFragments or {}
			saveConfig()
		end,
	})
	task.defer(refreshShopDropdowns)

	gameTab:AddToggle("AutoBuyFragments", {
		Title = "Auto Buy Fragments",
		Description = "Safely buys the selected fragments from any shop that currently sells them.",
		Default = Config.autoBuyFragments ~= false,
		Callback = function(enabled)
			Config.autoBuyFragments = enabled == true
			saveConfig()
		end,
	})
	gameTab:AddInput("ShopBuyInterval", {
		Title = "Buy Delay",
		Default = tostring(Config.shopInterval or 1),
		Numeric = true,
		Callback = function(intervalText)
			local buyDelay = tonumber(intervalText)
			if buyDelay then
				Config.shopInterval = math.clamp(buyDelay, 0.1, 60)
				saveConfig()
			end
		end,
	})

	gameTab:AddToggle("AutoBuyShops", {
		Title = "Auto Buy Shops",
		Description = "Buys all affordable live stock from the selected shops (or only the selected items), and retries anything the game drops.",
		Default = Config.autoBuyShops == true,
		Callback = function(enabled)
			Config.autoBuyShops = enabled == true
			saveConfig()
		end,
	})
	gameTab:AddToggle("AutoShopFreeReroll", {
		Title = "Use Free Shop Rerolls",
		Description = "Spends free rerolls to find selected items, or to restock a shop once it is sold out.",
		Default = Config.autoShopFreeReroll ~= false,
		Callback = function(enabled)
			Config.autoShopFreeReroll = enabled == true
			saveConfig()
		end,
	})

	-- Buying used to send one single-item purchase per tick and never check it landed.
	-- While hatching, the game drops some of those requests, so a slot could sit unbought
	-- until the shop restocked. Now every affordable slot gets the game's own "Buy All"
	-- (as many as the currency covers, capped at the stock), and a slot whose stock has
	-- not gone down a moment later is simply sent again on the next pass.
	local lastShopBuyAttempt = {}
	local lastShopRerollAttempt = {}
	local SHOP_RETRY_SECONDS = 1.25
	local function shopSlotAffordable(playerData, slot)
		local ok, canAfford = pcall(itemUtil.CanAfford, itemUtil, playerData, slot.Item.Cost)
		return ok and canAfford == true
	end
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoBuyShops == true and math.clamp(tonumber(Config.shopInterval) or 1, 0.25, 60) or 0.85)
			if Config.autoBuyShops ~= true or Config.safeMode == true then continue end
			local ok, buyError = pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				if type(playerData) ~= "table" then return end
				local selectedShops = getSelectedValues(Config.selectedShops or {})
				if #selectedShops == 0 then selectedShops = getSortedShopNames() end
				local selectedItems = getSelectedValues(Config.selectedShopItems or {})
				local wanted = {}
				for _, name in ipairs(selectedItems) do wanted[string.lower(name)] = true end
				local useRerolls = Config.autoShopFreeReroll ~= false
				local bought = 0
				for _, shopName in ipairs(selectedShops) do
					local shopData = getShopData()[shopName]
					if type(shopData) == "table" then
						local slots, readOk = getLiveShopSlots(shopName, playerData)
						local targetVisible = false
						for _, slot in ipairs(slots) do
							if #selectedItems == 0 or (slot.Name and wanted[string.lower(slot.Name)]) then
								targetVisible = true
								local key = shopName .. "|" .. tostring(slot.Slot)
								if shopSlotAffordable(playerData, slot)
									and tick() - (lastShopBuyAttempt[key] or 0) >= SHOP_RETRY_SECONDS then
									lastShopBuyAttempt[key] = tick()
									if buyShopSlot(shopName, slot.Slot, true) then
										bought += 1
									else
										-- Don't walk back to a slot the game keeps refusing every second.
										lastShopBuyAttempt[key] = tick() + 30
									end
									task.wait(0.12)
								end
							end
						end
						if useRerolls and readOk and shopData.Rerollable == true
							and tick() - (lastShopRerollAttempt[shopName] or 0) >= 5 then
							local shouldReroll = false
							if #selectedItems > 0 then
								-- Hunting for a selected item this shop can stock but isn't showing.
								if not targetVisible then
									eachShopSlot(shopName, shopData, function(_, _, item)
										local name = getShopItemName(item)
										if name and wanted[string.lower(name)] then shouldReroll = true end
									end)
								end
							else
								-- Buying everything: restock once the shop is completely sold out.
								shouldReroll = #slots == 0
							end
							if shouldReroll then
								lastShopRerollAttempt[shopName] = tick()
								if tryFreeShopReroll(shopName, playerData) then
									playerData = profileStore:IsReady() and profileStore:Get() or playerData
								end
							end
						end
					end
				end
				activeStates.BGSI_Lite_LastShopBuyCount = bought
			end)
			closeShopWindow()
			if not ok then
				warn("[larp] Shop buy pass failed: " .. tostring(buyError))
			end
		end
	end)

	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoBuyFragments ~= false and math.max(0.75, tonumber(Config.shopInterval) or 1) or 0.85)
			if Config.autoBuyFragments == false or Config.safeMode == true then
				continue
			end
			pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				if type(playerData) ~= "table" then return end
				local selected = getSelectedValues(Config.selectedFragments or {})
				local wanted = {}
				for _, name in ipairs(selected) do wanted[string.lower(name)] = true end
				for _, shopName in ipairs(getSortedShopNames()) do
					for _, slot in ipairs(getLiveShopSlots(shopName, playerData)) do
						local name = slot.Name
						if name and string.find(string.lower(name), "fragment", 1, true)
							and (#selected == 0 or wanted[string.lower(name)]) then
							local key = shopName .. "|" .. slot.Slot
							local affordable, canAfford = pcall(itemUtil.CanAfford, itemUtil, playerData, slot.Item.Cost)
							if affordable and canAfford and tick() - (lastShopBuyAttempt[key] or 0) >= 2 then
								lastShopBuyAttempt[key] = tick()
								if not buyShopSlot(shopName, slot.Slot, false) then lastShopBuyAttempt[key] = tick() + 30 end
								closeShopWindow()
								return
							end
						end
					end
				end
			end)
		end
	end)
	-- Out of currency: when the egg being hatched costs more than this account has, switch to
	-- a team named after that currency (an empty team is renamed to it), Equip Best sorted by
	-- that currency (the game's own sort: "EquipBestPets", key), farm that currency's pickups
	-- until there is enough for a good while, then go back to the old team and egg.
	do
		if type(Config.autoCurrencyRefill) ~= "boolean" then
			local saved = activeStates.BGSI_Lite_SavedConfigValue and activeStates.BGSI_Lite_SavedConfigValue("autoCurrencyRefill")
			Config.autoCurrencyRefill = saved == true
		end
		gameTab:AddToggle("AutoCurrencyRefill", {
			Title = "Auto Refill Currency",
			Description = "When the egg's currency runs out: switch to a team for that currency, Equip Best for it, farm it, then go back to hatching.",
			Default = Config.autoCurrencyRefill == true,
			Callback = function(enabled) Config.autoCurrencyRefill = enabled == true; saveConfig() end,
		})
		local FARMS = {
			Coins = { world = "The Overworld", label = "Coins" },
			Gems = { world = "The Overworld", label = "Gems" },
			Tickets = { world = "Minigame Paradise", label = "Tickets", spot = CFrame.new(9913.1104, 26.3498, 185.9215) },
			Pearls = { world = "Seven Seas", label = "Pearls", spot = CFrame.new(-23666.748, 7.887, -2.197) },
			Candycanes = { label = "Candycanes", event = "Christmas26" },
			HolidayBells = { label = "Holiday Bells", spot = CFrame.new(-1843.5, 19, -4988.4) },
		}
		local function setActivity(text, level)
			activeStates.BGSI_Lite_ActivityDetail = { text = text, level = level or "collect", at = tick() }
		end
		local function short(value)
			value = tonumber(value) or 0
			for _, unit in ipairs({ { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
				if value >= unit[1] then return (string.format("%.1f", value / unit[1]):gsub("%.0$", "")) .. unit[2] end
			end
			return tostring(math.floor(value))
		end
		local function getData() return profileStore:IsReady() and profileStore:Get() or nil end
		local function owned(data, currency)
			local good, amount = pcall(itemUtil.GetOwnedAmount, itemUtil, data, { Type = "Currency", Currency = currency })
			return good and tonumber(amount) or tonumber(type(data) == "table" and data[currency]) or 0
		end
		-- The egg being hatched, its currency, and what a full hatch costs.
		local function shortfall(data)
			local egg = tostring(activeStates.BGSI_Lite_CurrentEggName or "")
			if egg == "" or egg == "None" then egg = tostring(Config.selectedEgg or "") end
			if egg == "" then return nil end
			local good, cost = pcall(statsUtil.GetEggCost, statsUtil, LocalPlayer, data, egg)
			if not good or type(cost) ~= "table" or cost.Type ~= "Currency" or type(cost.Currency) ~= "string" then return nil end
			local okMax, hatches = pcall(statsUtil.GetMaxEggHatches, statsUtil, data)
			local need = (tonumber(cost.Amount) or 0) * math.max(1, okMax and tonumber(hatches) or 1)
			if need <= 0 or owned(data, cost.Currency) >= need then return nil end
			return cost.Currency, need, egg
		end
		local function findTeam(data, label)
			local empty
			for index, team in ipairs(type(data.Teams) == "table" and data.Teams or {}) do
				if type(team) == "table" then
					if tostring(team.Name or ""):lower() == label:lower() then return index end
					if not empty and (type(team.Pets) ~= "table" or #team.Pets == 0) then empty = index end
				end
			end
			return empty
		end
		local function waitFor(check, seconds)
			local deadline = tick() + (seconds or 3)
			repeat task.wait(0.1) until check() or tick() >= deadline
			return check()
		end
		local function standAt(cframe)
			local character = LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and cframe then
				pcall(function() character:PivotTo(cframe + Vector3.new(0, 4, 0)) end)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
		local function farmSpot(farm)
			if farm.spot then return farm.spot end
			if farm.event then
				local event = Workspace:FindFirstChild(farm.event)
				local spawn = event and event:FindFirstChild("Spawn")
				return spawn and spawn:GetPivot() or nil
			end
			local worlds = Workspace:FindFirstChild("Worlds")
			local world = worlds and worlds:FindFirstChild(farm.world)
			local spawn = world and world:FindFirstChild("PortalSpawn")
			return spawn and spawn:GetPivot() or nil
		end
		local function runRefill(currency, need, egg)
			local farm = FARMS[currency]
			local data = getData()
			if not farm or type(data) ~= "table" then
				setActivity("Out of " .. currency .. " for " .. egg .. " (this currency can't be farmed automatically)", "idle")
				return
			end
			local character = LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root then return end
			local home, previousTeam = root.CFrame, data.TeamEquipped
			local target = need * math.max(5, tonumber(Config.currencyRefillHatches) or 25)
			activeStates.BGSI_Lite_CurrencyRefillActive = true
			-- Team: one named after the currency, or an empty one renamed to it, then Equip Best for it.
			local teamIndex = findTeam(data, farm.label)
			if teamIndex then
				setActivity("Out of " .. currency .. ": setting up a " .. farm.label .. " team", "collect")
				activeStates.BGSI_Lite_WithAutomationPaused(function()
					if getData().TeamEquipped ~= teamIndex then
						remoteEvent:FireServer("EquipTeam", teamIndex)
						waitFor(function() return getData().TeamEquipped == teamIndex end)
					end
					local team = getData().Teams[teamIndex]
					if type(team) == "table" and tostring(team.Name or "") ~= farm.label then
						remoteEvent:FireServer("RenameTeam", farm.label)
						task.wait(0.5)
					end
					remoteEvent:FireServer("EquipBestPets", currency)
					task.wait(1)
				end)
			end
			-- Farm: stand at the currency's spot and collect its pickups until there's enough.
			activeStates.BGSI_Lite_HoldPosition = true
			local spot = farmSpot(farm)
			standAt(spot)
			task.wait(2)
			local deadline = tick() + 900
			while isCurrentRun() and Config.autoCurrencyRefill == true and Config.safeMode ~= true
				and owned(getData(), currency) < target and tick() < deadline do
				if activeStates.BGSI_Lite_PauseHatching then activeStates.BGSI_Lite_PauseHatching(10) end
				local collected = activeStates.BGSI_Lite_CollectPickups and activeStates.BGSI_Lite_CollectPickups(20) or 0
				setActivity(string.format("Out of %s for %s: farming %s (%s / %s)", currency, egg, farm.label,
					short(owned(getData(), currency)), short(target)), "collect")
				if collected == 0 and spot and (root.Position - spot.Position).Magnitude > 60 then standAt(spot) end
				task.wait(collected > 0 and 0.2 or 1)
			end
			-- Back to the old team and the egg.
			activeStates.BGSI_Lite_HoldPosition = nil
			if teamIndex and previousTeam and previousTeam ~= teamIndex then
				setActivity("Refilled " .. farm.label .. ": switching back to the hatch team", "hatch")
				activeStates.BGSI_Lite_WithAutomationPaused(function()
					remoteEvent:FireServer("EquipTeam", previousTeam)
					waitFor(function() return getData().TeamEquipped == previousTeam end)
				end)
			end
			pcall(function() character:PivotTo(home) end)
			activeStates.BGSI_Lite_HatchPauseUntil = 0
			activeStates.BGSI_Lite_ForceAutoHatchTeleport = true
			activeStates.BGSI_Lite_CurrencyRefillActive = nil
			setActivity("Back to hatching " .. egg .. " with " .. short(owned(getData(), currency)) .. " " .. farm.label, "hatch")
		end
		task.spawn(function()
			while isCurrentRun() do
				task.wait(3)
				if Config.autoCurrencyRefill ~= true or Config.safeMode == true
					or (activeStates.BGSI_Lite_AutomationPauseDepth or 0) > 0 then continue end
				local ok, err = pcall(function()
					local data = getData()
					if type(data) ~= "table" then return end
					local currency, need, egg = shortfall(data)
					if currency then runRefill(currency, need, egg) end
				end)
				if not ok then
					activeStates.BGSI_Lite_HoldPosition = nil
					activeStates.BGSI_Lite_CurrencyRefillActive = nil
					warn("[larp] Currency refill: " .. tostring(err))
				end
			end
		end)
	end
	-- The Christmas tab (in the old Halloween tab's module) buys from the event shops with these.
	activeStates.BGSI_Lite_ShopApi = {
		getLiveShopSlots = getLiveShopSlots, shopSlotAffordable = shopSlotAffordable, buyShopSlot = buyShopSlot,
		claimShopVisit = claimShopVisit, closeShopWindow = closeShopWindow,
		itemNames = function(shopName)
			local names = {}
			local shopData = getShopData()[shopName]
			if type(shopData) == "table" then
				eachShopSlot(shopName, shopData, function(_, _, item)
					local name = getShopItemName(item)
					if name and not table.find(names, name) then table.insert(names, name) end
				end)
			end
			table.sort(names)
			return names
		end,
	}
	gameTab:AddSection("Mystery Boxes")
	local function getGiftNames()
		local giftNames = {}
		if type(giftData) == "table" then
			for loopSlotCZ, scriptStateAEU in pairs(giftData) do
				if
					type(loopSlotCZ) == "string"
					and type(scriptStateAEU) == "table"
					and scriptStateAEU.Type == "Gift"
				then
					table.insert(giftNames, loopSlotCZ)
				end
			end
		end
		table.sort(giftNames)
		if #giftNames == 0 then
			giftNames = {
				"Mystery Box",
				"Admin Mystery Box",
				"OG Mystery Box",
			}
		end
		return giftNames
	end
	-- Multi-select so regular, Condensed and Guild boxes can all be opened in rotation.
	-- selectedMysteryBox (single) stays in sync with the first pick for older code paths
	-- such as the pearl quest, which still read it.
	if type(Config.selectedMysteryBoxes) ~= "table" then
		Config.selectedMysteryBoxes = {}
	end
	if
		#getSelectedValues(Config.selectedMysteryBoxes) == 0
		and type(Config.selectedMysteryBox) == "string"
		and Config.selectedMysteryBox ~= ""
	then
		Config.selectedMysteryBoxes = { Config.selectedMysteryBox }
	end
	local mysteryBoxDropdown = gameTab:AddDropdown("SelectedMysteryBoxes", {
		Title = "Boxes To Open",
		Description = "Pick any mix, e.g. Mystery Box and Condensed Mystery Box. Auto Open Box takes turns between the ones you own.",
		Values = getGiftNames(),
		Default = getSelectedValues(Config.selectedMysteryBoxes),
		Multi = true,
		Search = true,
		Callback = function(selectedBoxes)
			Config.selectedMysteryBoxes = getSelectedValues(selectedBoxes)
			Config.selectedMysteryBox = Config.selectedMysteryBoxes[1] or "Mystery Box"
			saveConfig()
		end,
	})
	gameTab:AddButton({
		Title = "Load Mystery Boxes",
		Callback = function()
			fireRemoteEventRepeatedly(mysteryBoxDropdown, getGiftNames())
		end,
	})
	task.defer(function()
		fireRemoteEventRepeatedly(mysteryBoxDropdown, getGiftNames())
	end)
	gameTab:AddToggle("AutoOpenMystery", {
		Title = "Auto Open Box",
		Default = Config.autoOpenMystery,
		Callback = function(scriptStateRA)
			Config.autoOpenMystery = scriptStateRA
			saveConfig()
		end,
	})
	gameTab:AddInput("AutoOpenMysteryDelay", {
		Title = "Open Delay",
		Default = tostring(Config.autoOpenMysteryDelay),
		Numeric = true,
		Callback = function(scriptStateIC)
			local parsedDelayValue = tonumber(scriptStateIC)
			if parsedDelayValue then
				Config.autoOpenMysteryDelay = math.clamp(parsedDelayValue, 0.1, 60)
				saveConfig()
			end
		end,
	})
	-- Box Condenser (game update 72), from Shared.Data.BoxCondenser: 100 Mystery Boxes +
	-- 500 Gems -> 1 Condensed Mystery Box. The machine is
	-- workspace.Worlds["The Overworld"].Islands.Zen.Island.BoxCondenser, and the game's
	-- own buttons fire CondenseMysteryBox(false) for one craft or (true) for craft-all.
	activeStates.BGSI_Lite_InstallBoxCondenser = function()
		local condenserData = { Input = "Mystery Box", Output = "Condensed Mystery Box", Boxes = 100, Gems = 500 }
		pcall(function()
			local data = require(ReplicatedStorage.Shared.Data.BoxCondenser)
			if type(data) == "table" and data.Input and data.Output then
				condenserData = data
			end
		end)
		local boxesPerCraft = math.max(1, tonumber(condenserData.Boxes) or 100)
		local gemsPerCraft = math.max(1, tonumber(condenserData.Gems) or 500)

		local function getOwnedPowerup(powerupName)
			local owned = 0
			pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				owned = tonumber(itemUtil:GetOwnedAmount(playerData, { Type = "Powerup", Name = powerupName })) or 0
			end)
			return math.max(0, math.floor(owned))
		end

		local function getCraftCounts()
			local boxes = getOwnedPowerup(condenserData.Input)
			local gems = getCurrentGems()
			local reserve = math.max(0, tonumber(Config.condenserGemReserve) or 0)
			local byBoxes = math.floor(boxes / boxesPerCraft)
			local affordable = math.min(byBoxes, math.floor(gems / gemsPerCraft))
			local allowed = math.min(byBoxes, math.floor(math.max(0, gems - reserve) / gemsPerCraft))
			return allowed, affordable, boxes
		end
		activeStates.BGSI_Lite_CanCondenseMysteryBoxes = function()
			return (getCraftCounts()) > 0
		end

		local function getCondenserCFrame()
			local ok, targetCFrame = pcall(function()
				local machine = workspace.Worlds["The Overworld"].Islands.Zen.Island.BoxCondenser
				return activeStates.BGSI_Lite_GetInstanceTargetCFrame(machine:FindFirstChild("Activation") or machine)
			end)
			return ok and typeof(targetCFrame) == "CFrame" and targetCFrame or nil
		end

		-- Same snap-fire-snap-back trick as selling: the player is back where they were in
		-- the same frame, so Auto Hatch keeps its spot at the egg.
		local function fireAtCondenser(craftAll)
			local character = LocalPlayer.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			local originalCFrame = rootPart and rootPart.CFrame
			local machineCFrame = getCondenserCFrame()
			if rootPart and machineCFrame then
				rootPart.CFrame = machineCFrame
			end
			pcall(activeStates.BGSI_Lite_FireGameRemote, "CondenseMysteryBox", craftAll == true)
			if rootPart and machineCFrame and originalCFrame then
				rootPart.CFrame = originalCFrame
			end
		end

		local function waitForOutputAbove(previousAmount, seconds)
			local deadline = tick() + seconds
			repeat
				task.wait(0.1)
			until getOwnedPowerup(condenserData.Output) > previousAmount or tick() >= deadline
			return getOwnedPowerup(condenserData.Output) > previousAmount
		end

		activeStates.BGSI_Lite_CondenseMysteryBoxes = function()
			if Config.safeMode == true or activeStates.BGSI_Lite_CondenserBusy then
				return 0
			end
			local allowed, affordable = getCraftCounts()
			if allowed <= 0 then
				return 0
			end
			activeStates.BGSI_Lite_CondenserBusy = true
			local startAmount = getOwnedPowerup(condenserData.Output)
			pcall(function()
				if allowed >= affordable then
					-- Craft-all spends every Gem it can, so only use it when the reserve
					-- doesn't hold anything back.
					fireAtCondenser(true)
					waitForOutputAbove(startAmount, 3)
				else
					for _ = 1, allowed do
						if Config.safeMode == true or not isCurrentRun() then
							break
						end
						local before = getOwnedPowerup(condenserData.Output)
						fireAtCondenser(false)
						if not waitForOutputAbove(before, 2) then
							break
						end
					end
				end
			end)
			activeStates.BGSI_Lite_CondenserBusy = false
			return math.max(0, getOwnedPowerup(condenserData.Output) - startAmount)
		end

		gameTab:AddSection("Box Condenser")
		local condenserStatus = gameTab:AddParagraph({
			Title = "Condenser",
			Content = "Loading...",
		})
		gameTab:AddToggle("AutoCondenseMysteryBoxes", {
			Title = "Auto Condense Mystery Boxes",
			Description = "Turns every 100 Mystery Boxes into 1 Condensed Mystery Box (500 Gems each). Never takes your Gems below Keep Gems.",
			Default = Config.autoCondenseMysteryBoxes,
			Callback = function(isEnabled)
				Config.autoCondenseMysteryBoxes = isEnabled == true
				saveConfig()
			end,
		})
		gameTab:AddInput("CondenserGemReserve", {
			Title = "Keep Gems",
			Description = "Condensing stops before your Gems would drop below this.",
			Default = tostring(math.max(0, tonumber(Config.condenserGemReserve) or 0)),
			Numeric = true,
			Callback = function(value)
				local reserve = tonumber(value)
				if reserve then
					Config.condenserGemReserve = math.max(0, math.floor(reserve))
					saveConfig()
				end
			end,
		})
		gameTab:AddButton({
			Title = "Condense Now",
			Description = "Condenses as many as you can afford right now.",
			Callback = function()
				task.spawn(function()
					local made = activeStates.BGSI_Lite_CondenseMysteryBoxes()
					pcall(function()
						Interface:Notify({
							Title = "Box Condenser",
							Content = made > 0 and ("Made " .. tostring(made) .. " Condensed Mystery Box(es).")
								or "Nothing to condense (need 100 Mystery Boxes and 500 spare Gems).",
							Duration = 4,
						})
					end)
				end)
			end,
		})

		task.spawn(function()
			while isCurrentRun() do
				pcall(function()
					local allowed, _, boxes = getCraftCounts()
					condenserStatus:SetDesc(
						string.format(
							"Mystery Boxes: %d  -  Condensed: %d\nCan condense now: %d (%d boxes + %d Gems each)",
							boxes,
							getOwnedPowerup(condenserData.Output),
							allowed,
							boxesPerCraft,
							gemsPerCraft
						)
					)
				end)
				if Config.autoCondenseMysteryBoxes == true and Config.safeMode ~= true then
					pcall(activeStates.BGSI_Lite_CondenseMysteryBoxes)
				end
				task.wait(4)
			end
		end)
	end
	xpcall(activeStates.BGSI_Lite_InstallBoxCondenser, function(installError)
		warn("[1rzHub Lite] Box Condenser failed to load: " .. tostring(installError))
	end)
	local playtimeRewardsData
	pcall(function()
		playtimeRewardsData = require(ReplicatedStorage.Shared.Data.Playtime)
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoPlaytime and 5 or 0.85)
			if Config.autoPlaytime then
				pcall(function()
					local playerData = profileStore:IsReady() and profileStore:Get() or nil
					local rewards = type(playerData) == "table" and playerData.PlaytimeRewards
					local gifts = type(playtimeRewardsData) == "table" and playtimeRewardsData.Gifts
					if type(rewards) ~= "table" or type(gifts) ~= "table" then return end
					local elapsed = getCurrentTimestamp() - (tonumber(rewards.Start) or math.huge)
					for rewardIndex, gift in pairs(gifts) do
						if type(rewardIndex) == "number" and type(gift) == "table"
							and elapsed >= (tonumber(gift.Time) or math.huge)
							and (type(rewards.Claimed) ~= "table" or rewards.Claimed[tostring(rewardIndex)] == nil)
						then
							remoteFunction:InvokeServer("ClaimPlaytime", rewardIndex)
							break
						end
					end
				end)
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait((Config.autoDailyRewards or Config.autoWheelSpin) and 5 or 0.85)
			if Config.autoDailyRewards or Config.autoWheelSpin then
				pcall(activeStates.BGSI_Lite_ClaimDailyAndWheelRewards)
			end
		end
	end)
	task.spawn(function()
		local searchStartedAt = tick()
		local lastDetectedEggName
		while isCurrentRun() do
			task.wait(Config.autoHopLuckEgg and 2 or 0.85)
			if not Config.autoHopLuckEgg then
				activeStates.BGSI_Lite_DashboardJoinTarget = nil
				activeStates.BGSI_Lite_LuckEggHopTarget = nil
				activeStates.BGSI_Lite_LuckEggHopInProgress = false
				searchStartedAt = tick()
				continue
			end
			if activeStates.BGSI_Lite_DashboardJoinTarget then
				searchStartedAt = tick()
				continue
			end
			local detectedEggName = activeStates.BGSI_Lite_FindLuckEggName()
			if detectedEggName then
				if detectedEggName ~= lastDetectedEggName then
					print("[" .. LocalPlayer.Name .. "] Found " .. detectedEggName .. ". Staying in this server.")
				end
				lastDetectedEggName = detectedEggName
				searchStartedAt = tick()
			elseif tick() - searchStartedAt >= 12 then
				lastDetectedEggName = nil
				activeStates.BGSI_Lite_HopForLuckEgg()
				searchStartedAt = tick()
			end
		end
	end)
	task.spawn(function()
		local searchStartedAt = tick()
		local lastDetectedRiftName
		while isCurrentRun() do
			task.wait(Config.autoHopTargetRifts and 2 or 0.85)
			if not Config.autoHopTargetRifts then
				activeStates.BGSI_Lite_TargetRiftHopTarget = nil
				activeStates.BGSI_Lite_TargetRiftHopInProgress = false
				lastDetectedRiftName = nil
				searchStartedAt = tick()
				continue
			end
			local selectionKey = type(activeStates.BGSI_Lite_GetTargetRiftSelectionKey) == "function"
					and activeStates.BGSI_Lite_GetTargetRiftSelectionKey()
				or ""
			if selectionKey == "" or Config.autoHopLuckEgg == true or activeStates.BGSI_Lite_DashboardJoinTarget then
				lastDetectedRiftName = nil
				searchStartedAt = tick()
				continue
			end
			local targetedRift = type(activeStates.BGSI_Lite_FindTargetedHopRift) == "function"
					and activeStates.BGSI_Lite_FindTargetedHopRift()
				or nil
			if targetedRift then
				if targetedRift.Name ~= lastDetectedRiftName then
					print("[" .. LocalPlayer.Name .. "] Found selected rift " .. targetedRift.Name .. ". Staying in this server.")
				end
				lastDetectedRiftName = targetedRift.Name
				activeStates.BGSI_Lite_TargetRiftHopTarget = nil
				searchStartedAt = tick()
			elseif tick() - searchStartedAt >= 12 then
				lastDetectedRiftName = nil
				if type(activeStates.BGSI_Lite_HopForTargetRift) == "function" then
					activeStates.BGSI_Lite_HopForTargetRift()
				end
				searchStartedAt = tick()
			end
		end
	end)
	task.spawn(function()
		local previousHatchCount
		local previousSampleTime = tick()
		while isCurrentRun() do
			task.wait(5)
			-- Keep live telemetry independent from Account Dashboard connectivity.
			-- A dashboard outage must never stop the local hatch monitor.
			local playerData
			pcall(function()
				if profileStore and profileStore:IsReady() then
					playerData = profileStore:Get()
				end
			end)
				local currentHatchCount = playerData and playerData.Stats and tonumber(playerData.Stats.Hatches) or 0
				local currentSampleTime = tick()
				local elapsedTime = math.max(currentSampleTime - previousSampleTime, 0.001)
				local hatchRate = previousHatchCount
						and math.max(0, math.floor(((currentHatchCount - previousHatchCount) / elapsedTime) * 60 + 0.5))
					or 0
				local formattedHatchRate = tostring(hatchRate)
				while true do
					local formattedValue, replacementCount = formattedHatchRate:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
					formattedHatchRate = formattedValue
					if replacementCount == 0 then
						break
					end
				end
				local lastHatchRequestAt = tonumber(activeStates.BGSI_Lite_LastHatchRequestAt) or 0
				local lastHatchEventAt = tonumber(activeStates.BGSI_Lite_LastHatchEventAt) or 0
				local recentHatchActivity = currentSampleTime - math.max(lastHatchRequestAt, lastHatchEventAt) <= 8
				local currentEggName = recentHatchActivity
					and tostring(activeStates.BGSI_Lite_LastHatchRequestedEgg or "")
					or nil
				if currentEggName and currentEggName:lower():match("^%d+x%s+luck") and type(activeStates.BGSI_Lite_FindAdminEggName) == "function" then
					currentEggName = (os.clock() - (activeStates.BGSI_Lite_LastHatchedEggAt or -1e9) < 30 and activeStates.BGSI_Lite_LastHatchedEggName)
						or activeStates.BGSI_Lite_FindAdminEggName()
						or (Workspace:FindFirstChild("SummonedEgg") and os.clock() - (activeStates.BGSI_Lite_LuckEventSeenAt or -1e9) < 60 and activeStates.BGSI_Lite_LuckEventName)
						or currentEggName
				end
				if (not currentEggName or currentEggName == "") and activeStates.BGSI_Lite_LuckEggActive == true then
					currentEggName = (type(activeStates.BGSI_Lite_FindAdminEggName) == "function" and activeStates.BGSI_Lite_FindAdminEggName())
						or activeStates.BGSI_Lite_LuckEggName
						or activeStates.BGSI_Lite_FindLuckEggName()
						or "4x Luck Ultra Carnival Egg"
				elseif (not currentEggName or currentEggName == "") and activeStates.BGSI_Lite_RiftEggActive == true then
					currentEggName = tostring(Config.selectedRiftEgg or "")
				end
				if
					(not currentEggName or currentEggName == "")
					and (
						Config.autoHatch == true
						or scriptStateGV == true
						or recentHatchActivity
						or hatchRate > 0
					)
				then
					currentEggName = tostring(Config.selectedEgg or "")
				end
				if not currentEggName or currentEggName == "" then
					currentEggName = "None"
				end
				local isHatching = currentEggName ~= "None"
					and (recentHatchActivity or hatchRate > 0)
				activeStates.BGSI_Lite_CurrentEggName = currentEggName
				activeStates.BGSI_Lite_IsHatching = isHatching
				activeStates.BGSI_Lite_CurrentHatchRate = hatchRate
				local logPrefix = "[" .. LocalPlayer.Name .. "] "
				print(logPrefix .. "Egg = " .. currentEggName)
				print(logPrefix .. "isHatching = " .. tostring(isHatching))
			print(logPrefix .. "Hatchrate = " .. formattedHatchRate .. "/m")
			previousHatchCount = currentHatchCount
			previousSampleTime = currentSampleTime
		end
	end)
	-- Hatch schedule: hatch other eggs for set times, then go back to the main
	-- (selected) egg. Steps look like "Admin DIY Egg=60" (minutes; 1h30m and 45s
	-- also work), separated by ";" or new lines. Changing the schedule or turning
	-- it off and on starts it again from the first step.
	do
		local scheduleDefaults = { hatchScheduleEnabled = false, hatchSchedule = "", hatchScheduleRepeat = false }
		local savedConfig = {}
		pcall(function()
			if isfile and isfile(configFile) then
				savedConfig = HttpService:JSONDecode(readfile(configFile))
			end
		end)
		for key, value in pairs(scheduleDefaults) do
			defaultConfig[key] = value
			if type(Config[key]) ~= type(value) then
				local saved = type(savedConfig) == "table" and savedConfig[key]
				Config[key] = type(saved) == type(value) and saved or value
			end
		end
		local stateFile = "larplite_hatch_schedule_" .. tostring(LocalPlayer.UserId) .. ".json"
		local state = {}
		pcall(function()
			if isfile and isfile(stateFile) then
				local decoded = HttpService:JSONDecode(readfile(stateFile))
				if type(decoded) == "table" then
					state = decoded
				end
			end
		end)
		local function saveState()
			pcall(function()
				if writefile then
					writefile(stateFile, HttpService:JSONEncode(state))
				end
			end)
		end
		local function parseDuration(text)
			text = tostring(text or ""):lower():gsub("%s+", "")
			if text:match("^%d+%.?%d*$") then
				return tonumber(text) * 60
			end
			local total, matched = 0, false
			for amount, unit in text:gmatch("(%d+%.?%d*)([hms])") do
				matched = true
				total = total + tonumber(amount) * (unit == "h" and 3600 or unit == "m" and 60 or 1)
			end
			return matched and total or nil
		end
		local parsedText, parsedSteps
		local function parseSchedule(text)
			text = tostring(text or "")
			if text == parsedText then
				return parsedSteps
			end
			local steps = {}
			for entry in (text .. ";"):gmatch("([^;\n]+)") do
				local egg, duration = entry:match("^%s*(.-)%s*[=,|]%s*(.-)%s*$")
				local seconds = egg and egg ~= "" and parseDuration(duration)
				if seconds and seconds > 0 then
					table.insert(steps, { egg = egg, seconds = math.min(seconds, 7 * 86400) })
				end
			end
			parsedText, parsedSteps = text, steps
			return steps
		end
		local lastScheduledEgg
		local function announce(egg, secondsLeft)
			if egg == lastScheduledEgg then
				return
			end
			lastScheduledEgg = egg
			local prefix = "[" .. LocalPlayer.Name .. "] Hatch schedule: "
			if egg then
				print(prefix .. "hatching " .. egg .. " for " .. math.ceil(secondsLeft / 60) .. " min")
			else
				print(prefix .. "back to " .. tostring(Config.selectedEgg or "the main egg"))
			end
		end
		-- The egg auto hatch should open right now, or nil for the main egg.
		activeStates.BGSI_Lite_ScheduledEgg = function()
			if Config.hatchScheduleEnabled ~= true then
				if state.key then
					state = {}
					saveState()
					announce(nil)
				end
				activeStates.BGSI_Lite_HatchScheduleStatus = nil
				return nil
			end
			local steps = parseSchedule(Config.hatchSchedule)
			local key = tostring(Config.hatchSchedule) .. "|" .. tostring(Config.hatchScheduleRepeat == true)
			local now = os.time()
			if state.key ~= key or type(state.startedAt) ~= "number" then
				state = { key = key, startedAt = now }
				saveState()
			end
			local total = 0
			for _, step in ipairs(steps) do
				total = total + step.seconds
			end
			local elapsed = now - state.startedAt
			if total <= 0 or (elapsed >= total and Config.hatchScheduleRepeat ~= true) then
				activeStates.BGSI_Lite_HatchScheduleStatus = total > 0 and { done = true } or nil
				announce(nil)
				return nil
			end
			elapsed = elapsed % total
			for index, step in ipairs(steps) do
				if elapsed < step.seconds then
					local secondsLeft = step.seconds - elapsed
					activeStates.BGSI_Lite_HatchScheduleStatus = {
						egg = step.egg,
						step = index,
						steps = #steps,
						endsAt = now + secondsLeft,
					}
					announce(step.egg, secondsLeft)
					return step.egg
				end
				elapsed = elapsed - step.seconds
			end
			return nil
		end
	end
	activeStates.BGSI_Lite_SafeDashboardBuild = function(builder, fallbackValue)
		local buildOk, builtValue = pcall(builder)
		return buildOk and type(builtValue) == "table" and builtValue or fallbackValue
	end
	task.spawn(function()
		local dashboardEndpoint = tostring(Config.dashboardEndpoint or "")
		local dashboardIngestToken = tostring(Config.dashboardIngestToken or "")
		local dashboardInventoryEnabled = true
		local dashboardStatsUtil = safeRequireTable(function()
			return require(ReplicatedStorage.Shared.Utils.Stats.StatsUtil)
		end)
		local dashboardWorldUtil = safeRequireTable(function()
			return require(ReplicatedStorage.Shared.Utils.WorldUtil)
		end)
		local dashboardStartedAt = tick()
		activeStates.BGSI_Lite_BestHatchName = ""
		activeStates.BGSI_Lite_BestHatchChance = 0
		activeStates.BGSI_Lite_DashboardHandledCommands = {}
		activeStates.BGSI_Lite_DashboardPendingHatches = {}
		activeStates.BGSI_Lite_DashboardEggDiscoveries = {}
		-- Which egg a hatched pet really came from. The collection used to file every
		-- hatch under the egg the script believed was selected, which lags behind when
		-- quests or rifts switch eggs - so one egg's pets piled up under another.
		activeStates.BGSI_Lite_DiscoveryEggByPet = {}
		activeStates.BGSI_Lite_EggHasPet = function(eggName, petName)
			local egg = type(eggDataModule) == "table" and eggDataModule[eggName]
			if type(egg) ~= "table" or type(egg.Pool) ~= "table" then
				return false
			end
			for _, entry in pairs(egg.Pool) do
				local item = type(entry) == "table" and entry.Item
				if type(item) == "table" and item.Type == "Pet" and item.Name == petName then
					return true
				end
			end
			return false
		end
		activeStates.BGSI_Lite_ResolveDiscoveryEgg = function(hatchedPet, petInfo, eventName, hatchResult)
			local function clean(value)
				if type(value) == "table" then
					value = value.Name or value.EggName
				end
				if type(value) ~= "string" then
					return nil
				end
				value = value:match("^%s*(.-)%s*$")
				if value ~= "" and value ~= "Unknown" and value ~= "None" then
					return value
				end
				return nil
			end
			-- The hatch result names its egg; that is the cheap, exact answer.
			if type(hatchResult) == "table" then
				local resultEgg = clean(hatchResult.EggName)
					or clean(hatchResult.Egg)
					or clean(hatchResult.Name)
				if resultEgg then
					return resultEgg
				end
			end
			local petName = activeStates.BGSI_Lite_GetHatchPetName(hatchedPet)
			-- The selected egg is only trusted when the game's own data says it holds this pet.
			local currentEgg = clean(activeStates.BGSI_Lite_CurrentEggName)
			if currentEgg and activeStates.BGSI_Lite_EggHasPet(currentEgg, petName) then
				return currentEgg
			end
			local cached = activeStates.BGSI_Lite_DiscoveryEggByPet[petName]
			if cached == nil then
				cached = false
				if type(getWebhookHatchEggName) == "function" then
					local ok, resolved = pcall(getWebhookHatchEggName, hatchedPet, petInfo, eventName, hatchResult)
					cached = ok and clean(resolved) or false
				end
				activeStates.BGSI_Lite_DiscoveryEggByPet[petName] = cached
			end
			return cached or "Unknown Egg"
		end
		-- Every egg's real pet list and icon, straight from the game data. The dashboard
		-- uses it to show the right egg icon, to list pets not hatched yet, and to drop
		-- pets that were filed under the wrong egg by older versions.
		activeStates.BGSI_Lite_BuildEggPoolQueue = function()
			local queue = {}
			for eggName, egg in pairs(type(eggDataModule) == "table" and eggDataModule or {}) do
				if type(eggName) == "string" and type(egg) == "table" and type(egg.Pool) == "table" then
					local pets = {}
					for _, entry in pairs(egg.Pool) do
						local item = type(entry) == "table" and entry.Item
						if type(item) == "table" and item.Type == "Pet" and type(item.Name) == "string" and #pets < 60 then
							local petInfo = type(petRarityData) == "table" and petRarityData[item.Name] or nil
							local assetId
							if type(petInfo) == "table" and type(activeStates.BGSI_Lite_GetDashboardPetAssetId) == "function" then
								local ok, resolved = pcall(activeStates.BGSI_Lite_GetDashboardPetAssetId, {}, petInfo)
								assetId = ok and resolved or nil
							end
							table.insert(pets, {
								name = item.Name,
								-- Celestial, Infinity and Void are flags on Secret pets; report the real tier.
								rarity = type(petInfo) == "table" and tostring(activeStates.BGSI_Lite_ResolvePetRarity({ Name = item.Name }, petInfo) or petInfo.Rarity or "") or "",
								imageAssetId = assetId,
								chance = tonumber(entry.Chance),
							})
						end
					end
					if #pets > 0 then
						table.insert(queue, {
							name = eggName,
							iconAssetId = tostring(egg.Image or ""):match("%d+") or "",
							pets = pets,
						})
					end
				end
			end
			table.sort(queue, function(left, right)
				return left.name < right.name
			end)
			return queue
		end
		activeStates.BGSI_Lite_EggPoolQueue = nil
		activeStates.BGSI_Lite_EggPoolCursor = 0
		activeStates.BGSI_Lite_RecordEggDiscovery = function(
			eggName,
			petName,
			rarity,
			imageAssetId,
			shiny,
			mythic,
			xl,
			super,
			enchantments,
			existingCount
		)
			local discoveryKey = table.concat(
				{ eggName, petName, tostring(shiny), tostring(mythic), tostring(xl), tostring(super) },
				"|"
			)
			-- The site keeps a running count only for rare pets. A common pet it already
			-- has is never sent again, which keeps heartbeats small.
			local rarityName = string.lower(tostring(rarity or ""))
			local isRare = super == true
				or rarityName == "secret"
				or rarityName == "infinity"
				or rarityName == "void"
				or rarityName == "celestial"
			activeStates.BGSI_Lite_DashboardKnownDiscoveries = activeStates.BGSI_Lite_DashboardKnownDiscoveries or {}
			if not isRare and activeStates.BGSI_Lite_DashboardKnownDiscoveries[discoveryKey] then
				return
			end
			local discovery = activeStates.BGSI_Lite_DashboardEggDiscoveries[discoveryKey]
			if not discovery then
				discovery = {
					eggName = eggName,
					petName = petName,
					rarity = rarity,
					imageAssetId = imageAssetId,
					shiny = shiny,
					mythic = mythic,
					xl = xl,
					super = super,
					enchantments = enchantments,
					existingCount = existingCount,
					quantity = 0,
				}
				activeStates.BGSI_Lite_DashboardEggDiscoveries[discoveryKey] = discovery
			end
			discovery.imageAssetId = imageAssetId or discovery.imageAssetId
			discovery.enchantments = enchantments
			discovery.existingCount = existingCount or discovery.existingCount
			discovery.quantity = discovery.quantity + 1
		end
		local dashboardRequest = request
			or http_request
			or (type(syn) == "table" and rawget(syn, "request"))
			or rawget(activeStates, "http_request")
		if type(dashboardRequest) ~= "function" then
			local httpTable = rawget(activeStates, "http")
			dashboardRequest = type(httpTable) == "table" and rawget(httpTable, "request") or nil
		end
		local discoveredDashboardRelayPort
		local dashboardRelayDiscoveryAt = 0
		local function discoverDashboardRelay(force)
			if not force and discoveredDashboardRelayPort and tick() - dashboardRelayDiscoveryAt < 5 then
				return discoveredDashboardRelayPort
			end
			discoveredDashboardRelayPort = nil
			dashboardRelayDiscoveryAt = tick()
			for port = 17676, 17700 do
				local probeOk, probe = pcall(dashboardRequest, {
					Url = "http://127.0.0.1:" .. tostring(port) .. "/v1/health",
					Method = "GET",
					Headers = { ["Accept"] = "application/json" },
					Timeout = 0.25,
				})
				if probeOk and type(probe) == "table" then
					local status = tonumber(probe.StatusCode or probe.Status or probe.status_code)
					local body = tostring(probe.Body or probe.body or "")
					if not status or (status >= 200 and status < 300) then
						local decodeOk, health = pcall(HttpService.JSONDecode, HttpService, body)
						if decodeOk and type(health) == "table" and health.ok == true
							and health.relay == true and tonumber(health.protocol) == 2
							and tonumber(health.port) == port then
							discoveredDashboardRelayPort = port
							return port
						end
					end
				end
			end
			return nil
		end
		local function sendDashboardHeartbeat(encodedPayload, useRelay)
			local function post(url, upstream)
				return pcall(dashboardRequest, {
					Url = url,
					Method = "POST",
					Headers = {
						["Content-Type"] = "application/json",
						["Authorization"] = "Bearer " .. dashboardIngestToken,
						["X-Larplite-Protocol"] = "2",
						["X-Larplite-Upstream"] = upstream,
					},
					Body = encodedPayload,
					Timeout = useRelay and 1 or 10,
				})
			end
			local requestOk, response
			if useRelay then
				local relayPort = discoverDashboardRelay()
				if relayPort then
					requestOk, response = post("http://127.0.0.1:" .. tostring(relayPort) .. "/v1/heartbeat", dashboardEndpoint)
				else
					requestOk, response = false, nil
				end
			else
				local path = dashboardEndpoint:match("^https?://[^/]+(/.*)$") or "/api/proxy/heartbeat"
				for _, host in ipairs(activeStates.BGSI_Lite_DashboardHosts()) do
					requestOk, response = post(host .. path, host .. path)
					if not activeStates.BGSI_Lite_DashboardHostUnreachable(requestOk, response) then
						activeStates.BGSI_Lite_UseDashboardHost(host)
						break
					end
				end
			end
			local statusCode = requestOk
					and type(response) == "table"
					and tonumber(response.StatusCode or response.Status or response.status_code)
				or nil
			local responseBody = requestOk
					and type(response) == "table"
					and tostring(response.Body or response.body or "")
				or ""
			local responsePayload
			pcall(function()
				responsePayload = HttpService:JSONDecode(responseBody)
			end)
			local syncSucceeded = requestOk
				and (not statusCode or (statusCode >= 200 and statusCode < 300))
				and type(responsePayload) == "table"
				and responsePayload.ok == true
			return syncSucceeded, response, statusCode, responseBody, responsePayload
		end
		local lastInventorySync = tick() - 110 + (LocalPlayer.UserId % 20)
		activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick() - 50 + (LocalPlayer.UserId % 15)
		local lastDashboardState
		local dashboardConnected
		local dashboardFailureLogAt = 0
		local dashboardFailureStreak = 0
		local lastFleetKeyCheck = -math.huge
		local dashboardSyncDelay = 1 + ((LocalPlayer.UserId % 100) / 100)
		local pendingDashboardCommandResults = {}
		local carriedReloadConfirmation = activeStates.BGSI_Lite_PendingReloadConfirmation
		if type(carriedReloadConfirmation) == "table" and tonumber(carriedReloadConfirmation.id) then
			table.insert(pendingDashboardCommandResults, {
				id = tonumber(carriedReloadConfirmation.id),
				success = true,
			})
			activeStates.BGSI_Lite_PendingReloadConfirmation = nil
		end
		activeStates.BGSI_Lite_PendingDashboardReload = nil
		activeStates.BGSI_Lite_DashboardRelayAvailable = false
		activeStates.BGSI_Lite_DashboardRelayProbeAt = 0
		-- Item use from the local dashboard. Commands come in on a held request the
		-- moment they're queued (no waiting for the next heartbeat), run on their own
		-- worker so heartbeats keep flowing, and every step is reported straight back.
		local function relayCall(method, path, body, timeout)
			local port = discoveredDashboardRelayPort
			if not port or activeStates.BGSI_Lite_DashboardRelayAvailable ~= true then
				return nil
			end
			local ok, response = pcall(dashboardRequest, {
				Url = "http://127.0.0.1:" .. tostring(port) .. path,
				Method = method,
				Headers = {
					["Content-Type"] = "application/json",
					["Authorization"] = "Bearer " .. dashboardIngestToken,
					["X-Larplite-Protocol"] = "2",
				},
				Body = body,
				Timeout = timeout,
			})
			if not ok or type(response) ~= "table" then
				return nil
			end
			local status = tonumber(response.StatusCode or response.Status or response.status_code)
			if status and (status < 200 or status >= 300) then
				return nil
			end
			local decodeOk, decoded = pcall(HttpService.JSONDecode, HttpService, tostring(response.Body or response.body or ""))
			return decodeOk and type(decoded) == "table" and decoded or nil
		end

		-- Owned potions, powerups and runes, light enough to check every second.
		-- Names and icons are worked out once per item and kept.
		local dashboardItemDetails = {}
		local dashboardRuneData
		activeStates.BGSI_Lite_BuildDashboardItems = function()
			local playerData = profileStore:IsReady() and profileStore:Get() or nil
			if type(playerData) ~= "table" or not itemUtil or type(itemUtil.GetOwnedAmount) ~= "function" then
				return nil
			end
			local items = {}
			local function add(item, source, usable)
				local amountOk, amount = pcall(itemUtil.GetOwnedAmount, itemUtil, playerData, item)
				amount = amountOk and math.max(0, math.floor(tonumber(amount) or 0)) or 0
				if amount <= 0 then
					return
				end
				local key = table.concat({ tostring(item.Type), tostring(item.Name), tostring(item.Level or ""), tostring(item.Tier or "") }, "|")
				local known = dashboardItemDetails[key]
				if not known then
					local function text(methodName, fallback)
						if type(itemUtil[methodName]) == "function" then
							local ok, value = pcall(itemUtil[methodName], itemUtil, item)
							if ok and value ~= nil then
								return tostring(value)
							end
						end
						return tostring(fallback or "")
					end
					local icon = activeStates.BGSI_Lite_GetDashboardItemIcon and activeStates.BGSI_Lite_GetDashboardItemIcon(item)
					known = {
						name = text("GetName", item.Name),
						description = text("GetDescription", type(source) == "table" and source.Description or ""),
						imageAssetId = icon and icon.imageAssetId or nil,
						imageLayers = icon and icon.imageLayers or nil,
					}
					dashboardItemDetails[key] = known
				end
				table.insert(items, {
					key = key,
					type = tostring(item.Type),
					rawName = tostring(item.Name),
					name = known.name,
					level = tonumber(item.Level),
					tier = tonumber(item.Tier),
					amount = amount,
					description = known.description,
					imageAssetId = known.imageAssetId,
					imageLayers = known.imageLayers,
					usable = usable == true,
				})
			end
			for potionName, potion in pairs(type(potionData) == "table" and potionData or {}) do
				local levelCount = potion.OneLevel == true and 1
					or math.max(1, type(potion.Buff) == "table" and type(potion.Buff.Expiry) == "table" and #potion.Buff.Expiry or 0)
				for level = 1, levelCount do
					add({ Type = "Potion", Name = potionName, Level = level }, potion, true)
				end
			end
			for powerupName, powerup in pairs(type(giftData) == "table" and giftData or {}) do
				local usable = powerup.Type == "Gift"
					or powerup.Type == "Egg"
					or powerup.Type == "Fragment"
					or powerupName == "Golden Orb"
				add({ Type = "Powerup", Name = powerupName }, powerup, usable)
			end
			dashboardRuneData = dashboardRuneData or safeRequireTable(function()
				return require(ReplicatedStorage.Shared.Data.Runes)
			end) or {}
			for runeName, rune in pairs(dashboardRuneData) do
				for tier = 1, type(rune.Tiers) == "table" and #rune.Tiers or 0 do
					add({ Type = "Rune", Name = runeName, Tier = tier }, rune, true)
				end
			end
			table.sort(items, function(left, right)
				if left.type ~= right.type then
					return left.type < right.type
				end
				return left.key < right.key
			end)
			return items
		end
		activeStates.BGSI_Lite_DashboardItemsSignatureOf = function(items)
			local parts = {}
			for _, item in ipairs(items) do
				table.insert(parts, item.key .. "=" .. tostring(item.amount))
			end
			return table.concat(parts, ";")
		end

		-- Uses an item and returns how many were used, or errors with the reason.
		activeStates.BGSI_Lite_UseDashboardItem = function(command)
			local playerData = profileStore:IsReady() and profileStore:Get() or nil
			if type(playerData) ~= "table" or not itemUtil then
				error("Player inventory is unavailable")
			end
			local itemType = tostring(command.itemType or "")
			local itemName = tostring(command.itemName or "")
			local itemLevel = tonumber(command.level)
			local itemTier = tonumber(command.tier)
			local quantity = math.max(1, math.floor(tonumber(command.quantity) or 1))
			local item = { Type = itemType, Name = itemName, Level = itemLevel, Tier = itemTier }
			local function ownedNow()
				local data = profileStore:IsReady() and profileStore:Get() or nil
				local ok, amount = pcall(itemUtil.GetOwnedAmount, itemUtil, data, item)
				return ok and math.max(0, math.floor(tonumber(amount) or 0)) or nil
			end
			local amountBefore = ownedNow() or 0
			if amountBefore <= 0 then
				error("The selected item is no longer owned")
			end
			quantity = math.min(quantity, amountBefore)
			local targetAmount = amountBefore - quantity
			local powerup = itemType == "Powerup" and type(giftData) == "table" and giftData[itemName] or nil
			local powerupType = type(powerup) == "table" and powerup.Type or nil

			-- Fast path: send it straight away with the game's own request and per-request
			-- limit. Outside heavy hatching the server takes it within a ping, so most uses
			-- finish here; the slower paths below only handle whatever it didn't take.
			local cap
			if itemType == "Potion" or itemName == "Golden Orb" then cap = 250
			elseif powerupType == "Gift" then cap = 50
			elseif powerupType == "Egg" then cap = 12
			elseif itemType == "Rune" then cap = 1000
			elseif powerupType == "Fragment" then cap = 1
			else error("This item cannot be used from the dashboard") end
			local function send(chunk)
				if itemType == "Potion" then
					if chunk > 1 then remoteEvent:FireServer("UsePotion", itemName, itemLevel or 1, chunk)
					else remoteEvent:FireServer("UsePotion", itemName, itemLevel) end
				elseif itemType == "Rune" then remoteEvent:FireServer("UseRune", itemName, itemTier, chunk)
				elseif itemName == "Golden Orb" then remoteEvent:FireServer("UseGoldenOrb", chunk)
				elseif powerupType == "Gift" then remoteEvent:FireServer("UseGift", itemName, chunk)
				elseif powerupType == "Egg" then remoteEvent:FireServer("HatchPowerupEgg", itemName, chunk)
				else remoteEvent:FireServer("UseFragment", (itemName:gsub(" Fragment$", ""))) end
			end
			activeStates.BGSI_Lite_ActivityDetail = { text = "Using " .. tostring(quantity) .. " " .. itemName, level = "collect", at = tick() }
			if activeStates.BGSI_Lite_PauseHatching then
				pcall(activeStates.BGSI_Lite_PauseHatching, 1.5)
			end
			local current = amountBefore
			while isCurrentRun() and current > targetAmount do
				pcall(send, math.min(current - targetAmount, cap))
				local deadline = tick() + 0.5
				local now = current
				repeat
					task.wait(0.03)
					now = ownedNow() or now
				until now < current or tick() >= deadline
				if now >= current then
					-- Not taken. A late answer must not count twice, so give it a moment
					-- more before the slower paths work out what is left.
					local grace = tick() + 0.6
					repeat
						task.wait(0.05)
						now = ownedNow() or now
					until now < current or tick() >= grace
					current = math.min(current, now)
					break
				end
				current = now
			end
			if current <= targetAmount then
				return amountBefore - current
			end

			local remaining = current - targetAmount
			if itemType == "Potion" then
				local usedAmount, potionError = activeStates.BGSI_Lite_UsePotionAmount(itemName, itemLevel, remaining)
				if usedAmount < remaining then
					error(potionError or ("The game only used " .. tostring(amountBefore - current + usedAmount) .. " of " .. tostring(quantity) .. " " .. itemName))
				end
				return quantity
			end
			local viaError
			if activeStates.BGSI_Lite_UseItemViaInventory then
				local _, inventoryError = activeStates.BGSI_Lite_UseItemViaInventory(item, remaining)
				viaError = inventoryError
			end
			current = ownedNow() or current
			if current > targetAmount then
				error((viaError and (viaError .. ". ") or "") .. "The game only used "
					.. tostring(amountBefore - current) .. " of " .. tostring(quantity) .. " " .. itemName)
			end
			return amountBefore - current
		end

		-- One item use at a time, in the order they were asked for.
		local function reportItemJob(commandId, status, errorText, used)
			local result = {
				userId = tostring(LocalPlayer.UserId),
				id = commandId,
				status = status,
				error = errorText,
				used = used,
			}
			if status ~= "running" then
				local items = activeStates.BGSI_Lite_SafeDashboardBuild(activeStates.BGSI_Lite_BuildDashboardItems, nil)
				if items then
					result.items = items
				end
				activeStates.BGSI_Lite_DashboardPlayerDetailsSync = 0
				activeStates.BGSI_Lite_DashboardPlayerDetailsSignature = nil
			end
			local encodeOk, body = pcall(HttpService.JSONEncode, HttpService, result)
			local reply = encodeOk and relayCall("POST", "/v1/result", body, 2) or nil
			if reply and result.items then
				activeStates.BGSI_Lite_DashboardItemsSignature = activeStates.BGSI_Lite_DashboardItemsSignatureOf(result.items)
				activeStates.BGSI_Lite_DashboardItemsSentAt = tick()
			end
			if not reply and status ~= "running" then
				-- No relay (the web dashboard): the next heartbeat carries it.
				table.insert(pendingDashboardCommandResults, {
					id = commandId,
					success = status == "done",
					error = errorText,
				})
			end
		end
		local dashboardItemJobs, dashboardItemWorkerRunning = {}, false
		activeStates.BGSI_Lite_QueueDashboardItem = function(command)
			table.insert(dashboardItemJobs, command)
			if dashboardItemWorkerRunning then
				return
			end
			dashboardItemWorkerRunning = true
			task.spawn(function()
				while #dashboardItemJobs > 0 and isCurrentRun() do
					local job = table.remove(dashboardItemJobs, 1)
					local commandId = tonumber(job.id)
					reportItemJob(commandId, "running")
					local ok, usedOrError = pcall(activeStates.BGSI_Lite_UseDashboardItem, job)
					if ok then
						reportItemJob(commandId, "done", nil, usedOrError)
					else
						reportItemJob(commandId, "failed", (tostring(usedOrError):gsub("^.-:%d+: ", "")), nil)
					end
				end
				dashboardItemWorkerRunning = false
			end)
		end

		-- The command channel: the relay holds this request open until a command for
		-- this account is queued, so it arrives in milliseconds. If this executor's
		-- requests freeze the game while they wait, it polls quickly instead.
		task.spawn(function()
			local frames = 0
			local frameConnection = RunService.Heartbeat:Connect(function()
				frames += 1
			end)
			local holdSeconds = 1
			while isCurrentRun() do
				if activeStates.BGSI_Lite_DashboardRelayAvailable == true and discoveredDashboardRelayPort then
					local startedAt, startFrames = tick(), frames
					local reply = relayCall(
						"GET",
						"/v1/commands?user=" .. tostring(LocalPlayer.UserId) .. "&wait=" .. tostring(holdSeconds),
						nil,
						holdSeconds + 4
					)
					local took = tick() - startedAt
					local commands = reply and type(reply.commands) == "table" and reply.commands or {}
					if #commands == 0 and holdSeconds > 0 and took >= 0.7 then
						if frames - startFrames < 3 then
							holdSeconds = 0
						elseif holdSeconds < 8 then
							holdSeconds = 8
						end
					end
					for _, command in ipairs(commands) do
						local commandId = tonumber(command.id)
						if commandId and command.type == "use-item"
							and not activeStates.BGSI_Lite_DashboardHandledCommands[commandId]
						then
							activeStates.BGSI_Lite_DashboardHandledCommands[commandId] = true
							if Config.safeMode == true and (activeStates.BGSI_Lite_AutomationPauseDepth or 0) == 0 then
								task.spawn(reportItemJob, commandId, "failed", "Safe Mode is enabled")
							else
								activeStates.BGSI_Lite_QueueDashboardItem(command)
							end
						end
					end
					if not reply then
						task.wait(1)
					elseif holdSeconds == 0 then
						task.wait(0.1)
					end
				else
					task.wait(0.5)
				end
			end
			frameConnection:Disconnect()
		end)
		local lastInventorySignature
		activeStates.BGSI_Lite_DashboardPlayerDetailsSignature = nil
		local dashboardConfigKeys = {
			"safeMode",
			-- Eggs
			"selectedEgg",
			"selectedEggLocationPriorities",
			"autoHatch",
			"noHatchAnim",
			"autoSpamR",
			"autoBounty",
			"spawnRift",
			"autoLuckEgg",
			"autoHopLuckEgg",
			"autoSpecialRift",
			"selectedRiftEgg",
			"autoRiftEgg",
			"autoRiftEggSpawn",

			-- Carnival and events
			"autoCollectCarnivalCoins",
			"AutoCarnivalRebirth",
			"autoGuessThatPet",
			"autoCarnivalChest",
			"autoCollectPresentRain",
			"autoHalloweenChest",
			"autoTrickOrTreat",

			-- Chests and potions
			"selectedWorldChest",
			"selectedWorldChests",
			"autoClaimWorldChest",
			"selectedChest",
			"autoChestSummon",
			"autoChest",
			"potionType",
			"potionLevel",
			"selectedPotions",
			"potionSelectionMigrated",
			"potionUseAmount",
			"potionMaintainSeconds",
			"potionAuto",
			"autoEventPotions",

			-- General game automation
			"accountRole",
			"adaptiveHatch",
			"healthRecoveryEnabled",
			"autoPlaytime",
			"autoClaimPrizes",
			"autoDailyRewards",
			"autoWheelSpin",
			"autoInventoryCleanup",
			"inventoryCleanupMinCopies",
			"autoDeleteLowRarityEggPets",
			"autoUpgradeMastery",
			"autoPowerOrbEquipped",
			"autoCollectCoins",
			"autoBubble",
			"autoSell",
			"selectedObby",
			"autoObby",
			"autoObbyCycle",
			"autoObbyChest",
			"obbyChestUseThreeKeys",
			"autoUseFragments",
			"autoBuyFragments",
			"selectedFragments",
			"selectedShops",
			"selectedShopItems",
			"autoXmasGifts", "autoXmasPresentRain", "autoXmasChest", "autoXmasUpgrades",
			"autoXmasCandyShop", "autoXmasGiftShop", "xmasCandyShopItems", "xmasGiftShopItems",
			"autoSwitchRotatingEgg", "autoFarmHolidayBells", "autoWreathWheel", "autoHolidayTrack", "autoHolidayShop", "holidayShopItems",
			"autoIceShrine", "iceShrineEgg", "iceShrineReroll",
			"autoCurrencyRefill",
			"shopInterval",
			"autoBuyShops",
			"autoShopFreeReroll",
			"selectedMysteryBox",
			"selectedMysteryBoxes",
			"autoOpenMystery",
			"autoOpenMysteryDelay",
			"autoCondenseMysteryBoxes",
			"condenserGemReserve",

			-- Enchants and quests
			"autoEnchant",
			"equippedTargetEnchant",
			"equippedTargetEnchant2",
			"equippedTargetEnchantLevel",
			"equippedReenchantThreshold",
			"equippedEnchantCurrency",
			"gemGenieTargetItem",
			"autoGemGenie",
			"optimisedGemGenie",
			"autoSeason",
			"autoChallengePassQuests",
			"autoClaimChallengePassRewards",
			"autoResetChallengePass",
			"autoDailyHourlyChallenge",
			"skipTicketPearlQuests",
			"skipBubblingQuests",
			"bubbleQuestSwitchTeams",
			"questStallTimeoutSeconds",
			"autoShadowLeviathanQuest",
			"autoRerollShadowLeviathanQuest",
			"shadowLeviathanTargetItem",
			"optimisedShadowLeviathanQuest",
			"autoGuildQuests",
			"autoClaimGuildRewards",
			"autoAcceptGuildInvites",
			"serverAntiAfk",
			"serverAutoRejoin",
			"serverJoinLeaveAlerts",
			"autoCurrencyTeams",
			"selectedTicketTeam",
			"selectedTicketReturnTeam",
			"selectedPearlTeam",
			"selectedPearlReturnTeam",
			"autoGlobalIncentive",
			"autoClaimGlobalIncentive",

			-- Shrines
			"DreamerShrineEnabled",
			"DreamerShrineAmount",
			"shrineAuto",
			"shrineLevel",
			"shrinePotion",
			"shrineAmount",

			-- Webhook preferences. The URL is accepted from authenticated
			-- dashboard commands, but is never included in heartbeat telemetry.
			"webhookEnabled", "webhookURL", "webhookHidePlayerName", "webhookMinimumChance", "webhookShowUserInfo", "webhookSendEasySecrets",
			"webhookPingEnabled",
			"webhookPingUserId",
			"webhookLowCurrencyEnabled",
			"webhookLowCoinsBelow",
			"webhookLowGemsBelow",
			"webhookLowPearlsBelow",
			"webhookLowTicketsBelow",
			"webhookLowCurrencyCooldownMinutes",
			"webhookRarities",

			-- Rebirth and performance
			"RebirthPetName",
			"AdminRebirthPetName",
			"RebirthVariants",
			"RebirthMachineEnabled",
			"AdminRebirthMachineEnabled",
			"fishingAuto", "fishingAutoProgress", "fishingInstantReel", "fishingAutoClaimIndex", "fishingIndexSweep",
			"fishingAutoEquipBestRod", "fishingAutoSellWhenFull",
			"autoHalloweenRebirth",
			"disableRendering",
			"renderDistance",
			"chunkerRenderDistance",

			-- Auto update
			"autoUpdateScript",
			"autoUpdateIntervalSeconds",

			-- Safe dashboard preference; endpoint/token/runtime state stay local.
			"dashboardSyncEnabled",
		}
		local dashboardConfigKeySet = {}
		local dashboardPrivateConfigKeys = {
			safeModeSavedConfig = true,
			dashboardEndpoint = true,
			dashboardIngestToken = true,
			dashboardSyncAutoEnabled = true,
			dashboardBestHatchName = true,
			dashboardBestHatchChance = true,
			lastSeenScriptVersion = true,
			LiveWebhookMessageIds = true,
		}
		for _, configKey in ipairs(dashboardConfigKeys) do
			if not dashboardPrivateConfigKeys[configKey] then
				dashboardConfigKeySet[configKey] = true
			end
		end
		for configKey in pairs(defaultConfig) do
			if not dashboardPrivateConfigKeys[configKey] then
				dashboardConfigKeySet[configKey] = true
				if not table.find(dashboardConfigKeys, configKey) then
					table.insert(dashboardConfigKeys, configKey)
				end
			end
		end

		activeStates.BGSI_Lite_PendingViewedPlayers = activeStates.BGSI_Lite_PendingViewedPlayers or {}
		activeStates.BGSI_Lite_ViewPlayerInventory = function(targetUserId)
			local target = Players:GetPlayerByUserId(tonumber(targetUserId) or 0)
			if not target then
				error("That player is no longer in this server")
			end
			local invokeOk, data = pcall(function()
				return remoteFunction:InvokeServer("TradeViewInventory", target)
			end)
			if not invokeOk or type(data) ~= "table" then
				error("The game did not share this player's inventory")
			end
			local rarityRank = { Common = 1, Unique = 2, Rare = 3, Epic = 4, Legendary = 5, Secret = 6, Infinity = 7, Void = 8, Celestial = 9 }
			local stacks, totals, totalPets = {}, {}, 0
			local idToName = {}
			for key, entry in pairs(type(data.Pets) == "table" and data.Pets or {}) do
				if type(entry) == "table" then
					local name = activeStates.BGSI_Lite_GetHatchPetName(entry)
					local info = type(petRarityData) == "table" and petRarityData[name] or nil
					local amount = math.max(1, math.floor(tonumber(entry.Amount) or 1))
					local shiny = activeStates.BGSI_Lite_GetHatchPetFlag(entry, "Shiny") == true
					local mythic = activeStates.BGSI_Lite_GetHatchPetFlag(entry, "Mythic") == true
					local xl = activeStates.BGSI_Lite_GetHatchPetFlag(entry, "XL") == true
					local super = activeStates.BGSI_Lite_GetHatchPetFlag(entry, "Super") == true
						or activeStates.BGSI_Lite_GetHatchPetFlag(entry, "SuperLegendary") == true
					local rarity = tostring(activeStates.BGSI_Lite_ResolvePetRarity(entry, info) or "")
					local id = tostring(entry.Id or key)
					idToName[id] = name
					totalPets += amount
					totals[rarity] = (totals[rarity] or 0) + amount
					local stackKey = table.concat({ name, tostring(shiny), tostring(mythic), tostring(xl), tostring(super) }, "|")
					local stack = stacks[stackKey]
					if not stack then
						local assetId
						if type(activeStates.BGSI_Lite_GetDashboardPetAssetId) == "function" and type(info) == "table" then
							local ok, resolved = pcall(activeStates.BGSI_Lite_GetDashboardPetAssetId, entry, info)
							assetId = ok and resolved or nil
						end
						stack = { name = name, rarity = rarity, shiny = shiny, mythic = mythic, xl = xl, super = super, amount = 0, imageAssetId = assetId }
						stacks[stackKey] = stack
					end
					stack.amount += amount
				end
			end
			local list = {}
			for _, stack in pairs(stacks) do
				table.insert(list, stack)
			end
			table.sort(list, function(left, right)
				local leftRank = (left.super and 10 or 0) + (rarityRank[left.rarity] or 0)
				local rightRank = (right.super and 10 or 0) + (rarityRank[right.rarity] or 0)
				if leftRank ~= rightRank then
					return leftRank > rightRank
				end
				return left.amount > right.amount
			end)
			while #list > 150 do
				table.remove(list)
			end
			local team = {}
			local teams = type(data.Teams) == "table" and data.Teams or {}
			local equipped = teams[data.TeamEquipped]
			for _, petId in ipairs(type(equipped) == "table" and type(equipped.Pets) == "table" and equipped.Pets or {}) do
				table.insert(team, idToName[tostring(petId)] or tostring(petId))
			end
			local fields = {}
			for key, value in pairs(data) do
				if type(key) == "string" and #fields < 30 then
					table.insert(fields, key .. ":" .. type(value))
				end
			end
			return {
				userId = tostring(target.UserId),
				username = target.Name,
				displayName = target.DisplayName,
				totalPets = totalPets,
				uniquePets = #list,
				rarityTotals = totals,
				pets = list,
				team = team,
				fields = fields,
			}
		end
		-- Hatch alerts go through one queue per webhook URL and are sent in order, a little
		-- under Discord's rate limit. A rejected or failed send waits (as long as Discord asks)
		-- and tries again, so a burst of hatches arrives late rather than not at all. Only a
		-- webhook Discord says no longer exists (404) or will never accept (400/401/403) is
		-- given up on.
		activeStates.BGSI_Lite_WebhookQueues = type(activeStates.BGSI_Lite_WebhookQueues) == "table"
				and activeStates.BGSI_Lite_WebhookQueues
			or {}
		activeStates.BGSI_Lite_QueueWebhook = function(url, payload)
			local queues = activeStates.BGSI_Lite_WebhookQueues
			local queue = queues[url]
			if not queue then
				queue = { items = {}, running = false }
				queues[url] = queue
			end
			table.insert(queue.items, { payload = payload, attempts = 0 })
			while #queue.items > 2000 do
				table.remove(queue.items, 1)
			end
			if queue.running then
				return
			end
			queue.running = true
			task.spawn(function()
				while #queue.items > 0 do
					local item = queue.items[1]
					local ok, status, retryAfter = runRebirthFuse(url, item.payload)
					if ok then
						table.remove(queue.items, 1)
						task.wait(0.45)
					elseif status == 400 then
						table.remove(queue.items, 1)
					elseif status == 401 or status == 403 or status == 404 then
						-- This webhook is gone: hand its alerts to another one that still works.
						table.remove(queue.items, 1)
						for otherUrl in string.gmatch(tostring(Config.webhookURL or ""), "([^,%s]+)") do
							if otherUrl ~= url then
								activeStates.BGSI_Lite_QueueWebhook(otherUrl, item.payload)
								break
							end
						end
					else
						item.attempts += 1
						local delay = tonumber(retryAfter)
						if delay and delay > 60 then
							delay = delay / 1000
						end
						task.wait(math.clamp(delay or math.min(30, 2 ^ math.min(item.attempts, 5)), 0.5, 60))
					end
				end
				queue.running = false
			end)
		end

		activeStates.BGSI_Lite_HardenPopup = function(shell, properties)
			-- The library's popup can end up under another on-screen layer (or lose its
			-- button input) and then nothing closes it. Keep it on top, let Escape or
			-- Enter close it, and close it on its own after a while if asked to.
			if type(shell) == "table" then
				local function closeShell()
					if not shell._closed and type(shell.Close) == "function" then
						pcall(shell.Close, shell)
					end
				end
				pcall(function()
					local gui = shell.screenGui
					if gui then
						gui.DisplayOrder = 2147483000
						if gui:IsA("ScreenGui") then
							gui.IgnoreGuiInset = true
						end
					end
				end)
				local keyConnection
				keyConnection = UserInputService.InputBegan:Connect(function(input)
					if shell._closed then
						keyConnection:Disconnect()
						return
					end
					if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Return
						or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonB then
						keyConnection:Disconnect()
						closeShell()
					end
				end)
				local seconds = tonumber(properties.AutoCloseSeconds)
				if seconds and seconds > 0 then
					task.delay(seconds, function()
						if keyConnection.Connected then
							keyConnection:Disconnect()
						end
						closeShell()
					end)
				end
			end
		end
		-- The egg a pet really came from ("Admin DIY Egg") names the egg being hatched,
		-- which in game can carry a dormant "4x Luck" egg's name.
		if type(getWebhookHatchEggName) == "function" and not activeStates.BGSI_Lite_HatchEggTracked then
			activeStates.BGSI_Lite_HatchEggTracked = true
			local resolveHatchEggName = getWebhookHatchEggName
			getWebhookHatchEggName = function(...)
				local result = resolveHatchEggName(...)
				if type(result) == "string" and result ~= "Unknown" and not result:lower():match("^%d+x%s+luck") then
					activeStates.BGSI_Lite_LastHatchedEggName = result
					activeStates.BGSI_Lite_LastHatchedEggAt = os.clock()
				end
				return result
			end
		end
		-- Pets the Season Pass hands out arrive as received items, not hatches, so they
		-- never reached the dashboard's Hatches tab. They are listed there under
		-- "Season Pass".
		activeStates.BGSI_Lite_RecordRewardPets = function(pets)
			local pending = activeStates.BGSI_Lite_DashboardPendingHatches
			if Config.dashboardSyncEnabled ~= true or type(pending) ~= "table" then
				return
			end
			for _, pet in ipairs(pets) do
				local petName = activeStates.BGSI_Lite_GetHatchPetName(pet)
				local petInfo = type(petRarityData) == "table" and petRarityData[petName] or {}
				local origin = table.concat({
					tostring(type(petInfo) == "table" and (petInfo.Tag or petInfo.Origin or petInfo.Origins) or ""),
					tostring(type(pet) == "table" and (pet.Origin or pet.Source or pet.Tag) or ""),
				}, " "):lower()
				local fromSeason = origin:find("season", 1, true) or origin:find("mega shop", 1, true)
				if not fromSeason and type(getWebhookPetSource) == "function" then
					local ok, source = pcall(getWebhookPetSource, pet, petInfo, "ItemsReceived")
					fromSeason = ok and source == "Season Pass"
				end
				if fromSeason and petName ~= "Unknown" then
					local shiny = activeStates.BGSI_Lite_GetHatchPetFlag(pet, "Shiny") == true
					local mythic = activeStates.BGSI_Lite_GetHatchPetFlag(pet, "Mythic") == true
					local xl = activeStates.BGSI_Lite_GetHatchPetFlag(pet, "XL") == true
					table.insert(pending, {
						eventId = HttpService:GenerateGUID(false),
						petName = tostring(petName),
						rarity = activeStates.BGSI_Lite_ResolvePetRarity(pet, petInfo),
						chance = 0,
						eggName = "Season Pass",
						imageAssetId = type(activeStates.BGSI_Lite_GetDashboardPetAssetId) == "function"
								and activeStates.BGSI_Lite_GetDashboardPetAssetId(pet, petInfo)
							or nil,
						shiny = shiny,
						mythic = mythic,
						xl = xl,
						super = false,
						enchantments = {},
					})
					if #pending > 500 then
						table.remove(pending, 1)
					end
				end
			end
		end
		if activeStates.BGSI_Lite_RewardPetConnection then
			pcall(function()
				activeStates.BGSI_Lite_RewardPetConnection:Disconnect()
			end)
		end
		activeStates.BGSI_Lite_RewardPetConnection = remoteEvent.OnClientEvent:Connect(function(eventName, items)
			if eventName ~= "ItemsReceived" or type(items) ~= "table" or not isCurrentRun() then
				return
			end
			local pets = {}
			for _, item in ipairs(items) do
				if type(item) == "table" and item.Type == "Pet" then
					table.insert(pets, item)
				end
			end
			if #pets > 0 then
				pcall(activeStates.BGSI_Lite_RecordRewardPets, pets)
			end
		end)
		activeStates.BGSI_Lite_GetDashboardPetAssetId = function(pet, petInfo)
			local images = petInfo and petInfo.Images
			if type(images) ~= "table" then
				return nil
			end
			local image
			local shiny = activeStates.BGSI_Lite_GetHatchPetFlag(pet, "Shiny")
			local mythic = activeStates.BGSI_Lite_GetHatchPetFlag(pet, "Mythic")
			if shiny and mythic then
				image = images[4] or images.MythicShiny or images["Shiny Mythic"] or images.ShinyMythic
			elseif shiny then
				image = images[2] or images.Shiny
			elseif mythic then
				image = images[3] or images.Mythic
			else
				image = images[1] or images.Normal
			end
			return string.match(tostring(image or ""), "rbxassetid://(%d+)")
				or string.match(tostring(image or ""), "^(%d+)$")
		end
		activeStates.BGSI_Lite_DashboardItemIconCache = type(activeStates.BGSI_Lite_DashboardItemIconCache) == "table"
			and activeStates.BGSI_Lite_DashboardItemIconCache
			or {}
		if activeStates.BGSI_Lite_DashboardConfigOptionsVersion ~= 2 then
			activeStates.BGSI_Lite_DashboardConfigOptions = nil
			activeStates.BGSI_Lite_DashboardConfigOptionsUpdatedAt = 0
			activeStates.BGSI_Lite_DashboardConfigOptionsVersion = 2
		end
		-- A potion's liquid is a white image the game colours at runtime: one tint for
		-- low levels, a moving gradient for high levels and the Infinity/Secret/Egg
		-- elixirs. The dashboard only saw the white image, so every bottle came out
		-- blank; send the colours along with the layer.
		activeStates.BGSI_Lite_ColorHex = function(color)
			if typeof(color) ~= "Color3" then
				return nil
			end
			return string.format(
				"%02x%02x%02x",
				math.clamp(math.floor(color.R * 255 + 0.5), 0, 255),
				math.clamp(math.floor(color.G * 255 + 0.5), 0, 255),
				math.clamp(math.floor(color.B * 255 + 0.5), 0, 255)
			)
		end
		activeStates.BGSI_Lite_GetPotionLiquidTint = function(item)
			if type(item) ~= "table" or item.Type ~= "Potion" then
				return nil
			end
			local function gradientStops(gradient)
				if type(gradient) == "string" then
					local assets = ReplicatedStorage:FindFirstChild("Assets")
					local folder = assets and assets:FindFirstChild("Gradients")
					gradient = folder and folder:FindFirstChild(gradient)
				end
				if typeof(gradient) ~= "Instance" or not gradient:IsA("UIGradient") then
					return nil
				end
				local stops = {}
				for _, keypoint in ipairs(gradient.Color.Keypoints) do
					table.insert(stops, activeStates.BGSI_Lite_ColorHex(keypoint.Value))
					if #stops >= 8 then
						break
					end
				end
				return #stops > 0 and stops or nil
			end
			local name = tostring(item.Name or "")
			local animated = name == "Infinity Elixir" and "Rainbow"
				or name == "Secret Elixir" and "PotionSecret"
				or name == "Egg Elixir" and "PotionEgg"
				or nil
			if animated then
				local stops = gradientStops(animated)
				if not stops and animated == "Rainbow" then
					stops = { "ff3b3b", "ffa53b", "fff23b", "4dff5e", "3bc8ff", "8f5bff", "ff3bd7" }
				end
				return stops and { gradient = stops } or nil
			end
			local entry = type(potionData) == "table" and potionData[name]
			local gradient = type(entry) == "table" and entry.Gradient
			if typeof(gradient) ~= "Instance" or not gradient:IsA("UIGradient") then
				return nil
			end
			if not entry.OneLevel and (tonumber(item.Level) or 1) <= 3 then
				local keypoints = gradient.Color.Keypoints
				local keypoint = keypoints[2] or keypoints[1]
				return keypoint and { color = activeStates.BGSI_Lite_ColorHex(keypoint.Value) } or nil
			end
			local stops = gradientStops(gradient)
			return stops and { gradient = stops } or nil
		end
		activeStates.BGSI_Lite_GetDashboardItemIcon = function(item)
			if type(item) ~= "table" or not item.Type then
				return nil
			end
			local cacheKey = table.concat({ "v2", tostring(item.Type), tostring(item.Name or item.Currency or ""), tostring(item.Level or ""), tostring(item.Tier or "") }, "|")
			local cachedIcon = activeStates.BGSI_Lite_DashboardItemIconCache[cacheKey]
			if type(cachedIcon) == "table" then
				return cachedIcon
			end
			local icon
			if itemUtil and type(itemUtil.UpdateIcon) == "function" then
				local iconContainer = Instance.new("Frame")
				iconContainer.Size = UDim2.fromScale(1, 1)
				iconContainer.BackgroundTransparency = 1
				local iconLabel = Instance.new("ImageLabel")
				iconLabel.Name = "Label"
				iconLabel.Size = UDim2.fromScale(1, 1)
				iconLabel.BackgroundTransparency = 1
				iconLabel.Parent = iconContainer
				pcall(itemUtil.UpdateIcon, itemUtil, iconContainer, item)
				local liquidTint = activeStates.BGSI_Lite_GetPotionLiquidTint(item)
				local imageLayers = {}
				for _, descendant in ipairs(iconContainer:GetDescendants()) do
					if (descendant:IsA("ImageLabel") or descendant:IsA("ImageButton")) and descendant.Visible then
						local imageAssetId = string.match(tostring(descendant.Image or ""), "rbxassetid://(%d+)")
							or string.match(tostring(descendant.Image or ""), "[?&]id=(%d+)")
							or string.match(tostring(descendant.Image or ""), "^(%d+)$")
						if imageAssetId and imageAssetId ~= "0" then
							local scale = math.max(descendant.Size.X.Scale, descendant.Size.Y.Scale)
							local ancestor = descendant.Parent
							while ancestor and ancestor ~= iconContainer do
								if ancestor:IsA("GuiObject") then
									scale *= math.max(ancestor.Size.X.Scale, ancestor.Size.Y.Scale)
								end
								ancestor = ancestor.Parent
							end
							local tint = descendant.Name == "Liquid" and liquidTint or nil
							local color = tint and tint.color
							if not tint and descendant.ImageColor3 ~= Color3.new(1, 1, 1) then
								color = activeStates.BGSI_Lite_ColorHex(descendant.ImageColor3)
							end
							table.insert(imageLayers, {
								imageAssetId = imageAssetId,
								name = descendant.Name,
								zIndex = descendant.ZIndex,
								scale = scale > 0 and scale or 1,
								color = color,
								gradient = tint and tint.gradient or nil,
							})
						end
					end
				end
				table.sort(imageLayers, function(left, right)
					return left.zIndex < right.zIndex
				end)
				if #imageLayers > 0 then
					icon = {
						imageAssetId = imageLayers[#imageLayers].imageAssetId,
						imageLayers = imageLayers,
					}
				end
				iconContainer:Destroy()
			end
			if icon then
				activeStates.BGSI_Lite_DashboardItemIconCache[cacheKey] = icon
			end
			return icon
		end
		task.spawn(function()
			while isCurrentRun() do
				local dashboardWorkerOk, dashboardWorkerError = pcall(function()
					local function getDashboardLuckPercent()
						local luckMultiplier = 1
						pcall(function()
							local playerData = profileStore:IsReady() and profileStore:Get() or nil
							local playerWorld = dashboardWorldUtil and dashboardWorldUtil:GetPlayerWorld(LocalPlayer)
								or "The Overworld"
							if
								playerData
								and dashboardStatsUtil
								and type(dashboardStatsUtil.GetLuckMultiplier) == "function"
							then
								luckMultiplier = tonumber(
									dashboardStatsUtil:GetLuckMultiplier(LocalPlayer, playerData, playerWorld, true)
								) or 1
							end
						end)
						return math.max(0, (luckMultiplier - 1) * 100)
					end

					local function buildDashboardServerPlayers()
						local serverPlayers = {}
						for _, serverPlayer in ipairs(Players:GetPlayers()) do
							local leaderstats = {}
							local leaderstatsFolder = serverPlayer:FindFirstChild("leaderstats")
							for _, leaderstat in ipairs(leaderstatsFolder and leaderstatsFolder:GetChildren() or {}) do
								if leaderstat:IsA("ValueBase") then
									leaderstats[tostring(leaderstat.Name)] = tostring(leaderstat.Value)
								end
							end
							table.insert(serverPlayers, {
								userId = tostring(serverPlayer.UserId),
								username = serverPlayer.Name,
								displayName = serverPlayer.DisplayName,
								leaderstats = leaderstats,
							})
						end
						return serverPlayers
					end

					local function getDashboardServerCapacity()
						local serverCapacity = 10
						pcall(function()
							serverCapacity = math.max(
								#Players:GetPlayers(),
								math.floor(tonumber(Players.MaxPlayers) or serverCapacity)
							)
						end)
						return serverCapacity
					end

					local function superEnchantNames(pet)
						local names = {}
						pcall(function()
							for _, entry in ipairs(getSuperLegendaryWebhookEnchantList(pet)) do
								local enchantId = type(entry) == "table" and entry.Id or entry
								local info = type(enchantData) == "table" and enchantData[enchantId]
								local name = pet.Super == true and superWebhookEnchantNames[enchantId]
									or getWebhookEnchantDisplayName(entry)
									or (type(info) == "table" and info.DisplayName)
								if type(name) == "string" and not table.find(names, name) then
									table.insert(names, name)
								end
							end
						end)
						table.sort(names)
						return names
					end
					local function buildDashboardInventory()
						local inventory = {}
						local inventoryStacks = {}
						local playerData = profileStore:IsReady() and profileStore:Get() or nil
						local equippedIds = {}
						local equippedTeam = type(playerData) == "table" and type(playerData.Teams) == "table"
							and playerData.Teams[playerData.TeamEquipped] or nil
						for _, equippedId in ipairs(type(equippedTeam) == "table" and type(equippedTeam.Pets) == "table" and equippedTeam.Pets or {}) do
							equippedIds[tostring(equippedId)] = true
						end
						for _, pet in ipairs(playerData and playerData.Pets or {}) do
							if type(pet) ~= "table" then
								continue
							end
							local petInfo = type(petRarityData) == "table" and petRarityData[pet.Name] or nil
							local petId = tostring(pet.Id or "")
							local petName = tostring(pet.Name or "Unknown Pet")
							local petRarity = activeStates.BGSI_Lite_ResolvePetRarity(pet, petInfo)
							local imageAssetId = activeStates.BGSI_Lite_GetDashboardPetAssetId(pet, petInfo)
							-- Enchants for the pets the dashboard's Pets page lists: Supers and Secret or rarer.
							local enchants = (pet.Super == true or petRarity == "Secret" or petRarity == "Celestial"
								or petRarity == "Infinity" or petRarity == "Void") and superEnchantNames(pet) or nil
							local stackKey = table.concat(
								{
									petName,
									petRarity,
									tostring(imageAssetId or ""),
									tostring(pet.Shiny == true),
									tostring(pet.Mythic == true),
									tostring(pet.XL == true),
									tostring(pet.Super == true),
									enchants and table.concat(enchants, "+") or "",
								},
								"|"
							)
							local stack = inventoryStacks[stackKey]
							if not stack then
								stack = {
									id = petId,
									ids = {},
									name = petName,
									amount = 0,
									rarity = petRarity,
									imageAssetId = imageAssetId,
									shiny = pet.Shiny == true,
									mythic = pet.Mythic == true,
									xl = pet.XL == true,
									super = pet.Super == true,
									enchants = enchants,
									equipped = 0,
								}
								inventoryStacks[stackKey] = stack
								table.insert(inventory, stack)
							end
							-- A few ids per stack are enough: deleting from the dashboard finds the
							-- rest of the stack in-game. Every id made the inventory ~200 KB.
							-- Equipped pets go first so the dashboard can tell which copies are on the team.
							if equippedIds[petId] then
								stack.equipped += 1
								table.insert(stack.ids, 1, petId)
								if #stack.ids > 10 then table.remove(stack.ids) end
							elseif petId ~= "" and #stack.ids < 10 then
								table.insert(stack.ids, petId)
							end
							stack.amount = stack.amount
								+ math.max(1, math.floor(tonumber(pet.Amount or pet.Count) or 1))
							if #inventory >= 1000 then
								break
							end
						end
						return inventory
					end

					local equipPetsNow
					-- Verified live: while hatching/enchanting runs, the server ignores equip and
					-- unequip requests; with automation paused for a moment they go straight
					-- through. So pause (Safe Mode, not saved), equip, and restore.
					activeStates.BGSI_Lite_EquipPetsCommand = function(command)
						activeStates.BGSI_Lite_ActivityDetail = { text = "Equipping pets from the dashboard", level = "collect", at = tick() }
						local ok, result = activeStates.BGSI_Lite_WithAutomationPaused(equipPetsNow, command)
						if not ok then error(result, 0) end
						return result
					end
					equipPetsNow = function(command)
						local wanted, order = {}, {}
						for _, petId in ipairs(type(command.petIds) == "table" and command.petIds or {}) do
							petId = tostring(petId)
							if not wanted[petId] then wanted[petId] = true; table.insert(order, petId) end
						end
						if #order == 0 then error("No pets were picked") end
						local function getData() return profileStore:IsReady() and profileStore:Get() or nil end
						local function teamIds(data)
							local team = type(data) == "table" and type(data.Teams) == "table" and data.Teams[data.TeamEquipped] or nil
							local ids = {}
							for _, petId in ipairs(type(team) == "table" and type(team.Pets) == "table" and team.Pets or {}) do
								ids[tostring(petId)] = true
							end
							return ids
						end
						local data = getData()
						if type(data) ~= "table" then error("Player data isn't loaded yet") end
						local owned = {}
						for _, pet in ipairs(type(data.Pets) == "table" and data.Pets or {}) do
							owned[tostring(pet.Id)] = pet
						end
						local selected = {}
						for _, petId in ipairs(order) do
							if owned[petId] then table.insert(selected, petId) end
						end
						if #selected == 0 then error("Those pets aren't in this account's inventory any more") end
						local maxEquipped = 1000
						pcall(function()
							maxEquipped = tonumber(require(ReplicatedStorage.Shared.Utils.Stats.StatsUtil):GetMaxPetsEquipped(data)) or maxEquipped
						end)
						if #selected > maxEquipped then
							for index = #selected, maxEquipped + 1, -1 do table.remove(selected, index) end
						end
						local equipped = teamIds(data)
						local equippedCount, missing = 0, 0
						for _ in pairs(equipped) do equippedCount += 1 end
						for _, petId in ipairs(selected) do
							if not equipped[petId] then missing += 1 end
						end
						local removable = {}
						for petId in pairs(equipped) do
							if not wanted[petId] then
								table.insert(removable, { id = petId, super = owned[petId] and owned[petId].Super == true })
							end
						end
						table.sort(removable, function(left, right) return (left.super and 1 or 0) < (right.super and 1 or 0) end)
						-- Supers have their own limit (StatsUtil:GetMaxSupersEquipped); the game
						-- hides Equip on a Super while that limit is reached.
						local maxSupers = 1000
						pcall(function()
							maxSupers = tonumber(require(ReplicatedStorage.Shared.Utils.Stats.StatsUtil):GetMaxSupersEquipped(data)) or maxSupers
						end)
						local equippedSupers, missingSupers = 0, 0
						for petId in pairs(equipped) do
							if owned[petId] and owned[petId].Super == true then equippedSupers += 1 end
						end
						for _, petId in ipairs(selected) do
							if not equipped[petId] and owned[petId].Super == true then missingSupers += 1 end
						end
						local toRemove = {}
						if command.mode == "replace" then
							for _, entry in ipairs(removable) do table.insert(toRemove, entry.id) end
						else
							local superExcess = math.max(0, equippedSupers + missingSupers - maxSupers)
							for index = #removable, 1, -1 do
								if superExcess <= 0 then break end
								if removable[index].super then
									table.insert(toRemove, removable[index].id)
									removable[index].taken = true
									superExcess -= 1
								end
							end
							local excess = math.max(0, equippedCount + missing - maxEquipped) - #toRemove
							for _, entry in ipairs(removable) do
								if excess <= 0 then break end
								if not entry.taken then table.insert(toRemove, entry.id); excess -= 1 end
							end
						end
						local removeCount = #toRemove
						local function waitUntil(check, seconds)
							local deadline = tick() + (seconds or 5)
							repeat task.wait(0.1) until check() or tick() >= deadline
							return check()
						end
						-- Like potions, a request sent from the script can be ignored on some
						-- executors, so each pet goes through the inventory's own Equip/Unequip
						-- buttons: the pet is selected client-side, then the button really pressed.
						local GuiService = game:GetService("GuiService")
						local screenGui = LocalPlayer.PlayerGui:FindFirstChild("ScreenGui")
						local inventory = screenGui and screenGui:FindFirstChild("Inventory")
						local GuiFrame = require(ReplicatedStorage.Client.Gui.GuiFrame)
						local canPress = inventory and type(getconnections) == "function" and VirtualInputManager
						local function buttonOf(node)
							if not node then return nil end
							if node:IsA("GuiButton") then return node end
							return node:FindFirstChild("Button") or node:FindFirstChildWhichIsA("GuiButton", true)
						end
						local function fireLocal(node)
							local button = buttonOf(node)
							if not button then return false end
							for _, connection in ipairs(getconnections(button.Activated)) do pcall(function() connection:Fire() end) end
							return true
						end
						local function press(node)
							local button = buttonOf(node)
							if not button then return false end
							GuiService.SelectedObject = button
							task.wait(0.08)
							VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
							task.wait(0.04)
							VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
							task.wait(0.1)
							if GuiService.SelectedObject == button then GuiService.SelectedObject = nil end
							return true
						end
						local opened = false
						local function selectInInventory(petId, fromTeam)
							if not canPress then return false end
							if not opened then
								opened = true
								pcall(function() GuiFrame:Open("Inventory") end)
								task.wait(0.3)
								fireLocal(inventory.Frame.Sidebar.Buttons:FindFirstChild("Pets"))
								task.wait(0.4)
							end
							-- The pet list only builds rows on screen; borrow one, point it at this pet
							-- and click it (the game selects whatever id the row is named).
							-- Team rows select a pet as "on the team" (shows Unequip), pet rows as
							-- "in the inventory" (shows Equip).
							local scroll = inventory.Frame.Inner.Pets.Main.ScrollingFrame
							local list = scroll:FindFirstChild(fromTeam and "Team" or "Pets") or scroll
							for _, row in ipairs(list:GetDescendants()) do
								local inner = row:FindFirstChild("Inner")
								if inner and inner:FindFirstChild("Button") and row.Name:match("^%x+%-%x+%-%x+%-%x+%-%x+") then
									row.Name = petId .. (fromTeam and "-team-1" or "-0")
									fireLocal(inner.Button)
									task.wait(0.15)
									return true
								end
							end
							return false
						end
						local function setEquipped(petId, equip)
							local function done() return (teamIds(getData())[petId] == true) == equip end
							for _ = 1, 3 do
								remoteEvent:FireServer(equip and "EquipPet" or "UnequipPet", petId)
								if waitUntil(done, 1.5) then return true end
							end
							return false
						end
						for _, petId in ipairs(toRemove) do
							setEquipped(petId, false)
						end
						for _, petId in ipairs(selected) do
							if not teamIds(getData())[petId] then setEquipped(petId, true) end
						end
						if opened then
							pcall(function() GuiFrame:Close("Inventory") end)
							GuiService.SelectedObject = nil
						end
						local now, failed = teamIds(getData()), 0
						for _, petId in ipairs(selected) do if not now[petId] then failed += 1 end end
						if failed > 0 then
							error(string.format("The game didn't equip %d of %d pets (team %d/%d, made room for %d, buttons %s)",
								failed, #selected, equippedCount, maxEquipped, removeCount, canPress and "yes" or "no"))
						end
						return #selected
					end

					activeStates.BGSI_Lite_BuildDashboardPlayerDetails = function()
						local playerData = profileStore:IsReady() and profileStore:Get() or nil
						if type(playerData) ~= "table" then
							return nil
						end

						local function getAssetId(value, depth, seen)
							if type(value) == "string" or type(value) == "number" then
								return string.match(tostring(value), "rbxassetid://(%d+)")
									or string.match(tostring(value), "^(%d+)$")
							end
							if type(value) ~= "table" or depth >= 3 or seen[value] then
								return nil
							end
							seen[value] = true
							for _, key in ipairs({ "Image", "Icon", "ImageId", "IconId", "AssetId", "ImageAssetId", "Thumbnail", "Texture" }) do
								local assetId = getAssetId(value[key], depth + 1, seen)
								if assetId then
									return assetId
								end
							end
							-- Last resort: anything nested that looks like an asset. pairs() has no
							-- defined order, so without sorting two clients walking the same record
							-- could each settle on a different image - which is exactly what made
							-- the dashboard show a different icon per account for the same egg.
							local childKeys = {}
							for childKey in pairs(value) do
								if type(childKey) == "string" or type(childKey) == "number" then
									table.insert(childKeys, childKey)
								end
							end
							table.sort(childKeys, function(left, right)
								return tostring(left) < tostring(right)
							end)
							for _, childKey in ipairs(childKeys) do
								local assetId = getAssetId(value[childKey], depth + 1, seen)
								if assetId then
									return assetId
								end
							end
							return nil
						end

						local function getItemAmount(item)
							if not itemUtil or type(itemUtil.GetOwnedAmount) ~= "function" then
								return 0
							end
							local ok, amount = pcall(itemUtil.GetOwnedAmount, itemUtil, playerData, item)
							return ok and math.max(0, math.floor(tonumber(amount) or 0)) or 0
						end

						local function getItemText(methodName, item, fallback)
							if itemUtil and type(itemUtil[methodName]) == "function" then
								local ok, value = pcall(itemUtil[methodName], itemUtil, item)
								if ok and value ~= nil then
									return tostring(value)
								end
							end
							return tostring(fallback or "")
						end

						local details = {
							leaderstats = {},
							currencies = {},
							debugStats = {},
							inventory = {},
							prizes = {},
							quests = { completedTotal = 0, completed = {}, active = {} },
							configOptions = {},
						}
						local cachedConfigOptions = activeStates.BGSI_Lite_DashboardConfigOptions
						if type(cachedConfigOptions) == "table"
							and tick() - (tonumber(activeStates.BGSI_Lite_DashboardConfigOptionsUpdatedAt) or 0) < 30
						then
							details.configOptions = cachedConfigOptions
						else
						local configOptionSeen = {}
						local function addConfigOption(configKey, value, label, optionData, optionItem)
							if value == nil then
								return
							end
							local optionKey = tostring(value)
							configOptionSeen[configKey] = configOptionSeen[configKey] or {}
							if configOptionSeen[configKey][optionKey] then
								return
							end
							configOptionSeen[configKey][optionKey] = true
							details.configOptions[configKey] = details.configOptions[configKey] or {}
							local option = {
								value = value,
								label = tostring(label or value),
							}
							local itemIcon = type(optionItem) == "table"
								and activeStates.BGSI_Lite_GetDashboardItemIcon(optionItem)
							local imageAssetId = itemIcon and itemIcon.imageAssetId
								or type(optionData) == "table" and getAssetId(optionData, 0, {})
							if imageAssetId then
								option.imageAssetId = imageAssetId
							end
							if itemIcon and #itemIcon.imageLayers > 0 then
								option.imageLayers = itemIcon.imageLayers
							end
							table.insert(details.configOptions[configKey], option)
						end

						-- getEggDataLookup returns name -> true, so passing its value through as
						-- the option's data meant every egg option came back with no icon, and
						-- the dashboard fell back to a generic egg for all of them. The real
						-- record lives in the Eggs data module.
						-- An egg keeps its icon in Image, the same field the in-game egg list
						-- reads. Handing the whole record to the generic resolver instead let
						-- it fall through to the egg's pet list and pick a pet's image, so
						-- narrow it to the one field that is actually the egg.
						local function eggIconData(eggName)
							local record = type(eggDataModule) == "table" and eggDataModule[eggName] or nil
							local image = type(record) == "table" and record.Image or nil
							return image and { Image = image } or nil
						end
						activeStates.BGSI_Lite_GetDashboardEggAssetId = function(eggName)
							if type(eggName) ~= "string" or eggName == "" then
								return nil
							end
							local ok, assetId = pcall(function()
								local record = type(eggDataModule) == "table" and eggDataModule[eggName] or nil
								local image = type(record) == "table" and record.Image or nil
								return image and tostring(image):match("%d+") or nil
							end)
							return ok and assetId or nil
						end
						for eggName in pairs(getEggDataLookup()) do
							if not string.lower(tostring(eggName)):find(" golden$") then
								addConfigOption("selectedEgg", eggName, eggName, eggIconData(eggName))
							end
						end
						if not string.lower(tostring(activeStates.BGSI_Lite_CurrentEggName or "")):find(" golden$") then
							addConfigOption("selectedEgg", activeStates.BGSI_Lite_CurrentEggName)
						end
						if not string.lower(tostring(activeStates.BGSI_Lite_LuckEggName or "")):find(" golden$") then
							addConfigOption("selectedEgg", activeStates.BGSI_Lite_LuckEggName)
						end
						-- Use each rift's Egg field for dashboard target-rift labels.
						local function riftOptionLabel(riftId, riftInfo)
							if type(riftInfo) == "table" and type(riftInfo.Egg) == "string" and riftInfo.Egg ~= "" then
								return riftInfo.Egg
							end
							local words = {}
							for word in tostring(riftId):gsub("%-rift$", ""):gmatch("[%a%d]+") do
								table.insert(words, word:sub(1, 1):upper() .. word:sub(2))
							end
							table.insert(words, "Rift")
							return table.concat(words, " ")
						end
						for riftName, riftInfo in pairs(type(riftData) == "table" and riftData or {}) do
							if type(riftInfo) == "table" and riftInfo.Type == "Egg" then
								addConfigOption("selectedRiftEgg", riftName, riftName, riftInfo)
								-- Matches getTargetRiftHopOptions: every egg rift can be hopped to.
								addConfigOption("targetRiftIds", riftName, riftOptionLabel(riftName, riftInfo), riftInfo)
							elseif type(riftInfo) == "table" and riftInfo.Type == "Chest" then
								addConfigOption("selectedChest", riftName, riftName, riftInfo)
							end
						end
						-- selectedWorldChests is the multi-select that superseded the single
						-- selectedWorldChest; both are still live config keys, so feed both.
						local function addWorldChestOption(chestName, chestInfo)
							addConfigOption("selectedWorldChest", chestName, chestName, chestInfo)
							addConfigOption("selectedWorldChests", chestName, chestName, chestInfo)
						end
						local rendered = Workspace:FindFirstChild("Rendered")
						local renderedChests = rendered and rendered:FindFirstChild("Chests")
						for _, chest in ipairs(renderedChests and renderedChests:GetChildren() or {}) do
							addWorldChestOption(chest.Name)
						end
						local chestData = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Data.Chests)
						end) or {}
						for chestName, chestInfo in pairs(chestData) do
							addWorldChestOption(chestName, chestInfo)
						end
						for _, chestName in ipairs({ "Giant Chest", "Infinity Chest", "Ticket Chest", "Void Chest" }) do
							addWorldChestOption(chestName)
						end
						for enchantName, enchantInfo in pairs(type(enchantData) == "table" and enchantData or {}) do
							if type(enchantName) == "string" and not string.lower(enchantName):find("^super%-") then
								addConfigOption("equippedTargetEnchant", enchantName, enchantName, enchantInfo)
								addConfigOption("equippedTargetEnchant2", enchantName, enchantName, enchantInfo)
							end
						end
						addConfigOption("equippedTargetEnchant2", "", "None")
						for potionName, potion in pairs(type(potionData) == "table" and potionData or {}) do
							if type(potionName) == "string" and type(potion) == "table" then
								local potionItem = { Type = "Potion", Name = potionName, Level = 1 }
								local potionLabel = getItemText("GetName", potionItem, potionName)
								addConfigOption("potionType", potionName, potionLabel, potion, potionItem)
								addConfigOption("shrinePotion", potionName, potionLabel, potion, potionItem)
								addConfigOption("gemGenieTargetItem", potionName, potionLabel, potion, potionItem)
							end
						end
						for level = 1, 7 do
							addConfigOption("potionLevel", level)
							if level <= 5 then
								addConfigOption("shrineLevel", level)
							end
						end
						for powerupName, powerup in pairs(type(giftData) == "table" and giftData or {}) do
							if type(powerupName) == "string" then
								local powerupItem = { Type = "Powerup", Name = powerupName }
								local powerupLabel = getItemText("GetName", powerupItem, powerupName)
								addConfigOption("gemGenieTargetItem", powerupName, powerupLabel, powerup, powerupItem)
								if type(powerup) == "table" and powerup.Type == "Gift" then
									addConfigOption("selectedMysteryBox", powerupName, powerupLabel, powerup, powerupItem)
									addConfigOption("selectedMysteryBoxes", powerupName, powerupLabel, powerup, powerupItem)
								elseif type(powerup) == "table" and powerup.Type == "Fragment" then
									addConfigOption("selectedFragments", powerupName, powerupLabel, powerup, powerupItem)
								elseif type(powerup) == "table" and powerup.Type == "Egg" then
									-- Same source getInventoryEggNames reads for the in-game dropdown.
									addConfigOption("selectedInventoryEgg", powerupName, powerupLabel, powerup, powerupItem)
								end
							end
						end
						local shops = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Data.Shops)
						end) or {}
						local function addShopItem(shopItem, depth)
							if depth > 4 or shopItem == nil then
								return
							end
							if type(shopItem) == "string" then
								local shopItemData = { Type = "Powerup", Name = shopItem }
								local shopItemLabel = getItemText("GetName", shopItemData, shopItem)
								addConfigOption("selectedShopItems", shopItem, shopItemLabel, giftData and giftData[shopItem], shopItemData)
								if string.find(string.lower(shopItem), "fragment", 1, true) then
									addConfigOption("selectedFragments", shopItem, shopItemLabel, giftData and giftData[shopItem], shopItemData)
								end
								return
							end
							if type(shopItem) ~= "table" then
								return
							end
							local item = shopItem.Item or shopItem.Product or shopItem
							local itemName = type(item) == "table" and (item.Name or item.Item or item.ItemName or item.Id)
								or type(item) == "string" and item
							if itemName then
								local shopItemDescriptor = type(item) == "table" and item or { Type = "Powerup", Name = itemName }
								if not shopItemDescriptor.Type then
									shopItemDescriptor = { Type = "Powerup", Name = itemName }
								end
								local itemOptionData = type(item) == "table" and item or nil
								if not itemOptionData or not getAssetId(itemOptionData, 0, {}) then
									itemOptionData = giftData and giftData[itemName]
								end
								local itemLabel = getItemText("GetName", shopItemDescriptor, itemName)
								addConfigOption("selectedShopItems", itemName, itemLabel, itemOptionData, shopItemDescriptor)
								if string.find(string.lower(tostring(itemName)), "fragment", 1, true) then
									addConfigOption(
										"selectedFragments",
										itemName,
										itemLabel,
										itemOptionData,
										shopItemDescriptor
									)
								end
							end
							if type(item) == "table" and item.Product then
								addShopItem(item.Product, depth + 1)
							end
						end
						for optionKey, shopName in pairs({ xmasCandyShopItems = "xmas26-shop", xmasGiftShopItems = "xmasgift-shop", holidayShopItems = "holiday-shop" }) do
							local shop = shops[shopName]
							for _, listName in ipairs({ "PermanentItems", "RandomItems" }) do
								for _, entry in pairs(type(shop) == "table" and type(shop[listName]) == "table" and shop[listName] or {}) do
									local product = type(entry) == "table" and (entry.Product or (type(entry.Item) == "table" and entry.Item.Product)) or nil
									if type(product) == "table" and type(product.Name) == "string" then
										addConfigOption(optionKey, product.Name, getItemText("GetName", product, product.Name), product, product)
									end
								end
							end
						end
						for shopName, shop in pairs(shops) do
							addConfigOption("selectedShops", shopName)
							if type(shop) == "table" then
								for _, listName in ipairs({ "PermanentItems", "RandomItems", "Items", "Slots" }) do
									for _, shopItem in pairs(type(shop[listName]) == "table" and shop[listName] or {}) do
										addShopItem(shopItem, 0)
									end
								end
							end
						end
						local ownedPetNames = {}
						for _, pet in ipairs(type(playerData.Pets) == "table" and playerData.Pets or {}) do
							if type(pet) == "table" and type(pet.Name) == "string" and not ownedPetNames[pet.Name] then
								ownedPetNames[pet.Name] = true
								local petInfo = type(petRarityData) == "table" and petRarityData[pet.Name] or nil
								local petAssetId = activeStates.BGSI_Lite_GetDashboardPetAssetId(pet, petInfo)
								local petOptionData = petAssetId and { ImageAssetId = petAssetId } or petInfo
								addConfigOption("RebirthPetName", pet.Name, pet.Name, petOptionData)
								addConfigOption("AdminRebirthPetName", pet.Name, pet.Name, petOptionData)
							end
						end
						for teamKey, team in pairs(type(playerData.Teams) == "table" and playerData.Teams or {}) do
							local teamName = type(team) == "table" and (team.Name or team.TeamName) or nil
							local teamLabel = string.format("%s [%s]", tostring(teamName or "Team"), tostring(teamKey))
							for _, configKey in ipairs({ "selectedPearlTeam", "selectedTicketTeam", "selectedPearlReturnTeam", "selectedTicketReturnTeam" }) do
								addConfigOption(configKey, teamKey, teamLabel)
							end
						end
						addConfigOption("selectedPearlReturnTeam", "", "Restore previous team")
						addConfigOption("selectedTicketReturnTeam", "", "Restore previous team")
						-- Fixed choice lists the in-game UI offers. Reporting them means the
						-- dashboard shows exactly what this build supports instead of relying
						-- on its own copy, which silently goes stale when a list changes here.
						for _, difficulty in ipairs(activeStates.BGSI_Lite_ObbyDifficultyOptions or {}) do
							addConfigOption("selectedObby", difficulty)
						end
						for _, eventName in ipairs(activeStates.BGSI_Lite_PriorityEventOptions or {}) do
							addConfigOption("PriorityEvents", eventName)
						end
						for _, upgrade in ipairs(activeStates.BGSI_Lite_FallUpgradeOptions or {}) do
							addConfigOption("fallUpgradePriority", upgrade.value, upgrade.label)
						end
						for _, currency in ipairs(activeStates.BGSI_Lite_EnchantCurrencyOptions or {}) do
							addConfigOption("equippedEnchantCurrency", currency)
						end
						for _, options in pairs(details.configOptions) do
							table.sort(options, function(left, right)
								return string.lower(left.label) < string.lower(right.label)
							end)
						end
						activeStates.BGSI_Lite_DashboardConfigOptions = details.configOptions
						activeStates.BGSI_Lite_DashboardConfigOptionsUpdatedAt = tick()
						end

						local leaderstatsFolder = LocalPlayer:FindFirstChild("leaderstats")
						for _, leaderstat in ipairs(leaderstatsFolder and leaderstatsFolder:GetChildren() or {}) do
							if leaderstat:IsA("ValueBase") then
								details.leaderstats[tostring(leaderstat.Name)] = tostring(leaderstat.Value)
							end
						end

						local currencyData = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Data.Currency)
						end) or {}
						local currencyUtil = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Utils.CurrencyUtil)
						end)
						local reportedCurrencies = {}
						for currencyName, currencyInfo in pairs(currencyData) do
							local balanceOk, amount = pcall(currencyUtil.GetBalance, currencyUtil, playerData, currencyName)
							if balanceOk and type(amount) == "number" and amount ~= 0 then
								local imageAssetId = getAssetId(currencyInfo, 0, {})
								if not imageAssetId and itemUtil and type(itemUtil.UpdateIcon) == "function" then
									local iconContainer = Instance.new("Frame")
									local iconLabel = Instance.new("ImageLabel")
									iconLabel.Name = "Label"
									iconLabel.Parent = iconContainer
									pcall(itemUtil.UpdateIcon, itemUtil, iconContainer, {
										Type = "Currency",
										Currency = currencyName,
									})
									imageAssetId = getAssetId(iconContainer:FindFirstChild("Border", true), 0, {})
										or getAssetId(iconContainer:FindFirstChild("Icon", true), 0, {})
										or getAssetId(iconLabel.Image, 0, {})
									iconContainer:Destroy()
								end
								table.insert(details.currencies, {
									key = tostring(currencyName),
									name = tostring(currencyInfo.Display or currencyName),
									amount = tostring(amount),
									imageAssetId = imageAssetId,
								})
								reportedCurrencies[string.lower(tostring(currencyName))] = true
							end
						end
						local bubbles = tonumber(playerData.Bubbles)
							or (type(playerData.Stats) == "table" and tonumber(playerData.Stats.Bubbles))
						if bubbles and bubbles ~= 0 and not reportedCurrencies.bubbles then
							table.insert(details.currencies, { key = "Bubbles", name = "Bubbles", amount = tostring(bubbles) })
						end
						table.sort(details.currencies, function(left, right)
							return left.name < right.name
						end)

						for statName, statValue in pairs(type(playerData.Stats) == "table" and playerData.Stats or {}) do
							if type(statValue) == "number" or type(statValue) == "string" or type(statValue) == "boolean" then
								table.insert(details.debugStats, {
									name = tostring(statName),
									value = tostring(statValue),
									category = "Profile stats",
								})
							end
						end
						for _, statName in ipairs({ "SecretsHatched", "GemGenieCompletions", "RebirthMachineFuses", "TotalFishCaught" }) do
							if type(playerData[statName]) == "number" then
								table.insert(details.debugStats, {
									name = statName,
									value = tostring(playerData[statName]),
									category = "Progress",
								})
							end
						end
						local debugGui = LocalPlayer:FindFirstChild("PlayerGui")
						debugGui = debugGui and debugGui:FindFirstChild("ScreenGui")
						debugGui = debugGui and debugGui:FindFirstChild("_debug")
						local debugTags = debugGui and debugGui:FindFirstChild("Tags")
						for _, debugTag in ipairs(debugTags and debugTags:GetChildren() or {}) do
							local debugLabel = debugTag:FindFirstChild("Label")
							if debugLabel and (debugLabel:IsA("TextLabel") or debugLabel:IsA("TextButton")) then
								local debugText = tostring(debugLabel.Text or ""):gsub("<.->", ""):gsub("&nbsp;", " ")
								if debugText ~= "" then
									table.insert(details.debugStats, {
										name = tostring(debugTag.Name):gsub("^BGSI_Lite_", ""),
										value = debugText,
										category = "Debug panel",
									})
								end
							end
						end

						local function addInventoryItem(item, source, usable)
							local amount = getItemAmount(item)
							if amount <= 0 then
								return
							end
							-- A potion icon is several stacked images - bottle, liquid, border,
							-- level pip - and this used to pick out only the two named "Border"
							-- and "Liquid", so anything drawn differently came through blank.
							-- GetDashboardItemIcon renders the item the way the game does and
							-- keeps every visible layer with its z-order and scale, which is
							-- what the config pickers already use.
							local itemIcon = activeStates.BGSI_Lite_GetDashboardItemIcon(item)
							local imageLayers = itemIcon and itemIcon.imageLayers or nil
							local imageAssetId = itemIcon and itemIcon.imageAssetId
								or getAssetId(source, 0, {})
							local itemName = getItemText("GetName", item, item.Name)
							local itemKey = table.concat({ tostring(item.Type), tostring(item.Name), tostring(item.Level or ""), tostring(item.Tier or "") }, "|")
							table.insert(details.inventory, {
								key = itemKey,
								type = tostring(item.Type),
								rawName = tostring(item.Name),
								name = itemName,
								level = tonumber(item.Level),
								tier = tonumber(item.Tier),
								amount = amount,
								description = getItemText("GetDescription", item, source and source.Description),
								imageAssetId = imageAssetId,
								imageLayers = imageLayers,
								usable = usable == true,
							})
						end

						for potionName, potion in pairs(type(potionData) == "table" and potionData or {}) do
							local levelCount = potion.OneLevel == true and 1
								or math.max(1, type(potion.Buff) == "table" and type(potion.Buff.Expiry) == "table" and #potion.Buff.Expiry or 0)
							for level = 1, levelCount do
								addInventoryItem({ Type = "Potion", Name = potionName, Level = level }, potion, true)
							end
						end
						for powerupName, powerup in pairs(type(giftData) == "table" and giftData or {}) do
							local usable = powerup.Type == "Gift"
								or powerup.Type == "Egg"
								or powerup.Type == "Fragment"
								or powerupName == "Golden Orb"
							addInventoryItem({ Type = "Powerup", Name = powerupName }, powerup, usable)
						end
						local runeData = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Data.Runes)
						end) or {}
						for runeName, rune in pairs(runeData) do
							for tier = 1, type(rune.Tiers) == "table" and #rune.Tiers or 0 do
								addInventoryItem({ Type = "Rune", Name = runeName, Tier = tier }, rune, true)
							end
						end
						table.sort(details.inventory, function(left, right)
							return left.type == right.type and left.name < right.name or left.type < right.type
						end)

						local prizesData = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Data.Prizes)
						end)
						local prizesUtil = safeRequireTable(function()
							return require(ReplicatedStorage.Shared.Utils.PrizesUtil)
						end)
						for _, prize in ipairs(prizesData and prizesData.data or {}) do
							local progressOk, progress = pcall(prizesUtil.GetProgress, prizesUtil, playerData, prize.Type)
							local reward = prize.Reward or {}
							local rewardName = getItemText("GetName", reward, reward.Name or reward.Currency or reward.Type)
							local rewardSource = reward.Type == "Potion" and potionData and potionData[reward.Name]
								or reward.Type == "Powerup" and giftData and giftData[reward.Name]
								or reward.Type == "Currency" and currencyData[reward.Currency]
								or reward.Type == "Rune" and runeData[reward.Name]
							local prizeDescription = tostring(prize.Type or "")
							pcall(function()
								prizeDescription = prizesUtil:GetDescription(prize)
							end)
							table.insert(details.prizes, {
								key = tostring(prize.Key or ""),
								type = tostring(prize.Type or ""),
								progress = progressOk and tonumber(progress) or 0,
								requirement = tonumber(prize.Requirement) or 0,
								claimed = type(playerData.ClaimedPrizes) == "table" and playerData.ClaimedPrizes[prize.Key] ~= nil,
								claimable = progressOk and tonumber(progress) >= (tonumber(prize.Requirement) or math.huge),
								description = prizeDescription,
								imageAssetId = getAssetId(rewardSource, 0, {})
									or getAssetId(prizesData and prizesData.meta and prizesData.meta[prize.Type], 0, {}),
								reward = (tonumber(reward.Amount) and ("x" .. tostring(reward.Amount) .. " ") or "") .. rewardName,
							})
						end

						for questId, completedCount in pairs(type(playerData.QuestsCompleted) == "table" and playerData.QuestsCompleted or {}) do
							if type(completedCount) == "number" then
								details.quests.completed[tostring(questId)] = completedCount
								details.quests.completedTotal = details.quests.completedTotal + completedCount
							end
						end
						for questKey, quest in pairs(type(playerData.Quests) == "table" and playerData.Quests or {}) do
							for taskIndex, questTask in ipairs(type(quest.Tasks) == "table" and quest.Tasks or {}) do
								local title = tostring(questTask.Type or quest.Name or questKey)
								pcall(function()
									title = questModule:FormatTask(questTask)
								end)
								local requirement = tonumber(questTask.Requirement) or 0
								pcall(function()
									requirement = tonumber(questModule:GetRequirement(questTask)) or requirement
								end)
								local progress = type(quest.Progress) == "table" and tonumber(quest.Progress[taskIndex]) or 0
								table.insert(details.quests.active, {
									id = tostring(quest.Id or questKey) .. ":" .. tostring(taskIndex),
									title = title,
									progress = progress or 0,
									requirement = requirement,
									completed = requirement > 0 and (progress or 0) >= requirement,
								})
								if #details.quests.active >= 100 then
									break
								end
							end
							if #details.quests.active >= 100 then
								break
							end
						end
						return details
					end

					-- Destinations the dashboard lets you set but must never read back: it
					-- shows them as write-only fields, so reporting the saved value would
					-- hand every viewer of the dashboard a working webhook URL.
					local dashboardWriteOnlyConfigKeys = {
						webhookURL = true,
						LiveWebhookURL = true,
						hatchTelemetryEndpoint = true,
					}

					local function buildDashboardConfig()
						local dashboardConfig = {}
						for _, configKey in ipairs(dashboardConfigKeys) do
							if not dashboardWriteOnlyConfigKeys[configKey] then
								if
									Config.safeMode == true
									and configKey ~= "safeMode"
									and type(Config.safeModeSavedConfig) == "table"
									and Config.safeModeSavedConfig[configKey] ~= nil
								then
									dashboardConfig[configKey] = Config.safeModeSavedConfig[configKey]
								else
									dashboardConfig[configKey] = Config[configKey]
								end
							end
						end
						local playerData = profileStore:IsReady() and profileStore:Get() or nil
						dashboardConfig.dashboardPetStorageUsed = activeStates.BGSI_Lite_GetPetInventoryUsage(playerData)
						dashboardConfig.dashboardPetStorageCapacity =
							activeStates.BGSI_Lite_GetPetInventoryCapacity(playerData) or 0
						pcall(function()
							dashboardConfig.dashboardEggsPerHatch = dashboardStatsUtil:GetMaxEggHatches(playerData)
							dashboardConfig.dashboardHatchSpeedMultiplier =
								dashboardStatsUtil:GetHatchSpeed(LocalPlayer, playerData)
						end)
						-- The dashboard's egg icons come from a third-party catalog that lags
						-- behind the game, so a newly added egg shows a generic placeholder.
						-- The game already knows the real asset; send it.
						-- Clear the previous egg icon first: if the new egg has no usable
						-- image yet, never keep displaying the prior egg's thumbnail.
						dashboardConfig.dashboardCurrentEggIcon = ""
						pcall(function()
							local currentEggName = tostring(activeStates.BGSI_Lite_CurrentEggName or "")
							if
								currentEggName ~= ""
								and type(activeStates.BGSI_Lite_GetDashboardEggAssetId) == "function"
							then
								local eggAssetId = activeStates.BGSI_Lite_GetDashboardEggAssetId(currentEggName)
								if eggAssetId then
									dashboardConfig.dashboardCurrentEggIcon = tostring(eggAssetId)
								end
							end
						end)
						return dashboardConfig
					end

					local function getDashboardActivity(currentEggName, isHatching)
						local detail = activeStates.BGSI_Lite_ActivityDetail
						if type(detail) == "table" and tick() - (tonumber(detail.at) or 0) < 30 then
							return tostring(detail.text), tostring(detail.level or "collect")
						end
						if Config.safeMode == true then
							return "Safe Mode", "idle"
						end
						local activeQuest = activeStates.BGSI_Lite_ActiveQuest
						if type(activeQuest) == "table" and activeQuest.state ~= "complete" then
							local progress = math.max(0, tonumber(activeQuest.progress) or 0)
							local requirement = math.max(0, tonumber(activeQuest.requirement) or 0)
							local progressText = requirement > 0
								and (" (" .. tostring(math.floor(progress)) .. "/" .. tostring(math.floor(requirement)) .. ")")
								or ""
							return tostring(activeQuest.title or "Working on a quest") .. progressText, "quest"
						end
						if activeStates.BGSI_Lite_SeasonActive then
							return "Working on a seasonal quest", "quest"
						end
						if activeStates.BGSI_Lite_ChallengePassActive then
							return "Working on a challenge quest", "quest"
						end
						if activeStates.BGSI_Lite_GlobalIncentiveActive then
							return "Working on a global quest", "quest"
						end
						if activeStates.BGSI_Lite_GemGenieActive then
							return "Running Gem Genie", "collect"
						end
						if activeStates.BGSI_Lite_PetInventoryCleanupActive then
							return "Clearing duplicate pets from full storage", "collect"
						end
						if activeStates.BGSI_Lite_TicketPickupActive then
							return "Collecting Tickets", "collect"
						end
						if activeStates.BGSI_Lite_CarnivalPickupActive then
							return "Collecting Carnival Coins", "collect"
						end
						if activeStates.BGSI_Lite_RiftEggActive then
							return "Working on a rift egg", "quest"
						end
						if Config.autoHopLuckEgg and activeStates.BGSI_Lite_LuckEggActive ~= true then
							return "Searching for a 4x Luck egg", "search"
						end
						if isHatching then
							return "Hatching " .. tostring(currentEggName), "hatch"
						end
						if activeStates.BGSI_Lite_IdleHatchFallbackActive then
							return "Starting " .. tostring(Config.selectedEgg or "the selected egg"), "hatch"
						end
						if Config.autoEnchant then
							return "Monitoring the enchant team", "enchant"
						end
						if Config.autoBuyShops then
							return "Checking selected shops", "collect"
						end
						if Config.autoUseFragments then
							return "Using available fragments", "collect"
						end
						if Config.autoClaimPrizes then
							return "Checking prize milestones", "collect"
						end
						return "Idle", "idle"
					end

					while isCurrentRun() do
						task.wait(Config.dashboardSyncEnabled and dashboardSyncDelay or 0.85)
						dashboardEndpoint = tostring(Config.dashboardEndpoint or ""):match("^%s*(.-)%s*$") or ""
						dashboardIngestToken = tostring(Config.dashboardIngestToken or ""):match("^%s*(.-)%s*$") or ""
						dashboardEndpoint = string.gsub(dashboardEndpoint, "/+$", "")
						if dashboardEndpoint ~= "" and not string.match(dashboardEndpoint, "^https?://") then
							dashboardEndpoint = "https://" .. dashboardEndpoint
						end
						if dashboardEndpoint ~= "" and not string.find(dashboardEndpoint, "/api/", 1, true) then
							dashboardEndpoint = dashboardEndpoint .. "/api/proxy/heartbeat"
						end
						-- Pick up (or request) the fleet's shared key: quickly while there is none,
						-- then every 10s so a key pasted on any account reaches all of them.
						if Config.dashboardSyncEnabled
							and tick() - lastFleetKeyCheck >= (dashboardIngestToken == "" and 2 or 10)
						then
							lastFleetKeyCheck = tick()
							local fleetKey = activeStates.BGSI_Lite_EnsureFleetDashboardKey(
								type(dashboardRequest) == "function" and dashboardRequest or request or http_request
							)
							if fleetKey then
								dashboardIngestToken = fleetKey
							end
						end
						if Config.dashboardSyncEnabled and dashboardEndpoint ~= "" and dashboardIngestToken ~= "" then
							if type(dashboardRequest) ~= "function" then
								local runtimeSyn = type(syn) == "table" and syn or rawget(activeStates, "syn")
								dashboardRequest = request
									or http_request
									or rawget(activeStates, "request")
									or rawget(activeStates, "http_request")
									or (type(runtimeSyn) == "table" and rawget(runtimeSyn, "request"))
								if type(dashboardRequest) ~= "function" then
									local httpTable = rawget(activeStates, "http")
									dashboardRequest = type(httpTable) == "table" and rawget(httpTable, "request")
										or nil
								end
							end
							if type(dashboardRequest) ~= "function" then
								if dashboardConnected ~= false then
									print(
										"[" .. LocalPlayer.Name .. "] Account Dashboard request function unavailable."
									)
								end
								dashboardConnected = false
								dashboardSyncDelay = math.min(12, math.max(3, dashboardSyncDelay * 2))
								continue
							end

							local currentEggName = tostring(activeStates.BGSI_Lite_CurrentEggName or "None")
							local isHatching = activeStates.BGSI_Lite_IsHatching == true
							local hatchRate =
								math.max(0, math.floor(tonumber(activeStates.BGSI_Lite_CurrentHatchRate) or 0))
							local dashboardActivity, dashboardActivityLevel =
								getDashboardActivity(currentEggName, isHatching)
							local activeQuest = activeStates.BGSI_Lite_ActiveQuest
							local currentState = type(activeQuest) == "table"
								and table.concat({
									"quest",
									tostring(activeQuest.kind or "quest"),
									tostring(activeQuest.id or ""),
									tostring(activeQuest.state or "active"),
								}, "|")
								or dashboardActivity .. "|" .. dashboardActivityLevel
							local currentInventory
							local inventorySignature
							local includeInventory = false
							if dashboardInventoryEnabled and tick() - lastInventorySync >= 300
							then
								currentInventory = activeStates.BGSI_Lite_SafeDashboardBuild(buildDashboardInventory)
								if currentInventory then
									inventorySignature = HttpService:JSONEncode(currentInventory)
									-- Sent when it changes, plus a full copy every 15 minutes. Resending
									-- 100-200 KB every two minutes cost the site more CPU than it has.
									includeInventory = inventorySignature ~= lastInventorySignature
										or tick() - (activeStates.BGSI_Lite_DashboardInventorySentAt or 0) >= 900
								end
								if not includeInventory then
									lastInventorySync = tick()
								end
							end
							activeStates.BGSI_Lite_DashboardIncludePlayerDetails = false
							if tick() - activeStates.BGSI_Lite_DashboardPlayerDetailsSync >= 60
							then
								activeStates.BGSI_Lite_DashboardPlayerDetails = activeStates.BGSI_Lite_SafeDashboardBuild(
									activeStates.BGSI_Lite_BuildDashboardPlayerDetails,
									nil
								)
								if activeStates.BGSI_Lite_DashboardPlayerDetails then
									-- The full details (~90 KB) go every 5 minutes. In between, only the
									-- parts that change minute to minute: stats, leaderstats, currencies.
									local details = activeStates.BGSI_Lite_DashboardPlayerDetails
									if tick() - (activeStates.BGSI_Lite_DashboardPlayerDetailsFullAt or 0) >= 300 then
										activeStates.BGSI_Lite_DashboardCurrentPlayerDetailsSignature = HttpService:JSONEncode(details)
										activeStates.BGSI_Lite_DashboardIncludePlayerDetails = true
									else
										activeStates.BGSI_Lite_DashboardLiveDetails = {
											debugStats = details.debugStats,
											leaderstats = details.leaderstats,
											currencies = details.currencies,
										}
										activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick()
									end
								else
									activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick()
								end
							end
							local pendingDashboardHatches = activeStates.BGSI_Lite_DashboardPendingHatches
							local sentDashboardHatchCount = math.min(#pendingDashboardHatches, 100)
							local dashboardEggDiscoveries = activeStates.BGSI_Lite_DashboardEggDiscoveries
							local sentDashboardEggDiscoveries = {}
							local payload = {
								protocolVersion = 2,
								scriptVersion = activeStates.BGSI_Lite_ScriptVersion,
								userId = tostring(LocalPlayer.UserId),
								username = LocalPlayer.Name,
								displayName = LocalPlayer.DisplayName,
								status = dashboardActivity,
								gameName = tostring(game.Name),
								placeId = tostring(game.PlaceId),
								jobId = tostring(game.JobId),
								isHatching = isHatching,
								hatchRate = hatchRate,
								luckPercent = getDashboardLuckPercent(),
								currentEgg = currentEggName ~= "None" and currentEggName or "",
								bestHatchName = tostring(activeStates.BGSI_Lite_BestHatchName or ""),
								bestHatchChance = math.max(
									0,
									tonumber(activeStates.BGSI_Lite_BestHatchChance) or 0
								),
								uptimeSeconds = math.max(0, math.floor(tick() - dashboardStartedAt)),
								serverCapacity = getDashboardServerCapacity(),
								luckEggName = activeStates.BGSI_Lite_FindLuckEggName
										and activeStates.BGSI_Lite_FindLuckEggName()
									or nil,
								serverPlayers = activeStates.BGSI_Lite_SafeDashboardBuild(buildDashboardServerPlayers, {}),
								config = activeStates.BGSI_Lite_SafeDashboardBuild(buildDashboardConfig, {}),
								rifts = activeStates.BGSI_Lite_SafeDashboardBuild(function()
									return activeStates.BGSI_Lite_DashboardRifts or {}
								end, {}),
								gameEvents = activeStates.BGSI_Lite_SafeDashboardBuild(
									activeStates.BGSI_Lite_BuildGlobalEventSnapshot,
									{}
								),
								luckEvent = (function()
									local ok, result = pcall(activeStates.BGSI_Lite_BuildLuckEventSnapshot)
									if ok then
										return result
									end
									return Workspace:FindFirstChild("SummonedEgg")
											and { id = "error", name = "", error = tostring(result):sub(1, 300) }
										or nil
								end)(),
								fourXEgg = activeStates.BGSI_Lite_SafeDashboardBuild(
									activeStates.BGSI_Lite_BuildFourXEggSnapshot,
									nil
								),
								christmas = activeStates.BGSI_Lite_XmasStatus,
								secretBounty = activeStates.BGSI_Lite_GetSecretBounty and activeStates.BGSI_Lite_GetSecretBounty(),
								-- Where the hatch schedule is, for the dashboard's Schedule page.
								hatchSchedule = (function()
									local status = activeStates.BGSI_Lite_HatchScheduleStatus
									if type(status) ~= "table" then
										return nil
									end
									if status.done then
										return { done = true }
									end
									return {
										egg = tostring(status.egg or ""),
										step = tonumber(status.step) or 0,
										steps = tonumber(status.steps) or 0,
										secondsLeft = math.max(0, (tonumber(status.endsAt) or 0) - os.time()),
									}
								end)(),
							}
							if type(activeQuest) == "table" then
								payload.activeQuest = {
									kind = tostring(activeQuest.kind or "quest"),
									id = tostring(activeQuest.id or ""),
									title = tostring(activeQuest.title or "Quest task"),
									progress = math.max(0, tonumber(activeQuest.progress) or 0),
									requirement = math.max(0, tonumber(activeQuest.requirement) or 0),
									state = tostring(activeQuest.state or "active"),
								}
							end
							if sentDashboardHatchCount > 0 then
								payload.hatches = {}
								for hatchIndex = 1, sentDashboardHatchCount do
									table.insert(payload.hatches, pendingDashboardHatches[hatchIndex])
								end
							end
							for discoveryKey, discovery in pairs(dashboardEggDiscoveries) do
								if payload.eggDiscoveries and #payload.eggDiscoveries >= 20 then
									break
								end
								local sentQuantity = math.max(0, math.floor(tonumber(discovery.quantity) or 0))
								if sentQuantity > 0 then
									payload.eggDiscoveries = payload.eggDiscoveries or {}
									table.insert(payload.eggDiscoveries, {
										eggName = discovery.eggName,
										petName = discovery.petName,
										rarity = discovery.rarity,
										imageAssetId = discovery.imageAssetId,
										shiny = discovery.shiny,
										mythic = discovery.mythic,
										xl = discovery.xl,
										super = discovery.super,
										enchantments = discovery.enchantments,
										existingCount = discovery.existingCount,
										quantity = sentQuantity,
									})
									sentDashboardEggDiscoveries[discoveryKey] = sentQuantity
								end
							end
							local sentViewedPlayers = #activeStates.BGSI_Lite_PendingViewedPlayers
							if sentViewedPlayers > 0 then
								payload.viewedPlayers = activeStates.BGSI_Lite_PendingViewedPlayers
							end
							-- Egg pet lists go out a few at a time until every egg has been sent once.
							local sentEggPoolCount = 0
							if activeStates.BGSI_Lite_EggPoolQueue == nil then
								local queueOk, queue = pcall(activeStates.BGSI_Lite_BuildEggPoolQueue)
								activeStates.BGSI_Lite_EggPoolQueue = queueOk and queue or {}
							end
							do
								local queue = activeStates.BGSI_Lite_EggPoolQueue
								local cursor = activeStates.BGSI_Lite_EggPoolCursor
								if cursor < #queue then
									payload.eggPools = {}
									for queueIndex = cursor + 1, math.min(#queue, cursor + 12) do
										table.insert(payload.eggPools, queue[queueIndex])
									end
									sentEggPoolCount = #payload.eggPools
								end
							end
							activeStates.BGSI_Lite_SentDashboardCommandResultCount = #pendingDashboardCommandResults
							if activeStates.BGSI_Lite_SentDashboardCommandResultCount > 0 then
								payload.commandResults = pendingDashboardCommandResults
							end
							-- The local dashboard shows item counts live: checked every second,
							-- sent when they change (and once a minute regardless).
							activeStates.BGSI_Lite_DashboardItemsPending = nil
							if activeStates.BGSI_Lite_DashboardRelayAvailable == true
								and tick() - (activeStates.BGSI_Lite_DashboardItemsCheckedAt or 0) >= 1
							then
								activeStates.BGSI_Lite_DashboardItemsCheckedAt = tick()
								local items = activeStates.BGSI_Lite_SafeDashboardBuild(activeStates.BGSI_Lite_BuildDashboardItems, nil)
								if items then
									local signature = activeStates.BGSI_Lite_DashboardItemsSignatureOf(items)
									if signature ~= activeStates.BGSI_Lite_DashboardItemsSignature
										or tick() - (activeStates.BGSI_Lite_DashboardItemsSentAt or 0) >= 60
									then
										payload.items = items
										activeStates.BGSI_Lite_DashboardItemsPending = signature
									end
								end
							end
							if includeInventory then
								payload.inventory = currentInventory
								lastInventorySync = tick()
								lastInventorySignature = inventorySignature
								activeStates.BGSI_Lite_DashboardInventorySentAt = tick()
							end
							if activeStates.BGSI_Lite_AddLeaderboards then
								pcall(activeStates.BGSI_Lite_AddLeaderboards, payload, payload.inventory ~= nil)
							end
							if activeStates.BGSI_Lite_DashboardIncludePlayerDetails and includeInventory then
								-- One big piece per beat: the details wait for the next one.
								activeStates.BGSI_Lite_DashboardIncludePlayerDetails = false
								activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick() - 55
							end
							-- The game's choice lists (~165 KB) go a few at a time, only when a list
							-- changes or every 30 minutes; the site keeps the lists it already has.
							local currentDetails = activeStates.BGSI_Lite_DashboardPlayerDetails
							if not includeInventory and type(currentDetails) == "table" and type(currentDetails.configOptions) == "table" then
								activeStates.BGSI_Lite_DashboardOptionsSent = activeStates.BGSI_Lite_DashboardOptionsSent or {}
								local sentOptions = activeStates.BGSI_Lite_DashboardOptionsSent
								if tick() - (activeStates.BGSI_Lite_DashboardOptionsRefreshAt or 0) >= 1800 then
									table.clear(sentOptions)
									activeStates.BGSI_Lite_DashboardOptionsRefreshAt = tick()
								end
								local part, partSize, partSignatures = {}, 0, {}
								for optionKey, optionList in pairs(currentDetails.configOptions) do
									local listSignature = HttpService:JSONEncode(optionList)
									if sentOptions[optionKey] ~= listSignature then
										if partSize > 0 and partSize + #listSignature > 40000 then
											break
										end
										part[optionKey] = optionList
										partSignatures[optionKey] = listSignature
										partSize += #listSignature
									end
								end
								if partSize > 0 then
									payload.configOptionsPart = part
									activeStates.BGSI_Lite_DashboardOptionsPending = partSignatures
								end
							end
							if activeStates.BGSI_Lite_DashboardIncludePlayerDetails then
								local details = {}
								for key, value in pairs(activeStates.BGSI_Lite_DashboardPlayerDetails) do
									if key ~= "configOptions" then
										details[key] = value
									end
								end
								payload.playerDetails = details
								activeStates.BGSI_Lite_DashboardPlayerDetailsFullAt = tick()
								activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick()
								activeStates.BGSI_Lite_DashboardPlayerDetailsSignature =
									activeStates.BGSI_Lite_DashboardCurrentPlayerDetailsSignature
							elseif type(activeStates.BGSI_Lite_DashboardLiveDetails) == "table" then
								payload.liveDetails = activeStates.BGSI_Lite_DashboardLiveDetails
								activeStates.BGSI_Lite_DashboardLiveDetails = nil
							end
							if type(activeStates.BGSI_Lite_PendingDashboardLog) == "table" then
								payload.log = tostring(activeStates.BGSI_Lite_PendingDashboardLog.message or "")
								payload.logLevel = tostring(activeStates.BGSI_Lite_PendingDashboardLog.level or "info")
								activeStates.BGSI_Lite_SentDashboardLogId =
									tonumber(activeStates.BGSI_Lite_PendingDashboardLog.id)
							elseif currentState ~= lastDashboardState then
								payload.log = dashboardActivity
								payload.logLevel = dashboardActivityLevel
								lastDashboardState = currentState
								activeStates.BGSI_Lite_SentDashboardLogId = nil
							end

							local encodedPayload = HttpService:JSONEncode(payload)
							if #encodedPayload > 700000 and payload.inventory then
								payload.inventory = nil
								encodedPayload = HttpService:JSONEncode(payload)
								includeInventory = false
								lastInventorySync = 0
								lastInventorySignature = nil
								print(
									"["
										.. LocalPlayer.Name
										.. "] Account Dashboard inventory snapshot was too large. Sending live status without inventory."
								)
							end
							if #encodedPayload > 700000 and payload.playerDetails then
								payload.playerDetails = nil
								activeStates.BGSI_Lite_DashboardConfigOptionsSent = nil
								encodedPayload = HttpService:JSONEncode(payload)
								activeStates.BGSI_Lite_DashboardIncludePlayerDetails = false
								activeStates.BGSI_Lite_DashboardPlayerDetailsSync = 0
								activeStates.BGSI_Lite_DashboardPlayerDetailsSignature = nil
							end

							local useDashboardRelay = activeStates.BGSI_Lite_DashboardRelayAvailable == true
								or tick() - (tonumber(activeStates.BGSI_Lite_DashboardRelayProbeAt) or 0) >= 60
							if useDashboardRelay then
								activeStates.BGSI_Lite_DashboardRelayProbeAt = tick()
							end
							local syncSucceeded, response, statusCode, responseBody, responsePayload =
								sendDashboardHeartbeat(encodedPayload, useDashboardRelay)
							if useDashboardRelay and syncSucceeded and responsePayload.relay == true then
								if activeStates.BGSI_Lite_DashboardRelayAvailable ~= true then
									print(
										"["
											.. LocalPlayer.Name
											.. "] Connection relay detected. Fast dashboard controls enabled."
									)
								end
								activeStates.BGSI_Lite_DashboardRelayAvailable = true
							elseif useDashboardRelay then
								if activeStates.BGSI_Lite_DashboardRelayAvailable == true then
									print(
										"["
											.. LocalPlayer.Name
											.. "] Connection relay closed. Returning to direct dashboard sync."
									)
								end
								activeStates.BGSI_Lite_DashboardRelayAvailable = false
								syncSucceeded, response, statusCode, responseBody, responsePayload =
									sendDashboardHeartbeat(encodedPayload, false)
							end
							if syncSucceeded then
								if responsePayload.relay == true then
									dashboardSyncDelay =
										math.max(0.2, tonumber(responsePayload.heartbeatSeconds) or 0.25)
								else
									dashboardSyncDelay = math.max(3, tonumber(responsePayload.heartbeatSeconds) or 5)
										+ ((LocalPlayer.UserId % 100) / 100)
								end
								if not dashboardConnected then
									print("[" .. LocalPlayer.Name .. "] Account Dashboard connected.")
								end
								dashboardConnected = true
								dashboardFailureStreak = 0
								if
									type(activeStates.BGSI_Lite_PendingDashboardLog) == "table"
									and tonumber(activeStates.BGSI_Lite_PendingDashboardLog.id)
										== tonumber(activeStates.BGSI_Lite_SentDashboardLogId)
								then
									activeStates.BGSI_Lite_PendingDashboardLog = nil
								end
								for _ = 1, math.min(#pendingDashboardCommandResults, activeStates.BGSI_Lite_SentDashboardCommandResultCount or 0) do
									table.remove(pendingDashboardCommandResults, 1)
								end
								if activeStates.BGSI_Lite_DashboardItemsPending then
									activeStates.BGSI_Lite_DashboardItemsSignature = activeStates.BGSI_Lite_DashboardItemsPending
									activeStates.BGSI_Lite_DashboardItemsSentAt = tick()
									activeStates.BGSI_Lite_DashboardItemsPending = nil
								end
								for _ = 1, sentDashboardHatchCount do
									table.remove(pendingDashboardHatches, 1)
								end
								activeStates.BGSI_Lite_EggPoolCursor = activeStates.BGSI_Lite_EggPoolCursor + sentEggPoolCount
								for _ = 1, sentViewedPlayers do
									table.remove(activeStates.BGSI_Lite_PendingViewedPlayers, 1)
								end
								if payload.configOptionsPart and type(activeStates.BGSI_Lite_DashboardOptionsPending) == "table" then
									for optionKey, listSignature in pairs(activeStates.BGSI_Lite_DashboardOptionsPending) do
										activeStates.BGSI_Lite_DashboardOptionsSent[optionKey] = listSignature
									end
								end
								activeStates.BGSI_Lite_DashboardOptionsPending = nil
								for discoveryKey, sentQuantity in pairs(sentDashboardEggDiscoveries) do
									local discovery = dashboardEggDiscoveries[discoveryKey]
									if discovery then
										local sentRarity = string.lower(tostring(discovery.rarity or ""))
										if discovery.super ~= true and sentRarity ~= "secret" and sentRarity ~= "infinity"
											and sentRarity ~= "void" and sentRarity ~= "celestial"
										then
											activeStates.BGSI_Lite_DashboardKnownDiscoveries = activeStates.BGSI_Lite_DashboardKnownDiscoveries or {}
											activeStates.BGSI_Lite_DashboardKnownDiscoveries[discoveryKey] = true
										end
										discovery.quantity =
											math.max(0, (tonumber(discovery.quantity) or 0) - sentQuantity)
										if discovery.quantity <= 0 then
											dashboardEggDiscoveries[discoveryKey] = nil
										end
									end
								end
								for _, dashboardCommand in
									ipairs(type(responsePayload) == "table" and responsePayload.commands or {})
								do
									local commandId = tonumber(dashboardCommand.id)
									if commandId and not activeStates.BGSI_Lite_DashboardHandledCommands[commandId] then
										activeStates.BGSI_Lite_DashboardHandledCommands[commandId] = true
										if Config.safeMode == true and dashboardCommand.type ~= "apply-config"
											and (activeStates.BGSI_Lite_AutomationPauseDepth or 0) == 0 then
											table.insert(pendingDashboardCommandResults, {
												id = commandId,
												success = false,
												error = "Safe Mode is enabled",
											})
											continue
										end
										local commandSucceeded = false
										local commandError = "Unsupported command"
										local commandDeferred = false
										if
											dashboardCommand.type == "delete-pet"
											and tostring(dashboardCommand.petId or "") ~= ""
										then
											local commandPetIds = {}
											for _, commandPetId in
												ipairs(
													type(dashboardCommand.petIds) == "table" and dashboardCommand.petIds
														or { dashboardCommand.petId }
												)
											do
												commandPetId = tostring(commandPetId or "")
												if commandPetId ~= "" then
													table.insert(commandPetIds, commandPetId)
												end
											end
											local commandQuantity = math.max(
												1,
												math.floor(tonumber(dashboardCommand.quantity) or #commandPetIds)
											)
											commandSucceeded, commandError = pcall(function()
												local commandPetIdSet = {}
												for _, commandPetId in ipairs(commandPetIds) do
													commandPetIdSet[commandPetId] = true
												end
												-- The dashboard only knows a few ids per stack, so add every pet in
												-- the same stack (same name and Shiny/Mythic/XL/Super flags).
												pcall(function()
													local playerData = profileStore:IsReady() and profileStore:Get() or nil
													local pets = playerData and playerData.Pets or {}
													local template
													for _, inventoryPet in ipairs(pets) do
														if commandPetIdSet[tostring(inventoryPet.Id or "")] then
															template = inventoryPet
															break
														end
													end
													if not template then
														return
													end
													for _, inventoryPet in ipairs(pets) do
														if
															inventoryPet.Name == template.Name
															and (inventoryPet.Shiny == true) == (template.Shiny == true)
															and (inventoryPet.Mythic == true) == (template.Mythic == true)
															and (inventoryPet.XL == true) == (template.XL == true)
															and (inventoryPet.Super == true) == (template.Super == true)
														then
															local inventoryPetId = tostring(inventoryPet.Id or "")
															if inventoryPetId ~= "" then
																commandPetIdSet[inventoryPetId] = true
															end
														end
													end
												end)
												local function getCommandPetAmount()
													local amount = 0
													local playerData = profileStore:IsReady() and profileStore:Get()
														or nil
													for _, inventoryPet in ipairs(playerData and playerData.Pets or {}) do
														if commandPetIdSet[tostring(inventoryPet.Id or "")] then
															amount = amount
																+ math.max(
																	1,
																	math.floor(
																		tonumber(
																			inventoryPet.Amount or inventoryPet.Count
																		) or 1
																	)
																)
														end
													end
													return amount
												end
												local function getCommandPet(petId)
													local playerData = profileStore:IsReady() and profileStore:Get()
														or nil
													for _, inventoryPet in ipairs(playerData and playerData.Pets or {}) do
														if tostring(inventoryPet.Id or "") == petId then
															return inventoryPet, playerData
														end
													end
													return nil, playerData
												end
												local function isCommandPetEquipped(playerData, petId)
													local equippedTeam = playerData
														and playerData.Teams
														and playerData.Teams[playerData.TeamEquipped]
													for _, equippedPetId in
														ipairs(equippedTeam and equippedTeam.Pets or {})
													do
														if tostring(equippedPetId) == petId then
															return true
														end
													end
													return false
												end
												local previousAmount = getCommandPetAmount()
												if previousAmount <= 0 then
													error("The selected pet is no longer in the inventory")
												end
												local targetAmount = math.min(commandQuantity, previousAmount)
												local deletedAmount = 0
												while deletedAmount < targetAmount do
													local playerData = profileStore:IsReady() and profileStore:Get()
														or nil
													local nextPetId
													for _, inventoryPet in ipairs(playerData and playerData.Pets or {}) do
														local inventoryPetId = tostring(inventoryPet.Id or "")
														if commandPetIdSet[inventoryPetId] then
															nextPetId = inventoryPetId
															break
														end
													end
													if not nextPetId then
														error("The selected pet stack changed before deletion finished")
													end

													local selectedPet, playerData = getCommandPet(nextPetId)
													if
														selectedPet
														and (selectedPet.Locked == true or selectedPet.IsLocked == true)
													then
														error("Unlock pet " .. nextPetId .. " before deleting it")
													end
													if isCommandPetEquipped(playerData, nextPetId) then
														remoteEvent:FireServer("UnequipPet", nextPetId)
														local unequipDeadline = tick() + 5
														repeat
															task.wait(0.1)
															local _, updatedPlayerData = getCommandPet(nextPetId)
															if
																not isCommandPetEquipped(updatedPlayerData, nextPetId)
															then
																break
															end
														until tick() >= unequipDeadline
														local _, updatedPlayerData = getCommandPet(nextPetId)
														if isCommandPetEquipped(updatedPlayerData, nextPetId) then
															error("The game did not unequip pet " .. nextPetId)
														end
													end

													local amountBeforeDelete = getCommandPetAmount()
													local amountAfterDelete = amountBeforeDelete
													-- Three arguments, as the game sends them: the 36-character
													-- pet id, how many copies to delete, and whether the pet came
													-- from a team. Sending only the id left the server with no
													-- amount, so nothing was ever deleted.
													local deleteId = string.sub(tostring(nextPetId), 1, 36)
													local deleteAmount =
														math.max(1, math.min(amountBeforeDelete, targetAmount - deletedAmount))
													for deleteAttempt = 1, 3 do
														remoteEvent:FireServer("DeletePet", deleteId, deleteAmount, false)
														local deleteDeadline = tick() + 4
														repeat
															task.wait(0.1)
															amountAfterDelete = getCommandPetAmount()
														until amountAfterDelete < amountBeforeDelete
															or tick() >= deleteDeadline
														if amountAfterDelete < amountBeforeDelete then
															break
														end
														if deleteAttempt < 3 then
															task.wait(0.5)
														end
													end

													if amountAfterDelete >= amountBeforeDelete then
														error("The game did not delete pet " .. nextPetId)
													end
													deletedAmount = deletedAmount
														+ amountBeforeDelete
														- amountAfterDelete
												end
											end)
											if commandSucceeded then
												commandError = nil
												lastInventorySync = 0
											end
										elseif dashboardCommand.type == "equip-pets" then
											commandSucceeded, commandError = pcall(activeStates.BGSI_Lite_EquipPetsCommand, dashboardCommand)
											if commandSucceeded then
												commandError = nil
												lastInventorySync = 0
											end
										elseif
											dashboardCommand.type == "use-item"
											and tostring(dashboardCommand.itemName or "") ~= ""
										then
											-- Runs on the item worker so this loop keeps beating; the worker
											-- reports the result itself.
											activeStates.BGSI_Lite_QueueDashboardItem(dashboardCommand)
											commandSucceeded = true
											commandError = nil
											commandDeferred = true
										elseif dashboardCommand.type == "view-player" then
											commandSucceeded, commandError = pcall(function()
												local snapshot = activeStates.BGSI_Lite_ViewPlayerInventory(dashboardCommand.targetUserId)
												table.insert(activeStates.BGSI_Lite_PendingViewedPlayers, snapshot)
												while #activeStates.BGSI_Lite_PendingViewedPlayers > 3 do
													table.remove(activeStates.BGSI_Lite_PendingViewedPlayers, 1)
												end
											end)
										elseif
											dashboardCommand.type == "rift-action"
											and tostring(dashboardCommand.riftId or "") ~= ""
										then
											commandSucceeded, commandError = pcall(function()
												local riftId = tostring(dashboardCommand.riftId)
												local renderedFolder = Workspace:FindFirstChild("Rendered")
												local riftsFolder = renderedFolder and renderedFolder:FindFirstChild("Rifts")
												local riftModel = riftsFolder and riftsFolder:FindFirstChild(riftId)
												local riftInfo = type(riftData) == "table" and riftData[riftId] or nil
												local riftType = riftModel
														and tostring(
															riftModel:GetAttribute("Type")
																or (riftInfo and riftInfo.Type)
																or ""
														)
													or ""
												local despawnAt = riftModel and tonumber(riftModel:GetAttribute("DespawnAt"))
												if not riftModel or not despawnAt or despawnAt <= getCurrentTimestamp() then
													error("The selected rift is no longer active")
												end
												if dashboardCommand.action == "hatch" and riftType == "Egg" then
													Config.selectedRiftEgg = riftId
													Config.autoRiftEgg = true
													activeStates.BGSI_Lite_RiftEggActive = true
													saveConfig()
												else
													local riftTarget =
														activeStates.BGSI_Lite_GetRiftTargetCFrame(riftModel)
													if not riftTarget or not teleportToCFrame(riftTarget + Vector3.new(0, 3, 0)) then
														error("The rift cannot be reached right now")
													end
													task.wait(0.25)
													if dashboardCommand.action == "collect" and riftType == "Chest" then
														remoteEvent:FireServer("UnlockRiftChest", riftId, false)
													elseif dashboardCommand.action == "collect" and riftType == "Gift" then
														remoteEvent:FireServer("ClaimRiftGift", riftId)
													elseif dashboardCommand.action == "sell" and riftType == "Sell" then
														activeStates.BGSI_Lite_SellBubble()
													end
												end
											end)
											if commandSucceeded then
												commandError = nil
											end
										elseif
											dashboardCommand.type == "apply-config"
											and type(dashboardCommand.config) == "table"
										then
											commandSucceeded, commandError = pcall(function()
												local appliedConfigCount = 0
												for configKey, configValue in pairs(dashboardCommand.config) do
													if
														dashboardConfigKeySet[configKey]
														and configKey ~= "safeMode"
														and type(configValue) == type(defaultConfig[configKey] == nil and Config[configKey] or defaultConfig[configKey])
													then
														if
															Config.safeMode == true
															and type(Config.safeModeSavedConfig) == "table"
														then
															Config.safeModeSavedConfig[configKey] = configValue
														else
															Config[configKey] = configValue
														end
														appliedConfigCount = appliedConfigCount + 1
													end
												end
												-- Remembered across rejoins so the fleet Leader's older
												-- settings can't undo what the dashboard just set.
												activeStates.BGSI_Lite_DashboardAppliedAt = tick()
												pcall(function()
													if writefile then
														writefile("larplite_dashboard_applied_" .. tostring(LocalPlayer.UserId) .. ".txt", tostring(activeStates.BGSI_Lite_DashboardAppliedAt))
													end
												end)
												if type(dashboardCommand.config.safeMode) == "boolean" then
													activeStates.BGSI_Lite_SetSafeMode(dashboardCommand.config.safeMode)
													appliedConfigCount = appliedConfigCount + 1
												else
													saveConfig()
												end
											activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
											activeStates.BGSI_Lite_LastAutoEnchantTeamAttempt = 0
											activeStates.BGSI_Lite_AutoEnchantBlockedUntil = 0
											clearDisabledPriorityStates()
											_G.BGSI_CHUNK_RENDER_DISTANCE = Config.chunkerRenderDistance
											pcall(function()
												RunService:Set3dRenderingEnabled(Config.safeMode == true or not Config.disableRendering)
											end)
											activeStates.BGSI_Lite_ApplyPerformanceSettings()
											pcall(installChunkerRenderDistanceHook)
											pcall(refreshChunkerAroundPlayer)
											print(
													"["
														.. LocalPlayer.Name
														.. "] Dashboard config applied = "
														.. tostring(appliedConfigCount)
														.. " setting(s)"
												)
											end)
											if commandSucceeded then
												commandError = nil
											end
										elseif dashboardCommand.type == "reload-script" then
											commandSucceeded, commandError = pcall(function()
												local requestedVersion = tostring(
													dashboardCommand.version or dashboardCommand.targetVersion or ""
												)
												local scriptSource
												local downloadedVersion
												for reloadAttempt = 1, 4 do
													local reloadNonce = table.concat({
														tostring(os.time()),
														tostring(math.random(100000, 999999)),
														tostring(reloadAttempt),
														requestedVersion,
													}, "-")
													local sourceReference = "main"
													-- The dashboard sends the exact commit for the version it wants; that
													-- needs no GitHub API call and is never served stale by the cache.
													local commandRevision = tostring(dashboardCommand.sourceRevision or "")
													if commandRevision:match("^%x+$") and #commandRevision >= 7 then
														sourceReference = commandRevision
													else
													pcall(function()
														local commitMetadata = HttpService:JSONDecode(game:HttpGet(
															"https://api.github.com/repos/nf4z/larp/commits/main?reload="
																.. HttpService:UrlEncode(reloadNonce),
															true
														))
														local commitSha = type(commitMetadata) == "table"
																and tostring(commitMetadata.sha or "")
															or ""
														if commitSha:match("^[%da-fA-F]+$") then
															sourceReference = commitSha
														end
													end)
													end
													scriptSource = game:HttpGet(
														"https://raw.githubusercontent.com/nf4z/larp/"
															.. sourceReference
															.. "/larp?reload="
															.. HttpService:UrlEncode(reloadNonce),
														true
													)
													downloadedVersion = scriptSource:match(
														'BGSI_Lite_ScriptVersion%s*=%s*"([^"]+)"'
													)
													if
														downloadedVersion
														and (requestedVersion == "" or downloadedVersion == requestedVersion)
													then
														break
													end
													if reloadAttempt < 4 then
														task.wait(reloadAttempt)
													end
												end
												if not downloadedVersion then
													error("The downloaded script has no version marker")
												end
												if requestedVersion ~= "" and downloadedVersion ~= requestedVersion then
													error(
														"GitHub returned version "
															.. downloadedVersion
															.. " while "
															.. requestedVersion
															.. " was requested"
													)
												end
												local compiledScript, compileError = loadstring(scriptSource)
												if type(compiledScript) ~= "function" then
													error(compileError or "The latest script could not be compiled")
												end
												activeStates.BGSI_Lite_PendingReloadConfirmation = {
													id = commandId,
													version = downloadedVersion,
												}
												commandDeferred = true
												print(
													"["
														.. LocalPlayer.Name
														.. "] Loading script version "
														.. downloadedVersion
												)
												task.defer(compiledScript)
											end)
											if not commandSucceeded then
												activeStates.BGSI_Lite_PendingReloadConfirmation = nil
												commandDeferred = false
											else
												commandError = nil
											end
										elseif dashboardCommand.type == "rejoin" then
											local rejoinPlaceId = tonumber(dashboardCommand.placeId) or game.PlaceId
											local rejoinJobId = tostring(dashboardCommand.jobId or game.JobId)
											if tostring(game.PrivateServerId or "") ~= "" then
												commandSucceeded = false
												commandError = "Private server rejoin blocked. Dashboard config was already applied live."
											else
												commandSucceeded = true
												commandError = nil
												task.delay(7, function()
													if isCurrentRun() then
														TeleportService:TeleportToPlaceInstance(
															rejoinPlaceId,
															rejoinJobId,
															LocalPlayer
														)
													end
												end)
											end
										elseif dashboardCommand.type == "join-server" then
											if Config.autoHopLuckEgg ~= true then
												activeStates.BGSI_Lite_DashboardJoinTarget = nil
												commandError = "Server hop for 4x egg is disabled"
											else
												local targetPlaceId = tonumber(dashboardCommand.placeId) or game.PlaceId
												local targetJobId = tostring(dashboardCommand.jobId or "")
												local currentLuckEggName = activeStates.BGSI_Lite_LuckEggName
												if activeStates.BGSI_Lite_FindLuckEggName then
													pcall(function()
														currentLuckEggName = activeStates.BGSI_Lite_FindLuckEggName()
															or currentLuckEggName
													end)
												end
												local alreadyAtLuckEgg = activeStates.BGSI_Lite_LuckEggActive == true
													or (
														string.find(
															string.lower(tostring(currentLuckEggName or "")),
															"4x luck",
															1,
															true
														) ~= nil
													)
												if alreadyAtLuckEgg then
													activeStates.BGSI_Lite_DashboardJoinTarget = nil
													commandSucceeded = true
													commandError = nil
													print(
														"["
															.. LocalPlayer.Name
															.. "] Already at "
															.. tostring(currentLuckEggName or "4x Luck Egg")
															.. ". Ignoring fleet move request."
													)
												elseif targetJobId == "" then
													commandError = "Missing target JobId"
												elseif targetJobId == tostring(game.JobId) then
													activeStates.BGSI_Lite_DashboardJoinTarget = nil
													commandSucceeded = true
													commandError = nil
													print(
														"["
															.. LocalPlayer.Name
															.. "] Joined shared 4x egg server = "
															.. targetJobId
													)
												else
													commandDeferred = true
													activeStates.BGSI_Lite_DashboardJoinTarget = targetJobId
													print(
														"["
															.. LocalPlayer.Name
															.. "] Fleet 4x egg found = "
															.. tostring(dashboardCommand.eggName or "4x Luck Egg")
													)
													print(
														"["
															.. LocalPlayer.Name
															.. "] Joining fleet server JobId = "
															.. targetJobId
													)
													local sourceJobId = tostring(game.JobId)
													local joinAttemptFinished = false
													task.delay(1, function()
														if not isCurrentRun() then
															return
														end
														local teleportOk, teleportError = pcall(function()
															TeleportService:TeleportToPlaceInstance(
																targetPlaceId,
																targetJobId,
																LocalPlayer
															)
														end)
														if not teleportOk and not joinAttemptFinished then
															joinAttemptFinished = true
															activeStates.BGSI_Lite_DashboardJoinTarget = nil
															table.insert(pendingDashboardCommandResults, {
																id = commandId,
																success = false,
																error = tostring(teleportError),
															})
														end
													end)
													task.delay(15, function()
														if
															isCurrentRun()
															and not joinAttemptFinished
															and tostring(game.JobId) == sourceJobId
														then
															joinAttemptFinished = true
															activeStates.BGSI_Lite_DashboardJoinTarget = nil
															table.insert(pendingDashboardCommandResults, {
																id = commandId,
																success = false,
																error = "Fleet server was full or teleport timed out",
															})
															print(
																"["
																	.. LocalPlayer.Name
																	.. "] Fleet server join timed out. Continuing 4x egg search."
															)
														end
													end)
												end
											end
										end
										if not commandDeferred then
											table.insert(pendingDashboardCommandResults, {
												id = commandId,
												success = commandSucceeded,
												error = commandError and tostring(commandError) or nil,
											})
										end
									end
								end
								if #pendingDashboardCommandResults > 0 then
									dashboardSyncDelay = 1
								end
							else
								-- A 401 from the dashboard itself means the connection key is
								-- wrong. A 401 from the host in front of it means the request
								-- never arrived, which looks identical from here unless the
								-- body is read - so name the common cases instead of printing
								-- a status code that sends people hunting for the wrong thing.
								local failureHint
								local lowerBody = string.lower(tostring(responseBody or ""))
								if string.find(lowerBody, "vercel_auth_enabled", 1, true)
									or string.find(lowerBody, "protected deployment", 1, true)
								then
									failureHint = "This dashboard URL is behind Vercel Deployment Protection, so the"
										.. " request never reaches the dashboard. Turn Vercel Authentication off for"
										.. " the project, or point the dashboard endpoint at the production domain."
								elseif string.find(lowerBody, "password_enabled\":true", 1, true) then
									failureHint = "This dashboard URL is password protected by its host, so the request"
										.. " never reaches the dashboard."
								elseif statusCode == 401 or statusCode == 403 then
									failureHint = "The dashboard rejected the connection key. Generate a new key on the"
										.. " dashboard and paste it into the script config."
								elseif statusCode == 404 then
									failureHint = "Nothing is listening at this dashboard URL. Check the endpoint in the"
										.. " script config."
								end
								if tick() - dashboardFailureLogAt >= 10 then
									print(
										"["
											.. LocalPlayer.Name
											.. "] Account Dashboard sync failed. Status = "
											.. tostring(statusCode or response)
											.. ", Body = "
											.. string.sub(responseBody, 1, 200)
									)
									if failureHint then
										print("[" .. LocalPlayer.Name .. "] " .. failureHint)
									end
									dashboardFailureLogAt = tick()
								end
								dashboardConnected = false
								-- Back off exponentially with jitter so a dashboard outage is not
								-- hammered by every account in lockstep, and recovers within a
								-- minute once it is back. 413 just drops the inventory snapshot.
								dashboardFailureStreak += 1
								if statusCode == 413 then
									dashboardInventoryEnabled = false
									dashboardSyncDelay = 5
								else
									local ceiling = (statusCode == 401 or statusCode == 403 or statusCode == 404) and 60 or 30
									dashboardSyncDelay = math.min(ceiling, 3 * 2 ^ math.min(dashboardFailureStreak - 1, 5))
										* (0.75 + math.random() * 0.5)
								end
								if includeInventory then
									lastInventorySync = tick() - 105
									lastInventorySignature = nil
								end
								if payload.playerDetails then
									activeStates.BGSI_Lite_DashboardPlayerDetailsSync = tick() - 45
									activeStates.BGSI_Lite_DashboardPlayerDetailsSignature = nil
									activeStates.BGSI_Lite_DashboardConfigOptionsSent = nil
									activeStates.BGSI_Lite_DashboardPlayerDetailsFullAt = nil
								end
							end
						else
							dashboardConnected = nil
							lastDashboardState = nil
							dashboardSyncDelay = 1
						end
					end
				end)
				if not dashboardWorkerOk then
					dashboardConnected = false
					dashboardSyncDelay = math.min(30, math.max(3, dashboardSyncDelay * 2))
					if tick() - dashboardFailureLogAt >= 10 then
						print(
							"["
								.. LocalPlayer.Name
								.. "] Account Dashboard worker recovered from an error: "
								.. tostring(dashboardWorkerError)
						)
						dashboardFailureLogAt = tick()
					end
					task.wait(2)
				end
			end
		end)
	end)
	-- Removed: this used to auto-fire EquipBestPets in the background. The script no longer
	-- equips or unequips pets on its own for any reason.
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoUpgradeMastery and 1 or 0.85)
			if Config.autoUpgradeMastery then
				local upgradeOk, upgraded = pcall(activeStates.BGSI_Lite_TryUpgradeMastery)
				if not upgradeOk or not upgraded then
					task.wait(5)
				end
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoClaimPrizes and 5 or 0.85)
			if Config.autoClaimPrizes then
				pcall(claimAvailablePrizes)
				pcall(activeStates.BGSI_Lite_ClaimIndexRewards)
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoPowerOrbEquipped and 0.4 or 0.85)
			if Config.autoPowerOrbEquipped then
				local scriptStateAR = getSelectedChestName()
				local scriptStateRE = scriptStateAR
					and scriptStateAR.Teams
					and scriptStateAR.TeamEquipped
					and scriptStateAR.Teams[scriptStateAR.TeamEquipped]
				local scriptStateOC = scriptStateRE and scriptStateRE.Pets
				if type(scriptStateOC) == "table" then
					for loopSlotDP, scriptStateIB in ipairs(scriptStateOC) do
						if not Config.autoPowerOrbEquipped then
							break
						end
						if scriptStateIB and scriptStateIB ~= "" then
							pcall(function()
								remoteEvent:FireServer("UsePowerOrb", scriptStateIB)
							end)
							task.wait(0.08)
						end
					end
				end
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoCollectCoins and 2 or 0.85)
			if Config.autoCollectCoins then
				pcall(installPickupRangeHook)
				pcall(function()
					remoteEvent:FireServer("UseGoldenOrb")
				end)
				if type(activeStates.BGSI_Lite_CollectVisibleRenderedPickups) == "function" then
					pcall(activeStates.BGSI_Lite_CollectVisibleRenderedPickups, 12, false)
				end
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoBubble and 0.01 or 0.85)
			if Config.autoBubble then
				activeStates.BGSI_Lite_BlowBubble()
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoSell and 0.05 or 0.85)
			if Config.autoSell then
				local bubbleState = activeStates.BGSI_Lite_GetBubbleState()
				if
					bubbleState
					and bubbleState.Amount > 0
					and (
						(
							not bubbleState.Infinite
							and bubbleState.Storage > 0
							and bubbleState.Amount + math.max(1, bubbleState.Power) >= bubbleState.Storage
						)
						or (
							bubbleState.Infinite
							and Config.autoSell
							and tick() - (tonumber(activeStates.BGSI_Lite_LastBubbleSellAt) or 0) >= 2
						)
					)
				then
					activeStates.BGSI_Lite_SellBubble()
				end
			end
		end
	end)
	task.spawn(function()
		while isCurrentRun() do
			task.wait(Config.autoUseFragments and 1 or 0.85)
			if Config.autoUseFragments then
				for _, fragmentType in ipairs(fragmentTypes) do
					if not Config.autoUseFragments then
						break
					end
					while Config.autoUseFragments do
						if not useFragment(fragmentType) then
							break
						end
						task.wait(0.1)
					end
				end
			end
		end
	end)
	-- Mystery Box / Gift opening.
	--
	-- UseGift only tells the server to spawn the physical drop(s) - it never grants the
	-- reward by itself. The visible player flow is: hit the drop 8 times, which then calls
	-- the Gift wrapper's own :Collect() method, which is what actually fires
	-- Remote:FireServer("ClaimGift", ...) - the real grant. Reading the Gift class itself
	-- (confirmed from the game's own decompiled source) shows :Collect() has no hit-count
	-- check at all; the 8-hit requirement lives entirely in :Hit(), which only calls
	-- :Collect() once its own counter reaches 8. :Collect() only checks that the drop's
	-- spawn-in animation has finished (Animating == false, ~0.5s after it appears) and
	-- never checks the player's position. So calling :Collect() directly, the moment the
	-- drop is done animating, claims it instantly with no hitting and no need to be near it.
	activeStates.BGSI_Lite_GetPhysicalItemModule = function()
		if type(activeStates.BGSI_Lite_PhysicalItemModule) ~= "table" then
			pcall(function()
				activeStates.BGSI_Lite_PhysicalItemModule = require(ReplicatedStorage.Client.Effects.PhysicalItem)
			end)
		end
		return activeStates.BGSI_Lite_PhysicalItemModule
	end

	-- Instantly collects every currently-loaded gift drop as soon as it's done spawning in,
	-- with no hitting and no teleporting. Returns true if at least one drop was collected.
	activeStates.BGSI_Lite_OpenSpawnedGifts = function(deadlineSeconds)
		local physicalItem = activeStates.BGSI_Lite_GetPhysicalItemModule()
		if type(physicalItem) ~= "table" or type(physicalItem.GetActiveGifts) ~= "function" then
			return false
		end
		local deadline = tick() + (tonumber(deadlineSeconds) or 15)
		local collectedAnyEver = false
		local triedGiftInstances = {}
		while tick() < deadline and isCurrentRun() do
			local activeCount = 0
			pcall(function()
				activeCount = physicalItem:GetActiveObjects("Gift")
			end)
			if activeCount <= 0 then
				break
			end
			local activeGifts
			local getOk = pcall(function()
				activeGifts = physicalItem:GetActiveGifts()
			end)
			if getOk and type(activeGifts) == "table" then
				for physicalInstance, giftWrapper in pairs(activeGifts) do
					if
						type(giftWrapper) == "table"
						and giftWrapper.Animating ~= true
						and not triedGiftInstances[physicalInstance]
					then
						triedGiftInstances[physicalInstance] = true
						collectedAnyEver = true
						-- Collect() blocks on its own squash/explode tweens for roughly half a
						-- second internally (confirmed from the decompiled Gift class). Calling
						-- it in a loop without spawning each call lets every prior drop's wait
						-- serialize the next one, which is what made a whole batch collect
						-- visibly one at a time. Spawning each call lets every ready drop's
						-- ClaimGift fire in the same instant instead of queued behind the last.
						task.spawn(function()
							pcall(function()
								giftWrapper:Collect()
							end)
						end)
					end
				end
			end
			task.wait(0.1)
		end
		return collectedAnyEver
	end

	-- Concurrent batch consumer: fires a Powerup-consuming remote (UseGift,
	-- HatchPowerupEgg, ...) from several worker coroutines at once instead of one call,
	-- wait, check, repeat. Confirmed straight from the game's own Constants table
	-- (v1.MaxSpawnableLimit = 50) that UseGift's real per-call cap is 50, not the 10 this
	-- script used to assume - and neither UseGift nor HatchPowerupEgg carry any
	-- server-side cooldown attribute the way world HatchEgg's NextEggOpenAt does, so
	-- nothing actually stops several batches from being in flight together. The only
	-- thing that was limiting speed before was firing them one at a time.
	--
	-- lastObservedOwned/reconcileObserved is the concurrency-safety mechanism: Luau
	-- coroutines only yield at task.wait, so any stretch of code with no task.wait in it
	-- runs atomically relative to every other worker. reconcileObserved reads the live
	-- owned amount and, if it dropped since the last time ANYONE observed it, claims the
	-- whole drop for totalConsumed and rebases the baseline - all without yielding - so
	-- whichever worker notices a drop first claims it and the next worker to check sees
	-- the already-updated baseline and claims nothing extra. That rules out two workers
	-- double-crediting the same server-side consumption. pendingClaimed works the same
	-- way to stop two workers claiming the same not-yet-consumed units for their batches.
	activeStates.BGSI_Lite_ConcurrentConsumeItem = function(options)
		local remoteName = options.remoteName
		local itemName = options.itemName
		local perCallCap = math.max(1, math.floor(tonumber(options.perCallCap) or 12))
		local concurrency = math.max(1, math.floor(tonumber(options.concurrency) or 4))
		local targetTotal = math.max(1, math.floor(tonumber(options.targetTotal) or perCallCap))
		local shouldContinue = type(options.shouldContinue) == "function" and options.shouldContinue
			or function()
				return true
			end
		local onBatchConfirmed = options.onBatchConfirmed
		local giftItem = { Type = "Powerup", Name = itemName }
		if activeStates.BGSI_Lite_UseItemViaInventory and shouldContinue() then
			local viaUsed = activeStates.BGSI_Lite_UseItemViaInventory(giftItem, targetTotal)
			if viaUsed > 0 then
				if type(onBatchConfirmed) == "function" then pcall(onBatchConfirmed, viaUsed) end
				return viaUsed
			end
		end

		local function getOwned()
			local ownedAmount = 0
			pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				local amount = itemUtil:GetOwnedAmount(playerData, giftItem)
				ownedAmount = math.max(0, math.floor(tonumber(amount) or 0))
			end)
			return ownedAmount
		end

		local lastObservedOwned = getOwned()
		local totalConsumed = 0
		local pendingClaimed = 0
		local activeWorkers = 0

		local function reconcileObserved()
			local current = getOwned()
			if current < lastObservedOwned then
				local delta = lastObservedOwned - current
				lastObservedOwned = current
				totalConsumed += delta
				if type(onBatchConfirmed) == "function" then
					pcall(onBatchConfirmed, delta)
				end
			end
			return current
		end

		local function worker()
			activeWorkers += 1
			while totalConsumed < targetTotal and shouldContinue() do
				local ownedAmount = reconcileObserved()
				local available = ownedAmount - pendingClaimed
				local remainingTarget = targetTotal - totalConsumed - pendingClaimed
				local batchAmount = math.min(perCallCap, remainingTarget, available)
				if batchAmount <= 0 then
					break
				end
				pendingClaimed += batchAmount
				pcall(activeStates.BGSI_Lite_FireGameRemote, remoteName, itemName, batchAmount)
				local waitDeadline = tick() + 3
				local sawDrop = false
				repeat
					task.wait(0.1)
					local before = lastObservedOwned
					reconcileObserved()
					if lastObservedOwned < before then
						sawDrop = true
					end
				until sawDrop or tick() >= waitDeadline or not shouldContinue()
				pendingClaimed = math.max(0, pendingClaimed - batchAmount)
				if not sawDrop then
					task.wait(0.2)
				end
			end
			activeWorkers -= 1
		end

		for _ = 1, concurrency do
			task.spawn(worker)
		end

		local overallDeadline = tick() + 60
		while activeWorkers > 0 and tick() < overallDeadline and shouldContinue() do
			task.wait(0.1)
		end
		reconcileObserved()
		return totalConsumed
	end

	activeStates.BGSI_Lite_GetSelectedMysteryBoxes = function()
		local selectedBoxes = getSelectedValues(
			type(Config.selectedMysteryBoxes) == "table" and Config.selectedMysteryBoxes or {}
		)
		if #selectedBoxes == 0 and type(Config.selectedMysteryBox) == "string" and Config.selectedMysteryBox ~= "" then
			selectedBoxes = { Config.selectedMysteryBox }
		end
		return selectedBoxes
	end
	activeStates.BGSI_Lite_IsMysteryBoxSelected = function(boxName)
		return table.find(activeStates.BGSI_Lite_GetSelectedMysteryBoxes(), boxName) ~= nil
	end
	-- Takes turns between the selected boxes you actually own. Plain Mystery Boxes are
	-- left alone while Auto Condense can still turn them into Condensed ones, so the two
	-- features never race for the same boxes.
	activeStates.BGSI_Lite_PickNextMysteryBox = function()
		local selectedBoxes = activeStates.BGSI_Lite_GetSelectedMysteryBoxes()
		if #selectedBoxes == 0 then
			return nil
		end
		for _ = 1, #selectedBoxes do
			activeStates.BGSI_Lite_MysteryBoxRotation = (tonumber(activeStates.BGSI_Lite_MysteryBoxRotation) or 0)
					% #selectedBoxes
				+ 1
			local candidate = selectedBoxes[activeStates.BGSI_Lite_MysteryBoxRotation]
			local owned = 0
			pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				owned = tonumber(itemUtil:GetOwnedAmount(playerData, { Type = "Powerup", Name = candidate })) or 0
			end)
			local heldForCondenser = candidate == "Mystery Box"
				and Config.autoCondenseMysteryBoxes == true
				and type(activeStates.BGSI_Lite_CanCondenseMysteryBoxes) == "function"
				and activeStates.BGSI_Lite_CanCondenseMysteryBoxes()
			if owned > 0 and not heldForCondenser then
				return candidate
			end
		end
		return nil
	end
	task.spawn(function()
		while isCurrentRun() do
			local scriptStateIP = math.clamp(tonumber(Config.autoOpenMysteryDelay) or 0.2, 0.2, 60)
			task.wait(Config.autoOpenMystery and scriptStateIP or 0.85)
			local boxName = Config.autoOpenMystery and activeStates.BGSI_Lite_PickNextMysteryBox() or nil
			if boxName then
				local physicalItem = activeStates.BGSI_Lite_GetPhysicalItemModule()
				local collectorRunning = true
				-- Collecting runs concurrently with the consume workers below instead of
				-- after each batch - since multiple UseGift batches can legitimately be in
				-- flight together now, waiting for one batch's drops to fully clear before
				-- requesting the next would only waste time again.
				task.spawn(function()
					local collectDeadline = tick() + 65
					while collectorRunning and isCurrentRun() and tick() < collectDeadline do
						local activeCount = 0
						if type(physicalItem) == "table" then
							pcall(function()
								activeCount = physicalItem:GetActiveObjects("Gift")
							end)
						end
						if activeCount > 0 then
							activeStates.BGSI_Lite_OpenSpawnedGifts(2)
						end
						task.wait(0.15)
					end
				end)
				activeStates.BGSI_Lite_ConcurrentConsumeItem({
					remoteName = "UseGift",
					itemName = boxName,
					perCallCap = math.max(
						1,
						math.floor(tonumber(sharedConstants and sharedConstants.MaxSpawnableLimit) or 50)
					),
					concurrency = 3,
					targetTotal = 50,
					shouldContinue = function()
						return isCurrentRun()
							and Config.autoOpenMystery
							and activeStates.BGSI_Lite_IsMysteryBoxSelected(boxName)
					end,
				})
				collectorRunning = false
				task.wait(0.2)
				if type(physicalItem) == "table" then
					activeStates.BGSI_Lite_OpenSpawnedGifts(3)
				end
			end
		end
	end)
end
end,
function(...)
do -- built into the gameTab module: core is at its size budget
	-- Out of the egg's currency (e.g. under 2,500 Candycanes for Starlight Egg): keep hatching
	-- the Infinity Egg until the selected egg is affordable again, instead of standing idle.
	-- Auto Refill Currency, when on, farms the currency instead.
	local checkedEgg, checkedAt, checkedResult = nil, 0, nil
	activeStates.BGSI_Lite_HatchableEgg = function(egg)
		if activeStates.BGSI_Lite_Wonderland then egg = activeStates.BGSI_Lite_Wonderland.LiveEgg(egg) end
		if Config.autoCurrencyRefill == true or activeStates.BGSI_Lite_CurrencyRefillActive then return egg end
		if egg ~= checkedEgg or tick() - checkedAt >= 2 then
			checkedEgg, checkedAt = egg, tick()
			checkedResult = egg
			if activeStates.BGSI_Lite_CanAffordEgg(egg) == false and activeStates.BGSI_Lite_CanAffordEgg("Infinity Egg") ~= false then
				checkedResult = "Infinity Egg"
			end
		end
		return checkedResult
	end
end
do -- built into the gameTab module: core is at its size budget
	-- "Hatch X <rarity> Pets" quests need an egg that can drop that rarity. Infinity Egg has
	-- no Common pets, so those quests sat at 0. Prefer the selected egg, then Common Egg.
	local function eggDrops(eggName, rarity)
		local info = type(eggDataModule) == "table" and eggDataModule[eggName] or nil
		local pool = type(info) == "table" and (info.Pool or info.Pets) or nil
		for key, entry in pairs(type(pool) == "table" and pool or {}) do
			local item = type(entry) == "table" and entry.Item or nil
			local name = type(item) == "table" and item.Name
				or type(entry) == "table" and (entry.Pet or entry.Name)
				or (type(entry) == "string" and entry) or (type(key) == "string" and key)
			local petInfo = type(petRarityData) == "table" and petRarityData[name] or nil
			if type(petInfo) == "table" and petInfo.Rarity == rarity then
				return true
			end
		end
		return false
	end
	activeStates.BGSI_Lite_EggForRarity = function(rarity)
		if type(rarity) ~= "string" or rarity == "" then return nil end
		rarity = rarity:sub(1, 1):upper() .. rarity:sub(2):lower()
		if rarity ~= "Common" and rarity ~= "Rare" and rarity ~= "Epic" then return nil end
		local selected = Config.selectedEgg
		if activeStates.BGSI_Lite_IsSpecificEggName(selected) and eggDrops(selected, rarity)
			and activeStates.BGSI_Lite_CanAffordEgg(selected) ~= false then
			return selected
		end
		if eggDrops("Common Egg", rarity) then return "Common Egg" end
		return nil
	end
end
do -- built into the gameTab module: core is at its size budget
local petStatUtil
activeStates.BGSI_Lite_GetPetStats = function(pet)
	if type(pet) ~= "table" or not pet.Name then
		return nil
	end
	local ok, stats = pcall(function()
		petStatUtil = petStatUtil or require(ReplicatedStorage.Shared.Utils.Stats.PetUtil)
		return petStatUtil:GetStats(pet, profileStore:IsReady() and profileStore:Get() or nil)
	end)
	if not ok or type(stats) ~= "table" then
		return nil
	end
	local out, count = {}, 0
	for name, amount in pairs(stats) do
		if type(amount) == "number" and amount == amount and count < 12 then
			out[tostring(name)] = math.floor(amount * 100 + 0.5) / 100
			count += 1
		end
	end
	return count > 0 and out or nil
end
end
do -- built into the gameTab module: core is at its size budget
-- Pet storage cleanup. Deletes extra copies of Legendary-and-below pets, never Secret or
-- rarer, Super, enchanted, locked or levelled pets. Shiny/Mythic/XL Legendaries are kept
-- down to 20 per pet and variant (they filled whole inventories before, because variants
-- were never touched); normal pets keep the "minimum copies" setting. Equipped stacks are
-- trimmed too but always keep at least one copy. While storage is full it runs every 5s.
local VARIANT_KEEP = 20
local T3_KEEP = 50 -- Tier 3 Legendaries are only trimmed above a stack of 50
local RANKS = { Common = 1, Unique = 2, Rare = 3, Epic = 4, Legendary = 5 }
local function cleanupInfo(pet)
	if type(pet) ~= "table" or pet.Super == true or pet.IsSuper == true or pet.SuperLegendary == true then return nil end
	if pet.Locked == true or pet.IsLocked == true or (tonumber(pet.XP) or 0) > 0 then return nil end
	if next(type(pet.Enchants) == "table" and pet.Enchants or (type(pet.Enchantments) == "table" and pet.Enchantments or {})) ~= nil then return nil end
	local petInfo = type(petRarityData) == "table" and petRarityData[pet.Name] or nil
	local rank = RANKS[activeStates.BGSI_Lite_ResolvePetRarity(pet, petInfo)]
	if not rank then return nil end
	if rank == RANKS.Legendary and (type(petInfo) == "table" and tonumber(petInfo.Tier) or 1) >= 3 then
		rank = 6 -- Tier 3: its own group, kept at 50
	end
	local shiny = pet.Shiny == true or pet.IsShiny == true
	local mythic = pet.Mythic == true or pet.IsMythic == true
	local xl = pet.XL == true or pet.IsXL == true
	local variant = (shiny and "S" or "") .. (mythic and "M" or "") .. (xl and "X" or "")
	if variant ~= "" and rank < RANKS.Legendary then return nil end -- variants only for Legendary+
	return rank, variant
end
local function amountOf(pet)
	return pet and math.max(1, math.floor(tonumber(pet.Amount or pet.Count) or 1)) or 0
end
activeStates.BGSI_Lite_CleanupFullPetInventory = function()
	if Config.autoInventoryCleanup ~= true or activeStates.BGSI_Lite_PetInventoryCleanupActive then return false end
	local playerData = profileStore:IsReady() and profileStore:Get() or nil
	if type(playerData) ~= "table" or type(playerData.Pets) ~= "table" then return false end
	local groups = {}
	for _, pet in ipairs(playerData.Pets) do
		local rank, variant = cleanupInfo(pet)
		local petId = rank and tostring(pet.Id or "") or ""
		if petId ~= "" then
			local key = tostring(pet.Name) .. "|" .. variant
			local group = groups[key]
			if not group then
				group = { name = tostring(pet.Name), variant = variant, rank = rank, amount = 0, pets = {},
					keep = rank == 6 and T3_KEEP or (variant ~= "" and VARIANT_KEEP) or 0 }
				groups[key] = group
			end
			local amount = amountOf(pet)
			group.amount += amount
			table.insert(group.pets, { id = petId, amount = amount, equipped = activeStates.BGSI_Lite_IsPetEquipped(playerData, petId) })
		end
	end
	local candidates = {}
	for _, group in pairs(groups) do
		if group.amount > group.keep then
			-- Unequipped stacks first, smallest first; an equipped stack is trimmed last.
			table.sort(group.pets, function(a, b)
				if a.equipped ~= b.equipped then return not a.equipped end
				return a.amount < b.amount
			end)
			table.insert(candidates, group)
		end
	end
	if not candidates[1] then return false end
	table.sort(candidates, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return (a.amount - a.keep) > (b.amount - b.keep)
	end)
	activeStates.BGSI_Lite_BlockedCleanupPets = type(activeStates.BGSI_Lite_BlockedCleanupPets) == "table" and activeStates.BGSI_Lite_BlockedCleanupPets or {}
	for petId, blockedAt in pairs(activeStates.BGSI_Lite_BlockedCleanupPets) do
		if tick() - (tonumber(blockedAt) or 0) >= 60 then activeStates.BGSI_Lite_BlockedCleanupPets[petId] = nil end
	end
	activeStates.BGSI_Lite_PetInventoryCleanupActive = true
	local deleted = 0
	local ok = pcall(function()
		for _, group in ipairs(candidates) do
			local remaining = group.amount
			for _, entry in ipairs(group.pets) do
				if not isCurrentRun() or remaining <= group.keep then break end
				playerData = profileStore:IsReady() and profileStore:Get() or nil
				local livePet = activeStates.BGSI_Lite_FindPetById(playerData, entry.id)
				local before = amountOf(livePet)
				local rank, variant = cleanupInfo(livePet)
				local deletable = math.min(before - (entry.equipped and 1 or 0), remaining - group.keep)
				if livePet and rank and variant == group.variant and livePet.Name == group.name
					and deletable >= 1 and activeStates.BGSI_Lite_BlockedCleanupPets[entry.id] == nil then
					-- DeletePet(36-character id, amount, picked from a team) - as the game sends it.
					local after = before
					for _ = 1, 3 do
						remoteEvent:FireServer("DeletePet", string.sub(entry.id, 1, 36), deletable, false)
						local deadline = tick() + 4
						repeat
							task.wait(0.1)
							after = amountOf(activeStates.BGSI_Lite_FindPetById(profileStore:IsReady() and profileStore:Get() or nil, entry.id))
						until after < before or tick() >= deadline
						if after < before then break end
						task.wait(0.5)
					end
					if after < before then
						deleted += before - after
						remaining -= before - after
					else
						activeStates.BGSI_Lite_BlockedCleanupPets[entry.id] = tick()
					end
				end
			end
		end
	end)
	activeStates.BGSI_Lite_PetInventoryCleanupActive = false
	-- The loop runs this every 20s; while storage is full, every 5s instead.
	local full = activeStates.BGSI_Lite_IsPetInventoryFull(profileStore:IsReady() and profileStore:Get() or nil)
	activeStates.BGSI_Lite_LastPetInventoryCleanup = (ok and not full) and tick() or tick() - 15
	if deleted > 0 then
		activeStates.BGSI_Lite_ActivityDetail = { text = ("Deleted %d extra pets to free storage"):format(deleted), level = "collect", at = tick() }
	end
	return ok and deleted > 0
end
end
do -- built into the gameTab module: core is at its size budget
-- Leaderboards for the site: the game streams every board's top 100 to each client
-- ("LeaderboardUpdate"). Each heartbeat carries this account's ranks; every 5 minutes
-- it also carries the board catalog (periods, reward tiers, rank cutoffs, #1, resets).
local ok = pcall(function()
	local shared = ReplicatedStorage:WaitForChild("Shared", 10)
	local remote = shared.Framework.Network.Remote.RemoteEvent
	local serde = require(shared.Utils.LeaderboardSerde)
	local boardData = require(shared.Data.Leaderboards)
	local constants = require(shared.Constants)
	local items = require(shared.Utils.Stats.ItemUtil)
	local latest, catalogSentAt, requestedAt = nil, -math.huge, -math.huge
	remote.OnClientEvent:Connect(function(action, buffer)
		if action ~= "LeaderboardUpdate" then return end
		local good, decoded = pcall(serde.deserialize, buffer)
		if good and type(decoded) == "table" then latest = decoded end
	end)
	local function request()
		requestedAt = os.clock()
		pcall(function() remote:FireServer("RequestLeaderboardData") end)
	end
	task.delay(8, request)
	local function resetsAt(period, now)
		local info = type(constants.LeaderboardPeriodIntervals) == "table" and constants.LeaderboardPeriodIntervals[period]
		if type(info) ~= "table" or not tonumber(info.Interval) then return 0 end
		local interval, offset = info.Interval, tonumber(info.Offset) or 0
		return ((now + offset) // interval + 1) * interval - offset
	end
	local function reward(item)
		local name = select(2, pcall(items.GetName, items, item))
		local amount = select(2, pcall(items.GetAmount, items, item))
		local icon = activeStates.BGSI_Lite_GetDashboardItemIcon and select(2, pcall(activeStates.BGSI_Lite_GetDashboardItemIcon, item))
		return {
			name = type(name) == "string" and name or tostring(item.Name or item.Type or "Reward"),
			kind = tostring(item.Type or ""),
			amount = tonumber(amount) or tonumber(item.Amount) or 1,
			icon = type(icon) == "table" and icon.imageAssetId or nil,
			shiny = item.Shiny == true, mythic = item.Mythic == true,
		}
	end
	activeStates.BGSI_Lite_AddLeaderboards = function(payload, busy)
		if os.clock() - requestedAt > 240 then request() end
		if type(latest) ~= "table" then return end
		local myId = LocalPlayer.UserId
		local ranks, catalog = {}, {}
		-- The catalog (with each board's top 100) is big, so it skips beats that carry the inventory.
		local wantCatalog = not busy and os.clock() - catalogSentAt > 300
		local now = workspace:GetServerTimeNow()
		for id, periods in pairs(latest) do
			local info = type(boardData.Data) == "table" and boardData.Data[id] or {}
			local board = {id = tostring(id), name = tostring(info.DisplayName or info.Name or id),
				order = tonumber(info.Order) or 99, types = {}}
			for period, entries in pairs(type(periods) == "table" and periods or {}) do
				for rank, entry in ipairs(entries) do
					if tonumber(entry.UserId) == myId then
						table.insert(ranks, {board = tostring(id), type = tostring(period), rank = rank, amount = tonumber(entry.Amount) or 0})
						break
					end
				end
				if wantCatalog and #entries > 0 then
					-- Top 100 as {username, amount, userId}, in rank order.
					local members = {}
					for index = 1, math.min(100, #entries) do
						local entry = entries[index]
						table.insert(members, {tostring(entry.Username or entry.DisplayName or "?"), tonumber(entry.Amount) or 0, tostring(entry.UserId or "")})
					end
					local tiers = {}
					local rewardList = type(info.Rewards) == "table" and info.Rewards[period] or {}
					for _, tier in ipairs(rewardList) do
						if type(tier) == "table" and type(tier.Item) == "table" and #tiers < 8 then
							local entry = reward(tier.Item)
							entry.maxRank = tonumber(tier.MaxRank) or 1
							local last = entries[math.min(entry.maxRank, #entries)]
							entry.cutoff = last and tonumber(last.Amount) or 0
							table.insert(tiers, entry)
						end
					end
					table.insert(board.types, {type = tostring(period), resetsAt = resetsAt(period, now), entries = #entries,
						top = {name = tostring(entries[1].DisplayName or entries[1].Username or "?"), amount = tonumber(entries[1].Amount) or 0},
						rewards = tiers, members = members})
				end
			end
			if #board.types > 0 then table.insert(catalog, board) end
		end
		payload.leaderboardRanks = ranks
		if wantCatalog and #catalog > 0 then
			payload.leaderboards = catalog
			catalogSentAt = os.clock()
		end
	end
end)
if not ok then activeStates.BGSI_Lite_AddLeaderboards = nil end
end
do -- built into the gameTab module: core is at its size budget
local bountyUtil
activeStates.BGSI_Lite_GetSecretBounty = function()
	local ok, bounty = pcall(function()
		bountyUtil = bountyUtil or require(ReplicatedStorage.Shared.Utils.Stats.SecretBountyUtil)
		return bountyUtil:Get()
	end)
	if not ok or type(bounty) ~= "table" or not bounty.Name then return nil end
	local now = workspace:GetServerTimeNow()
	local petInfo = type(petRarityData) == "table" and petRarityData[bounty.Name] or nil
	local assetId = type(activeStates.BGSI_Lite_GetDashboardPetAssetId) == "function"
		and activeStates.BGSI_Lite_GetDashboardPetAssetId({ Name = bounty.Name }, petInfo) or nil
	if not assetId and type(petInfo) == "table" then
		local images = type(petInfo.Images) == "table" and petInfo.Images or {}
		assetId = tostring(images[1] or images.Normal or petInfo.Image or ""):match("%d+")
	end
	local eggInfo = type(eggDataModule) == "table" and eggDataModule[bounty.Egg] or nil
	return {
		name = tostring(bounty.Name),
		chance = tonumber(bounty.Chance),
		egg = tostring(bounty.Egg or ""),
		imageAssetId = assetId,
		eggImageAssetId = type(eggInfo) == "table" and tostring(eggInfo.Image or eggInfo.Icon or ""):match("%d+") or nil,
		endsAt = (math.floor(now / 86400) + 1) * 86400, -- it changes once a day
	}
end
end
end
}
