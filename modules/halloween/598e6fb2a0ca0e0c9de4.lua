-- Generated from larplite.lua; rebuild with tools/build_modules.py.
return {
function(...)
halloweenTab = scriptStateOG:AddTab({
	Title = "Christmas",
	Icon = "gift",
})
end,
function(...)
do
	local christmasTab = halloweenTab
	local function shopApi() return activeStates.BGSI_Lite_ShopApi or {} end
	local savedFile
	-- Saved value of a setting that isn't in defaultConfig (those are dropped on load).
	activeStates.BGSI_Lite_SavedConfigValue = function(key)
		if savedFile == nil then
			savedFile = false
			pcall(function()
				if isfile and isfile(configFile) then savedFile = HttpService:JSONDecode(readfile(configFile)) end
			end)
		end
		return type(savedFile) == "table" and savedFile[key] or nil
	end
	local savedValue = activeStates.BGSI_Lite_SavedConfigValue
	for key, value in pairs({ autoXmasGifts = false, autoXmasPresentRain = false, autoXmasChest = false,
		autoXmasUpgrades = false, autoXmasCandyShop = false, autoXmasGiftShop = false }) do
		if type(Config[key]) ~= "boolean" then
			local saved = savedValue(key)
			Config[key] = type(saved) == "boolean" and saved or value
		end
	end
	if type(Config.xmasFocusSaved) ~= "table" and type(savedValue("xmasFocusSaved")) == "table" then
		Config.xmasFocusSaved = savedValue("xmasFocusSaved")
	end
	local function addToggle(id, key, title, description)
		christmasTab:AddToggle(id, { Title = title, Description = description, Default = Config[key] == true,
			Callback = function(enabled) Config[key] = enabled == true; saveConfig() end })
	end
	christmasTab:AddSection("Christmas Event")
	addToggle("AutoXmasGifts", "autoXmasGifts", "Auto House Gifts", "Visits every cabin the moment it's ready. Pauses hatching and other automation while on, and turns them back on after.")
	addToggle("AutoXmasPresentRain", "autoXmasPresentRain", "Auto Collect Present Rain", "Grabs every falling giftbox during present rain.")
	addToggle("AutoXmasChest", "autoXmasChest", "Auto Christmas Chest", "Opens the Peppermint Chest whenever its cooldown is up.")
	addToggle("AutoXmasUpgrades", "autoXmasUpgrades", "Auto Christmas Upgrades", "Buys Luck, Secret Luck and Infinity Luck upgrades with Gifts.")
	-- Christmas Pass: the game's Challenge Pass (id "xmas", quests bubble-challenge-1..3).
	-- While it works on a quest, normal hatching and other automation pause.
	christmasTab:AddSection("Christmas Pass")
	christmasTab:AddToggle("AutoChallengePassQuests", {
		Title = "Auto Christmas Pass Quests",
		Description = "Does the Christmas Pass quests. Hatching and other automation pause while it works on one.",
		Default = Config.autoChallengePassQuests == true,
		Callback = function(isEnabled)
			Config.autoChallengePassQuests = isEnabled == true
			activeStates.BGSI_Lite_LastQuestAutomationAt = tick()
			if Config.autoChallengePassQuests then
				activeStates.BGSI_Lite_ChallengePassActive = true
				pauseNormalAutomation()
			else
				activeStates.BGSI_Lite_ChallengePassActive = false
				resumeNormalAutomation()
			end
			saveConfig()
		end,
	})
	addToggle("AutoClaimChallengePassRewards", "autoClaimChallengePassRewards", "Auto Claim Christmas Pass", "Claims every unlocked tier whenever one is ready.")
	addToggle("AutoResetChallengePass", "autoResetChallengePass", "Auto Restart Christmas Pass (Gems)", "When all 15 tiers are claimed, restarts the pass with Gems only (never Robux), if you can afford it.")
	christmasTab:AddSection("Christmas Shops")
	addToggle("AutoXmasCandyShop", "autoXmasCandyShop", "Auto Buy Candycane Shop", "Buys what's picked below (everything if nothing is picked).")
	local shopPickers = {}
	local function addShopPicker(id, key, shopName, title)
		if type(Config[key]) ~= "table" then Config[key] = type(savedValue(key)) == "table" and savedValue(key) or {} end
		shopPickers[shopName] = christmasTab:AddDropdown(id, {
			Title = title, Description = "Leave empty to buy everything this shop sells.",
			Values = #Config[key] > 0 and Config[key] or { "(loading items)" }, Default = Config[key], Multi = true, Search = true,
			Callback = function(selected)
				local chosen = {}
				for k, v in pairs(type(selected) == "table" and selected or {}) do
					local name = type(k) == "number" and v or (v == true and k) or nil
					if type(name) == "string" and name:sub(1, 1) ~= "(" then table.insert(chosen, name) end
				end
				table.sort(chosen)
				Config[key] = chosen
				saveConfig()
			end,
		})
	end
	addShopPicker("XmasCandyShopItems", "xmasCandyShopItems", "xmas26-shop", "Candycane Shop Items")
	addToggle("AutoXmasGiftShop", "autoXmasGiftShop", "Auto Buy Christmas Giftshop", "Buys what's picked below (everything if nothing is picked).")
	addShopPicker("XmasGiftShopItems", "xmasGiftShopItems", "xmasgift-shop", "Christmas Giftshop Items")
	task.spawn(function()
		for _ = 1, 60 do
			local api = activeStates.BGSI_Lite_ShopApi
			if api and api.itemNames then
				for shopName, picker in pairs(shopPickers) do
					local names = api.itemNames(shopName)
					if #names > 0 then pcall(fireRemoteEventRepeatedly, picker, names) end
				end
				return
			end
			task.wait(1)
		end
	end)
	local christmasStatus = christmasTab:AddParagraph({ Title = "Christmas Status", Content = "Turn on a feature above." })
	-- Halloween ended: its automation stays off.
	Config.autoTrickOrTreat = false
	Config.autoHalloweenChest = false
	local function setStatus(text)
		pcall(function() christmasStatus:SetDesc(text) end)
		text = tostring(text)
		if not (text:find("^Waiting") or text:find("Safe Mode") or text:find("isn't loaded")) then
			activeStates.BGSI_Lite_ActivityDetail = { text = "Christmas: " .. text, level = "collect", at = tick() }
		end
	end

	local giftReadyAt, giftSkipUntil = {}, {}
	-- Houses visited and Giant Sacks found, counted here (the game keeps neither) and saved
	-- per account. The file used to hold just the house count; that still loads.
	local houseFile = "LarpLiteXmasHouses_" .. tostring(LocalPlayer.UserId) .. ".txt"
	local housesVisited, sacksFound, lastSackAt = 0, 0, 0
	pcall(function()
		if not (isfile and isfile(houseFile)) then return end
		local text = readfile(houseFile)
		local ok, saved = pcall(HttpService.JSONDecode, HttpService, text)
		if ok and type(saved) == "table" then
			housesVisited = tonumber(saved.houses) or 0
			sacksFound = tonumber(saved.found) or 0
			lastSackAt = tonumber(saved.lastSackAt) or 0
		else
			housesVisited = tonumber(text) or 0
		end
	end)
	local function saveHouseFile()
		pcall(writefile, houseFile, HttpService:JSONEncode({ houses = housesVisited, found = sacksFound, lastSackAt = lastSackAt }))
	end
	activeStates.BGSI_Lite_XmasHousesVisited = housesVisited
	-- For the dashboard's Christmas tab. The rate counts the last 30 minutes only: when
	-- farming starts every ready cabin is visited at once, which made the rate look huge.
	local sessionStart, sessionHouses, lastHouseAt = os.time(), 0, 0
	local recentVisits = {}
	local sackCount
	local function updateXmasStatus()
		local data = profileStore:IsReady() and profileStore:Get() or nil
		local now = os.time()
		while recentVisits[1] and now - recentVisits[1] > 1800 do table.remove(recentVisits, 1) end
		local window = math.min(1800, now - sessionStart)
		local status = activeStates.BGSI_Lite_XmasStatus or {}
		status.farming = Config.autoXmasGifts == true
		status.houses = housesVisited
		status.sessionHouses = sessionHouses
		status.sessionSeconds = now - sessionStart
		status.rate = window >= 600 and math.floor(#recentVisits / window * 36000 + 0.5) / 10 or nil
		status.lastHouseAt = lastHouseAt
		status.lastSackAt = lastSackAt
		status.found = sacksFound
		status.sacks = sackCount
		status.gifts = type(data) == "table" and tonumber(data.Gifts) or nil
		status.candycanes = type(data) == "table" and tonumber(data.Candycanes) or nil
		activeStates.BGSI_Lite_XmasStatus = status
	end
	-- Giant Sack o' Angel comes only from cabins. Copies can stack into one entry with an
	-- Amount, so the owned total is summed by name and variant (not tracked by pet id),
	-- checked every couple of seconds; any rise is a new find.
	local SACK_NAME = "Giant Sack o' Angel"
	local sackBaseline
	local function checkSacks()
		local data = profileStore:IsReady() and profileStore:Get() or nil
		if type(data) ~= "table" or type(data.Pets) ~= "table" then return end
		local counts, sample, total = {}, {}, 0
		for _, pet in pairs(data.Pets) do
			if type(pet) == "table" and pet.Name == SACK_NAME then
				local key = (pet.Shiny and "S" or "") .. (pet.Mythic and "M" or "") .. (pet.XL and "X" or "")
				local amount = math.max(1, tonumber(pet.Amount) or 1)
				counts[key] = (counts[key] or 0) + amount
				sample[key] = pet
				total += amount
			end
		end
		sackCount = total
		if sackBaseline then
			for key, count in pairs(counts) do
				local gained = count - (sackBaseline[key] or 0)
				if gained > 0 then
					sacksFound += gained
					lastSackAt = os.time()
					saveHouseFile()
					print(("[larp] %s found %d %s (owns %d)"):format(LocalPlayer.Name, gained, SACK_NAME, count))
					if type(activeStates.BGSI_Lite_SendFoundPetWebhook) == "function" then
						task.spawn(pcall, activeStates.BGSI_Lite_SendFoundPetWebhook, sample[key], "Christmas Cabins",
							"\240\159\143\160 Houses Visited: **" .. tostring(housesVisited) .. "**")
					end
				end
			end
		end
		sackBaseline = counts
		updateXmasStatus()
	end
	task.spawn(function()
		while isCurrentRun() do
			pcall(checkSacks)
			task.wait(2)
		end
	end)
	local giftConnection = remoteEvent.OnClientEvent:Connect(function(action, name, ready)
		if action == "GiveGiftsResult" and name ~= nil then
			giftReadyAt[tostring(name)] = tonumber(ready) or (getCurrentTimestamp() + 60)
			housesVisited += 1
			sessionHouses += 1
			lastHouseAt = os.time()
			table.insert(recentVisits, lastHouseAt)
			activeStates.BGSI_Lite_XmasHousesVisited = housesVisited
			saveHouseFile()
		end
	end)
	local function holdAt(position)
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return false end
		character:PivotTo(CFrame.new(position))
		root.AssemblyLinearVelocity = Vector3.zero
		return true
	end
	-- Stands still for a task (egg teleports and hatching wait), then goes back.
	local function whileAway(task)
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local api = shopApi()
		if not root or (api.claimShopVisit and not api.claimShopVisit()) then return end
		local home = root.CFrame
		activeStates.BGSI_Lite_HoldPosition = true
		if activeStates.BGSI_Lite_PauseHatching then activeStates.BGSI_Lite_PauseHatching(60) end
		local ok, err = pcall(task)
		activeStates.BGSI_Lite_HoldPosition = nil
		activeStates.BGSI_Lite_HatchPauseUntil = 0
		pcall(function() character:PivotTo(home) end)
		if api.closeShopWindow then api.closeShopWindow() end
		if not ok then warn("[larp] Christmas: " .. tostring(err)) end
	end
	local function giftPads()
		local event = Workspace:FindFirstChild("Christmas26")
		local folder = event and event:FindFirstChild("GiveGifts")
		local pads = {}
		for _, pad in ipairs(folder and folder:GetChildren() or {}) do
			local activation = pad:FindFirstChild("Activation")
			local root = activation and activation:FindFirstChild("Root")
			if root then table.insert(pads, { name = pad.Name, root = root }) end
		end
		table.sort(pads, function(a, b) return (tonumber(a.name) or 0) < (tonumber(b.name) or 0) end)
		return pads
	end
	local function padReady(pad)
		if (giftReadyAt[pad.name] or 0) > getCurrentTimestamp() then return false end
		if (giftSkipUntil[pad.name] or 0) > os.clock() then return false end
		local billboard = pad.root:FindFirstChild("BillboardGui")
		local title = billboard and billboard:FindFirstChild("Title")
		return not (title and title:IsA("GuiObject") and not title.Visible)
	end
	-- Stand on the pad and keep asking until the server confirms (or two seconds pass).
	local function giveAt(pad, since)
		local target = pad.root.Position + Vector3.new(0, 3, 0)
		local deadline, lastFire = tick() + 2, 0
		while isCurrentRun() and tick() < deadline do
			if (giftReadyAt[pad.name] or 0) > since then return true end
			if not holdAt(target) then return false end
			if tick() - lastFire >= 0.05 then
				lastFire = tick()
				pcall(remoteEvent.FireServer, remoteEvent, "GiveGifts", pad.name)
			end
			RunService.Heartbeat:Wait()
		end
		return (giftReadyAt[pad.name] or 0) > since
	end
	local function runHouseGifts()
		local due = {}
		for _, pad in ipairs(giftPads()) do
			if padReady(pad) then table.insert(due, pad) end
		end
		if #due == 0 then return nil end
		local given, since = 0, getCurrentTimestamp()
		whileAway(function()
			local todo = due
			for _ = 0, 3 do
				local missed = {}
				for _, pad in ipairs(todo) do
					if (giftReadyAt[pad.name] or 0) <= since and not giveAt(pad, since) then table.insert(missed, pad) end
				end
				task.wait(0.3)
				todo = {}
				for _, pad in ipairs(missed) do
					if (giftReadyAt[pad.name] or 0) <= since then table.insert(todo, pad) end
				end
				if #todo == 0 then break end
			end
		end)
		for _, pad in ipairs(due) do
			if (giftReadyAt[pad.name] or 0) > since then given += 1 else giftSkipUntil[pad.name] = os.clock() + 60 end
		end
		return "Gave gifts at " .. given .. " of " .. #due .. " cabins."
	end
	local function runPresentRain()
		local markers = Workspace:FindFirstChild("Markers")
		markers = markers and markers:FindFirstChild("PresentRain")
		local list = markers and markers:GetChildren() or {}
		if #list == 0 then return nil end
		whileAway(function()
			for _, marker in ipairs(list) do
				if marker.Parent then
					local target = marker:GetAttribute("Target")
					if typeof(target) == "CFrame" then holdAt(target.Position + Vector3.new(0, 3, 0)) end
					for _ = 1, 3 do
						pcall(remoteEvent.FireServer, remoteEvent, "CollectPresentRain", marker.Name)
						task.wait(0.05)
						if not marker.Parent then break end
					end
				end
			end
		end)
		return "Collected present rain (" .. #list .. " giftboxes)."
	end
	local function runChest(playerData)
		local chestName = "Peppermint Chest"
		local cooldowns = type(playerData.Cooldowns) == "table" and playerData.Cooldowns or {}
		if (tonumber(cooldowns[chestName]) or 0) > getCurrentTimestamp() then return nil end
		local rendered = Workspace:FindFirstChild("Rendered")
		local chests = rendered and rendered:FindFirstChild("Chests")
		local chest = chests and chests:FindFirstChild(chestName)
		local opened = false
		whileAway(function()
			if chest then
				local okPivot, pivot = pcall(function() return chest:GetPivot() end)
				if okPivot then holdAt(pivot.Position + Vector3.new(0, 4, 0)); task.wait(1) end
			end
			for _ = 1, 10 do
				pcall(remoteEvent.FireServer, remoteEvent, "ClaimChest", chestName, true)
				task.wait(0.3)
				local data = profileStore:IsReady() and profileStore:Get() or nil
				local now = type(data) == "table" and type(data.Cooldowns) == "table" and tonumber(data.Cooldowns[chestName]) or 0
				if now > getCurrentTimestamp() then opened = true; break end
			end
		end)
		return opened and "Opened the Peppermint Chest." or nil
	end
	local upgradeData
	pcall(function() upgradeData = require(ReplicatedStorage.Shared.Data.Christmas26Upgrades) end)
	local lastUpgradeTry = {}
	local function runUpgrades(playerData)
		if type(upgradeData) ~= "table" or type(playerData.Christmas26Upgrades) ~= "table" then return nil end
		local gifts = tonumber(playerData.Gifts) or 0
		for _, key in ipairs({ "Luck", "SecretLuck", "InfinityLuck" }) do
			local info = upgradeData[key]
			local level = tonumber(playerData.Christmas26Upgrades[key]) or 0
			local nextUpgrade = type(info) == "table" and type(info.Upgrades) == "table" and info.Upgrades[level + 1] or nil
			if nextUpgrade and gifts >= (tonumber(nextUpgrade.Cost) or math.huge)
				and os.clock() - (lastUpgradeTry[key] or 0) >= 5 then
				lastUpgradeTry[key] = os.clock()
				pcall(remoteEvent.FireServer, remoteEvent, "BuyChristmas26Upgrade", key)
				return "Bought " .. tostring(info.Name or key) .. " level " .. (level + 1) .. "."
			end
		end
		return nil
	end
	local lastXmasBuy = {}
	local pickedKeys = { ["xmas26-shop"] = "xmasCandyShopItems", ["xmasgift-shop"] = "xmasGiftShopItems" }
	local function runShop(shopName, label)
		local picked = {}
		for _, name in ipairs(type(Config[pickedKeys[shopName]]) == "table" and Config[pickedKeys[shopName]] or {}) do picked[name] = true end
		local everything = next(picked) == nil
		local playerData = profileStore:IsReady() and profileStore:Get() or nil
		local api = shopApi()
		if type(playerData) ~= "table" or not api.getLiveShopSlots then return nil end
		local bought = 0
		for _, slot in ipairs(api.getLiveShopSlots(shopName, playerData)) do
			local key = shopName .. "|" .. tostring(slot.Slot)
			local product = type(slot.Item) == "table" and slot.Item.Product or nil
			if (everything or (slot.Name and picked[slot.Name]) or (type(product) == "table" and picked[product.Name]))
				and api.shopSlotAffordable(playerData, slot)
				and os.clock() >= (lastXmasBuy[key] or 0) then
				if api.buyShopSlot(shopName, slot.Slot, true) then bought += 1 else lastXmasBuy[key] = os.clock() + 30 end
			end
		end
		api.closeShopWindow()
		return bought > 0 and ("Bought " .. bought .. " item(s) in the " .. label .. ".") or nil
	end
	task.spawn(function()
		-- House farming takes over the account: hatching and other automation that moves the
		-- player is switched off while it runs and switched back on when it is turned off.
		-- What was on is saved in the config, so a restart still restores it.
		local FOCUS_KEYS = { "autoHatch", "autoBounty", "spawnRift", "autoLuckEgg", "autoRiftEgg",
			"autoHatchInventoryEgg", "autoCurrencyRefill", "autoGemGenie", "autoDailyHourlyChallenge",
			"autoGlobalIncentive", "autoObby" }
		local function syncHouseFocus()
			if Config.autoXmasGifts == true and type(Config.xmasFocusSaved) ~= "table" then
				local saved = {}
				for _, key in ipairs(FOCUS_KEYS) do
					if Config[key] == true then saved[key] = true; Config[key] = false end
				end
				Config.xmasFocusSaved = saved
				saveConfig()
				setStatus("Farming houses: hatching and other automation are paused.")
			elseif Config.autoXmasGifts ~= true and type(Config.xmasFocusSaved) == "table" then
				for key in pairs(Config.xmasFocusSaved) do Config[key] = true end
				Config.xmasFocusSaved = nil
				saveConfig()
				setStatus("House farming off: hatching and other automation are back on.")
			end
		end
		while isCurrentRun() do
			task.wait(2)
			pcall(syncHouseFocus)
			pcall(updateXmasStatus)
			if Config.safeMode == true then
				setStatus("Safe Mode is on, so Christmas automation is paused.")
				continue
			end
			local ok, err = pcall(function()
				local playerData = profileStore:IsReady() and profileStore:Get() or nil
				if type(playerData) ~= "table" then return end
				local done
				if Config.autoXmasPresentRain == true then done = runPresentRain() or done end
				if Config.autoXmasGifts == true then done = runHouseGifts() or done end
				if Config.autoXmasChest == true then done = runChest(playerData) or done end
				if Config.autoXmasUpgrades == true then done = runUpgrades(playerData) or done end
				if Config.autoXmasCandyShop == true then done = runShop("xmas26-shop", "Candycane Shop") or done end
				if Config.autoXmasGiftShop == true then done = runShop("xmasgift-shop", "Christmas Giftshop") or done end
				if done then
					setStatus(done)
				elseif Config.autoXmasGifts or Config.autoXmasPresentRain or Config.autoXmasChest
					or Config.autoXmasUpgrades or Config.autoXmasCandyShop or Config.autoXmasGiftShop then
					local event = Workspace:FindFirstChild("Christmas26")
					setStatus(event and "Waiting: no cabin, chest, rain, upgrade or shop item is ready right now."
						or "The Christmas event isn't loaded in this server.")
				end
			end)
			if not ok then warn("[larp] Christmas pass failed: " .. tostring(err)) end
		end
		giftConnection:Disconnect()
	end)
end
end
}
