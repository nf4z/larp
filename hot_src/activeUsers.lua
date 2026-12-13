-- @hot activeUsers 1
-- Live module: the shared "Active Users" Discord board. Loaded by the hub's live-module
-- system (see "Live modules" in bgsiscript); a newer version here replaces the running one
-- without reloading the hub. Returns function(ctx) -> {Stop = function(reason) end}.
return function(ctx)
local HttpService = ctx.HttpService
local player = ctx.player

-- One shared Discord message lists every running account, grouped by session (machine).
-- Every account edits only its own line: read the message, drop lines older than
-- ACTIVE_STALE_AFTER, replace its own line, write it back, then re-check that it stuck.
-- Each line's last-update time is stored invisibly as zero-width characters at its end, so
-- the board shows only names. Session = this PC's shared session file in the executor
-- workspace (every account on one PC), else the account alone.
local ACTIVE_REFRESH = 60
local ACTIVE_STALE_AFTER = 180
local ACTIVE_HEADER = "^### Session `?([%w]+)`?"
local ACTIVE_ZW = {0x200B, 0x200C, 0x200D, 0x2060} -- base-4 digits, all invisible in Discord
local ACTIVE_ZW_DIGIT = {[0x200B] = 0, [0x200C] = 1, [0x200D] = 2, [0x2060] = 3}
local activeBoardUrl = ctx.discordWebhookUrl(ctx.SESSION_WEBHOOK .. "/messages/" .. ctx.ACTIVE_USERS_MESSAGE_ID, false)

local function shortCode(text)
    local hash = 5381
    for i = 1, #text do hash = (hash * 33 + string.byte(text, i)) % 4294967296 end
    local alphabet, out = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789", ""
    for _ = 1, 5 do
        local index = hash % 32
        out = out .. alphabet:sub(index + 1, index + 1)
        hash = (hash - index) / 32
    end
    return out
end

local sessionCode
local function activeSessionCode()
    if sessionCode then return sessionCode end
    -- The executor's shared workspace file is the same for every account on this PC.
    -- gethwid() is not: executors return a different value for each Roblox client, which
    -- put every account in its own session (v173).
    local ok, code = pcall(ctx.getOrCreateLocalSessionId)
    local source = "shared session file"
    if ok and code then
        sessionCode = code
    else
        sessionCode, source = shortCode("roblox:" .. tostring(player.UserId)), "this account only (no executor file access)"
    end
    ctx.Log("session " .. sessionCode .. " from " .. source)
    return sessionCode
end

