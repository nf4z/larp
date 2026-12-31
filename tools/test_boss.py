"""Simulated Glacier Guardian fights against shared_src/boss.lua (needs .tools/luau/luau.exe)."""
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MOCKS = r'''
local clock, queue = 0, {}
local function resume(co, ...) local ok, e = coroutine.resume(co, ...); if not ok then error(e .. debug.traceback(co)) end end
task = {
	spawn = function(f, ...) local co = coroutine.create(f); resume(co, ...) end,
	wait = function(s) table.insert(queue, { at = clock + math.max(s or 1/60, 1/60), co = coroutine.running() }); coroutine.yield() end,
}
os = { clock = function() return clock end, time = function() return 1000 end }
local function run(untilT)
	while true do
		local best
		for i, q in queue do if not best or q.at < queue[best].at then best = i end end
		if not best or queue[best].at > untilT then break end
		local q = table.remove(queue, best)
		clock = q.at
		resume(q.co)
	end
	clock = untilT
end
workspace = { GetServerTimeNow = function() return 1000 + clock end }
CFrame = { new = function(p) return { Position = p } end }
local handlers, fired = {}, {}
local print = print
local Remote = {
	Event = function(name) return { Connect = function(_, f) handlers[name] = f; return { Disconnect = function() end } end } end,
	FireServer = function(_, ...) table.insert(fired, { ... }) end,
}
local Bosses = { ["Glacier Guardian"] = { ClickCooldown = 0.25, WalkSpeed = 60, HitLeniency = 1 } }
local modules = { Remote = Remote, Bosses = Bosses }
local function node(name) return { name = name, WaitForChild = function(_, n) return node(n) end } end
require = function(n) return modules[n.name] end
'''

