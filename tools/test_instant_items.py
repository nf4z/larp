"""Offline checks for dashboard item use: the fast path, the fallback hand-off,
the worker's reports, and the item list. Runs the real block from
src/larplite.lua against a mocked game and a simulated server.

    python tools/test_instant_items.py
"""
import os
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = os.environ.get("LUAU") or str(ROOT / ".tools" / "luau" / "luau.exe")
START = "-- Item use from the local dashboard."
END = "\t\t\tframeConnection:Disconnect()\n\t\tend)\n"

HARNESS = r"""
local clock = 0
function tick() return clock end
local running = false
function isCurrentRun() return running end
local task = {
	wait = function(seconds) clock += (seconds or 0.03); return seconds end,
	spawn = function(fn, ...) fn(...) end,
}

-- A server that takes requests after `latency` seconds, or ignores them.
local server = { latency = 0.1, ignore = false, owned = {}, due = {}, fired = {} }
local function settle()
	for index = #server.due, 1, -1 do
		local change = server.due[index]
		if clock >= change.at then
			server.owned[change.key] = math.max(0, (server.owned[change.key] or 0) - change.amount)
			table.remove(server.due, index)
		end
	end
end
local function keyOf(item) return item.Type .. "|" .. item.Name .. "|" .. tostring(item.Level or "") end
local remoteEvent = {}
function remoteEvent:FireServer(action, name, a, b)
	table.insert(server.fired, { action = action, name = name, a = a, b = b })
	if server.ignore then return end
	local key, amount
	if action == "UsePotion" then key, amount = "Potion|" .. name .. "|" .. tostring(a or ""), b or 1
	elseif action == "UseFragment" then key, amount = "Powerup|" .. name .. " Fragment|", 1
	elseif action == "UseGift" then key, amount = "Powerup|" .. name .. "|", a
	else return end
	table.insert(server.due, { key = key, amount = amount, at = clock + (server.lateBy or server.latency) })
end
local itemUtil = {
	GetOwnedAmount = function(_, _, item) settle(); return server.owned[keyOf(item)] or 0 end,
	GetName = function(_, item) return item.Name .. (item.Level and (" " .. item.Level) or "") end,
	GetDescription = function(_, item) return "about " .. item.Name end,
}
local profileStore = { IsReady = function() return true end, Get = function() return {} end }
local potionData = { Lucky = { Buff = { Expiry = { 1, 2, 3 } } } }
local giftData = { ["Mystery Box"] = { Type = "Gift" }, ["Shiny Fragment"] = { Type = "Fragment" }, Trophy = { Type = "Other" } }
local Config = { safeMode = false }
local LocalPlayer = { UserId = 42 }
local ReplicatedStorage = { Shared = { Data = { Runes = {} } } }
local function safeRequireTable(fn) local ok, v = pcall(fn); return ok and v or nil end
local function require(x) return x end
local encoded = {}
local HttpService = {
	JSONEncode = function(_, value) table.insert(encoded, value); return "#" .. #encoded end,
	JSONDecode = function(_, body) if body == "ok" then return { ok = true } end; error("bad json") end,
}
local RunService = { Heartbeat = { Connect = function() return { Disconnect = function() end } end } }
local discoveredDashboardRelayPort = 17676
local dashboardIngestToken = "t"
local posts = {}
local function dashboardRequest(options)
	table.insert(posts, options)
	return { StatusCode = 200, Body = "ok" }
end
local pendingDashboardCommandResults = {}
local activeStates = {
	BGSI_Lite_DashboardRelayAvailable = false,
	BGSI_Lite_DashboardHandledCommands = {},
	BGSI_Lite_SafeDashboardBuild = function(builder, fallback)
		local ok, value = pcall(builder)
		return ok and type(value) == "table" and value or fallback
	end,
	BGSI_Lite_GetDashboardItemIcon = function(item) return { imageAssetId = "7", imageLayers = { { imageAssetId = "7", scale = 1 } } } end,
}
local slowCalls = {}
activeStates.BGSI_Lite_UsePotionAmount = function(name, level, amount)
	table.insert(slowCalls, { name = name, level = level, amount = amount })
	server.owned["Potion|" .. name .. "|" .. tostring(level or "")] -= amount
	return amount
end
activeStates.BGSI_Lite_UseItemViaInventory = function(item, amount)
	table.insert(slowCalls, { name = item.Name, amount = amount })
	server.owned[keyOf(item)] -= amount
	return amount
end

__BLOCK__

running = true
local failures = 0
local function check(label, condition, detail)
	if condition then print("ok   " .. label)
	else failures += 1; print("FAIL " .. label .. (detail and (" -- " .. tostring(detail)) or "")) end
end
local function reset(owned)
	server.owned, server.due, server.fired, server.ignore, server.lateBy = owned, {}, {}, false, nil
	table.clear(slowCalls); table.clear(posts); table.clear(encoded); table.clear(pendingDashboardCommandResults)
end
local use = activeStates.BGSI_Lite_UseDashboardItem

reset({ ["Potion|Lucky|2"] = 100 })
local before = clock
local used = use({ itemType = "Potion", itemName = "Lucky", level = 2, quantity = 30 })
check("fast path uses 30 potions in one request", used == 30 and #server.fired == 1 and server.fired[1].b == 30, used)
check("fast path leaves the slow path alone", #slowCalls == 0)
check("fast path finishes within a ping", clock - before < 0.3, clock - before)
check("owned count drops by exactly 30", server.owned["Potion|Lucky|2"] == 70)

reset({ ["Potion|Lucky|1"] = 10 })
server.ignore = true
used = use({ itemType = "Potion", itemName = "Lucky", level = 1, quantity = 4 })
check("ignored request hands the rest to the slow path", #slowCalls == 1 and slowCalls[1].amount == 4, #slowCalls)
check("slow path result is returned", used == 4)

reset({ ["Potion|Lucky|1"] = 10 })
server.lateBy = 0.8
used = use({ itemType = "Potion", itemName = "Lucky", level = 1, quantity = 4 })
check("a late answer within the grace window is not used twice", #slowCalls == 0 and server.owned["Potion|Lucky|1"] == 6, server.owned["Potion|Lucky|1"])

reset({ ["Powerup|Shiny Fragment|"] = 9 })
used = use({ itemType = "Powerup", itemName = "Shiny Fragment", quantity = 5 })
check("one-per-request items keep going on the fast path", used == 5 and #server.fired == 5 and #slowCalls == 0, #server.fired)

reset({ ["Powerup|Mystery Box|"] = 120 })
used = use({ itemType = "Powerup", itemName = "Mystery Box", quantity = 120 })
check("gifts go 50 at a time", used == 120 and #server.fired == 3 and server.fired[1].a == 50, #server.fired)

reset({ ["Potion|Lucky|1"] = 3 })
used = use({ itemType = "Potion", itemName = "Lucky", level = 1, quantity = 50 })
check("never uses more than is owned", used == 3 and server.fired[1].b == 3)

reset({})
local ok, err = pcall(use, { itemType = "Potion", itemName = "Lucky", level = 1, quantity = 1 })
check("unowned item errors", not ok and tostring(err):find("no longer owned") ~= nil, err)

reset({ ["Powerup|Trophy|"] = 2 })
ok, err = pcall(use, { itemType = "Powerup", itemName = "Trophy", quantity = 1 })
check("unusable item errors", not ok and tostring(err):find("cannot be used") ~= nil, err)

-- The worker over the relay: running, then done with fresh counts.
reset({ ["Potion|Lucky|1"] = 10, ["Potion|Lucky|3"] = 1 })
activeStates.BGSI_Lite_DashboardRelayAvailable = true
activeStates.BGSI_Lite_QueueDashboardItem({ id = 7, type = "use-item", itemType = "Potion", itemName = "Lucky", level = 1, quantity = 2 })
local reports = {}
for _, value in ipairs(encoded) do if value.status then table.insert(reports, value) end end
check("worker reports running then done", #reports == 2 and reports[1].status == "running" and reports[2].status == "done", #reports)
check("done report says how many were used", reports[2] and reports[2].used == 2)
check("done report carries fresh item counts", reports[2] and reports[2].items and reports[2].items[1].amount == 8
	and reports[2].items[1].name == "Lucky 1" and reports[2].items[1].usable == true, reports[2] and reports[2].items and #reports[2].items)
check("reports go to the relay's result endpoint", #posts == 2 and posts[2].Url == "http://127.0.0.1:17676/v1/result")
check("nothing waits for a heartbeat", #pendingDashboardCommandResults == 0)

reset({ ["Potion|Lucky|1"] = 10 })
activeStates.BGSI_Lite_QueueDashboardItem({ id = 8, type = "use-item", itemType = "Potion", itemName = "Nope", level = 1, quantity = 2 })
reports = {}
for _, value in ipairs(encoded) do if value.status then table.insert(reports, value) end end
check("failures report the reason without a source location", reports[2] and reports[2].status == "failed"
	and reports[2].error == "The selected item is no longer owned", reports[2] and reports[2].error)

-- Without the relay (web dashboard) results ride the next heartbeat.
reset({ ["Potion|Lucky|1"] = 10 })
activeStates.BGSI_Lite_DashboardRelayAvailable = false
activeStates.BGSI_Lite_QueueDashboardItem({ id = 9, type = "use-item", itemType = "Potion", itemName = "Lucky", level = 1, quantity = 1 })
check("without the relay the result waits for the heartbeat", #pendingDashboardCommandResults == 1
	and pendingDashboardCommandResults[1].id == 9 and pendingDashboardCommandResults[1].success == true)

reset({ ["Potion|Lucky|1"] = 1, ["Potion|Lucky|2"] = 2 })
local items = activeStates.BGSI_Lite_BuildDashboardItems()
check("item list holds only owned items, sorted", #items == 2 and items[1].key == "Potion|Lucky|1|" and items[2].amount == 2, #items)
check("signature changes with counts", activeStates.BGSI_Lite_DashboardItemsSignatureOf(items) == "Potion|Lucky|1|=1;Potion|Lucky|2|=2")

if failures > 0 then error(failures .. " check(s) failed") end
print("all instant item checks passed")
"""


def main():
    source = (ROOT / "src" / "larplite.lua").read_text(encoding="utf-8").replace("\r\n", "\n")
    start = source.index(START)
    end = source.index(END, start) + len(END)
    block = source[start:end]
    with tempfile.TemporaryDirectory() as directory:
        script = pathlib.Path(directory) / "instant_items.luau"
        script.write_text(HARNESS.replace("__BLOCK__", block), encoding="utf-8")
        result = subprocess.run([LUAU, str(script)], capture_output=True, text=True)
    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