local function hideStamp(stamp)
    local out = {}
    for i = 15, 0, -1 do
        local digit = math.floor(stamp / 4 ^ i) % 4
        out[#out + 1] = utf8.char(ACTIVE_ZW[digit + 1])
    end
    return table.concat(out)
end

-- Splits a board line into its visible text and hidden timestamp.
local function readStamp(line)
    local visible, stamp, digits = {}, 0, 0
    local ok = pcall(function()
        for _, code in utf8.codes(line) do
            local digit = ACTIVE_ZW_DIGIT[code]
            if digit then stamp = stamp * 4 + digit; digits = digits + 1
            else visible[#visible + 1] = utf8.char(code) end
        end
    end)
    if not ok then return line, nil end
    return table.concat(visible), digits == 16 and stamp or nil
end

local function escapeName(text) return (tostring(text):gsub("[%c]", ""):gsub("[_*~`|\\]", "\\%0")) end
local function unescapeName(text) return (text:gsub("\\(.)", "%1")) end

-- Returns status, body. A 429 waits out Discord's retry_after first.
local function activeBoardRequest(method, payload)
    local ok, response = pcall(ctx.request, {
        Url = activeBoardUrl,
        Method = method,
        Headers = {["Content-Type"] = "application/json"},
        Body = payload and HttpService:JSONEncode(payload) or nil,
    })
    if not ok or type(response) ~= "table" then return nil end
    local status = tonumber(response.StatusCode or response.Status or response.status_code)
    local body = response.Body or response.body
    if status == 429 then
        local decoded, info = pcall(HttpService.JSONDecode, HttpService, body or "")
        local retry = decoded and type(info) == "table" and tonumber(info.retry_after) or 5
        task.wait(math.clamp(retry, 1, 60) + math.random())
    end
    return status, body
end

local function activeBoardText(body)
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body or "")
    if not ok or type(data) ~= "table" then return nil end
    local parts = {}
    local function walk(list)
        if type(list) ~= "table" then return end
        for _, component in ipairs(list) do
            if type(component) == "table" then
                if component.type == 10 and type(component.content) == "string" then table.insert(parts, component.content) end
                walk(component.components)
            end
        end
    end
    walk(data.components)
    if #parts == 0 and type(data.content) == "string" then parts[1] = data.content end
    return table.concat(parts, "\n")
end

local function parseActiveBoard(text)
    local entries, group = {}, nil
    for line in (text or ""):gmatch("[^\n]+") do
        local visible, stamp = readStamp(line)
        local code = visible:match(ACTIVE_HEADER)
        if code then
            group = code
        elseif group and stamp then
            local display, username = visible:match("^%*%*(.-)%*%* %(@(.-)%)%s*$")
            if username then
                table.insert(entries, {group = group, display = unescapeName(display),
                    username = unescapeName(username), at = stamp})
            end
        end
    end
    return entries
end

-- Returns the board as text blocks: header, one per session, footer.
local function renderActiveBoard(entries)
    local groups, codes = {}, {}
    for _, entry in ipairs(entries) do
        if not groups[entry.group] then groups[entry.group] = {}; table.insert(codes, entry.group) end
        table.insert(groups[entry.group], entry)
    end
    table.sort(codes, function(a, b)
        if #groups[a] ~= #groups[b] then return #groups[a] > #groups[b] end
        return a < b
    end)
    local blocks = {"# Active Users\n**" .. #entries .. "** accounts across **" .. #codes .. "** sessions"
        .. (#entries == 0 and "\n_Waiting for active accounts…_" or "")}
    for _, code in ipairs(codes) do
        local list = groups[code]
        table.sort(list, function(a, b) return a.username:lower() < b.username:lower() end)
        local lines = {"### Session `" .. code .. "`"}
        for _, entry in ipairs(list) do
            table.insert(lines, "**" .. escapeName(entry.display) .. "** (@" .. escapeName(entry.username) .. ")"
                .. hideStamp(entry.at))
        end
        table.insert(blocks, table.concat(lines, "\n"))
    end
    table.insert(blocks, "-# Updates every minute · accounts drop off "
        .. math.floor(ACTIVE_STALE_AFTER / 60) .. " min after their last update")
    return blocks
end

local function boardLength(blocks)
    local total = 0
    for _, block in ipairs(blocks) do total = total + (utf8.len(block) or #block) end
    return total
end

-- Text blocks split by Discord's divider components. A message holds at most 40 components,
-- so sessions past the 17th share one block, separated by blank lines instead.
local function boardComponents(blocks)
    local MAX_SECTIONS = 17
    local header, footer = blocks[1], blocks[#blocks]
    local sessions = {}
    for index = 2, #blocks - 1 do sessions[#sessions + 1] = blocks[index] end
    if #sessions > MAX_SECTIONS then
        local rest = {}
        for index = MAX_SECTIONS, #sessions do rest[#rest + 1] = sessions[index] end
        for index = #sessions, MAX_SECTIONS, -1 do sessions[index] = nil end
        sessions[MAX_SECTIONS] = table.concat(rest, "\n\n")
    end
    local children = {{type = 10, content = header}}
    for _, block in ipairs(sessions) do
        table.insert(children, {type = 14, divider = true, spacing = 1})
        table.insert(children, {type = 10, content = block})
    end
    table.insert(children, {type = 14, divider = true, spacing = 1})
    table.insert(children, {type = 10, content = footer})
    return {{type = 17, components = children}}
end

-- Rewrites the board with this account's line refreshed (or removed). Returns ok, status.
local function publishActiveLine(remove)
    local status, body = activeBoardRequest("GET")
    if status ~= 200 then return false, status end
    local text = activeBoardText(body)
    if not text then return false, status end
    local now, me = os.time(), player.Name
    local entries = {}
    for _, entry in ipairs(parseActiveBoard(text)) do
        if entry.username ~= me and now - entry.at <= ACTIVE_STALE_AFTER then table.insert(entries, entry) end
    end
    if not remove then
        table.insert(entries, {group = activeSessionCode(), display = tostring(player.DisplayName),
            username = me, at = now, self = true})
    end
    local blocks = renderActiveBoard(entries)
    while boardLength(blocks) > 3900 do -- Discord's limit: drop the stalest other line
        local oldest
        for index, entry in ipairs(entries) do
            if not entry.self and (not oldest or entry.at < entries[oldest].at) then oldest = index end
        end
        if not oldest then break end
        table.remove(entries, oldest)
        blocks = renderActiveBoard(entries)
    end
    local patched = activeBoardRequest("PATCH", {
        flags = 32768,
        allowed_mentions = {parse = {}},
        components = boardComponents(blocks),
    })
    return patched ~= nil and patched >= 200 and patched < 300, patched
end

local function activeLineListed()
    local status, body = activeBoardRequest("GET")
    local text = status == 200 and activeBoardText(body)
    if not text then return nil end
    for _, entry in ipairs(parseActiveBoard(text)) do
        if entry.username == player.Name then return true end
    end
    return false
end


local stopped = false
task.spawn(function()
    task.wait(math.random(3, 15)) -- spread out accounts that launch together
    local lastWrite = -math.huge
    while ctx.Alive() do
        if os.clock() - lastWrite >= ACTIVE_REFRESH then
            local ok, status = publishActiveLine(false)
            if not ctx.Alive() then break end
            if ok then
                lastWrite = os.clock()
                -- Another account writing at the same moment can drop this line: re-check
                -- up to 3 times and write it back if it is missing.
                for _ = 1, 3 do
                    task.wait(math.random(3, 8))
                    if not ctx.Alive() or activeLineListed() ~= false then break end
                    publishActiveLine(false)
                end
            elseif status == 401 or status == 403 or status == 404 then
                warn("[BGSIScript] Active Users message was not found or is not editable by the configured webhook.")
                for _ = 1, 120 do if not ctx.Alive() then break end; task.wait(5) end
            else
                lastWrite = os.clock() - ACTIVE_REFRESH + 20 -- try again in 20 s
            end
        end
        task.wait(3 + math.random())
    end
end)

return {
    -- "swap": a newer version takes over and refreshes the line itself.
    -- "unload": the hub is closing, so take this account off the board.
    Stop = function(reason)
        if stopped then return end
        stopped = true
        if reason == "unload" then ctx.realTask.spawn(publishActiveLine, true) end
    end,
}
end