TEST = r'''
local V = vector.create
local root = setmetatable({}, { __index = function(t, k) return rawget(t, "cf") and t.cf.Position end })
local pos = V(0, 5, -70)
root = setmetatable({}, {
	__index = function(_, k) if k == "Position" then return pos end end,
	__newindex = function(_, k, v) if k == "CFrame" then pos = v.Position end end,
})
local none = function() end
local BOSS_SHAPES = {
	AOE = { Kind = "Rings", Gap = 10 }, SlashSideways = { Kind = "Cone", Radius = 75, Angle = 150 },
	SlashVertical = { Kind = "Line", Length = 110, Width = 20 }, Throw = { Kind = "Circle", Radius = 16, At = "Target" },
}
-- the game's hit rule (BossUtil:IsInsideAttack, leniency 1)
local function hit(sh, facing, target, p, w)
	local rel = V(p.X, 0, p.Z)
	if sh.Kind == "Circle" then return vector.magnitude(V(p.X - target.X, 0, p.Z - target.Z)) <= sh.Radius - 1 end
	if sh.Kind == "Rings" then
		local into = (vector.magnitude(rel) - vector.magnitude(V(target.X, 0, target.Z)) + w / 2) % (w + sh.Gap)
		return 1 <= into and into <= w - 1
	end
	if sh.Kind == "Line" then
		local f = vector.dot(rel, facing)
		return f >= 0 and f <= sh.Length - 1 and math.abs(vector.dot(rel, vector.cross(facing, V(0, 1, 0)))) <= sh.Width / 2 - 1
	end
	local m = vector.magnitude(rel)
	if m > sh.Radius - 1 then return false end
	local edge = math.rad(sh.Angle) / 2 - math.acos(math.clamp(vector.dot(rel / m, facing), -1, 1))
	return edge >= 0 and 1 <= m * math.sin(math.min(edge, math.pi / 2))
end

for _, mode in { "Teleport", "Walk" } do
	local config = { bossAutoFight = true, bossMoveMode = mode }
	queue, handlers, fired = {}, {}, {}
	local alive = true
	BossFeature({
		storage = node("root"), config = config,
		ui = { section = none, status = function() return none end, toggle = none, dropdown = none, input = none },
		data = function() return nil end, root = function() return root end,
		alive = function() return alive end, paused = function() return false end, hold = none, inArena = function() return nil end,
		save = none,
	})
	pos = V(500, 40, 500) -- still on the Overworld: must be moved into the arena
	handlers.StartMinigame({ Name = "Glacier Guardian", Difficulty = "Demon", Boss = { Origin = V(0, 0, 0), StartsAt = 1000 + clock }, FinishAt = 2000 + clock })
	run(clock + 1)
	assert(vector.magnitude(pos - V(0, 5, 0)) < 100, mode .. ": not moved into the arena")
	local rng, hits, total, inZone, samples = Random(7), 0, 0, 0, 0
	local names = { "AOE", "SlashSideways", "SlashVertical", "Throw" }
	local zonePos, zoneId = V(50, 0, 0), 0
	for i = 1, 60 do
		if i % 5 == 1 then
			local a = rng(0, 628) / 100
			local from = zoneId > 0 and zoneId or nil
			zoneId += 1
			zonePos = V(math.cos(a) * 55, 0, math.sin(a) * 55)
			handlers.BossZone(zoneId, zonePos, 8, 1000 + clock + 0.5, nil, from)
		end
		local batch, pair = {}, i % 2 == 0 and { "Throw", rng(1, 3) == 1 and "AOE" or "SlashVertical" } or { names[rng(1, 4)] }
		for k, name in pair do
			local a = rng(0, 628) / 100
			local facing = if name == "Throw" then V(0, 0, -1) else vector.normalize(V(pos.X + math.cos(a) * 5, 0, pos.Z + math.sin(a) * 5))
			table.insert(batch, { Id = i * 10 + k, Attack = name, Facing = facing, Target = pos, StartedAt = 1000 + clock, HitAt = 1000 + clock + 1.6 })
		end
		handlers.BossAttack(batch)
		run(clock + 1.6)
		for _, atk in batch do
			total += 1
			if hit(BOSS_SHAPES[atk.Attack], atk.Facing, atk.Target, pos, 32) then hits += 1 end
			handlers.BossAttackResolved(atk.Id, 100)
		end
		run(clock + 0.2)
		samples += 1
		if vector.magnitude(V(pos.X - zonePos.X, 0, pos.Z - zonePos.Z)) <= 8 then inZone += 1 end
	end
	local clicks = 0
	for _, f in fired do if f[1] == "BossClick" then clicks += 1 end end
	print(("%s: %d/%d attacks hit, %d%% of samples in a zone, %d clicks"):format(mode, hits, total, inZone * 100 // samples, clicks))
	assert(clicks > 200, "not clicking")
	assert(hits <= total * (mode == "Teleport" and 0.03 or 0.15), "dodging failed")
	handlers.FinishMinigame("Win", {})
	alive = false
	run(clock + 5)
end
-- two fights in a row with the arena left behind, and the webhook cards
do
	queue, handlers, fired = {}, {}, {}
	local alive, posts = true, {}
	local arena = { FindFirstChild = function() return { Position = V(0, 0, 0) } end }
	local left = false
	BossFeature({
		storage = node("root"), config = { bossAutoStart = true, bossSuperElixir = false, bossWebhook = "https://discord.com/api/webhooks/1/x" },
		ui = { section = none, status = function() return none end, toggle = none, dropdown = none, input = none },
		data = function() return { Gems = 1e6, BossTokens = 7055, Cooldowns = {}, MinigameLevels = {} } end,
		root = function() return root end, save = none, player = "Tester",
		request = function(r)
			if r.Method == "GET" then return { StatusCode = 200, Body = { data = { { state = "Completed", imageUrl = "https://x/p.png" } } } } end
			table.insert(posts, r.Body); return { StatusCode = 204 }
		end,
		encode = function(t) return t end, decode = function(t) return t end,
		alive = function() return alive end, paused = function() return false end, hold = none,
		inArena = function() return left and arena or nil end,
	})
	local function starts()
		local n = 0
		for _, f in fired do if f[1] == "StartMinigame" then n += 1 end end
		return n
	end
	for round = 1, 2 do
		run(clock + 8)
		assert(starts() == round, "fight " .. round .. " was not started")
		handlers.StartMinigame({ Name = "Glacier Guardian", Difficulty = "Demon", Boss = { Origin = V(0, 0, 0), StartsAt = 1000 + clock }, FinishAt = 1200 + clock })
		run(clock + 3)
		left = true
		handlers.FinishMinigame("Win", { { Type = "Currency", Currency = "BossTokens", Amount = 8 }, { Type = "Pet", Name = "Silent Knight", Amount = 1, Shiny = true } })
	end
	run(clock + 10)
	assert(starts() == 3, "no third fight")
	-- dropped as it opens: a card with the reason
	handlers.StartMinigame({ Name = "Glacier Guardian", Difficulty = "Demon", Boss = { Origin = V(0, 0, 0), StartsAt = 1000 + clock }, FinishAt = 1200 + clock })
	handlers.FinishMinigame("Lose", {}, true)
	run(clock + 10)
	local dropped = table.remove(posts).components[1].components[1].content
	assert(dropped:find("was dropped from") and dropped:find("died true") and dropped:find("2 won %· 0 lost"), dropped)
	print(dropped)
	assert(#posts == 4, "expected 4 cards, got " .. #posts)
	print(posts[1].components[1].components[1].content)
	print(posts[2].components[1].components[1].components[1].content)
	alive = false
	run(clock + 40)
end
print("PASS")
'''
RANDOM = r'''
function Random(seed)
	local s = seed
	return function(a, b) s = (s * 1103515245 + 12345) % 2147483648; return a + (s // 65536) % (b - a + 1) end
end
'''

with tempfile.TemporaryDirectory() as folder:
    script = Path(folder) / 'boss_sim.luau'
    boss = (ROOT / 'shared_src/boss.lua').read_text(encoding='utf-8')
    script.write_text(MOCKS + RANDOM + boss + TEST, encoding='utf-8')
    result = subprocess.run([str(ROOT / '.tools/luau/luau.exe'), str(script)], capture_output=True, text=True)
    print(result.stdout + result.stderr)
    raise SystemExit(0 if 'PASS' in result.stdout else 1)
