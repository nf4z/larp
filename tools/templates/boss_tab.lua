-- Boss tab: Glacier Guardian auto fight (dodging + clicking), auto start, Boss Upgrades,
-- Boss Track claims. Ported from the standalone glacier-guardian.lua.
do
	local bossTab = scriptStateOG:AddTab({ Title = "Boss", Icon = "swords" })
	local BOSS_NAME = "Glacier Guardian"
	local TRACK_ID = "glacier-26"
	local FIGHT_GEMS = 10000
	local DIFFS = { "Easy", "Medium", "Hard", "Insane", "Demon" }
	local DIFF_LEVEL = { Easy = 1, Medium = 2, Hard = 3, Insane = 4, Demon = 5 }
	local ORDERS = {
		["Damage first"] = { "ClickDamage", "ExtraHealth", "ExtraDrops", "DoubleDropChance" },
		["Drops first"] = { "ExtraDrops", "DoubleDropChance", "ClickDamage", "ExtraHealth" },
	}
	local MACHINE = CFrame.new(-1184.8, 22, 6611.8) -- The Overworld.GlacierGuardian
	local PAD = CFrame.new(-1166.5, 22, 6603.2) -- The Overworld.GlacierBossUpgrades

	local function req(path)
		local ok, m = pcall(function()
			local node = ReplicatedStorage
			for part in string.gmatch(path, "[^%.]+") do node = node:WaitForChild(part, 10) end
			return require(node)
		end)
		return ok and m or nil
	end
	local Remote = req("Shared.Framework.Network.Remote")
	local Time = req("Shared.Framework.Utilities.Math.Time")
	local Bosses = req("Shared.Data.Bosses")
	local BossUtil = req("Shared.Utils.BossUtil")
	local UPGRADES = req("Shared.Data.GlacierBossUpgrades")
	local EventRewards = req("Shared.Data.EventRewards")
	local BOSS = type(Bosses) == "table" and Bosses[BOSS_NAME] or nil

	local function now() return Time and Time.now() or workspace:GetServerTimeNow() end
	local function data() return profileStore and profileStore:IsReady() and profileStore:Get() or nil end
	local function fire(...) if Remote then Remote:FireServer(...) else remoteEvent:FireServer(...) end end
	local function fighting() return Config.bossAutoFight == true or Config.bossAutoStart == true end
	local function blocked() return not isCurrentRun() or Config.safeMode == true end
	local lastLog = ""
	local function log(msg)
		lastLog = msg
		print("[LarpLite Boss] " .. msg)
	end

	-- ===== UI =====
	local statusCard
	bossTab:AddSection("Glacier Guardian")
	statusCard = bossTab:AddParagraph({ Title = "Boss Status", Content = BOSS and "Loading..." or "Boss data not found in this game version." })
	bossTab:AddToggle("bossAutoFight", {
		Title = "Auto Fight",
		Description = "Dodges every attack and clicks at the cooldown in any Glacier Guardian fight you are in.",
		Default = Config.bossAutoFight == true,
		Callback = function(v) Config.bossAutoFight = v == true; saveConfig() end,
	})
	bossTab:AddToggle("bossAutoStart", {
		Title = "Auto Start Fights",
		Description = "Starts the next fight (10,000 Gems) when the cooldown ends. Hatching pauses during the fight.",
		Default = Config.bossAutoStart == true,
		Callback = function(v) Config.bossAutoStart = v == true; saveConfig() end,
	})
	bossTab:AddDropdown("bossDifficulty", {
		Title = "Difficulty",
		Description = "Played once unlocked; until then the highest you have.",
		Values = DIFFS,
		Default = Config.bossDifficulty,
		Multi = false,
		Callback = function(v) Config.bossDifficulty = type(v) == "string" and v or "Demon"; saveConfig() end,
	})
	bossTab:AddToggle("bossUnlockFirst", {
		Title = "Unlock Demon First",
		Description = "Climbs to Demon (beat Hard for Insane, Insane for Demon), then plays the picked difficulty.",
		Default = Config.bossUnlockFirst ~= false,
		Callback = function(v) Config.bossUnlockFirst = v == true; saveConfig() end,
	})
	bossTab:AddToggle("bossStepDown", {
		Title = "Step Down After 2 Losses",
		Description = "Two losses in a row at a difficulty: plays one lower until the next upgrade.",
		Default = Config.bossStepDown ~= false,
		Callback = function(v) Config.bossStepDown = v == true; saveConfig() end,
	})
	bossTab:AddInput("bossGemReserve", {
		Title = "Gem Reserve",
		Description = "Never start a fight that drops your gems below this.",
		Default = tostring(Config.bossGemReserve or 0),
		Placeholder = "0",
		Callback = function(v)
			Config.bossGemReserve = math.max(0, math.floor(tonumber((tostring(v or ""):gsub("[,%s]", ""))) or 0))
			saveConfig()
		end,
	})
	bossTab:AddToggle("bossSuperTickets", {
		Title = "Skip Cooldown With Super Tickets",
		Default = Config.bossSuperTickets == true,
		Callback = function(v) Config.bossSuperTickets = v == true; saveConfig() end,
	})
	bossTab:AddToggle("bossSuperElixir", {
		Title = "Use Super Boss Elixir",
		Description = "Starts one right before a fight whenever none is running (Legendary/Secret drops 1.5x).",
		Default = Config.bossSuperElixir ~= false,
		Callback = function(v) Config.bossSuperElixir = v == true; saveConfig() end,
	})
	bossTab:AddSection("Boss Upgrades")
	bossTab:AddToggle("bossAutoUpgrade", {
		Title = "Auto Buy Upgrades",
		Description = "Spends Boss Helmets on the Boss Upgrades between fights.",
		Default = Config.bossAutoUpgrade == true,
		Callback = function(v) Config.bossAutoUpgrade = v == true; saveConfig() end,
	})
	bossTab:AddDropdown("bossUpgradeOrder", {
		Title = "Upgrade Order",
		Values = { "Damage first", "Drops first", "Cheapest first" },
		Default = Config.bossUpgradeOrder,
		Multi = false,
		Callback = function(v) Config.bossUpgradeOrder = type(v) == "string" and v or "Damage first"; saveConfig() end,
	})
	bossTab:AddSection("Boss Track")
	bossTab:AddToggle("bossAutoTrack", {
		Title = "Auto Claim Boss Track",
		Description = "Claims each Boss Track level with Boss Helmets as soon as you can afford it (level 75 = Twilight Shard).",
		Default = Config.bossAutoTrack == true,
		Callback = function(v) Config.bossAutoTrack = v == true; saveConfig() end,
	})
	bossTab:AddToggle("bossTrackAfterUpgrades", {
		Title = "Upgrades Before Track",
		Description = "While Auto Buy Upgrades is on, helmets go to the upgrades until they are all maxed.",
		Default = Config.bossTrackAfterUpgrades ~= false,
		Callback = function(v) Config.bossTrackAfterUpgrades = v == true; saveConfig() end,
	})

	local function runBoss()

	-- ===== the game's attack check, with a copy as fallback =====
	local function intoRing(width, gap, targetDist, dist) return (dist - targetDist + width / 2) % (width + gap) end
	local function insideFallback(shape, origin, facing, target, pos, len, ringWidth)
		if shape.Kind == "Circle" then
			local o = shape.At == "Target" and target or origin
			return Vector3.new(pos.X - o.X, 0, pos.Z - o.Z).Magnitude <= shape.Radius - len
		end
		local rel = Vector3.new(pos.X - origin.X, 0, pos.Z - origin.Z)
		if shape.Kind == "Rings" then
			local tdist = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z).Magnitude
			local into = intoRing(ringWidth, shape.Gap, tdist, rel.Magnitude)
			return len <= into and into <= ringWidth - len
		end
		if shape.Kind ~= "Cone" then
			local fwd = rel:Dot(facing)
			local side = math.abs(rel:Dot(facing:Cross(Vector3.new(0, 1, 0))))
			return fwd >= 0 and fwd <= shape.Length - len and side <= shape.Width / 2 - len
		end
		local mag = rel.Magnitude
		if shape.Radius - len < mag then return false end
		if mag < 1e-3 then return true end
		local edge = math.rad(shape.Angle) / 2 - math.acos(math.clamp(rel.Unit:Dot(facing), -1, 1))
		return edge >= 0 and len <= mag * math.sin(math.min(edge, math.pi / 2))
	end
	local useGame = false
	if BossUtil and type(BossUtil.IsInsideAttack) == "function" then
		local ok, r = pcall(BossUtil.IsInsideAttack, BossUtil, { Kind = "Circle", Radius = 16 }, Vector3.zero, Vector3.new(0, 0, -1), Vector3.zero, Vector3.new(1, 0, 0), 1, 20)
		useGame = ok and r == true
	end
	local function isInside(shape, origin, facing, target, pos, ringWidth)
		if useGame then return BossUtil:IsInsideAttack(shape, origin, facing, target, pos, BOSS.HitLeniency, ringWidth) end
		return insideFallback(shape, origin, facing, target, pos, BOSS.HitLeniency, ringWidth)
	end

	-- ===== fight state =====
	local CFG = { Margin = 3, ReactLag = 0.2, GridStep = 5, InnerRadius = 30, OuterRadius = 90, PlanEvery = 0.1 }
	local F = nil
	local conns = {}
	local function on(name, fn) table.insert(conns, Remote.Event(name):Connect(fn)) end
	local function flat(v) return Vector3.new(v.X, 0, v.Z) end
	local function flatDist(a, b) return (flat(a) - flat(b)).Magnitude end
	local function arenaFrom(origin)
		if BossUtil then
			local ok, a = pcall(BossUtil.GetArena, BossUtil, BOSS_NAME, origin)
			if ok and a then return a end
		end
		return { Boss = CFrame.new(origin), Centre = origin, BarrierRadius = 26, ZoneAreaRadius = 95 }
	end
	local function newFight(d, origin)
		local diff = d and d.Difficulty
		local arena = arenaFrom(origin)
		F = {
			difficulty = diff,
			ringWidths = diff and BOSS.Difficulties[diff] and { BOSS.Difficulties[diff].RingWidth } or { 20, 24, 28, 32 },
			bossPos = arena.Boss.Position,
			centre = arena.Centre,
			inner = math.max(CFG.InnerRadius, (arena.BarrierRadius or 26) + 4),
			outer = math.min(CFG.OuterRadius, (arena.ZoneAreaRadius or 95) - 3),
			startsAt = d and d.Boss and d.Boss.StartsAt or 0,
			finishAt = d and d.FinishAt or math.huge,
			bossHp = d and d.Boss and d.Boss.Health or math.huge,
			playerHp = d and d.Boss and d.Boss.PlayerHealth or 100,
			zones = {}, attacks = {}, seq = 0, nextClick = 0, clicks = 0, over = false,
		}
		log(("fight on · %s · boss hp %s"):format(tostring(diff or "difficulty unknown"), tostring(F.bossHp)))
	end
	local function adoptRunningFight()
		local arena = Workspace:FindFirstChild("Arena")
		if not (arena and arena:FindFirstChild("ZoneArea") and arena:FindFirstChild("Barrier")) then return false end
		newFight(nil, arena:GetPivot().Position)
		local id = -1
		for _, ch in arena:GetChildren() do
			if ch.Name == "Zone" and ch:IsA("BasePart") then
				local bb = ch:FindFirstChildOfClass("BillboardGui")
				if not bb or bb.Enabled then
					F.zones[id] = { pos = ch.Position, radius = ch.Size.Y / 2, landAt = 0, fadeAt = math.huge }
					id -= 1
				end
			end
		end
		return true
	end

	on("StartMinigame", function(d)
		if type(d) ~= "table" or d.Name ~= BOSS_NAME then return end
		newFight(d, d.Boss and d.Boss.Origin or Vector3.zero)
		local f = F
		task.spawn(function()
			local t0 = os.clock()
			while F == f and not f.ready and now() < (f.startsAt or 0) + 1.5 and os.clock() - t0 < 6 do task.wait(0.2) end
			for _ = 1, 8 do
				if F ~= f or f.ready or not fighting() then break end
				fire("BossReady")
				task.wait(2.5)
			end
		end)
	end)
	on("MinigameStateChanged", function(d)
		if F and type(d) == "table" and type(d.Boss) == "table" then
			F.startsAt = d.Boss.StartsAt or F.startsAt
			F.finishAt = d.FinishAt or F.finishAt
		end
	end)
	on("BossZone", function(id, pos, radius, landAt, fadeAt, fromId)
		if not F and not adoptRunningFight() then return end
		local t = now()
		local z = { pos = pos, radius = tonumber(radius) or 10, landAt = fromId and (tonumber(landAt) or t) or t, fadeAt = tonumber(fadeAt) or math.huge }
		if fromId and F.zones[fromId] then F.zones[fromId].goneAt = z.landAt end
		F.zones[id] = z
		F.ready = true
	end)
	on("BossAttack", function(list)
		if type(list) ~= "table" then return end
		if not F and not adoptRunningFight() then return end
		if list.Attack ~= nil then list = { list } end
		local attacks = {}
		for _, a in list do
			local def = type(a) == "table" and BOSS.Attacks[a.Attack]
			if def then
				local facing = flat(a.Facing or Vector3.new(0, 0, -1))
				facing = facing.Magnitude > 1e-3 and facing.Unit or Vector3.new(0, 0, -1)
				table.insert(attacks, { id = a.Id, name = a.Attack, shape = def.Shape, facing = facing, target = a.Target or F.bossPos, hitAt = a.HitAt or (now() + 1) })
			end
		end
		F.attacks = attacks
		F.ready = true
		F.replan = true
	end)
	on("BossAttackResolved", function(id, hp)
		if not F then return end
		F.playerHp = hp
		for i = #F.attacks, 1, -1 do if F.attacks[i].id == id then table.remove(F.attacks, i) end end
	end)
	on("BossHealth", function(hp, seq)
		if not F then return end
		F.bossHp = hp
		if typeof(seq) == "number" and seq > F.seq then F.seq = seq end
		if hp <= 0 then F.over = true end
	end)
	local timeouts = {}
	local results = { won = 0, lost = 0 }
	on("FinishMinigame", function(result, rewards)
		if F then
			local d = F.difficulty
			if result == "Win" then
				results.won += 1
				if d then timeouts[d] = 0 end
			else
				results.lost += 1
				if d then timeouts[d] = (timeouts[d] or 0) + 1 end
			end
			local got = {}
			for _, it in type(rewards) == "table" and rewards or {} do
				if type(it) == "table" then table.insert(got, ("%sx%s %s"):format(it.Type == "Pet" and "PET " or "", tostring(it.Amount or 1), tostring(it.Name or it.Currency))) end
			end
			log(("fight %s (%s) · %s"):format(tostring(result), tostring(d), #got > 0 and table.concat(got, ", ") or "no rewards"))
		end
		F = nil
	end)

	-- ===== where to stand =====
	local function zoneAt(pos, t)
		for _, z in F.zones do
			local gone = z.goneAt or math.huge
			if t >= z.landAt and t < gone and t < z.fadeAt and flatDist(pos, z.pos) <= z.radius - 1.5 then return z end
		end
		return nil
	end
	local function zonesSoon(t, within)
		local list = {}
		for _, z in F.zones do
			local gone = z.goneAt or math.huge
			if z.landAt <= t + within and t < gone and t < z.fadeAt then table.insert(list, z) end
		end
		return list
	end
	local DIRS = {}
	for i = 0, 7 do local a = i * math.pi / 4; table.insert(DIRS, Vector3.new(math.cos(a), 0, math.sin(a))) end
	local function safeFrom(atk, pos)
		for _, w in F.ringWidths do
			if isInside(atk.shape, F.bossPos, atk.facing, atk.target, pos, w) then return false end
		end
		for _, w in F.ringWidths do
			for _, d in DIRS do
				if isInside(atk.shape, F.bossPos, atk.facing, atk.target, pos + d * CFG.Margin, w) then return false end
			end
		end
		return true
	end
	local function pathVia(a, b)
		local c = F.centre
		local ra, rb = flat(a - c), flat(b - c)
		local ab = flat(b - a)
		local L = ab.Magnitude
		if L < 1e-3 then return 0, nil end
		local tProj = math.clamp(-ra:Dot(ab) / (L * L), 0, 1)
		if (ra + ab * tProj).Magnitude >= F.inner - 2 then return L, nil end
		local angA, angB = math.atan2(ra.Z, ra.X), math.atan2(rb.Z, rb.X)
		local diff = (angB - angA + math.pi) % (2 * math.pi) - math.pi
		local mid = angA + diff / 2
		local r = math.max(F.inner + 4, (ra.Magnitude + rb.Magnitude) / 2)
		local wp = c + Vector3.new(math.cos(mid) * r, 0, math.sin(mid) * r)
		wp = Vector3.new(wp.X, a.Y, wp.Z)
		return flatDist(a, wp) + flatDist(wp, b), wp
	end
	local function candidates(from)
		local list = { from }
		local c = F.centre
		for x = -F.outer, F.outer, CFG.GridStep do
			for z = -F.outer, F.outer, CFG.GridStep do
				local d = math.sqrt(x * x + z * z)
				if d >= F.inner and d <= F.outer then table.insert(list, Vector3.new(c.X + x, from.Y, c.Z + z)) end
			end
		end
		for _, z in F.zones do
			table.insert(list, Vector3.new(z.pos.X, from.Y, z.pos.Z))
			for _, d in DIRS do
				table.insert(list, Vector3.new(z.pos.X, from.Y, z.pos.Z) + d * math.max(z.radius * 0.5, 1))
			end
		end
		return list
	end
	local function plan(from)
		local t = now()
		local speed = math.max(BOSS.WalkSpeed - 3, 30)
		local best, bestScore, bestWp = from, -math.huge, nil
		local soon = zonesSoon(t, 1.5)
		for _, p in candidates(from) do
			local dist, wp = pathVia(from, p)
			local arrive = t + dist / speed + CFG.ReactLag
			local score = -dist * 0.15
			local ok = true
			for _, atk in F.attacks do
				if atk.hitAt > t - 0.05 then
					if not safeFrom(atk, p) then ok = false; break end
					local left = atk.hitAt - t
					local expect = math.max(0, (left - CFG.ReactLag) * speed)
					local dMin, dMax = expect * 0.6, left * BOSS.WalkSpeed * 1.15 + 2
					if dMin < dist + 0.5 then
						local first = wp or p
						local leg = flatDist(from, first)
						for k = 0, 8 do
							local d = math.min(dMin + (dMax - dMin) * k / 8, dist)
							local at
							if d <= leg then
								at = leg > 1e-3 and from + flat(first - from).Unit * d or from
							else
								at = first + flat(p - first).Unit * (d - leg)
							end
							if not safeFrom(atk, at) then ok = false; break end
						end
						if not ok then break end
						score -= 20
					end
				end
			end
			if ok then
				if zoneAt(p, math.max(arrive, t)) then score += 100 end
				for _, z in soon do
					if flatDist(p, z.pos) <= z.radius - 1.5 then score += 60; break end
				end
				if flatDist(p, F.centre) < F.inner + 6 then score -= 5 end
				if score > bestScore then best, bestScore, bestWp = p, score, wp end
			end
		end
		if bestScore == -math.huge then
			local atk = F.attacks[1]
			for _, a in F.attacks do if a.hitAt < atk.hitAt then atk = a end end
			if atk then
				local list = candidates(from)
				local out = flat(from - F.bossPos)
				out = out.Magnitude > 1e-3 and out.Unit or Vector3.new(1, 0, 0)
				local side = out:Cross(Vector3.new(0, 1, 0))
				for d = -45, 45, 1 do
					table.insert(list, from + out * d)
					table.insert(list, from + side * d)
				end
				local reach = math.max(0, atk.hitAt - now()) * BOSS.WalkSpeed
				local pick, pickCost = nil, math.huge
				for _, p in list do
					local r = flatDist(p, F.centre)
					if r >= F.inner - 2 and r <= F.outer + 8 then
						local dist = pathVia(from, p)
						local cost
						local all, bare = true, true
						for _, a in F.attacks do
							if a.hitAt > t - 0.05 then
								if not safeFrom(a, p) then all = false end
								if isInside(a.shape, F.bossPos, a.facing, a.target, p, F.ringWidths[1]) then bare = false end
							end
						end
						if all then cost = dist elseif bare then cost = dist + 40 end
						if cost and dist > reach then cost += 1000 end
						if cost and cost < pickCost then pick, pickCost = p, cost end
					end
				end
				if pick then
					local _, wp = pathVia(from, pick)
					best, bestWp = pick, wp
				end
			end
		end
		return best, bestWp
	end

	-- ===== moving (the root part itself, a step per frame at the boss walk speed) =====
	local function character()
		local c = LocalPlayer.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
		if h and r and h.Health > 0 then return c, h, r end
		return nil
	end
	local function stepTo(r, goal, wp, dt)
		local target = wp or goal
		local here = r.Position
		local d = flatDist(here, target)
		if d < 0.3 then return end
		local dir = flat(target - here).Unit
		local step = math.min(d, BOSS.WalkSpeed * dt)
		local to = Vector3.new(here.X + dir.X * step, here.Y, here.Z + dir.Z * step)
		r.CFrame = CFrame.new(to, to + dir)
		r.AssemblyLinearVelocity = Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
	end

	-- other automation (egg / rift teleports, hatching) holds while the boss has the character
	local holding = false
	local function hold(on)
		if on then
			if activeStates.BGSI_Lite_PauseHatching then pcall(activeStates.BGSI_Lite_PauseHatching, 3) end
			if not holding then holding = true; activeStates.BGSI_Lite_HoldPosition = true end
		elseif holding then
			holding = false
			activeStates.BGSI_Lite_HoldPosition = nil
		end
		activeStates.BGSI_Lite_BossBusy = on or nil
	end

	-- ===== loops =====
	task.spawn(function() -- clicks at the exact cooldown
		while isCurrentRun() do
			RunService.Heartbeat:Wait()
			if F and fighting() and not blocked() and not F.over and now() >= F.startsAt and now() < F.finishAt and character() then
				local c = os.clock()
				if c >= F.nextClick then
					F.nextClick = math.max(F.nextClick, c - BOSS.ClickCooldown) + BOSS.ClickCooldown + 0.01
					F.seq += 1
					F.clicks += 1
					fire("BossClick", F.seq)
				end
			end
		end
	end)
	task.spawn(function() -- the brain
		local lastPlan = 0
		local lastHold = 0
		while isCurrentRun() do
			local dt = math.min(RunService.Heartbeat:Wait(), 0.1)
			if not F and fighting() and Workspace:FindFirstChild("Arena") then adoptRunningFight() end
			if F and fighting() and not blocked() and not F.over then
				if os.clock() - lastHold > 1 then lastHold = os.clock(); hold(true) end
				local _, _, r = character()
				if r then
					if F.replan or os.clock() - lastPlan >= CFG.PlanEvery then
						F.replan = false
						lastPlan = os.clock()
						local ok, goal, wp = pcall(plan, r.Position)
						if ok then F.goal, F.wp = goal, wp end
					end
					if F.goal then
						if F.wp and flatDist(r.Position, F.wp) < 4 then F.wp = nil end
						stepTo(r, F.goal, F.wp, dt)
					end
				end
			end
		end
		for _, c in conns do pcall(function() c:Disconnect() end) end
		hold(false)
	end)

	-- ===== trips, upgrades, elixir, next fight, Boss Track =====
	local function goTo(cf)
		local c = LocalPlayer.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if (root.Position - cf.Position).Magnitude > 3000 then
			fire("Teleport", "Workspace.Worlds.The Overworld.FastTravel.Spawn")
			task.wait(2.5)
		end
		for _ = 1, 4 do
			c = LocalPlayer.Character
			if c then c:PivotTo(cf) end
			task.wait(0.25)
		end
	end
	local function upgradeCost(d, name)
		local u = UPGRADES and UPGRADES[name]
		local lv = (d.GlacierBossUpgrades or {})[name] or 0
		local nxt = u and u.Upgrades and u.Upgrades[lv + 1]
		return nxt and nxt.Cost
	end
	local function nextUpgrade(d)
		if not UPGRADES then return nil end
		local order = ORDERS[Config.bossUpgradeOrder]
		if order then
			for _, name in order do local c = upgradeCost(d, name); if c then return name, c end end
			return nil
		end
		local best, bc = nil, math.huge
		for name in UPGRADES do local c = upgradeCost(d, name); if c and c < bc then best, bc = name, c end end
		return best, best and bc
	end
	local upgradeFailedAt = -math.huge
	local function buyUpgrades()
		if Config.bossAutoUpgrade ~= true or not UPGRADES or os.clock() - upgradeFailedAt < 120 then return end
		local moved = false
		for _ = 1, 25 do
			local d = data()
			if not d or blocked() then break end
			local name, cost = nextUpgrade(d)
			if not name or (d.BossTokens or 0) < cost then break end
			if not moved then moved = true; hold(true); goTo(PAD) end
			local before = (d.GlacierBossUpgrades or {})[name] or 0
			fire("BuyGlacierBossUpgrade", name)
			local t0 = os.clock()
			repeat task.wait(0.1); d = data() until not d or os.clock() - t0 > 4 or ((d.GlacierBossUpgrades or {})[name] or 0) > before
			if not d or ((d.GlacierBossUpgrades or {})[name] or 0) <= before then
				upgradeFailedAt = os.clock()
				log("upgrade " .. name .. " didn't buy, trying again in 2 minutes")
				break
			end
			log(("bought %s %d (%d Boss Helmets)"):format(UPGRADES[name].Name or name, before + 1, cost))
			table.clear(timeouts)
			task.wait(0.4)
		end
		if moved then hold(false) end
	end

	local function track()
		local t = EventRewards and EventRewards.Tracks and EventRewards.Tracks[TRACK_ID]
		return t and t.Rewards and t.Rewards.Levels
	end
	local function trackProgress(d)
		local e = d.EventRewards and d.EventRewards[TRACK_ID]
		return type(e) == "table" and tonumber(e.Progress) or 0
	end
	local trackFailedAt = -math.huge
	local function claimTrack()
		if Config.bossAutoTrack ~= true or os.clock() - trackFailedAt < 60 then return end
		local levels = track()
		if not levels then return end
		if EventRewards.IsAvailable and not EventRewards.IsAvailable() then return end
		for _ = 1, 80 do
			local d = data()
			if not d or blocked() then return end
			if Config.bossTrackAfterUpgrades ~= false and Config.bossAutoUpgrade == true and nextUpgrade(d) then return end
			local p = trackProgress(d)
			local lvl = levels[p + 1]
			if not lvl then return end
			local cost = lvl.Cost and lvl.Cost.Amount or math.huge
			if (d.BossTokens or 0) < cost then return end
			fire("ClaimEventReward", TRACK_ID, p + 1)
			local t0 = os.clock()
			repeat task.wait(0.15); d = data() until not d or os.clock() - t0 > 4 or trackProgress(d) > p
			if not d or trackProgress(d) <= p then
				trackFailedAt = os.clock()
				log(("Boss Track level %d didn't claim (full inventory?), trying again in 1 minute"):format(p + 1))
				return
			end
			local reward = lvl.Reward or {}
			log(("Boss Track level %d claimed · %s"):format(p + 1, tostring(reward.Name or reward.Currency or "reward")))
			task.wait(0.3)
		end
	end

	local ELIXIR = "Super Boss Elixir"
	local function elixirLeft(d)
		local a = d.ActivePotions and d.ActivePotions[ELIXIR]
		if type(a) == "table" and type(a.Active) == "table" and type(a.Active.Expiry) == "table" then
			return math.max(0, (a.Active.Expiry.Duration or 0) - now())
		end
		for _, b in d.ActiveBuffs or {} do
			if type(b) == "table" and b.Name == "SuperBoss" and type(b.Expiry) == "table" then return math.max(0, (b.Expiry.Duration or 0) - now()) end
		end
		return 0
	end
	local function elixirOwned(d)
		local n = 0
		for _, p in d.Potions or {} do if type(p) == "table" and p.Name == ELIXIR then n += p.Amount or 0 end end
		return n
	end
	local elixirFailedAt = -math.huge
	local function useElixir()
		if Config.bossSuperElixir == false or os.clock() - elixirFailedAt < 60 then return end
		local d = data()
		if not d or elixirLeft(d) > 20 then return end
		local have = elixirOwned(d)
		if have < 1 then return end
		fire("UsePotion", ELIXIR, 1, 1)
		local t0 = os.clock()
		repeat task.wait(0.25); d = data() until not d or os.clock() - t0 > 5 or elixirLeft(d) > 20 or elixirOwned(d) < have
		if d and (elixirLeft(d) > 20 or elixirOwned(d) < have) then log(("used a Super Boss Elixir (%d left)"):format(elixirOwned(d)))
		else elixirFailedAt = os.clock() end
	end
	local function pickDifficulty(d)
		local have = 3
		local lv = d.MinigameLevels and d.MinigameLevels[BOSS_NAME]
		if tonumber(lv) then have = math.max(have, tonumber(lv)) end
		local want = DIFF_LEVEL[Config.bossDifficulty] or 5
		if Config.bossUnlockFirst ~= false and have < 5 then want = 5 end
		want = math.min(want, have)
		while Config.bossStepDown ~= false and want > 1 and (timeouts[DIFFS[want]] or 0) >= 2 do want -= 1 end
		return DIFFS[want]
	end

	local function fmt(n)
		n = math.floor(tonumber(n) or 0)
		local s = tostring(n)
		repeat local k; s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
		return s
	end
	local function clockText(s)
		s = math.max(0, math.floor(s))
		return ("%d:%02d"):format(s // 60, s % 60)
	end
	local nextNote = ""
	local function updateStatus()
		if not statusCard then return end
		local lines = {}
		local d = data()
		if F then
			table.insert(lines, ("Fighting %s · boss %s hp · you %s hp · %d clicks"):format(tostring(F.difficulty or "?"), fmt(F.bossHp), fmt(F.playerHp), F.clicks))
		elseif nextNote ~= "" then
			table.insert(lines, nextNote)
		end
		table.insert(lines, ("Won %d · Lost %d this session"):format(results.won, results.lost))
		if d then
			table.insert(lines, ("Boss Helmets %s · Gems %s · best difficulty %s"):format(fmt(d.BossTokens), fmt(d.Gems), DIFFS[math.clamp(tonumber(d.MinigameLevels and d.MinigameLevels[BOSS_NAME]) or 3, 1, 5)]))
			if UPGRADES then
				local parts = {}
				for _, name in ORDERS["Damage first"] do
					local u = UPGRADES[name]
					if u then table.insert(parts, ("%s %d/%d"):format(u.Name or name, (d.GlacierBossUpgrades or {})[name] or 0, #(u.Upgrades or {}))) end
				end
				table.insert(lines, "Upgrades: " .. table.concat(parts, " · "))
			end
			local levels = track()
			if levels then
				local p = trackProgress(d)
				local nxt = levels[p + 1]
				table.insert(lines, ("Boss Track %d/%d%s"):format(p, #levels, nxt and (" · next costs " .. fmt(nxt.Cost and nxt.Cost.Amount) .. " helmets") or " · done"))
			end
		end
		if lastLog ~= "" then table.insert(lines, "Last: " .. lastLog) end
		pcall(statusCard.SetDesc, statusCard, table.concat(lines, "\n"))
	end

	task.spawn(function()
		task.wait(3)
		if fighting() and not F then adoptRunningFight() end
		while isCurrentRun() do
			task.wait(1)
			pcall(updateStatus)
			if blocked() or F or Workspace:FindFirstChild("Arena") then continue end
			hold(false)
			local ok, err = pcall(function()
				buyUpgrades()
				claimTrack()
				local d = data()
				if Config.bossAutoStart ~= true or not d then nextNote = ""; return end
				local left = (d.Cooldowns and d.Cooldowns[BOSS_NAME] or 0) - now()
				local tickets = d.Powerups and d.Powerups["Super Ticket"] or 0
				local reserve = tonumber(Config.bossGemReserve) or 0
				if left > 0 and Config.bossSuperTickets == true and tickets > 0 then
					fire("SkipMinigameCooldown", BOSS_NAME)
					log("used a Super Ticket to skip the cooldown")
					task.wait(2)
				elseif left > 0 then
					nextNote = "Next fight in " .. clockText(left)
				elseif (d.Gems or 0) < FIGHT_GEMS + reserve then
					nextNote = ("Waiting for gems: %s / %s"):format(fmt(d.Gems), fmt(FIGHT_GEMS + reserve))
				else
					local diff = pickDifficulty(d)
					nextNote = "Starting " .. diff
					hold(true)
					useElixir()
					goTo(MACHINE)
					fire("StartMinigame", BOSS_NAME, diff)
					local t0 = os.clock()
					repeat task.wait(0.2) until F or os.clock() - t0 > 8
					if not F then
						hold(false)
						log("the fight didn't start (gems / cooldown / locked?)")
						task.wait(20)
					end
				end
			end)
			if not ok then log("error: " .. tostring(err)) end
		end
	end)
	end
	if BOSS and Remote then runBoss() end
end
