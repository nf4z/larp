-- Generated from larplite.lua; rebuild with tools/build_modules.py.
return {
function(...)
do
-- BEGIN shared boss (generated from shared_src/boss.lua by tools/port_boss.py)
-- Glacier Guardian: auto fight (dodging + clicking), auto start, Boss Upgrades and Boss Track.
-- Shared by LarpLite and bgsiscript; tools/port_boss.py copies it into both.
-- Fight logic from bgsi-starter 1.1.6 (lib/combat.luau).
--
-- env: storage (ReplicatedStorage), config (table of boss* settings), save(), data() -> profile|nil,
--      root() -> living HumanoidRootPart|nil, alive(), paused(), hold(on), inArena() -> arena|nil,
--      player (name), request (executor http, optional), encode(t), decode(s),
--      ui = { section(title), status(title) -> set(text), toggle(key, title, desc, default),
--             dropdown(key, title, desc, values, default), input(key, title, desc, placeholder, parse) }
local function BossFeature(env)
	local Config, ui = env.config, env.ui
	local NAME, TRACK_ID, FIGHT_GEMS = "Glacier Guardian", "glacier-26", 10000
	local DIFFS = { "Easy", "Medium", "Hard", "Insane", "Demon" }
	local LEVEL = { Easy = 1, Medium = 2, Hard = 3, Insane = 4, Demon = 5 }
	local ORDERS = {
		["Damage first"] = { "ClickDamage", "ExtraHealth", "ExtraDrops", "DoubleDropChance" },
		["Drops first"] = { "ExtraDrops", "DoubleDropChance", "ClickDamage", "ExtraHealth" },
	}
	local MACHINE = vector.create(-1184.8, 22, 6611.8) -- The Overworld.GlacierGuardian
	local PAD = vector.create(-1166.5, 22, 6603.2) -- The Overworld.GlacierBossUpgrades
	local OVERWORLD = "Workspace.Worlds.The Overworld.FastTravel.Spawn"

	local function req(path)
		local ok, m = pcall(function()
			local node = env.storage
			for part in string.gmatch(path, "[^%.]+") do node = node:WaitForChild(part, 10) end
			return require(node)
		end)
		return ok and m or nil
	end
	local Remote = req("Shared.Framework.Network.Remote")
	local Time = req("Shared.Framework.Utilities.Math.Time")
	local Bosses = req("Shared.Data.Bosses")
	local UPGRADES = req("Shared.Data.GlacierBossUpgrades")
	local EventRewards = req("Shared.Data.EventRewards")
	local GAME = type(Bosses) == "table" and Bosses[NAME] or nil

	local function serverNow() return Time and Time.now() or workspace:GetServerTimeNow() end
	local function data() return env.data() end
	local function fire(...) if Remote then Remote:FireServer(...) end end
	local function blocked() return not env.alive() or env.paused() end
	local function fighting() return Config.bossAutoFight == true or Config.bossAutoStart == true end
	local function teleportMode() return Config.bossMoveMode ~= "Walk" end
	local lastLog = ""
	local function log(msg)
		lastLog = msg
		print("[Boss] " .. msg)
	end

	-- ===== UI =====
	ui.section("Glacier Guardian")
	local setStatus = ui.status("Boss Status")
	setStatus(GAME and "Loading..." or "Boss data not found in this game version.")
	ui.toggle("bossAutoFight", "Auto Fight", "Dodges attacks and clicks in any Glacier Guardian fight you are in.", false)
	ui.toggle("bossAutoStart", "Auto Start Fights", "Starts the next fight (10,000 Gems) when the cooldown ends.", false)
	ui.dropdown("bossDifficulty", "Difficulty", "Played once unlocked; until then the highest you have.", DIFFS, "Demon")
	ui.dropdown("bossMoveMode", "Movement", "Teleport jumps to each safe spot. Walk moves at walking speed.", { "Teleport", "Walk" }, "Teleport")
	ui.toggle("bossUnlockFirst", "Unlock Demon First", "Climbs to Demon, then plays the picked difficulty.", true)
	ui.toggle("bossStepDown", "Step Down After 2 Losses", "Plays one difficulty lower until the next upgrade or win.", true)
	ui.toggle("bossWaitForUpgrades", "Wait For Upgrades", "Holds back harder difficulties until you have the upgrades to win them.", true)
	ui.input("bossGemReserve", "Gem Reserve", "Never start a fight that drops your gems below this.", "0", function(v)
		return math.max(0, math.floor(tonumber((tostring(v or ""):gsub("[,%s]", ""))) or 0))
	end)
	ui.toggle("bossSuperTickets", "Skip Cooldown With Super Tickets", nil, false)
	ui.toggle("bossSuperElixir", "Use Super Boss Elixir", "Starts one before a fight when none is running.", true)
	ui.section("Boss Upgrades")
	ui.toggle("bossAutoUpgrade", "Auto Buy Upgrades", "Spends Boss Helmets on the Boss Upgrades between fights.", false)
	ui.dropdown("bossUpgradeOrder", "Upgrade Order", nil, { "Damage first", "Drops first", "Cheapest first" }, "Damage first")
	ui.section("Boss Track")
	ui.toggle("bossAutoTrack", "Auto Claim Boss Track", "Claims each level as soon as you can afford it (75 = Twilight Shard).", false)
	ui.toggle("bossTrackAfterUpgrades", "Upgrades Before Track", "While Auto Buy Upgrades is on, upgrades are maxed first.", true)
	ui.section("Boss Webhook")
	ui.input("bossWebhook", "Webhook URL", "Sends a card after every fight, and another when you get a boss pet. Leave empty for off.", "Paste webhook URL", function(v)
		local url = (tostring(v or ""):gsub("%s", ""))
		return (url:match("^https://[%w%.]*discord%.com/api/webhooks/") or url:match("^https://discordapp%.com/api/webhooks/")) and url or ""
	end)
	if not GAME or not Remote then return end

	-- ===== the fight (lib/combat.luau) =====
	local BOSS = {
		ClickCooldown = GAME.ClickCooldown or 0.25, WalkSpeed = GAME.WalkSpeed or 60, HitLeniency = GAME.HitLeniency or 1,
		Attacks = {
			AOE = { Kind = "Rings", Gap = 10 },
			SlashSideways = { Kind = "Cone", Radius = 75, Angle = 150 },
			SlashVertical = { Kind = "Line", Length = 110, Width = 20 },
			Throw = { Kind = "Circle", Radius = 16, At = "Target" },
		},
		Difficulties = {
			Easy = { RingWidth = 20, BossHealth = 150 }, Medium = { RingWidth = 24, BossHealth = 250 },
			Hard = { RingWidth = 28, BossHealth = 400 }, Insane = { RingWidth = 32, BossHealth = 600 },
			Demon = { RingWidth = 32, BossHealth = 600 },
		},
		BarrierRadius = 26, ZoneAreaRadius = 95,
	}
	-- the game's own numbers win over the copy above when it has them
	for name, a in GAME.Attacks or {} do if type(a) == "table" and a.Shape then BOSS.Attacks[name] = a.Shape end end
	for name, d in GAME.Difficulties or {} do if type(d) == "table" and d.RingWidth then BOSS.Difficulties[name] = d end end

	-- Hold: an attack stays live until the server says it landed, or this long past its HitAt
	local CFG = { Hold = 1.5, Margin = 3, ReactLag = 0.2, InnerRadius = 30, OuterRadius = 90, PlanEvery = 0.1 }
	-- the client's server clock can run behind the real one; StartedAt shows by how much
	local clockFix = 0
	local function now() return serverNow() + clockFix end
	local lagHi, svHi = 0.25, 0 -- how late attacks reach us, and how late the server sees our moves
	local hist = {} -- { t, p }, our recent positions
	local function posAt(t)
		local n = #hist
		if n == 0 then return nil end
		if t >= hist[n].t then return hist[n].p end
		for i = n - 1, 1, -1 do
			local a = hist[i]
			if a.t <= t then
				local b = hist[i + 1]
				local k = b.t > a.t and (t - a.t) / (b.t - a.t) or 0
				return a.p + (b.p - a.p) * k
			end
		end
		return nil
	end
	local function lead() return math.clamp(math.max(lagHi, svHi) + 0.15, 0.3, 1.5) end

	local UP = vector.create(0, 1, 0)
	local function V(x, y, z) return vector.create(x, y, z) end
	local function flat(v) return V(v.X, 0, v.Z) end
	local function flatDist(a, b) return vector.magnitude(flat(a) - flat(b)) end
	local function unit(v) local m = vector.magnitude(v); return m > 1e-3 and v / m or V(0, 0, -1) end

	local F = nil
	local function newFight(diff, origin, startsAt, finishAt, hp)
		local d = BOSS.Difficulties[diff or ""]
		F = {
			difficulty = diff,
			ringWidths = d and { d.RingWidth } or { 20, 24, 28, 32 }, -- unknown: clear of every width
			bossPos = origin, centre = origin,
			inner = math.max(CFG.InnerRadius, BOSS.BarrierRadius + 4),
			outer = math.min(CFG.OuterRadius, BOSS.ZoneAreaRadius - 3),
			startsAt = startsAt or now(), finishAt = finishAt or now() + 240,
			bossHp = hp or (d and d.BossHealth) or 0, playerHp = 100,
			zones = {}, attacks = {}, seq = 0, clicks = 0, over = false, ready = false, replan = true, gotAt = os.clock(),
			bossMax = hp or (d and d.BossHealth) or 0, hits = 0, zonesSeen = 0, attacksSeen = 0, jumps = 0, placed = 0, fightTime = 0, inZoneTime = 0,
		}
		log(("fight on · %s"):format(diff or "difficulty unknown"))
	end
	-- a fight already running when the script starts: rebuilt from the arena in Workspace.
	-- The arena stays for a moment after a result, so it is not read as a new fight then.
	local endedAt = -math.huge
	local function adopt()
		if os.clock() - endedAt < 8 then return false end
		local arena = env.inArena()
		if not arena then return false end
		local spawn = arena:FindFirstChild("BossSpawn")
		newFight(nil, spawn and spawn.Position or arena:GetPivot().Position)
		return true
	end

	local handlers = {}
	function handlers.StartMinigame(d)
		if type(d) ~= "table" or d.Name ~= NAME then return end
		local b = type(d.Boss) == "table" and d.Boss or {}
		newFight(d.Difficulty, b.Origin or V(0, 0, 0), b.StartsAt, d.FinishAt, b.Health)
		if type(b.PlayerHealth) == "number" then F.playerHp = b.PlayerHealth end
		-- the server holds the boss in its intro until it hears BossReady; a stripped client never sends it
		local f = F
		task.spawn(function()
			local t0 = os.clock()
			while F == f and not f.ready and now() < f.startsAt + 1.5 and os.clock() - t0 < 6 do task.wait(0.2) end
			for _ = 1, 8 do
				if F ~= f or f.ready or not fighting() or blocked() then break end
				fire("BossReady")
				task.wait(2.5)
			end
		end)
	end
	function handlers.MinigameStateChanged(d)
		if F and type(d) == "table" and type(d.Boss) == "table" then
			F.startsAt = d.Boss.StartsAt or F.startsAt
			F.finishAt = d.FinishAt or F.finishAt
		end
	end
	function handlers.BossZone(id, pos, radius, landAt, fadeAt, fromId)
		if not F and not adopt() then return end
		local t = now()
		local z = { pos = pos, radius = tonumber(radius) or 10, landAt = fromId and (tonumber(landAt) or t) or t, fadeAt = tonumber(fadeAt) or math.huge }
		if fromId and F.zones[fromId] then F.zones[fromId].goneAt = z.landAt end
		F.zones[id] = z
		F.ready = true
		F.zonesSeen += 1
		for k, old in F.zones do if (old.goneAt or math.huge) < t - 2 or old.fadeAt < t - 2 then F.zones[k] = nil end end
	end
	function handlers.BossAttack(list)
		if type(list) ~= "table" then return end
		if not F and not adopt() then return end
		if list.Attack ~= nil then list = { list } end
		local raw = serverNow()
		for _, a in list do
			local st = type(a) == "table" and tonumber(a.StartedAt)
			if st then
				local gap = raw - st
				if gap < -clockFix and gap > -5 then clockFix = -gap end
				local late = raw + clockFix - st
				if late >= 0 and late < 3 then lagHi = math.max(late, lagHi * 0.9 + late * 0.1) end
				-- Target is where the server had us; matching it against our track gives its delay
				local T, here, before = a.Target, posAt(st), posAt(st - 1)
				if T and here and before and flatDist(here, before) > 4 then
					local bestD, bestE = 0, math.huge
					for k = 0, 30 do
						local q = posAt(st - k * 0.05)
						if not q then break end
						local e = flatDist(T, q)
						if e < bestE then bestD, bestE = k * 0.05, e end
					end
					if bestE < 4 then svHi = math.max(bestD, svHi * 0.85 + bestD * 0.15) end
				end
			end
		end
		local attacks = {}
		for _, a in list do
			local shape = type(a) == "table" and BOSS.Attacks[a.Attack]
			if shape then
				local facing = flat(a.Facing or V(0, 0, -1))
				facing = vector.magnitude(facing) > 1e-3 and unit(facing) or V(0, 0, -1)
				table.insert(attacks, { id = a.Id, shape = shape, facing = facing, target = a.Target or F.bossPos, hitAt = tonumber(a.HitAt) or (now() + 1) })
			elseif type(a) == "table" then
				log("unknown boss attack " .. tostring(a.Attack))
			end
		end
		-- the next attack can arrive before a slow one lands: keep pending ones until resolved
		local t = now()
		for _, old in F.attacks do
			if old.hitAt > t - CFG.Hold then
				local dup = false
				for _, a in attacks do if a.id == old.id then dup = true; break end end
				if not dup then table.insert(attacks, old) end
			end
		end
		F.attacksSeen += #list
		F.attacks = attacks
		F.ready, F.replan = true, true
	end
	function handlers.BossAttackResolved(id, hp)
		if not F then return end
		if type(hp) == "number" then
			if hp < F.playerHp then F.hits += 1 end
			F.playerHp = hp
		end
		for i = #F.attacks, 1, -1 do if F.attacks[i].id == id then table.remove(F.attacks, i) end end
	end
	function handlers.BossHealth(hp, seq)
		if not F then return end
		F.bossHp = tonumber(hp) or F.bossHp
		if type(seq) == "number" and seq > F.seq then F.seq = seq end
		if F.bossHp <= 0 then F.over = true end
	end
	local timeouts, results, lastResult = {}, { won = 0, lost = 0 }, nil

	-- ===== Discord cards (Components V2) =====
	local CURRENCY = { BossTokens = "Boss Helmet", IceCrystal = "Ice Crystals", ShadowShard = "Shadow Shard" }
	local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII" }
	-- the boss's pets: pictures per variant (Normal, Shiny, Mythic, Mythic Shiny)
	local PETS = {
		["Glacier Guardian"] = { rarity = "Infinity Secret", odds = "1 in 24,150 per drop", color = 0x3DD6FF,
			img = { 97593180981236, 78060486120349, 81442619112309, 116794312542313 } },
		["Silent Knight"] = { rarity = "Celestial Secret", odds = "1 in 12,880 per drop", color = 0xFF3DA5,
			img = { 98886487725535, 106598528393516, 84574261378840, 86089755987007 } },
		["Twilight Shard"] = { rarity = "Secret", odds = "Boss Track level 75", color = 0xFF3DA5,
			img = { 107455177531743, 94622570761256 } },
	}
	local function commas(n)
		local s = tostring(math.floor(tonumber(n) or 0))
		repeat local k; s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
		return s
	end
	local function webhookUrl()
		local u = Config.bossWebhook
		return type(u) == "string" and u ~= "" and env.request and env.encode and u or nil
	end
	local sendQueue, sending = {}, false
	-- one card at a time; waits out Discord's rate limit. The URL is never printed.
	local function post(color, components)
		local url = webhookUrl()
		if not url then return end
		table.insert(sendQueue, { url = url, color = color, components = components })
		if sending then return end
		sending = true
		task.spawn(function()
			while #sendQueue > 0 do
				local c = table.remove(sendQueue, 1)
				local status = 0
				for attempt = 1, 4 do
					local ok, res = pcall(env.request, {
						Url = c.url .. (c.url:find("?", 1, true) and "&" or "?") .. "with_components=true",
						Method = "POST", Headers = { ["Content-Type"] = "application/json" },
						Body = env.encode({ flags = 32768, allowed_mentions = { parse = {} },
							components = { { type = 17, accent_color = c.color, components = c.components } } }),
					})
					status = ok and type(res) == "table" and tonumber(res.StatusCode or res.Status) or 0
					if (status >= 200 and status < 300) or (status >= 400 and status < 500 and status ~= 429) then break end
					task.wait(status == 429 and 5 or 2 * attempt)
				end
				if status < 200 or status >= 300 then log("webhook not sent (HTTP " .. status .. ")") end
				task.wait(1.2)
			end
			sending = false
		end)
	end
	local thumbs = {}
	local function thumb(assetId)
		if thumbs[assetId] then return thumbs[assetId] end
		if not env.request or not env.decode then return nil end
		for _, host in { "thumbnails.roblox.com", "thumbnails.roproxy.com" } do
			local ok, res = pcall(env.request, { Method = "GET",
				Url = ("https://%s/v1/assets?assetIds=%.0f&size=420x420&format=Png&isCircular=false"):format(host, assetId) })
			if ok and type(res) == "table" then
				local good, d = pcall(env.decode, res.Body)
				local first = good and type(d) == "table" and type(d.data) == "table" and d.data[1]
				if first and first.state == "Completed" and first.imageUrl then
					thumbs[assetId] = first.imageUrl
					return first.imageUrl
				end
			end
		end
		return nil
	end
	local function petCard(it, from)
		if not webhookUrl() then return end
		task.spawn(function()
			local name = tostring(it.Name)
			local info = PETS[name]
			local variant = (it.XL and "XL " or "") .. (it.Shiny and "Shiny " or "") .. (it.Mythic and "Mythic " or "")
			local text = ("# %s got %s%s!\nRarity: **%s**\nVariant: **%s**\nFrom: **%s**%s"):format(env.player, variant, name,
				info and info.rarity or "?", variant == "" and "Normal" or variant:sub(1, -2), from,
				info and ("\nOdds: " .. info.odds) or "")
			local image
			if info then
				local i = (it.Shiny and it.Mythic) and 4 or it.Mythic and 3 or it.Shiny and 2 or 1
				image = thumb(info.img[i] or info.img[1])
			end
			local body = image and { type = 9, components = { { type = 10, content = text } }, accessory = { type = 11, media = { url = image } } }
				or { type = 10, content = text }
			post(info and info.color or 0xFF3DA5, { body, { type = 14, divider = true, spacing = 1 },
				{ type = 10, content = ("-# <t:%d:F>"):format(os.time()) } })
		end)
	end
	local function rewardLine(rewards)
		local order, counts = {}, {}
		for _, it in rewards do
			local name = tostring(it.Name or it.Currency)
			if it.Type == "Currency" then local c = tostring(it.Currency or it.Name); name = CURRENCY[c] or c
			elseif it.Type == "Potion" and tonumber(it.Level) then name = name .. " " .. (ROMAN[tonumber(it.Level)] or it.Level) end
			if not counts[name] then counts[name] = 0; table.insert(order, name) end
			counts[name] += tonumber(it.Amount) or 1
		end
		table.sort(order, function(a, b) if counts[a] ~= counts[b] then return counts[a] > counts[b] end return a < b end)
		local parts = {}
		for _, name in order do table.insert(parts, ("x%s %s"):format(commas(counts[name]), name)) end
		return #parts > 0 and table.concat(parts, ", ") or "nothing"
	end
	-- the fight card, then one card per pet
	local function report(f, win, rewards, early)
		if not webhookUrl() then return end
		local took = math.max(0, math.floor(now() - f.startsAt))
		local head = ("**%s** %s the %s · **%s**\n%d:%02d · %s clicks · hit %d× · boss %s/%s\n%d zones · %d attacks · in a zone %d%% · moved in %d× · %d jumps\nRewards: %s"):format(
			env.player, win and "beat" or early and "was dropped from" or "lost to", NAME, f.difficulty or "?", took // 60, took % 60, commas(f.clicks), f.hits,
			commas(math.max(f.bossHp, 0)), commas(f.bossMax), f.zonesSeen, f.attacksSeen,
			f.fightTime > 0 and math.floor(f.inZoneTime / f.fightTime * 100) or 0, f.placed, f.jumps, rewardLine(rewards))
		if early then head = head .. "\nEnded before any attack: " .. early end
		local won, lost = Config.bossWins or 0, Config.bossLosses or 0
		task.spawn(function()
			task.wait(1) -- the helmets from this fight reach the data a moment later
			local d = data()
			local foot = { ("%s won · %s lost"):format(commas(won), commas(lost)) }
			if d then
				table.insert(foot, commas(d.BossTokens) .. " Boss Helmets")
				for _, name in ORDERS["Damage first"] do
					local u = UPGRADES and UPGRADES[name]
					if u then table.insert(foot, ("%s %d/%d"):format(u.Name or name, (d.GlacierBossUpgrades or {})[name] or 0, #(u.Upgrades or {}))) end
				end
			end
			post(win and 0x57F287 or 0xED4245, { { type = 10, content = head .. "\n-# " .. table.concat(foot, " · ") } })
			for _, it in rewards do if it.Type == "Pet" then petCard(it, ("%s (%s)"):format(NAME, f.difficulty or "?")) end end
		end)
	end
	function handlers.FinishMinigame(result, rewards, died)
		local f = F
		F = nil
		if not f then return end
		endedAt = os.clock()
		local d = f.difficulty
		-- over before one zone or attack: not a fight we lost, so it neither counts nor lowers the difficulty
		local early
		if result ~= "Win" and f.zonesSeen == 0 and f.attacksSeen == 0 then
			local r = env.root()
			early = ("result %s · died %s · %.1fs after it opened · intro %.1fs left · %s"):format(tostring(result), tostring(died),
				os.clock() - f.gotAt, f.startsAt - now(),
				r and ("%d studs from the boss"):format(math.floor(vector.magnitude(r.Position - f.centre))) or "no living character")
			log("fight ended early: " .. early)
		end
		if early then -- nothing to count
		elseif result == "Win" then
			results.won += 1
			if d then
				timeouts[d] = 0
				local up = DIFFS[(LEVEL[d] or 0) + 1] -- a win one level down: try the one above again
				if up and (timeouts[up] or 0) >= 2 then timeouts[up] = 0 end
			end
		else
			results.lost += 1
			if d then timeouts[d] = (timeouts[d] or 0) + 1 end
		end
		lastResult = { win = result == "Win", difficulty = d }
		if not early then
			local key = result == "Win" and "bossWins" or "bossLosses"
			Config[key] = (tonumber(Config[key]) or 0) + 1
			env.save()
		end
		local items = {}
		for _, it in type(rewards) == "table" and rewards or {} do if type(it) == "table" then table.insert(items, it) end end
		report(f, result == "Win", items, early)
		local got = {}
		for _, it in type(rewards) == "table" and rewards or {} do
			if type(it) == "table" then table.insert(got, ("%sx%s %s"):format(it.Type == "Pet" and "PET " or "", tostring(it.Amount or 1), tostring(it.Name or it.Currency))) end
		end
		log(("fight %s (%s) · %s"):format(tostring(result), tostring(d), #got > 0 and table.concat(got, ", ") or "no rewards"))
	end
	local conns = {}
	for action, handler in handlers do table.insert(conns, Remote.Event(action):Connect(handler)) end

	-- ===== where to stand =====
	local function zoneAt(pos, t)
		for _, z in F.zones do
			if t >= z.landAt and t < (z.goneAt or math.huge) and t < z.fadeAt and flatDist(pos, z.pos) <= z.radius - 1.5 then return z end
		end
		return nil
	end
	local function zonesSoon(t, within)
		local list = {}
		for _, z in F.zones do
			if z.landAt <= t + within and t < (z.goneAt or math.huge) and t < z.fadeAt then table.insert(list, z) end
		end
		return list
	end
	-- inside the attack grown by m studs (BossUtil:IsInsideAttack plus a margin), one cheap test per spot
	local function danger(atk, pos, m)
		local sh, o, len = atk.shape, F.bossPos, BOSS.HitLeniency
		if sh.Kind == "Circle" then
			local c = sh.At == "Target" and atk.target or o
			return vector.magnitude(V(pos.X - c.X, 0, pos.Z - c.Z)) <= sh.Radius - len + m
		end
		local rel = V(pos.X - o.X, 0, pos.Z - o.Z)
		local mag = vector.magnitude(rel)
		if sh.Kind == "Rings" then
			for _, w in F.ringWidths do
				local period = w + sh.Gap
				local td = vector.magnitude(V(atk.target.X - o.X, 0, atk.target.Z - o.Z))
				local into = (mag - td + w / 2) % period
				if into <= w - len + m or into >= period + len - m then return true end
			end
			return false
		end
		if sh.Kind ~= "Cone" then
			local fwd = vector.dot(rel, atk.facing)
			local side = math.abs(vector.dot(rel, vector.cross(atk.facing, UP)))
			return fwd >= -m and fwd <= sh.Length - len + m and side <= sh.Width / 2 - len + m
		end
		if mag > sh.Radius - len + m then return false end
		if mag <= m + len then return true end
		local dev = math.acos(math.clamp(vector.dot(rel / mag, atk.facing), -1, 1))
		local half = math.rad(sh.Angle) / 2
		if dev <= half then return true end
		return dev - half < math.pi / 2 and mag * math.sin(dev - half) <= m + len
	end

	local function pathVia(a, b)
		local c = F.centre
		local ra, rb = flat(a - c), flat(b - c)
		local ab = flat(b - a)
		local L = vector.magnitude(ab)
		if L < 1e-3 then return 0, nil end
		local tp = math.clamp(-vector.dot(ra, ab) / (L * L), 0, 1)
		if vector.magnitude(ra + ab * tp) >= F.inner - 2 then return L, nil end
		local angA, angB = math.atan2(ra.Z, ra.X), math.atan2(rb.Z, rb.X)
		local diff = (angB - angA + math.pi) % (2 * math.pi) - math.pi
		local mid = angA + diff / 2
		local r = math.max(F.inner + 4, (vector.magnitude(ra) + vector.magnitude(rb)) / 2)
		local wp = V(c.X + math.cos(mid) * r, a.Y, c.Z + math.sin(mid) * r)
		return flatDist(a, wp) + flatDist(wp, b), wp
	end

	local RAYS = {}
	for i = 0, 15 do local a = i * math.pi / 8; table.insert(RAYS, V(math.cos(a), 0, math.sin(a))) end
	local DISTS = { 7, 13, 19, 26, 34, 44, 56 }
	local function inRing(p)
		local r = flatDist(p, F.centre)
		return r >= F.inner and r <= F.outer
	end
	local function candidates(from)
		local list = { from }
		for _, d in DISTS do
			for _, r in RAYS do
				local p = from + r * d
				if inRing(p) then table.insert(list, p) end
			end
		end
		local c = F.centre
		for i = 0, 11 do
			local a = i * math.pi / 6
			table.insert(list, V(c.X + math.cos(a) * 60, from.Y, c.Z + math.sin(a) * 60))
		end
		for _, z in F.zones do
			local zp = V(z.pos.X, from.Y, z.pos.Z)
			table.insert(list, zp)
			local k = math.max(z.radius * 0.5, 1)
			for i = 1, 16, 4 do table.insert(list, zp + RAYS[i] * k) end
		end
		return list
	end
	local function liveAttacks(t)
		local live = {}
		for _, atk in F.attacks do if atk.hitAt > t - CFG.Hold then table.insert(live, atk) end end
		return live
	end
	local function clear(live, p, m)
		for _, atk in live do if danger(atk, p, m) then return false end end
		return true
	end

	local function planWalk(from)
		local t = now()
		local speed = math.max(BOSS.WalkSpeed - 3, 30)
		local best, bestScore, bestWp = from, -math.huge, nil
		local soon, live = zonesSoon(t, 1.5), liveAttacks(t)
		local list = candidates(from)
		for _, p in list do
			local dist, wp = pathVia(from, p)
			local score = -dist * 0.15
			local ok = true
			for _, atk in live do
				if danger(atk, p, CFG.Margin) then ok = false; break end
				-- still on the way when it lands: every point we could be at (0.6x expected .. full speed)
				local left = math.max(0, atk.hitAt - t - lead())
				local expect = math.max(0, (left - CFG.ReactLag) * speed)
				local dMin, dMax = expect * 0.6, left * BOSS.WalkSpeed * 1.15 + 2
				if dMin < dist + 0.5 then
					local first = wp or p
					local leg = flatDist(from, first)
					for k = 0, 4 do
						local d = math.min(dMin + (dMax - dMin) * k / 4, dist)
						local at
						if d <= leg then at = leg > 1e-3 and from + unit(flat(first - from)) * d or from
						else at = first + unit(flat(p - first)) * (d - leg) end
						if danger(atk, at, CFG.Margin) then ok = false; break end
					end
					if not ok then break end
					score -= 20
				end
			end
			if ok then
				if zoneAt(p, t + dist / speed + CFG.ReactLag) then score += 100 end
				for _, z in soon do
					if flatDist(p, z.pos) <= z.radius - 1.5 then score += 60; break end
				end
				if flatDist(p, F.centre) < F.inner + 6 then score -= 5 end
				if score > bestScore then best, bestScore, bestWp = p, score, wp end
			end
		end
		if bestScore == -math.huge and #live > 0 then
			-- nothing passed: the closest spot clear of every attack (with the margin, then without)
			local reach = math.huge
			for _, atk in live do reach = math.min(reach, math.max(0, atk.hitAt - t - lead()) * BOSS.WalkSpeed) end
			local pick, cost0 = nil, math.huge
			for _, p in list do
				local dist = pathVia(from, p)
				local cost = clear(live, p, CFG.Margin) and dist or clear(live, p, 0) and dist + 40 or nil
				if cost and dist > reach then cost += 1000 end
				if cost and cost < cost0 then pick, cost0 = p, cost end
			end
			if pick then local _, wp = pathVia(from, pick); best, bestWp = pick, wp end
		end
		return best, bestWp
	end
	-- Teleport: the server takes instant moves, so just jump to the best spot anywhere
	local function planTeleport(from)
		local t = now()
		local live = liveAttacks(t)
		local list = { from }
		for _, z in F.zones do
			if t < (z.goneAt or math.huge) and t < z.fadeAt then
				local zp = V(z.pos.X, from.Y, z.pos.Z)
				table.insert(list, zp)
				local r = math.max(z.radius - 2, 0.5)
				for i = 1, 16, 2 do table.insert(list, zp + RAYS[i] * r * 0.6) end
				for i = 2, 16, 4 do table.insert(list, zp + RAYS[i] * r) end
			end
		end
		local c = F.centre
		for i = 0, 15 do
			local a = i * math.pi / 8
			for _, rr in { 45, 70, 88 } do table.insert(list, V(c.X + math.cos(a) * rr, from.Y, c.Z + math.sin(a) * rr)) end
		end
		-- rings cover most of the floor: add spots in the middle of each gap
		local o = F.bossPos
		for _, atk in live do
			if atk.shape.Kind == "Rings" then
				local td = flatDist(atk.target, o)
				local dirs = { unit(flat(from - o)) }
				for _, z in F.zones do table.insert(dirs, unit(flat(z.pos - o))) end
				for i = 1, 16 do table.insert(dirs, RAYS[i]) end
				for _, w in F.ringWidths do
					local period = w + atk.shape.Gap
					local base = td - w / 2 + w + atk.shape.Gap / 2
					local k0 = math.floor((F.inner - base) / period)
					for k = k0, k0 + 6 do
						local r = base + k * period
						if r >= F.inner and r <= F.outer then
							for _, d in dirs do table.insert(list, V(o.X + d.X * r, from.Y, o.Z + d.Z * r)) end
						end
					end
				end
			end
		end
		local best, bestScore = nil, -math.huge
		local soon = zonesSoon(t, 1)
		for k, p in list do
			if k == 1 or inRing(p) then
				local score = clear(live, p, CFG.Margin) and 0 or (clear(live, p, 0) and -500 or -2000)
				if zoneAt(p, t) then score += 100
				else
					for _, z in soon do
						if flatDist(p, z.pos) <= z.radius - 1.5 then score += 60; break end
					end
				end
				if k == 1 then score += 8 end -- stay unless clearly better
				score -= flatDist(p, from) * 0.02
				if score > bestScore then best, bestScore = p, score end
			end
		end
		return best or from, nil
	end

	-- ===== moving =====
	local function place(p)
		local r = env.root()
		if not r then return end
		r.CFrame = CFrame.new(p)
		r.AssemblyLinearVelocity = vector.create(0, 0, 0)
	end
	local holding = false
	local function hold(on)
		if on or holding then env.hold(on) end
		holding = on
	end
	local function active() return F and fighting() and not blocked() and not F.over end

	task.spawn(function() -- clicks at the cooldown
		local nextAt = 0
		while env.alive() do
			local t = now()
			if active() and t >= F.startsAt and t < F.finishAt and env.root() then
				local c = os.clock()
				if c >= nextAt then
					nextAt = math.max(nextAt, c - BOSS.ClickCooldown) + BOSS.ClickCooldown + 0.01
					F.seq += 1
					F.clicks += 1
					fire("BossClick", F.seq)
				end
				task.wait(math.max(0, nextAt - os.clock()))
			else
				task.wait(F and 0.1 or 0.25)
			end
		end
	end)
	adopt()
	task.spawn(function() -- the brain
		local lastPlan, lastStep, lastHold = 0, os.clock(), 0
		local cur -- where we put the character (the reported position can lag)
		while env.alive() do
			if not F then task.wait(0.25) elseif teleportMode() then task.wait(0.05) else task.wait() end
			local c = os.clock()
			local dt = math.min(c - lastStep, 0.1)
			lastStep = c
			if F and now() > F.finishAt + 10 then F = nil end
			local f = F
			local r = active() and env.root()
			if r then
				if c - lastHold > 1 then lastHold = c; hold(true) end
				local pos = r.Position
				if cur and flatDist(pos, cur) < 12 and math.abs(pos.Y - cur.Y) < 12 then pos = cur end
				-- the game's fight script may never move us in: go to the player spawn, 70 studs out
				local standY = f.bossPos.Y + 5
				if flatDist(pos, f.centre) > BOSS.ZoneAreaRadius + 20 or math.abs(pos.Y - standY) > 15 then
					pos = V(f.centre.X, standY, f.centre.Z - 70)
					place(pos)
					f.placed += 1
				end
				cur = pos
				if now() >= f.startsAt then
					f.fightTime += dt
					if zoneAt(pos, now()) then f.inZoneTime += dt end
				end
				table.insert(hist, { t = now(), p = pos })
				if #hist > 200 then table.remove(hist, 1) end
				if f.replan or c - lastPlan >= (#f.attacks > 0 and CFG.PlanEvery or teleportMode() and 0.2 or 0.3) then
					f.replan, lastPlan = false, c
					local ok, goal, wp = pcall(teleportMode() and planTeleport or planWalk, pos)
					if ok then f.goal, f.wp = goal, wp else log("plan error: " .. tostring(goal)) end
				end
				if f.wp and flatDist(pos, f.wp) < 4 then f.wp = nil end
				local target = f.wp or f.goal
				if target then
					local d = flatDist(pos, target)
					if teleportMode() then
						if d > 0.5 then cur = V(target.X, standY, target.Z); place(cur); f.jumps += 1 end
					elseif d > 0.3 then
						local dir = unit(flat(target - pos))
						local step = math.min(d, BOSS.WalkSpeed * dt)
						cur = V(pos.X + dir.X * step, standY, pos.Z + dir.Z * step)
						place(cur)
					end
				end
			else
				cur = nil
				if not F then hold(false) end
			end
		end
		for _, conn in conns do pcall(function() conn:Disconnect() end) end
		hold(false)
	end)

	-- ===== between fights: upgrades, Boss Track, elixir, next fight =====
	local function goTo(pos)
		local r = env.root()
		if not r then return end
		if vector.magnitude(r.Position - pos) > 3000 then
			fire("Teleport", OVERWORLD)
			task.wait(2.5)
		end
		for _ = 1, 4 do place(pos); task.wait(0.25) end
	end
	local function owned(d, name) return (d.GlacierBossUpgrades or {})[name] or 0 end
	local function upgradeCost(d, name)
		local u = UPGRADES and UPGRADES[name]
		local nxt = u and u.Upgrades and u.Upgrades[owned(d, name) + 1]
		return nxt and nxt.Cost
	end
	-- the upgrades a difficulty needs before it can be won (walking spends less time in zones)
	local function needs()
		if teleportMode() then return { Demon = { "ClickDamage", 1 } } end
		return { Hard = { "ExtraHealth", 2 }, Insane = { "ClickDamage", 1 }, Demon = { "ClickDamage", 2 } }
	end
	local function nextUpgrade(d)
		if not UPGRADES then return nil end
		if Config.bossWaitForUpgrades ~= false then -- what difficulties wait for comes first
			local must = teleportMode() and { { "ClickDamage", 1 } } or { { "ExtraHealth", 2 }, { "ClickDamage", 1 } }
			for _, m in must do
				local cost = owned(d, m[1]) < m[2] and upgradeCost(d, m[1])
				if cost then return m[1], cost end
			end
		end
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
		if Config.bossAutoUpgrade ~= true or os.clock() - upgradeFailedAt < 120 then return end
		local moved = false
		for _ = 1, 25 do
			local d = data()
			if not d or blocked() then break end
			local name, cost = nextUpgrade(d)
			if not name or (d.BossTokens or 0) < cost then break end
			if not moved then moved = true; hold(true); goTo(PAD) end
			local before = owned(d, name)
			fire("BuyGlacierBossUpgrade", name)
			local t0 = os.clock()
			repeat task.wait(0.1); d = data() until not d or os.clock() - t0 > 4 or owned(d, name) > before
			if not d or owned(d, name) <= before then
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
	local function progress(d)
		local e = d.EventRewards and d.EventRewards[TRACK_ID]
		return type(e) == "table" and tonumber(e.Progress) or 0
	end
	local trackFailedAt = -math.huge
	local function claimTrack()
		if Config.bossAutoTrack ~= true or os.clock() - trackFailedAt < 60 then return end
		local levels = track()
		if not levels or (EventRewards.IsAvailable and not EventRewards.IsAvailable()) then return end
		for _ = 1, 80 do
			local d = data()
			if not d or blocked() then return end
			if Config.bossTrackAfterUpgrades ~= false and Config.bossAutoUpgrade == true and nextUpgrade(d) then return end
			local p = progress(d)
			local lvl = levels[p + 1]
			if not lvl then return end
			local cost = lvl.Cost and lvl.Cost.Amount or math.huge
			if (d.BossTokens or 0) < cost then return end
			fire("ClaimEventReward", TRACK_ID, p + 1)
			local t0 = os.clock()
			repeat task.wait(0.15); d = data() until not d or os.clock() - t0 > 4 or progress(d) > p
			if not d or progress(d) <= p then
				trackFailedAt = os.clock()
				log(("Boss Track level %d didn't claim (full inventory?), trying again in 1 minute"):format(p + 1))
				return
			end
			local reward = lvl.Reward or {}
			if reward.Type == "Pet" then petCard(reward, "Boss Track") end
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

	local refused = nil -- lowest level the game would not start
	local function bestUnlocked(d)
		return math.max(3, tonumber(d.MinigameLevels and d.MinigameLevels[NAME]) or 3)
	end
	local function pickDifficulty(d)
		local have = bestUnlocked(d)
		local want = LEVEL[Config.bossDifficulty] or 5
		if Config.bossUnlockFirst ~= false and have < 5 then want = 5 end
		-- the saved level can be out of date: try one above it until the game refuses
		want = math.min(want, refused and refused - 1 or math.max(have, want))
		while Config.bossStepDown ~= false and want > 1 and (timeouts[DIFFS[want]] or 0) >= 2 do want -= 1 end
		if Config.bossWaitForUpgrades ~= false and d.GlacierBossUpgrades then
			local need = needs()
			while want > 2 do
				local n = need[DIFFS[want]]
				if not n or owned(d, n[1]) >= n[2] then break end
				want -= 1
			end
		end
		return DIFFS[want]
	end

	local function fmt(n)
		local s = tostring(math.floor(tonumber(n) or 0))
		repeat local k; s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
		return s
	end
	local note = ""
	local function updateStatus()
		local lines = {}
		local d = data()
		if F then
			table.insert(lines, ("Fighting %s · boss %s hp · you %s hp · %d clicks"):format(tostring(F.difficulty or "?"), fmt(F.bossHp), fmt(F.playerHp), F.clicks))
		elseif note ~= "" then
			table.insert(lines, note)
		end
		table.insert(lines, ("Won %d · Lost %d this session"):format(results.won, results.lost))
		if d then
			table.insert(lines, ("Boss Helmets %s · Gems %s · best difficulty %s"):format(fmt(d.BossTokens), fmt(d.Gems), DIFFS[math.min(bestUnlocked(d), 5)]))
			if UPGRADES then
				local parts = {}
				for _, name in ORDERS["Damage first"] do
					local u = UPGRADES[name]
					if u then table.insert(parts, ("%s %d/%d"):format(u.Name or name, owned(d, name), #(u.Upgrades or {}))) end
				end
				table.insert(lines, "Upgrades: " .. table.concat(parts, " · "))
			end
			local levels = track()
			if levels then
				local p = progress(d)
				local nxt = levels[p + 1]
				table.insert(lines, ("Boss Track %d/%d%s"):format(p, #levels, nxt and (" · next costs " .. fmt(nxt.Cost and nxt.Cost.Amount) .. " helmets") or " · done"))
			end
		end
		if lastLog ~= "" then table.insert(lines, "Last: " .. lastLog) end
		setStatus(table.concat(lines, "\n"))
	end

	local function startNext()
		local d = data()
		if Config.bossAutoStart ~= true or not d then note = ""; return end
		local left = (d.Cooldowns and d.Cooldowns[NAME] or 0) - now()
		local tickets = d.Powerups and d.Powerups["Super Ticket"] or 0
		local reserve = tonumber(Config.bossGemReserve) or 0
		if left > 0 and Config.bossSuperTickets == true and tickets > 0 then
			fire("SkipMinigameCooldown", NAME)
			log("used a Super Ticket to skip the cooldown")
			task.wait(2)
		elseif left > 0 then
			local s = math.floor(left)
			note = ("Next fight in %d:%02d"):format(s // 60, s % 60)
		elseif (d.Gems or 0) < FIGHT_GEMS + reserve then
			note = ("Waiting for gems: %s / %s"):format(fmt(d.Gems), fmt(FIGHT_GEMS + reserve))
		else
			local diff = pickDifficulty(d)
			note = "Starting " .. diff
			useElixir()
			hold(true)
			goTo(MACHINE)
			if blocked() or Config.bossAutoStart ~= true then hold(false); return end
			fire("StartMinigame", NAME, diff)
			local t0 = os.clock()
			while not F and os.clock() - t0 < 8 do task.wait(0.2) end
			if F then
				if lastResult and lastResult.win and refused and LEVEL[lastResult.difficulty] == refused - 1 then refused = nil end
				note = ""
			else
				hold(false)
				if LEVEL[diff] > 3 and LEVEL[diff] > bestUnlocked(d) then
					refused = LEVEL[diff]
					log(diff .. " is not unlocked yet: playing the one below")
				else
					note = "The boss didn't start, retrying in 20s"
					task.wait(20)
				end
			end
		end
	end

	task.spawn(function()
		task.wait(3)
		while env.alive() do
			task.wait(1)
			pcall(updateStatus)
			if blocked() or F then continue end
			hold(false)
			local ok, err = pcall(function()
				buyUpgrades()
				claimTrack()
				startNext()
			end)
			if not ok then hold(false); log("error: " .. tostring(err)) end
		end
	end)
end
-- END shared boss
	local bossTab = scriptStateOG:AddTab({ Title = "Boss", Icon = "swords" })
	local ui = {}
	function ui.section(title) bossTab:AddSection(title) end
	function ui.status(title)
		local card = bossTab:AddParagraph({ Title = title, Content = "Loading..." })
		return function(text) pcall(card.SetDesc, card, text) end
	end
	local function store(key, v) Config[key] = v; saveConfig() end
	local function initial(key, default) if Config[key] == nil then return default end return Config[key] end
	function ui.toggle(key, title, desc, default)
		bossTab:AddToggle(key, { Title = title, Description = desc, Default = initial(key, default),
			Callback = function(v) store(key, v == true) end })
	end
	function ui.dropdown(key, title, desc, values, default)
		bossTab:AddDropdown(key, { Title = title, Description = desc, Values = values, Default = initial(key, default), Multi = false,
			Callback = function(v) store(key, type(v) == "string" and v or default) end })
	end
	function ui.input(key, title, desc, placeholder, parse)
		bossTab:AddInput(key, { Title = title, Description = desc, Default = tostring(initial(key, parse(placeholder))), Placeholder = placeholder,
			Callback = function(v) store(key, parse(v)) end })
	end
	BossFeature({
		storage = ReplicatedStorage, config = Config, ui = ui,
		save = saveConfig, player = LocalPlayer.Name,
		request = (syn and syn.request) or http_request or request or (http and http.request),
		encode = function(t) return HttpService:JSONEncode(t) end,
		decode = function(s) return HttpService:JSONDecode(s) end,
		data = function() return profileStore and profileStore:IsReady() and profileStore:Get() or nil end,
		root = function()
			local c = LocalPlayer.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local r = c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
			return h and h.Health > 0 and r or nil
		end,
		alive = isCurrentRun,
		paused = function() return Config.safeMode == true end,
		-- egg / rift teleports and hatching wait while the boss has the character
		hold = function(on)
			if on and activeStates.BGSI_Lite_PauseHatching then pcall(activeStates.BGSI_Lite_PauseHatching, 3) end
			activeStates.BGSI_Lite_HoldPosition = on or nil
			activeStates.BGSI_Lite_BossBusy = on or nil
		end,
		inArena = function()
			local arena = Workspace:FindFirstChild("Arena")
			return arena and arena:FindFirstChild("ZoneArea") and arena:FindFirstChild("Barrier") and arena or nil
		end,
	})
end
end
}
