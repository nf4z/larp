
-- // Services \\ --
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")

-- // Anti AFK \\ --
task.spawn(function()
    Players.LocalPlayer.Idled:Connect(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

-- // Settings \\ --
local settingsFile = "renoa_hub_settings.json"
function saveHubSettings()
    pcall(function()
        writefile(settingsFile, HttpService:JSONEncode(getgenv().HubSettings))
    end)
end
function loadHubSettings()
    local success, saved = pcall(function() return readfile(settingsFile) end)
    if success and saved then
        -- Preserve source loader behavior: invalid JSON raises an error.
        getgenv().HubSettings = HttpService:JSONDecode(saved)
    else
        getgenv().HubSettings = {}
    end
end
loadHubSettings()
print("[Hub] Loading WindUI...")

-- // WindUI external dependency \ --
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

-- WindUI defaults to gethui()/CoreGui. Game-module calls can run with a
-- context that cannot access that hierarchy, breaking both font updates
-- and parenting new sections. Keep every UI root in the player's UI tree
-- before creating the window, tabs, or callbacks.
local hubPlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
WindUI:SetParent(hubPlayerGui)
for index, name in ipairs({"ScreenGui", "NotificationGui", "DropdownGui", "TooltipGui"}) do
    local root = assert(WindUI[name], "[Hub] Missing WindUI root: " .. name)
    assert(root.Parent == hubPlayerGui, "[Hub] WindUI root was not moved to PlayerGui: " .. name)
    root.ResetOnSpawn = false
    -- WindUI's default order puts its window behind the game's menus.
    root.DisplayOrder = 1000000 + index
end


-- // Complete Window Base \\ --
local Window = WindUI:CreateWindow({
    Title = "Afbq Hub",
    Icon = "door-open",
    Author = "Bubblegum Simulator Infinity",
    Folder = "AfbqHub",
    ToggleKey = Enum.KeyCode.K,
    Size = UDim2.fromOffset(420, 320),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 160,
    HasOutline = true,
    User = { Enabled = true, Anonymous = false },
})
Window:EditOpenButton({
    Title = "Afbq Hub",
    Icon = "monitor",
    CornerRadius = UDim.new(0, 16),
    StrokeThickness = 2,
    Color = ColorSequence.new(
        Color3.fromHex("8B00FF"),
        Color3.fromHex("B84DFF")
    ),
    OnlyMobile = false,
})
getgenv().Window = Window
getgenv().WindUI = WindUI
if not getgenv().ActivityStatus then
    getgenv().ActivityStatus = { current = "Idle", trigger = false }
end

-- Shared egg scanner adapted from https://github.com/nf4z/larp/blob/main/larp
-- Reads Chunker entries, captured Add positions, and rendered instances.
-- No egg coordinates or world-name mappings are maintained here.
local EggScanner = (function()
    local storage = game:GetService("ReplicatedStorage")
    local collection = game:GetService("CollectionService")
    local tracker = getgenv().RenoaEggChunkerTracker
    if not tracker then
        tracker = {Chunkers = {}, Positions = setmetatable({}, {__mode = "k"})}
        getgenv().RenoaEggChunkerTracker = tracker
    end
    local cached, cachedList, cacheTime, cacheRevision = nil, nil, 0, -1
    local eggData, knownNames = {}, {}
    local lastDataRead, lastDiscovery = -math.huge, -math.huge
    local scanner = {}

    local function invalidate()
        tracker.Revision = (tracker.Revision or 0) + 1
    end

    local function register(chunker)
        if type(chunker) ~= "table" then return end
        if not table.find(tracker.Chunkers, chunker) then
            table.insert(tracker.Chunkers, chunker)
            invalidate()
        end
    end

    local chunkerModuleResolved = false
    local cachedChunkerModule
    local function findChunkerModule()
        if chunkerModuleResolved then return cachedChunkerModule end
        chunkerModuleResolved = true
        local shared = storage:FindFirstChild("Shared")
        local framework = shared and shared:FindFirstChild("Framework")
        local classes = framework and framework:FindFirstChild("Classes")
        local utils = shared and shared:FindFirstChild("Utils")
        local module = (classes and classes:FindFirstChild("Chunker"))
            or (utils and utils:FindFirstChild("Chunker"))
        if module and module:IsA("ModuleScript") then
            cachedChunkerModule = module
            return module
        end
        cachedChunkerModule = storage:FindFirstChild("Chunker", true)
        if cachedChunkerModule and not cachedChunkerModule:IsA("ModuleScript") then
            cachedChunkerModule = nil
        end
        return cachedChunkerModule
    end

    local function discoverChunkers()
        -- getgc is optional; rendered scanning still works without it.
        if tick() - lastDiscovery < 5 then return end
        lastDiscovery = tick()
        local module = findChunkerModule()
        if module then
            local ok, class = pcall(require, module)
            if ok and type(class) == "table" and tracker.PatchedClass ~= class then
                local originalNew, originalAdd = class.new, class.Add
                if type(originalNew) == "function" then
                    class.new = function(...)
                        local chunker = originalNew(...)
                        register(chunker)
                        return chunker
                    end
                end
                if type(originalAdd) == "function" then
                    class.Add = function(self, position, egg, ...)
                        register(self)
                        if position ~= nil and egg ~= nil then
                            tracker.Positions[egg] = position
                            invalidate()
                        end
                        return originalAdd(self, position, egg, ...)
                    end
                end
                tracker.PatchedClass = class
            end
        end
        if not tracker.GcDiscoveryDone and type(getgc) == "function" then
            tracker.GcDiscoveryDone = true
            pcall(function()
                for _, object in pairs(getgc(true)) do
                    if type(object) == "table"
                        and type(rawget(object, "_chunks")) == "table"
                        and type(rawget(object, "_loaded")) == "table"
                        and rawget(object, "_chunkSize") ~= nil
                        and rawget(object, "RenderDistance") ~= nil then
                        register(object)
                    end
                end
            end)
        end
    end

    local function readEggData()
        if tick() - lastDataRead < 5 then return end
        lastDataRead = tick()
        pcall(function()
            local data = require(storage.Shared.Data.Eggs)
            if type(data) == "table" then eggData = data end
        end)
        knownNames = {}
        for name in pairs(eggData) do
            if type(name) == "string" then knownNames[name] = true end
        end
        local assets = storage:FindFirstChild("Assets")
        local eggs = assets and assets:FindFirstChild("Eggs")
        if eggs then
            for _, egg in ipairs(eggs:GetChildren()) do knownNames[egg.Name] = true end
        end
    end

    local function displayName(egg)
        if typeof(egg) == "Instance" then return egg.Name end
        if type(egg) == "table" then
            return rawget(egg, "Name") or rawget(egg, "name")
                or rawget(egg, "Egg") or rawget(egg, "egg")
        end
        if type(egg) == "string" then return egg end
    end

    local function validEgg(egg, name)
        if type(name) ~= "string" or name == "" then return false end
        local lower = name:lower()
        -- Imported mesh children contain "Egg" in their names but are not eggs.
        if lower:sub(1, 7) == "meshes/" then return false end
        if name == "Egg" or name == "ShadowEgg" or name == "CelestialEgg"
            or lower:find("^4x") or lower:find("4x luck", 1, true)
            or (lower == name and name:find("%-egg$")) then return false end
        return knownNames[name] or (typeof(egg) == "Instance" and collection:HasTag(egg, "Egg"))
            or lower:find("egg", 1, true) ~= nil
    end

    local function toPosition(value)
        if typeof(value) == "Vector3" then return value end
        if typeof(value) == "CFrame" then return value.Position end
    end

    local function exactPosition(egg)
        local captured = toPosition(tracker.Positions[egg])
        if captured then return captured end
        if typeof(egg) ~= "Instance" then return nil end
        local root = egg:FindFirstChild("Root", true)
        if root and root:IsA("BasePart") then return root.Position end
        if egg:IsA("BasePart") then return egg.Position end
        if egg:IsA("Model") then return egg:GetPivot().Position end
        local part = egg:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position
    end

    local function chunkPosition(chunker, chunk)
        if typeof(chunk) ~= "Vector3" and type(chunk) ~= "table" then return nil end
        if type(chunk.X) ~= "number" or type(chunk.Y) ~= "number" or type(chunk.Z) ~= "number" then
            return nil
        end
        local size = rawget(chunker, "_chunkSize")
        if type(size) == "number" then size = Vector3.new(size, size, size) end
        if typeof(size) ~= "Vector3" then return nil end
        return Vector3.new((chunk.X - 0.5) * size.X, (chunk.Y - 0.5) * size.Y,
            (chunk.Z - 0.5) * size.Z)
    end

    local function worldFor(egg, name)
        local data = eggData[name]
        if type(data) == "table" and type(data.World) == "string" then return data.World end
        if typeof(egg) == "Instance" then
            local world = egg:GetAttribute("World")
            if type(world) == "string" then return world end
            local worlds = workspace:FindFirstChild("Worlds")
            local ancestor = egg.Parent
            while ancestor and ancestor ~= workspace do
                if worlds and ancestor.Parent == worlds then return ancestor.Name end
                ancestor = ancestor.Parent
            end
        end
    end

    function scanner.Scan(force)
        if not force and cached and tick() - cacheTime < 2
            and cacheRevision == (tracker.Revision or 0) then return cached, cachedList end
        readEggData()
        discoverChunkers()
        local best, results = {}, {}
        local function add(egg, chunker, chunk, loaded)
            -- Ignore individual stale/inaccessible objects, not the whole scan.
            pcall(function()
                local name = displayName(egg)
                if not validEgg(egg, name) then return end
                local exact = exactPosition(egg)
                local position = exact or (chunker and chunkPosition(chunker, chunk))
                if not position then return end
                local result = {name = name, position = position, instance = egg,
                    exact = exact ~= nil, loaded = loaded, world = worldFor(egg, name),
                    score = (exact and 1000 or 0) + (loaded and 100 or 0)}
                if not best[name] or result.score > best[name].score then best[name] = result end
            end)
        end
        for _, chunker in ipairs(tracker.Chunkers) do
            local chunks, loaded = rawget(chunker, "_chunks"), rawget(chunker, "_loaded")
            if type(chunks) == "table" then
                for chunk, entries in pairs(chunks) do
                    if type(entries) == "table" then
                        for _, egg in pairs(entries) do
                            add(egg, chunker, chunk, type(loaded) == "table" and loaded[chunk] ~= nil)
                        end
                    end
                end
            end
        end
        -- Fallback also covers eggs already rendered before the Chunker was hooked.
        local rendered = workspace:FindFirstChild("Rendered")
        local generic = rendered and rendered:FindFirstChild("Generic")
        if generic then
            for _, egg in ipairs(generic:GetDescendants()) do
                if egg:IsA("Model") or egg:IsA("BasePart") then
                    add(egg, nil, nil, true)
                end
            end
        end
        for _, entry in pairs(best) do table.insert(results, entry) end
        table.sort(results, function(a, b) return a.name:lower() < b.name:lower() end)
        cached, cachedList, cacheTime = best, results, tick()
        cacheRevision = tracker.Revision or 0
        return best, results
    end

    function scanner.Get(name, force)
        local best = scanner.Scan(force)
        return best[name]
    end

    function scanner.GetPosition(name)
        local result = scanner.Get(name)
        return result and result.position
    end

    function scanner.Teleport(name)
        local location = scanner.Get(name)
        local character = Players.LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not location or not root then return false end
        local target = location.position + Vector3.new(0, name == "Infinity Egg" and 10 or 5, 0)
        local egg = location.instance
        if typeof(egg) == "Instance" then
            local plate = egg:FindFirstChild("Plate", true)
            if plate and plate:IsA("BasePart") and plate:IsDescendantOf(workspace) then
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                local standingHeight = (humanoid and humanoid.HipHeight or 2) + root.Size.Y / 2
                target = (plate.CFrame * CFrame.new(0, plate.Size.Y / 2 + standingHeight + 0.05, 0)).Position
            end
        end
        if (root.Position - target).Magnitude > 4 then root.CFrame = CFrame.new(target) end
        -- Approximate chunk centers only navigate; callers wait for exact data to hatch.
        return location.exact
    end

    function scanner.GetWorld(name)
        readEggData()
        return worldFor(nil, name) or (scanner.Get(name) or {}).world
    end

    function scanner.GetNames(force)
        local best = scanner.Scan(force)
        local names = {}
        for name in pairs(best) do table.insert(names, name) end
        table.sort(names)
        return names
    end

    return scanner
end)()

-- // Module Base \\ --
-- Each module has independent local scope, as with the original loadstring calls.
-- Modules initialize in original order, with Guild added at the end.
task.spawn(function()

    -- // Embedded module: Info.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- INFO TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local InfoTab = Window:Tab({ Title = "Info", Icon = "info" })

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local player = Players.LocalPlayer

-- Automatically activate the game's intro/loading-screen continue button.
local introSettings = getgenv().HubSettings.intro
if type(introSettings) ~= "table" then
    introSettings = {enabled = true}
    getgenv().HubSettings.intro = introSettings
elseif introSettings.enabled == nil then
    introSettings.enabled = true
end
local function activateIntroButton(button)
    if not button or not button:IsA("GuiButton") or not button.Visible then return false end
    if type(firesignal) == "function" then
        local fired = pcall(function() firesignal(button.Activated) end)
        if fired then return true end
    end
    local activated = pcall(function()
        button:SetAttribute("ButtonActivated", true)
        task.wait()
        button:SetAttribute("Pressed", true)
        task.wait()
        button:SetAttribute("Pressed", false)
        task.wait()
        button:SetAttribute("ButtonActivated", false)
    end)
    if activated then return true end
    return pcall(function() button:Activate() end)
end
local function skipIntro()
    local playerGui = player and player:FindFirstChild("PlayerGui")
    local intro = playerGui and playerGui:FindFirstChild("Intro")
    if not intro or not intro.Enabled then return false end
    local play = intro:FindFirstChild("Play")
    if play and play.Visible then
        return activateIntroButton(play:FindFirstChild("Button"))
    end
    local graphics = intro:FindFirstChild("Graphics")
    local content = graphics and graphics:FindFirstChild("Content")
    local low = content and content:FindFirstChild("Low")
    local action = low and low:FindFirstChild("Action")
    if graphics and graphics.Visible then
        return activateIntroButton(action and action:FindFirstChild("Button"))
    end
    return false
end
local introWorkerRunning = false
local function startIntroSkip()
    if introWorkerRunning or not introSettings.enabled then return end
    introWorkerRunning = true
    task.spawn(function()
        local deadline, introFound = tick() + 180, false
        repeat
            if not runtime.Active or not introSettings.enabled then break end
            local playerGui = player and player:FindFirstChild("PlayerGui")
            local intro = playerGui and playerGui:FindFirstChild("Intro")
            if intro then introFound = true elseif introFound then break end
            pcall(skipIntro)
            task.wait(0.1)
        until tick() >= deadline
        introWorkerRunning = false
    end)
end
InfoTab:Toggle({
    Title = "Skip Intro",
    Desc = "Automatically press the game's intro or loading-screen continue button.",
    Value = introSettings.enabled ~= false,
    Callback = function(enabled)
        introSettings.enabled = enabled == true
        getgenv().HubSettings.intro = introSettings
        saveHubSettings()
        if introSettings.enabled then startIntroSkip() end
    end,
})
startIntroSkip()

local request = http_request or request or (syn and syn.request)

-- ======================================
-- WELCOME + SESSION TIMER
-- ======================================
local startTime = os.clock()

local welcomeParagraph = InfoTab:Paragraph({
    Title = "Hello " .. player.Name .. "! Welcome back",
    Desc = "Session: 00:00",
})

task.spawn(function()
    while true do
        task.wait(1)
        pcall(function()
            local elapsed = os.clock() - startTime
            local minutes = math.floor(elapsed / 60)
            local seconds = math.floor(elapsed % 60)
            welcomeParagraph:SetDesc(string.format("Session: %02d:%02d", minutes, seconds))
        end)
    end
end)

-- ======================================
-- DISCORD
-- ======================================
InfoTab:Section({ Title = "Discord" })

InfoTab:Paragraph({
    Title = "Don't join our Discord community!",
    Desc = "discord.gg/",
})

InfoTab:Button({
    Title = "Copy Discord Invite",
    Desc = "Copies invite link to clipboard",
    Callback = function()
        pcall(function()
            setclipboard("https://discord.gg/")
        end)
        print("[Info] Discord invite copied!")
    end,
})

-- ======================================
-- SUGGESTION
-- ======================================
InfoTab:Section({ Title = "Suggestion" })

InfoTab:Paragraph({
    Title = "Send your suggestion directly to us!",
    Desc = "We read every single message.",
})

InfoTab:Input({
    Title = "Your Suggestion",
    Value = "",
    Placeholder = "Type your suggestion here...",
    Callback = function(v)
        getgenv()._suggestionText = v
    end,
})

InfoTab:Button({
    Title = "Send Suggestion",
    Desc = "Sends your suggestion to the team",
    Callback = function()
        local message = getgenv()._suggestionText
        
        if not message or message == "" then
            print("[Info] Please type a suggestion first!")
            return
        end
        
        local webhookURL = ""
        
        if not request then
            print("[Info] Cannot send right now!")
            return
        end
        
        pcall(function()
            request({
                Url = webhookURL,
                Method = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body = HttpService:JSONEncode({
                    embeds = {{
                        title = "💡 New Suggestion!",
                        description = message,
                        color = 0x8B00FF,
                        fields = {{
                            name = "From",
                            value = player.Name,
                            inline = true
                        }, {
                            name = "Game",
                            value = MarketplaceService:GetProductInfo(game.PlaceId).Name,
                            inline = true
                        }},
                        footer = {text = "Afbq Hub Suggestion * " .. os.date("%Y-%m-%d %H:%M:%S")}
                    }}
                })
            })
            print("[Info] ✅ Suggestion sent! Thank you!")
            getgenv()._suggestionText = ""
        end)
    end,
})

-- ======================================
-- DONATION
-- ======================================
InfoTab:Section({ Title = "Donation" })

InfoTab:Paragraph({
    Title = "Support Afbq Hub development!",
    Desc = "Donation links coming soon!",
})

InfoTab:Button({
    Title = "Copy Donation Link",
    Desc = "Coming soon",
    Callback = function()
        print("[Info] Donation link coming soon!")
    end,
})

print("[Info] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Info.Lua")
        else warn("[Hub] Failed: Info.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: ActivityInfo.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- ACTIVITY INFO TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local ActivityTab = Window:Tab({ Title = "Activity Info", Icon = "activity" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local request = http_request or request or (syn and syn.request)

if not request then
    ActivityTab:Section({ Title = "Error" })
    ActivityTab:Paragraph({
        Title = "Webhook Not Supported",
        Desc = "Your executor doesn't support webhooks!",
    })
    return
end

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.activity then settings.activity = {} end
local activitySettings = settings.activity

-- ======================================
-- SETTINGS
-- ======================================
local activityWebhookURL = activitySettings.webhookURL or ""
local activityEnabled = activitySettings.enabled or false
local lastSent = ""

-- Initialize global activity tracker
if not getgenv().ActivityStatus then
    getgenv().ActivityStatus = {
        current = "Idle",
        trigger = false,
    }
end

-- ======================================
-- FUNCTIONS
-- ======================================
local function sendActivity(msg)
    if not activityEnabled then return end
    if activityWebhookURL == "" then return end
    if msg == lastSent then return end
    
    lastSent = msg
    
    pcall(function()
        request({
            Url = activityWebhookURL,
            Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = HttpService:JSONEncode({
                embeds = {{
                    title = "Activity Update",
                    description = "**" .. player.Name .. "**\n" .. msg,
                    color = 5814783,
                    footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
                }}
            })
        })
    end)
end

-- Monitor global activity trigger
task.spawn(function()
    while true do
        task.wait(3)
        local status = getgenv().ActivityStatus
        if status.trigger and status.current ~= lastSent then
            sendActivity(status.current)
            status.trigger = false
        end
    end
end)

-- ======================================
-- UI
-- ======================================
ActivityTab:Section({ Title = "Activity Webhook" })

ActivityTab:Paragraph({
    Title = "How It Works",
    Desc = "Sends webhook when your character is actively doing something. Only sends when action is actually being performed, not on toggle.",
})

ActivityTab:Input({
    Title = "Activity Webhook URL",
    Value = activityWebhookURL,
    Placeholder = "https://discord.com/api/webhooks/...",
    Callback = function(v)
        activityWebhookURL = v
        activitySettings.webhookURL = v
        getgenv().HubSettings.activity = activitySettings
        saveHubSettings()
    end,
})

ActivityTab:Toggle({
    Title = "Turn On/Turn Off",
    Desc = "Enables/disables activity webhook notifications",
    Value = activityEnabled,
    Callback = function(v)
        activityEnabled = v
        lastSent = ""
        activitySettings.enabled = v
        getgenv().HubSettings.activity = activitySettings
        saveHubSettings()
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1)
    
    if activityEnabled then
        activityEnabled = true
        lastSent = ""
    end
end)

print("[Activity Info] Loaded!")
        end)
        if ok then print("[Hub] Loaded: ActivityInfo.Lua")
        else warn("[Hub] Failed: ActivityInfo.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Webhook.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- WEBHOOK TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local WebhookTab = Window:Tab({ Title = "Webhook", Icon = "webhook" })

-- ======================================
-- SERVICES
-- ======================================
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

local player = Players.LocalPlayer

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.webhook then settings.webhook = {} end

-- ======================================
-- WEBHOOK SETTINGS
-- ======================================
local HATCH_WEBHOOK_URL = settings.webhook.hatchURL or ""
local ONLINE_WEBHOOK_URL = settings.webhook.onlineURL or ""
local DISCORD_USER_ID = settings.webhook.userId or ""
local PUBLIC_WEBHOOK_URL = ""
local webhookGeneration = (tonumber(getgenv().RenoaWebhookGeneration) or 0) + 1
getgenv().RenoaWebhookGeneration = webhookGeneration
local function isCurrentWebhookGeneration()
    return getgenv().RenoaWebhookGeneration == webhookGeneration
end

local request = http_request or request or (syn and syn.request) or (http and http.request)
if not request then
    WebhookTab:Section({ Title = "Error" })
    WebhookTab:Paragraph({
        Title = "Error",
        Desc = "Your executor doesn't support webhooks!",
    })
    return
end

-- ======================================
-- SETTINGS
-- ======================================
local hideUsername = settings.webhook.hideUsername or false
local rareEggNotify = settings.webhook.rareEggNotify
if rareEggNotify == nil then rareEggNotify = true end
local autoRejoinEnabled = settings.webhook.autoRejoin or false

local oddsThresholdInput = settings.webhook.oddsThreshold or ""

-- ======================================
-- SKIP LIST — Private webhook only, public still sent
-- ======================================
local SKIP_PRIVATE_PETS = {
    ["Inferno Bull"] = true,
    ["Quamatic's Creation"] = true,
    ["Fenner's Bruh Moment"] = true,
    ["Dark Wasp"] = true,
    ["Elite Shard"] = true,
    ["Lucky Dogcat"] = true,
    ["Inferno Wyrm"] = true,
    ["Demonic One"] = true,
    ["Royal Dogcat"] = true,
    ["Overworld Basket"] = true,
    ["Andromeda"] = true,
    ["Dark Weblord"] = true,
}

-- ======================================
-- RARE INVENTORY EGGS
-- ======================================
local RARE_EGGS = {
    ["VOID EGG??"] = {
        displayName = "VOID EGG??",
        imageURL = "https://cdn.bgsi.gg/eggs/void-egg.png",
        pets = {
            { name = "VOID PYRAMIDIUM", rarity = "Void", chance = "100" },
        },
        color = 0x8A2BE2,
    },
    ["Shadow Realm Egg"] = {
        displayName = "Shadow Realm Egg",
        imageURL = "https://cdn.bgsi.gg/eggs/shadow-realm-egg.png",
        pets = {
            { name = "Ancient Shadow Leviathan", rarity = "Infinity", chance = "10" },
            { name = "Shadow Shock", rarity = "Celestial", chance = "90" },
        },
        color = 0x8A2BE2,
    },
}

local rareEggsSeen = {}

-- ======================================
-- TRUE RARITY DETECTION
-- ======================================
local function getTrueRarity(info)
    if not info then return "Unknown" end
    
    if info.Void then
        return "Void"
    elseif info.Infinity then
        return "Infinity"
    elseif info.Celestial then
        return "Celestial"
    elseif info.Rarity then
        return info.Rarity
    end
    
    return "Unknown"
end

local function isTrackedRarity(info)
    local rarity = getTrueRarity(info)
    if not rarity then return false end
    
    if rarity == "Void" or rarity == "Infinity" or rarity == "Celestial" then
        return true
    end
    
    if rarity:find("Secret") then return true end
    if rarity:find("Super Legendary") then return true end
    
    return false
end

-- ======================================
-- ORIGIN DETECTOR
-- ======================================
local function getPetOrigin(info)
    if not info then return "Unknown" end
    
    local egg = info.Egg or ""
    local tag = info.Tag or ""
    
    if tag:find("Rebirth Machine") then
        return "Rebirth Machine"
    elseif tag:find("Secret Bounty") then
        return "Bounty"
    elseif tag:find("Leaderboard") then
        return "Leaderboard"
    elseif tag:find("Season") or tag:find("Mega Shop") then
        return "Season Pass"
    elseif tag:find("Competitive") or tag:find("Comp") then
        return "Competitive"
    elseif tag:find("Global") or tag:find("Incentive") then
        return "Global Incentive"
    elseif tag:find("Admin") or info.AdminAbuse then
        return "Admin Abuse Egg"
    end
    
    if egg and egg ~= "" and egg ~= "Unknown" then
        return egg
    end
    
    return "Unknown"
end

local function isOriginBypass(origin, rarity)
    if origin == "Rebirth Machine" and (rarity == "Celestial" or rarity == "Infinity") then
        return true
    end
    
    if origin == "Bounty" then
        return true
    end
    
    if origin == "Season Pass" and (rarity == "Celestial" or rarity == "Infinity" or rarity == "Void") then
        return true
    end
    
    if origin == "Competitive" then
        return true
    end
    
    if origin == "Leaderboard" then
        return true
    end
    
    return false
end

local function shouldSkipPet(origin, rarity)
    if origin == "Season Pass" and rarity == "Secret" then
        return true
    end
    return false
end

-- ======================================
-- ODDS THRESHOLD PARSER
-- ======================================
local function parseOddsInput(input)
    if not input or input == "" then return nil end
    
    local text = string.lower(string.gsub(input, "%s+", ""))
    local num, suffix = text:match("^(%d+%.?%d*)([bmtk]?)$")
    
    if not num then return nil end
    
    num = tonumber(num)
    
    if suffix == "t" then
        return num * 1e12
    elseif suffix == "b" then
        return num * 1e9
    elseif suffix == "m" then
        return num * 1e6
    elseif suffix == "k" then
        return num * 1e3
    else
        return num
    end
end

local function getThreshold()
    return parseOddsInput(oddsThresholdInput)
end

-- ======================================
-- DATA
-- ======================================
local Pets = require(ReplicatedStorage.Shared.Data.Pets)
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)

-- Hatch formatting and Components V2 renderer adapted from nf4z/larp.
-- Nested-pet/enchantment helpers also use the supplied standalone reference.
local HatchWebhook = (function()
local shared = ReplicatedStorage.Shared
local profileStore, petData, LocalPlayer = LocalData, Pets, player
local remoteFunction = shared.Framework.Network.Remote.RemoteFunction
local activeStates = {}
local sharedConstants
pcall(function() sharedConstants = require(shared.Constants) end)

local function loadModule(module)
    if not module or not module:IsA("ModuleScript") then
        return nil
    end

    local success, result = pcall(require, module)
    return success and result or nil
end

local function findModule(root, name)
    return root:FindFirstChild(name, true)
end

local statsUtil = loadModule(findModule(shared, "StatsUtil"))
local worldUtil = loadModule(findModule(shared, "WorldUtil"))
local enchantModule = loadModule(findModule(shared, "EnchantUtil"))
local enchantData = loadModule(findModule(shared.Data, "Enchants")) or {}
local eggData = loadModule(findModule(shared.Data, "Eggs")) or {}


local function getValue(data, keys, depth)
    depth = depth or 0

    if type(data) ~= "table" or depth > 4 then
        return nil
    end

    for _, key in ipairs(keys) do
        if data[key] ~= nil then
            return data[key]
        end
    end

    for _, key in ipairs({"Pet", "Data", "Info", "Item", "Reward"}) do
        local value = getValue(data[key], keys, depth + 1)

        if value ~= nil then
            return value
        end
    end

    return nil
end

local function getName(pet)
    if type(pet) ~= "table" then
        return "Unknown"
    end

    return tostring(
        getValue(pet, {"Name", "PetName"}, 0)
        or (type(pet.Pet) == "string" and pet.Pet)
        or "Unknown"
    )
end

local function getWebhookHatchEggName(pet, petName, petInfo)
    local function normalizeEggName(value)
        if type(value) == "table" then
            value = value.Name or value.EggName
        end
        if type(value) ~= "string" then
            return nil
        end
        value = value:match("^%s*(.-)%s*$")
        return value ~= "" and value ~= "Unknown" and value or nil
    end

    local explicitEgg = normalizeEggName(getValue(pet, { "Egg", "EggName", "SourceEgg" }, 0))
    if explicitEgg then
        return explicitEgg
    end
    local metadataEgg = normalizeEggName(type(petInfo) == "table" and petInfo.Egg)
    if metadataEgg then
        return metadataEgg
    end

    local foundEgg
    for eggName, eggInfo in pairs(eggData) do
        local pool = type(eggInfo) == "table" and (eggInfo.Pool or eggInfo.Pets)
        if type(pool) == "table" then
            for _, entry in pairs(pool) do
                local item = type(entry) == "table" and entry.Item
                if type(item) == "table" and item.Type == "Pet" and item.Name == petName then
                    if foundEgg and foundEgg ~= eggName then
                        return "Unknown"
                    end
                    foundEgg = eggName
                end
            end
        end
    end
    return normalizeEggName(foundEgg) or "Unknown"
end

local function getFlag(pet, flag)
    return getValue(pet, {flag, "Is" .. flag}, 0) == true
end

local function formatNumber(value)
    local number = tonumber(value)

    if not number then
        return "N/A"
    end

    local text = tostring(math.floor(number))

    repeat
        local count
        text, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")

        if count == 0 then
            break
        end
    until false

    return text
end

local function formatPercent(oneIn)
    oneIn = tonumber(oneIn)

    if not oneIn or oneIn <= 0 then
        return "N/A"
    end

    local percent = 100 / oneIn

    if percent < 0.000001 then
        return string.format("%.3g%%", percent)
    end

    local text = string.format("%.8f", percent)
    return (text:gsub("0+$", ""):gsub("%.$", "")) .. "%"
end

local function formatStat(value)
    local text = string.format("%.4f", tonumber(value) or 0)
    return "x" .. (text:gsub("0+$", ""):gsub("%.$", ""))
end

local function formatLuck(value)
    if type(value) ~= "number" then
        return "N/A"
    end

    return "x" .. string.format("%.4g", value)
end

local function normalizePetName(name)
    name = tostring(name or ""):lower()
    name = name:gsub("^%s+", ""):gsub("%s+$", "")

    repeat
        local previous = name

        name = name:gsub("^shiny%s+", "")
            :gsub("^mythic%s+", "")
            :gsub("^xl%s+", "")
            :gsub("^super%s+", "")

        if name == previous then
            break
        end
    until false

    return (name:gsub("[%s_%-]+", ""))
end

-- // Rarity \\ --
local function getRarity(pet, info)
    local rarity = tostring(
        getValue(pet, {"Rarity", "rarity"}, 0)
        or info.Rarity
        or "Unknown"
    )

    for _, special in ipairs({
        "Celestial", "Infinity", "Void", "Secret"
    }) do
        if getFlag(pet, special)
            or info[special] == true
            or rarity:lower():find(special:lower(), 1, true) then

            return special
        end
    end

    return rarity
end

local function isSuperLegendary(pet, info)
    local rarity = tostring(info.Rarity or "")

    return rarity == "Super Legendary"
        or (rarity == "Legendary" and getFlag(pet, "Super"))
        or getFlag(pet, "SuperLegendary")
        or getFlag(pet, "Super")
end


local function getProfile()
    local success, data = pcall(function()
        if profileStore:IsReady() then
            return profileStore:Get()
        end
    end)

    return success and type(data) == "table" and data or {}
end


local function getPetId(pet)
    if type(pet) ~= "table" then
        return nil
    end

    local id = getValue(pet, {
        "Id", "ID", "id", "PetId", "PetID",
        "petId", "Guid", "GUID", "guid",
        "PetGuid", "PetGUID", "UUID", "uuid",
        "PetUUID", "UID", "uid", "UniqueId",
        "UniqueID", "Identifier"
    }, 0)

    return id ~= nil and tostring(id) or nil
end

local function matchesStoredPet(storedPet, name, shiny, mythic, xl)
    if type(storedPet) ~= "table" then
        return false
    end

    return normalizePetName(getName(storedPet)) == normalizePetName(name)
        and getFlag(storedPet, "Shiny") == shiny
        and getFlag(storedPet, "Mythic") == mythic
        and getFlag(storedPet, "XL") == xl
end

local function findStoredPet(pet, name, shiny, mythic, xl)
    local profile = getProfile()
    local pets = profile.Pets

    if type(pets) ~= "table" then
        return nil, nil
    end

    local targetId = getPetId(pet)

    if targetId then
        for key, storedPet in pairs(pets) do
            if type(storedPet) == "table" then
                local storedId = getPetId(storedPet)
                    or (type(key) == "string" and key)

                if storedId and tostring(storedId) == targetId then
                    return storedPet, storedId
                end
            end
        end
    end

    for index = #pets, 1, -1 do
        local storedPet = pets[index]

        if matchesStoredPet(storedPet, name, shiny, mythic, xl) then
            return storedPet, getPetId(storedPet)
                or tostring(index)
        end
    end

    for key, storedPet in pairs(pets) do
        if type(key) ~= "number"
            and matchesStoredPet(storedPet, name, shiny, mythic, xl) then

            return storedPet, getPetId(storedPet)
                or (type(key) == "string" and key)
        end
    end

    return nil, nil
end


local superEnchantNames = {
    ["super-luck"] = "Luck Boost",
    ["super-luck-plus"] = "Luck Boost+",
    ["super-burst"] = "Burst Blessing",
    ["super-burst-plus"] = "Burst Blessing+",
    ["super-shiny"] = "Shiny Blessing",
    ["super-shiny-plus"] = "Shiny Blessing+",
    ["super-speed"] = "Hatch Blessing",
    ["super-speed-plus"] = "Hatch Blessing+",
    ["super-bubble"] = "Bubble Machine",
    ["super-bubble-plus"] = "Bubble Machine+",
    ["super-mythic"] = "Mythic Blessing",
    ["super-mythic-plus"] = "Mythic Blessing+",
    ["super-infinity"] = "Infinity Blessing",
    ["super-infinity-plus"] = "Infinity Blessing+",
    ["super-duplication"] = "Duplication",
    ["super-duplication-plus"] = "Duplication+"
}

local function getWebhookEnchantDisplayName(entry)
    local enchantId = type(entry) == "table"
        and (entry.Id or entry.id or entry.ID or entry.Name)
        or entry

    local level = type(entry) == "table"
        and (entry.Level or entry.level)
        or nil

    if type(enchantId) ~= "string" or enchantId == "" then
        return nil
    end

    if enchantModule
        and type(enchantModule.GetFullTitle) == "function" then

        local success, title = pcall(function()
            return enchantModule:GetFullTitle(enchantId, level)
        end)

        if success and type(title) == "string" and title ~= "" then
            return title
        end
    end

    if superEnchantNames[enchantId] then
        return superEnchantNames[enchantId]
    end

    local info = enchantData[enchantId]

    if type(info) == "table" then
        return info.DisplayName or info.Name or info.Title
            or enchantId
    end

    return enchantId
end

local function getSuperLegendaryWebhookEnchantList(pet)
    local result = {}
    local seen = {}

    local function addEntry(entry, fallbackId)
        local enchantId
        local level

        if type(entry) == "string" then
            enchantId = entry
        elseif type(entry) == "table" then
            enchantId = entry.Id or entry.id or entry.ID
                or entry.Name or entry.name
                or entry.Enchant or entry.enchant

            level = entry.Level or entry.level
        elseif type(fallbackId) == "string"
            and (entry == true or type(entry) == "number") then

            enchantId = fallbackId
            level = type(entry) == "number" and entry or nil
        end

        enchantId = enchantId or fallbackId

        if type(enchantId) ~= "string" then
            return
        end

        local key = enchantId .. ":" .. tostring(level or "")

        if seen[key] then
            return
        end

        seen[key] = true

        table.insert(result, {
            Id = enchantId,
            Level = level
        })
    end

    local function readSource(source)
        if type(source) ~= "table" then
            return
        end

        for _, field in ipairs({"Enchants", "Enchantments"}) do
            local container = source[field]

            if type(container) == "string" then
                addEntry(container)
            elseif type(container) == "table" then
                for key, value in pairs(container) do
                    addEntry(
                        value,
                        type(key) == "string" and key or nil
                    )
                end
            end
        end

        addEntry(source.Enchant)
        addEntry(source.Enchantment)
        addEntry(source.Blessing)
    end

    readSource(pet)

    if type(pet) == "table" then
        readSource(pet.Pet)
        readSource(pet.Data)
        readSource(pet.Info)
    end

    return result
end


activeStates.BGSI_Lite_FindStoredWebhookPet = findStoredPet
activeStates.BGSI_Lite_GetHatchPetValue = getValue
activeStates.BGSI_Lite_GetResolvedWebhookPetId = function(pet, name, shiny, mythic, xl)
    local id = getPetId(pet)
    if id then return id end
    for attempt = 1, 10 do
        local _, storedId = findStoredPet(pet, name, shiny, mythic, xl)
        if storedId then return storedId end
        task.wait(0.1)
    end
end

local function getWebhookSuperLegendaryEnchantText(webhookPetEntry, petName, isShiny, isMythic, isXL)
	local enchantNames, seenEnchantNames = {}, {}
	local function addEnchantSource(source)
		local enchantList = getSuperLegendaryWebhookEnchantList(source)
		for enchantSlot = 1, #enchantList do
			local enchantName = enchantList[enchantSlot]
			local enchantId = type(enchantName) == "table" and enchantName.Id or enchantName
			local enchantInfo = type(enchantData) == "table" and enchantData[enchantId]
			local displayName = superEnchantNames[enchantId]
				or (type(enchantInfo) == "table" and enchantInfo.DisplayName)
				or getWebhookEnchantDisplayName(enchantName)
			if displayName and not seenEnchantNames[displayName] then
				seenEnchantNames[displayName] = true
				table.insert(enchantNames, displayName)
			end
		end
	end
	if type(webhookPetEntry) == "table" then
		addEnchantSource(webhookPetEntry)
		addEnchantSource(webhookPetEntry.Pet)
		addEnchantSource(webhookPetEntry.Data)
		addEnchantSource(webhookPetEntry.Info)
	end
	if #enchantNames == 0 then
		for retryIndex = 1, 10 do
			local storedPet =
				activeStates.BGSI_Lite_FindStoredWebhookPet(webhookPetEntry, petName, isShiny, isMythic, isXL)
			if storedPet then
				activeStates.BGSI_Lite_LastWebhookStoredPet = storedPet
			end
			addEnchantSource(storedPet)
			if #enchantNames > 0 then
				break
			end
			task.wait(0.1)
		end
	end
	if #enchantNames == 0 then
		return nil, enchantNames
	end
	return "<:enchantments:1462135985759326370> Enchants: **"
		.. table.concat(enchantNames, ", ") .. "**", enchantNames
end

-- The transparent badge art is hosted with this script. The image proxy combines
-- one badge with the game's variant-specific 420x420 pet icon for Discord.
local superEnchantBadgeFiles = {
	["Bubble Machine"] = true,
	["Bubble Machine & Bubble Machine+"] = true,
	["Bubble Machine & Burst Blessing"] = true,
	["Bubble Machine & Burst Blessing+"] = true,
	["Bubble Machine & Duplication"] = true,
	["Bubble Machine & Duplication+"] = true,
	["Bubble Machine & Faster Bubbling"] = true,
	["Bubble Machine & Faster Bubbling+"] = true,
	["Bubble Machine & Hatch Blessing"] = true,
	["Bubble Machine & Hatch Blessing+"] = true,
	["Bubble Machine & Infinity Blessing"] = true,
	["Bubble Machine & Infinity Blessing+"] = true,
	["Bubble Machine & Luck Boost"] = true,
	["Bubble Machine & Luck Boost+"] = true,
	["Bubble Machine & Mythic Blessing"] = true,
	["Bubble Machine & Mythic Blessing+"] = true,
	["Bubble Machine & Shiny Blessing"] = true,
	["Bubble Machine & Shiny Blessing+"] = true,
	["Bubble Machine & Void Luck"] = true,
	["Bubble Machine & Void Luck+"] = true,
	["Bubble Machine & XL Luck"] = true,
	["Bubble Machine & XL Luck+"] = true,
	["Bubble Machine+"] = true,
	["Bubble Machine+ & Burst Blessing"] = true,
	["Bubble Machine+ & Burst Blessing+"] = true,
	["Bubble Machine+ & Duplication"] = true,
	["Bubble Machine+ & Duplication+"] = true,
	["Bubble Machine+ & Faster Bubbling"] = true,
	["Bubble Machine+ & Faster Bubbling+"] = true,
	["Bubble Machine+ & Hatch Blessing"] = true,
	["Bubble Machine+ & Hatch Blessing+"] = true,
	["Bubble Machine+ & Infinity Blessing"] = true,
	["Bubble Machine+ & Infinity Blessing+"] = true,
	["Bubble Machine+ & Luck Boost"] = true,
	["Bubble Machine+ & Luck Boost+"] = true,
	["Bubble Machine+ & Mythic Blessing"] = true,
	["Bubble Machine+ & Mythic Blessing+"] = true,
	["Bubble Machine+ & Shiny Blessing"] = true,
	["Bubble Machine+ & Shiny Blessing+"] = true,
	["Bubble Machine+ & Void Luck"] = true,
	["Bubble Machine+ & Void Luck+"] = true,
	["Bubble Machine+ & XL Luck"] = true,
	["Bubble Machine+ & XL Luck+"] = true,
	["Burst Blessing"] = true,
	["Burst Blessing & Burst Blessing+"] = true,
	["Burst Blessing & Duplication"] = true,
	["Burst Blessing & Duplication+"] = true,
	["Burst Blessing & Faster Bubbling"] = true,
	["Burst Blessing & Faster Bubbling+"] = true,
	["Burst Blessing & Hatch Blessing"] = true,
	["Burst Blessing & Hatch Blessing+"] = true,
	["Burst Blessing & Infinity Blessing"] = true,
	["Burst Blessing & Infinity Blessing+"] = true,
	["Burst Blessing & Luck Boost"] = true,
	["Burst Blessing & Luck Boost+"] = true,
	["Burst Blessing & Mythic Blessing"] = true,
	["Burst Blessing & Mythic Blessing+"] = true,
	["Burst Blessing & Shiny Blessing"] = true,
	["Burst Blessing & Shiny Blessing+"] = true,
	["Burst Blessing & Void Luck"] = true,
	["Burst Blessing & Void Luck+"] = true,
	["Burst Blessing & XL Luck"] = true,
	["Burst Blessing & XL Luck+"] = true,
	["Burst Blessing+"] = true,
	["Burst Blessing+ & Duplication"] = true,
	["Burst Blessing+ & Duplication+"] = true,
	["Burst Blessing+ & Faster Bubbling"] = true,
	["Burst Blessing+ & Faster Bubbling+"] = true,
	["Burst Blessing+ & Hatch Blessing"] = true,
	["Burst Blessing+ & Hatch Blessing+"] = true,
	["Burst Blessing+ & Infinity Blessing"] = true,
	["Burst Blessing+ & Infinity Blessing+"] = true,
	["Burst Blessing+ & Luck Boost"] = true,
	["Burst Blessing+ & Luck Boost+"] = true,
	["Burst Blessing+ & Mythic Blessing"] = true,
	["Burst Blessing+ & Mythic Blessing+"] = true,
	["Burst Blessing+ & Shiny Blessing"] = true,
	["Burst Blessing+ & Shiny Blessing+"] = true,
	["Burst Blessing+ & Void Luck"] = true,
	["Burst Blessing+ & Void Luck+"] = true,
	["Burst Blessing+ & XL Luck"] = true,
	["Burst Blessing+ & XL Luck+"] = true,
	["Duplication"] = true,
	["Duplication & Duplication+"] = true,
	["Duplication & Faster Bubbling"] = true,
	["Duplication & Faster Bubbling+"] = true,
	["Duplication & Hatch Blessing"] = true,
	["Duplication & Hatch Blessing+"] = true,
	["Duplication & Infinity Blessing"] = true,
	["Duplication & Infinity Blessing+"] = true,
	["Duplication & Luck Boost"] = true,
	["Duplication & Luck Boost+"] = true,
	["Duplication & Mythic Blessing"] = true,
	["Duplication & Mythic Blessing+"] = true,
	["Duplication & Shiny Blessing"] = true,
	["Duplication & Shiny Blessing+"] = true,
	["Duplication & Void Luck"] = true,
	["Duplication & Void Luck+"] = true,
	["Duplication & XL Luck"] = true,
	["Duplication & XL Luck+"] = true,
	["Duplication+"] = true,
	["Duplication+ & Faster Bubbling"] = true,
	["Duplication+ & Faster Bubbling+"] = true,
	["Duplication+ & Hatch Blessing"] = true,
	["Duplication+ & Hatch Blessing+"] = true,
	["Duplication+ & Infinity Blessing"] = true,
	["Duplication+ & Infinity Blessing+"] = true,
	["Duplication+ & Luck Boost"] = true,
	["Duplication+ & Luck Boost+"] = true,
	["Duplication+ & Mythic Blessing"] = true,
	["Duplication+ & Mythic Blessing+"] = true,
	["Duplication+ & Shiny Blessing"] = true,
	["Duplication+ & Shiny Blessing+"] = true,
	["Duplication+ & Void Luck"] = true,
	["Duplication+ & Void Luck+"] = true,
	["Duplication+ & XL Luck"] = true,
	["Duplication+ & XL Luck+"] = true,
	["Faster Bubbling"] = true,
	["Faster Bubbling & Faster Bubbling+"] = true,
	["Faster Bubbling & Hatch Blessing"] = true,
	["Faster Bubbling & Hatch Blessing+"] = true,
	["Faster Bubbling & Infinity Blessing"] = true,
	["Faster Bubbling & Infinity Blessing+"] = true,
	["Faster Bubbling & Luck Boost"] = true,
	["Faster Bubbling & Luck Boost+"] = true,
	["Faster Bubbling & Mythic Blessing"] = true,
	["Faster Bubbling & Mythic Blessing+"] = true,
	["Faster Bubbling & Shiny Blessing"] = true,
	["Faster Bubbling & Shiny Blessing+"] = true,
	["Faster Bubbling & Void Luck"] = true,
	["Faster Bubbling & Void Luck+"] = true,
	["Faster Bubbling & XL Luck"] = true,
	["Faster Bubbling & XL Luck+"] = true,
	["Faster Bubbling+"] = true,
	["Faster Bubbling+ & Hatch Blessing"] = true,
	["Faster Bubbling+ & Hatch Blessing+"] = true,
	["Faster Bubbling+ & Infinity Blessing"] = true,
	["Faster Bubbling+ & Infinity Blessing+"] = true,
	["Faster Bubbling+ & Luck Boost"] = true,
	["Faster Bubbling+ & Luck Boost+"] = true,
	["Faster Bubbling+ & Mythic Blessing"] = true,
	["Faster Bubbling+ & Mythic Blessing+"] = true,
	["Faster Bubbling+ & Shiny Blessing"] = true,
	["Faster Bubbling+ & Shiny Blessing+"] = true,
	["Faster Bubbling+ & Void Luck"] = true,
	["Faster Bubbling+ & Void Luck+"] = true,
	["Faster Bubbling+ & XL Luck"] = true,
	["Faster Bubbling+ & XL Luck+"] = true,
	["Hatch Blessing"] = true,
	["Hatch Blessing & Hatch Blessing+"] = true,
	["Hatch Blessing & Void Luck"] = true,
	["Hatch Blessing & Void Luck+"] = true,
	["Hatch Blessing & XL Luck"] = true,
	["Hatch Blessing & XL Luck+"] = true,
	["Hatch Blessing+"] = true,
	["Hatch Blessing+ & Void Luck"] = true,
	["Hatch Blessing+ & Void Luck+"] = true,
	["Hatch Blessing+ & XL Luck"] = true,
	["Hatch Blessing+ & XL Luck+"] = true,
	["Infinity Blessing"] = true,
	["Infinity Blessing & Hatch Blessing"] = true,
	["Infinity Blessing & Hatch Blessing+"] = true,
	["Infinity Blessing & Infinity Blessing+"] = true,
	["Infinity Blessing & Luck Boost"] = true,
	["Infinity Blessing & Luck Boost+"] = true,
	["Infinity Blessing & Mythic Blessing"] = true,
	["Infinity Blessing & Mythic Blessing+"] = true,
	["Infinity Blessing & Shiny Blessing"] = true,
	["Infinity Blessing & Shiny Blessing+"] = true,
	["Infinity Blessing & Void Luck"] = true,
	["Infinity Blessing & Void Luck+"] = true,
	["Infinity Blessing & XL Luck"] = true,
	["Infinity Blessing & XL Luck+"] = true,
	["Infinity Blessing+"] = true,
	["Infinity Blessing+ & Hatch Blessing"] = true,
	["Infinity Blessing+ & Hatch Blessing+"] = true,
	["Infinity Blessing+ & Luck Boost"] = true,
	["Infinity Blessing+ & Luck Boost+"] = true,
	["Infinity Blessing+ & Mythic Blessing"] = true,
	["Infinity Blessing+ & Mythic Blessing+"] = true,
	["Infinity Blessing+ & Shiny Blessing"] = true,
	["Infinity Blessing+ & Shiny Blessing+"] = true,
	["Infinity Blessing+ & Void Luck"] = true,
	["Infinity Blessing+ & Void Luck+"] = true,
	["Infinity Blessing+ & XL Luck"] = true,
	["Infinity Blessing+ & XL Luck+"] = true,
	["Luck Boost"] = true,
	["Luck Boost & Hatch Blessing"] = true,
	["Luck Boost & Hatch Blessing+"] = true,
	["Luck Boost & Luck Boost+"] = true,
	["Luck Boost & Mythic Blessing"] = true,
	["Luck Boost & Mythic Blessing+"] = true,
	["Luck Boost & Shiny Blessing"] = true,
	["Luck Boost & Shiny Blessing+"] = true,
	["Luck Boost & Void Luck"] = true,
	["Luck Boost & Void Luck+"] = true,
	["Luck Boost & XL Luck"] = true,
	["Luck Boost & XL Luck+"] = true,
	["Luck Boost+"] = true,
	["Luck Boost+ & Hatch Blessing"] = true,
	["Luck Boost+ & Hatch Blessing+"] = true,
	["Luck Boost+ & Mythic Blessing"] = true,
	["Luck Boost+ & Mythic Blessing+"] = true,
	["Luck Boost+ & Shiny Blessing"] = true,
	["Luck Boost+ & Shiny Blessing+"] = true,
	["Luck Boost+ & Void Luck"] = true,
	["Luck Boost+ & Void Luck+"] = true,
	["Luck Boost+ & XL Luck"] = true,
	["Luck Boost+ & XL Luck+"] = true,
	["Mythic Blessing"] = true,
	["Mythic Blessing & Hatch Blessing"] = true,
	["Mythic Blessing & Hatch Blessing+"] = true,
	["Mythic Blessing & Mythic Blessing+"] = true,
	["Mythic Blessing & Shiny Blessing"] = true,
	["Mythic Blessing & Shiny Blessing+"] = true,
	["Mythic Blessing & Void Luck"] = true,
	["Mythic Blessing & Void Luck+"] = true,
	["Mythic Blessing & XL Luck"] = true,
	["Mythic Blessing & XL Luck+"] = true,
	["Mythic Blessing+"] = true,
	["Mythic Blessing+ & Hatch Blessing"] = true,
	["Mythic Blessing+ & Hatch Blessing+"] = true,
	["Mythic Blessing+ & Shiny Blessing"] = true,
	["Mythic Blessing+ & Shiny Blessing+"] = true,
	["Mythic Blessing+ & Void Luck"] = true,
	["Mythic Blessing+ & Void Luck+"] = true,
	["Mythic Blessing+ & XL Luck"] = true,
	["Mythic Blessing+ & XL Luck+"] = true,
	["Shiny Blessing"] = true,
	["Shiny Blessing & Hatch Blessing"] = true,
	["Shiny Blessing & Hatch Blessing+"] = true,
	["Shiny Blessing & Shiny Blessing+"] = true,
	["Shiny Blessing & Void Luck"] = true,
	["Shiny Blessing & Void Luck+"] = true,
	["Shiny Blessing & XL Luck"] = true,
	["Shiny Blessing & XL Luck+"] = true,
	["Shiny Blessing+"] = true,
	["Shiny Blessing+ & Hatch Blessing"] = true,
	["Shiny Blessing+ & Hatch Blessing+"] = true,
	["Shiny Blessing+ & Void Luck"] = true,
	["Shiny Blessing+ & Void Luck+"] = true,
	["Shiny Blessing+ & XL Luck"] = true,
	["Shiny Blessing+ & XL Luck+"] = true,
	["Void Luck"] = true,
	["Void Luck & Void Luck+"] = true,
	["Void Luck & XL Luck"] = true,
	["Void Luck & XL Luck+"] = true,
	["Void Luck+"] = true,
	["Void Luck+ & XL Luck"] = true,
	["Void Luck+ & XL Luck+"] = true,
	["XL Luck"] = true,
	["XL Luck & XL Luck+"] = true,
	["XL Luck+"] = true,
}
local function getEnchantedSuperWebhookIcon(iconUrl, enchantNames)
	if type(iconUrl) ~= "string" or not iconUrl:match("^https://") or type(enchantNames) ~= "table" then
		return iconUrl
	end
	if #enchantNames < 1 or #enchantNames > 2 then
		return iconUrl
	end
	local badgeName = enchantNames[1]
	if #enchantNames == 2 then
		local forward = enchantNames[1] .. " & " .. enchantNames[2]
		local reverse = enchantNames[2] .. " & " .. enchantNames[1]
		badgeName = superEnchantBadgeFiles[forward] and forward or reverse
	end
	if not superEnchantBadgeFiles[badgeName] then
		return iconUrl
	end
	local badgePath = (badgeName .. ".png"):gsub(" ", "%%20"):gsub("&", "%%26"):gsub("%+", "%%2B")
	local badgeUrl = "https://raw.githubusercontent.com/nf4z/larp/main/enchants/"
		.. badgePath
	return "https://images.hsingh.app/?url=" .. HttpService:UrlEncode(iconUrl)
		.. "&ol=" .. HttpService:UrlEncode(badgeUrl)
		.. "&olw=32&olg=southwest&w=420&h=420&fit=fill&output=png"
end
local function getSuperEnchantIconDescription(enchantNames)
	if type(enchantNames) == "table" and #enchantNames > 0 then
		return "Enchants: " .. table.concat(enchantNames, ", ")
	end
	return nil
end
local function getShrineAmountValue(scriptStateYW)
	scriptStateYW = tonumber(scriptStateYW) or 0
	local scriptStateABQ = {
		"",
		"K",
		"M",
		"B",
		"T",
		"Q",
	}
	local scriptStateEZ = 1
	while scriptStateYW >= 1000 and scriptStateEZ < #scriptStateABQ do
		scriptStateYW = scriptStateYW / 1000
		scriptStateEZ = scriptStateEZ + 1
	end
	return string.format("%.1f%s", scriptStateYW, scriptStateABQ[scriptStateEZ])
end
local function runShrineDonation(scriptStateTR)
	scriptStateTR = tonumber(scriptStateTR) or 0
	local scriptStateCS = tostring(math.floor(scriptStateTR))
	while true do
		local scriptStateBK
		scriptStateCS, scriptStateBK = scriptStateCS:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if scriptStateBK == 0 then
			break
		end
	end
	return scriptStateCS
end
local scriptStateDX = {
	Bubbles = "\240\159\159\163",
	Coins = "\240\159\170\153",
	Gems = "\240\159\146\142",
	Snowflakes = "\226\157\132\239\184\143",
	CircusTickets = "\240\159\142\159\239\184\143",
	GameTickets = "\240\159\142\171",
	Tickets = "\240\159\142\171",
	Pearls = "<:Pearl:1561761464866308219>",
	Clovers = "\240\159\141\128",
}

local function getWebhookAvatarUrl(scriptStateWL)
	if type(scriptStateWL) ~= "number" or scriptStateWL ~= scriptStateWL then
		return "—"
	end
	if math.abs(scriptStateWL) >= 1000 then
		return "x" .. getShrineAmountValue(scriptStateWL)
	end
	return "x" .. string.format("%.4g", scriptStateWL)
end
activeStates.BGSI_Lite_GetWebhookPetStatValue = function(webhookStatValue)
    local number = tonumber(webhookStatValue) or 0
    local formattedStatValue = string.format("%.4f", number)
    formattedStatValue = formattedStatValue:gsub("0+$", ""):gsub("%.$", "")
    local integer, fraction = formattedStatValue:match("^(-?%d+)(%.%d+)$")
    if not integer then integer, fraction = formattedStatValue, "" end
    repeat
        local changed
        integer, changed = integer:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        if changed == 0 then break end
    until false
    return "x" .. integer .. fraction
end
local function getWebhookRequestFunction()
	local debugSecretLuck, debugInfinityLuck
	local scriptStateUY = {
		Coins = 0,
		Gems = 0,
		Pearls = 0,
		Tickets = 0,
		LuckDisplay = "—",
		SecretLuckDisplay = "—",
		InfinityLuckDisplay = "—",
	}
	if type(activeStates.BGSI_Lite_GetDebugLuckDisplays) == "function" then
		pcall(function()
			debugSecretLuck, debugInfinityLuck = activeStates.BGSI_Lite_GetDebugLuckDisplays()
		end)
	end
	if debugSecretLuck then
		scriptStateUY.SecretLuckDisplay = debugSecretLuck
	end
	if debugInfinityLuck then
		scriptStateUY.InfinityLuckDisplay = debugInfinityLuck
	end
	pcall(function()
		if not profileStore:IsReady() then
			return
		end
		local scriptStateIL = profileStore:Get() or {}
		scriptStateUY.Coins = tonumber(scriptStateIL.Coins) or 0
		scriptStateUY.Gems = tonumber(scriptStateIL.Gems) or 0
		scriptStateUY.Pearls = tonumber(scriptStateIL.Pearls) or 0
		scriptStateUY.Tickets = tonumber(
			scriptStateIL.Tickets or scriptStateIL.GameTickets or scriptStateIL.CircusTickets
		) or 0
		local scriptStateAAM = "The Overworld"
		if worldUtil and type(worldUtil.GetPlayerWorld) == "function" then
			pcall(function()
				scriptStateAAM = worldUtil:GetPlayerWorld(LocalPlayer) or scriptStateAAM
			end)
		end
		if statsUtil then
			pcall(function()
				if type(statsUtil.GetLuckMultiplier) == "function" then
					local scriptStateVW = statsUtil:GetLuckMultiplier(LocalPlayer, scriptStateIL, scriptStateAAM, true)
					if type(scriptStateVW) == "number" and scriptStateVW == scriptStateVW then
						scriptStateUY.LuckDisplay = string.format("+%.2f%%", (scriptStateVW - 1) * 100)
					end
				end
			end)
			pcall(function()
				if not debugSecretLuck and type(statsUtil.GetSecretLuck) == "function" then
					local scriptStateAAZ = statsUtil:GetSecretLuck(scriptStateIL, nil)
					if type(scriptStateAAZ) == "number" then
						scriptStateUY.SecretLuckDisplay = getWebhookAvatarUrl(scriptStateAAZ)
					end
				end
			end)
			pcall(function()
				if not debugInfinityLuck and type(statsUtil.GetInfinityLuck) == "function" then
					local scriptStateACI = (scriptStateAAM == "Christmas World") and "Aurora Egg" or nil
					local scriptStateVQ = statsUtil:GetInfinityLuck(scriptStateIL, scriptStateACI)
					if type(scriptStateVQ) == "number" then
						scriptStateUY.InfinityLuckDisplay = getWebhookAvatarUrl(scriptStateVQ)
					end
				end
			end)
		end
	end)
	return scriptStateUY
end
local function getDiscordTimestamp()
	local scriptStateXG = {
		BubblesBlown = 0,
		EggsHatched = 0,
	}
	if not LocalPlayer:FindFirstChild("leaderstats") then
		return scriptStateXG
	end
	for loopSlotAS, scriptStateAFC in ipairs(LocalPlayer.leaderstats:GetChildren()) do
		if scriptStateAFC.Name == "\240\159\159\163 Bubbles" then
			scriptStateXG.BubblesBlown = scriptStateAFC.Value
		elseif scriptStateAFC.Name == "\240\159\165\154 Hatches" then
			scriptStateXG.EggsHatched = scriptStateAFC.Value
		end
	end
	return scriptStateXG
end

-- // Variant hatch odds \ --
-- Uses the egg's unmodified pool and the game's fixed variant rates.
-- Account luck and event boosts do not change these displayed base odds.
local variantXLChanceDefaults = {
    Unique = 0.00028571428571428574,
    Common = 0.0002,
    Epic = 0.004,
    Secret = 0.4,
    Legendary = 0.05,
    Rare = 0.0013333333333333333,
}

local function getVariantHatchOdds(baseChancePercent, petInfo, shiny, mythic, xl)
    local chance = tonumber(baseChancePercent)
    if not chance or chance <= 0 then return nil, false end

    local shinyChance = tonumber(sharedConstants and sharedConstants.ShinyChance) or 2.5
    local mythicChance = tonumber(sharedConstants and sharedConstants.MythicChance) or 1
    if shiny then chance = chance * (shinyChance / 100) end
    if mythic then chance = chance * (mythicChance / 100) end

    if xl then
        local rarity = tostring(petInfo and petInfo.Rarity or "")
        local gameXLChances = sharedConstants and sharedConstants.XLChances
        local xlChance = (type(gameXLChances) == "table" and tonumber(gameXLChances[rarity]))
            or variantXLChanceDefaults[rarity]
        if not xlChance or xlChance <= 0 then
            -- No XL probability defined for this rarity; never invent odds.
            return nil, false
        end
        chance = chance * (xlChance / 100)
    end
    if chance <= 0 then return nil, false end
    return 100 / chance, true
end

local function getBaseEggChance(pet, petName, petInfo)
    local eggName = getWebhookHatchEggName(pet, petName, petInfo)
    local egg = type(eggData) == "table" and eggData[eggName]
    if type(egg) == "table" and type(egg.Pool) == "table" then
        for _, entry in pairs(egg.Pool) do
            if type(entry) == "table" and type(entry.Item) == "table"
                and entry.Item.Type == "Pet" and entry.Item.Name == petName then
                return tonumber(entry.Chance)
            end
        end
        return nil
    end
    if eggName == "Unknown" and type(eggData) == "table" and next(eggData) then
        return nil
    end
    -- Pet data carries the game's base chance when the egg module is unavailable.
    return type(petInfo) == "table" and tonumber(petInfo.Chance) or nil
end

local function getHatchOdds(pet, petName, petInfo, shiny, mythic, xl)
    return getVariantHatchOdds(
        getBaseEggChance(pet, petName, petInfo), petInfo, shiny, mythic, xl
    )
end
local function getPetVariantName(scriptStateSU, webhookPetEntry)
	if not remoteFunction or type(scriptStateSU) ~= "string" or scriptStateSU == "" then
		return nil
	end
    local remotePetName = type(webhookPetEntry) == "table" and getName(webhookPetEntry) or nil
    if type(remotePetName) ~= "string" or remotePetName == "" or remotePetName == "Unknown" then
        remotePetName = scriptStateSU
    end

	local function getExistingCount(existingValue)
		if type(existingValue) == "number" then
			return math.floor(existingValue)
		end
		if type(existingValue) == "string" then
			local cleanedValue = existingValue:gsub(",", "")
			local existingCount = tonumber(cleanedValue) or tonumber(cleanedValue:match("%d+"))
			return existingCount and math.floor(existingCount) or nil
		end
		if type(existingValue) == "table" then
			for _, existingKey in ipairs({
				scriptStateSU,
				"Existing",
				"Exists",
				"Exist",
				"Count",
				"Total",
				"Amount",
				"Value",
				"existing",
				"exists",
				"exist",
				"count",
				"total",
				"amount",
				"value",
			}) do
				local existingCount = getExistingCount(existingValue[existingKey])
				if existingCount then
					return existingCount
				end
			end
		end
		return nil
	end

	if type(webhookPetEntry) == "table" then
		local nestedPet = type(webhookPetEntry.Pet) == "table" and webhookPetEntry.Pet or nil
		for _, existingValue in pairs({
			webhookPetEntry.Existing,
			webhookPetEntry.Exists,
			webhookPetEntry.Exist,
			webhookPetEntry.ExistCount,
			webhookPetEntry.existing,
			webhookPetEntry.exists,
			webhookPetEntry.exist,
			webhookPetEntry.existCount,
			nestedPet and nestedPet.Existing,
			nestedPet and nestedPet.Exists,
			nestedPet and nestedPet.Exist,
			nestedPet and nestedPet.ExistCount,
			nestedPet and nestedPet.existing,
			nestedPet and nestedPet.exists,
			nestedPet and nestedPet.exist,
			nestedPet and nestedPet.existCount,
		}) do
			local existingCount = getExistingCount(existingValue)
			if existingCount then
				return existingCount
			end
		end
	end

	local latestExistingCount
	for existingAttempt = 1, 4 do
		local requestSucceeded, existingResponse = pcall(function()
            return remoteFunction:InvokeServer("GetExisting", remotePetName)
		end)
		local existingCount = requestSucceeded and getExistingCount(existingResponse) or nil
		if existingCount and (not latestExistingCount or existingCount > latestExistingCount) then
			latestExistingCount = existingCount
		end
		if existingAttempt < 4 then
			task.wait(0.4)
		end
	end
	return latestExistingCount
end
local function buildPetWebhookEmbed(scriptStateHC, scriptStateRV, scriptStateHH, scriptStateVT)
	if type(scriptStateHC) ~= "string" or scriptStateHC == "" then
		return scriptStateHC
	end
	local scriptStateBT = {}
	if scriptStateVT then
		table.insert(scriptStateBT, "XL")
	end
	if scriptStateRV then
		table.insert(scriptStateBT, "Shiny")
	end
	if scriptStateHH then
		table.insert(scriptStateBT, "Mythic")
	end
	if #scriptStateBT == 0 then
		return scriptStateHC
	end
	return table.concat(scriptStateBT, " ") .. " " .. scriptStateHC
end
local function sendPetWebhook(scriptStateUL, scriptStateADL, scriptStateXY)
	local scriptStateYI = scriptStateUL and scriptStateUL.Images
	if type(scriptStateYI) ~= "table" then
		return nil
	end
	local scriptStateOI
	if scriptStateADL and scriptStateXY then
		scriptStateOI = scriptStateYI[4]
			or scriptStateYI.MythicShiny
			or scriptStateYI["Shiny Mythic"]
			or scriptStateYI.ShinyMythic
	elseif scriptStateADL then
		scriptStateOI = scriptStateYI[2] or scriptStateYI.Shiny
	elseif scriptStateXY then
		scriptStateOI = scriptStateYI[3] or scriptStateYI.Mythic
	else
		scriptStateOI = scriptStateYI[1] or scriptStateYI.Normal
	end
	if not scriptStateOI then
		for loopSlotCS = 1, 4 do
			if scriptStateYI[loopSlotCS] then
				scriptStateOI = scriptStateYI[loopSlotCS]
				break
			end
		end
		if not scriptStateOI then
			scriptStateOI = scriptStateYI.Normal or scriptStateYI.Shiny or scriptStateYI.Mythic
		end
	end
	if not scriptStateOI then
		return nil
	end
	local scriptStateWR = string.match(tostring(scriptStateOI), "rbxassetid://(%d+)")
		or tostring(tonumber(scriptStateOI) or "")
	if scriptStateWR ~= "" then
		local scriptStateACO = ("https://thumbnails.roblox.com/v1/assets?assetIds=%s&size=420x420&format=Png"):format(
			scriptStateWR
		)
		local scriptStateFI
		local thumbnailRequestOk = pcall(function()
			scriptStateFI = game:HttpGet(scriptStateACO)
		end)
		if not thumbnailRequestOk or not scriptStateFI or scriptStateFI == "" then
			thumbnailRequestOk = pcall(function()
				scriptStateFI = HttpService:GetAsync(scriptStateACO)
			end)
		end
		if thumbnailRequestOk and scriptStateFI and scriptStateFI ~= "" then
			local scriptStateABU, scriptStateNH = pcall(function()
				return HttpService:JSONDecode(scriptStateFI)
			end)
			if
				scriptStateABU
				and scriptStateNH
				and scriptStateNH.data
				and scriptStateNH.data[1]
				and scriptStateNH.data[1].imageUrl
			then
				return scriptStateNH.data[1].imageUrl
			end
		end
	end
	if type(scriptStateOI) == "string" and scriptStateOI:find("http") then
		return scriptStateOI
	end
	return nil
end

local function getRebirthMachineCost(scriptStateKB)
	scriptStateKB = tostring(scriptStateKB or "")
	scriptStateKB = scriptStateKB:match("^%s*(.-)%s*$") or ""
	scriptStateKB = scriptStateKB:gsub("<@!?(%d+)>", "%1")
	scriptStateKB = scriptStateKB:gsub("%D", "")
	if #scriptStateKB < 15 then
		return nil
	end
	return scriptStateKB
end
local function normalizeDiscordWebhookV2Url(scriptStateQZ)
	scriptStateQZ = tostring(scriptStateQZ or ""):match("^%s*(.-)%s*$") or ""
	if scriptStateQZ == "" then
		return scriptStateQZ
	end
	if not scriptStateQZ:find("with_components=", 1, true) then
		scriptStateQZ = scriptStateQZ .. (scriptStateQZ:find("?", 1, true) and "&" or "?") .. "with_components=true"
	end
	if not scriptStateQZ:find("wait=", 1, true) then
		scriptStateQZ = scriptStateQZ .. "&wait=true"
	end
	return scriptStateQZ
end

local function buildDiscordV2WebhookPayload(scriptStateACW)
	local sourceEmbed = type(scriptStateACW) == "table" and type(scriptStateACW.embeds) == "table"
		and scriptStateACW.embeds[1] or nil
	local components = {}
	local function addText(content)
		content = tostring(content or "")
		if content ~= "" then
			table.insert(components, {
				type = 10,
				content = content,
			})
		end
	end
	local function addSeparator()
		table.insert(components, {
			type = 14,
			divider = true,
			spacing = 1,
		})
	end

	if sourceEmbed then
		local mentionContent = scriptStateACW and tostring(scriptStateACW.content or "") or ""
		if mentionContent ~= "" then
			addText(mentionContent)
		end
		local title = tostring(sourceEmbed.title or "")
		local description = tostring(sourceEmbed.description or "")
		local thumbnailUrl = type(sourceEmbed.thumbnail) == "table" and sourceEmbed.thumbnail.url or nil
		-- Keep the hatch announcement and fields together beside the pet icon.
		-- Explicit bold announcements retain their size instead of becoming H1 headings.
		local heading = description ~= "" and description or (title ~= "" and ("# " .. title) or "")
		if heading ~= "" and not heading:match("^#") and not heading:match("^%*%*") then
			heading = "# " .. heading
		end

		local fieldLines = {}
		if type(sourceEmbed.fields) == "table" and #sourceEmbed.fields > 0 then
			for _, field in ipairs(sourceEmbed.fields) do
				if type(field) == "table" then
					local fieldName = tostring(field.name or "")
					local fieldValue = tostring(field.value or "")
					if fieldName ~= "" and fieldValue ~= "" then
						table.insert(fieldLines, "**" .. fieldName .. "**\n" .. fieldValue)
					elseif fieldValue ~= "" then
						table.insert(fieldLines, fieldValue)
					elseif fieldName ~= "" then
						table.insert(fieldLines, "**" .. fieldName .. "**")
					end
				end
			end
		end

		local sectionTextParts = {}
		if heading ~= "" then
			table.insert(sectionTextParts, heading)
		end
		if #fieldLines > 0 then
			table.insert(sectionTextParts, table.concat(fieldLines, "\n\n"))
		end
		local sectionText = table.concat(sectionTextParts, "\n")

		if sectionText ~= "" and thumbnailUrl and tostring(thumbnailUrl) ~= "" then
			table.insert(components, {
				type = 9,
				components = {
					{
						type = 10,
						content = sectionText,
					},
				},
				accessory = {
					type = 11,
					media = {
						url = tostring(thumbnailUrl),
					},
				},
			})
		elseif sectionText ~= "" then
			addText(sectionText)
		end

		local imageUrl = type(sourceEmbed.image) == "table" and sourceEmbed.image.url or nil
		if imageUrl and tostring(imageUrl) ~= "" then
			addSeparator()
			table.insert(components, {
				type = 12,
				items = {
					{
						media = {
							url = tostring(imageUrl),
						},
					},
				},
			})
		end

		local footerText = type(sourceEmbed.footer) == "table" and sourceEmbed.footer.text or nil
		local timestamp = sourceEmbed.timestamp
		local footerLine = tostring(footerText or "")
		if timestamp then
			-- Components V2 text displays support Discord's <t:UNIX:STYLE> markup.
			local unixTime = tonumber(timestamp)
			if not unixTime and type(timestamp) == "string" then
				-- Existing ISO timestamps represent send time; use current Unix time.
				unixTime = os.time()
			end
			if unixTime then
				local discordTime = "<t:" .. tostring(math.floor(unixTime)) .. ":F>"
				footerLine = footerLine ~= "" and (footerLine .. " • " .. discordTime) or discordTime
			end
		end
		if footerLine ~= "" then
			addSeparator()
			addText("-# " .. footerLine)
		end
	else
		-- V2 does not support top-level content/embeds, so retain any plain content as Text Display.
		addText(scriptStateACW and scriptStateACW.content or "")
	end

	local payload = {
		flags = 32768,
		components = {
			{
				type = 17,
				accent_color = sourceEmbed and tonumber(sourceEmbed.color) or nil,
				components = components,
			},
		},
	}
	if scriptStateACW and type(scriptStateACW.allowed_mentions) == "table" then
		payload.allowed_mentions = scriptStateACW.allowed_mentions
	end
	return payload
end


local countsFile = "renoa_hatch_counts.json"
local hatchCounts = {}
pcall(function()
    local saved = HttpService:JSONDecode(readfile(countsFile))
    if type(saved) == "table" then hatchCounts = saved end
end)
local function incrementWebhookHatchTracker(name)
    hatchCounts[name] = (tonumber(hatchCounts[name]) or 0) + 1
    pcall(function() writefile(countsFile, HttpService:JSONEncode(hatchCounts)) end)
    return hatchCounts[name]
end

	local function formatWebhookChancePercent(oneInChance)
		oneInChance = tonumber(oneInChance) or 0
		if oneInChance <= 0 then
			return "0%"
		end
		local chancePercent = 100 / oneInChance
		if chancePercent < 0.000001 then
			return string.format("%.3g%%", chancePercent)
		end
		return string.format("%.8f", chancePercent):gsub("0+$", ""):gsub("%.$", "") .. "%"
	end

local function describe(pet, info)
    local name = getName(pet)
    info = info or petData[name]
    if not info then
        local normalized = normalizePetName(name)
        for baseName, baseInfo in pairs(petData) do
            if normalizePetName(baseName) == normalized then
                name, info = baseName, baseInfo
                break
            end
        end
    end
    info = info or {}
    return name, info, getRarity(pet, info), isSuperLegendary(pet, info),
        getFlag(pet, "Shiny"), getFlag(pet, "Mythic"), getFlag(pet, "XL")
end

local simulatedSuperEnchantWeights = {
    ["super-luck"] = 20, ["super-luck-plus"] = 5,
    ["super-burst"] = 45, ["super-burst-plus"] = 20,
    ["super-shiny"] = 10, ["super-shiny-plus"] = 4,
    ["super-speed"] = 10, ["super-speed-plus"] = 4,
    ["super-bubble"] = 5, ["super-bubble-plus"] = 2,
    ["super-mythic"] = 7.5, ["super-mythic-plus"] = 2.5,
    ["super-infinity"] = 2, ["super-infinity-plus"] = 0.5,
    ["super-duplication"] = 0.5, ["super-duplication-plus"] = 0.1,
}
local function rollSimulatedSuperEnchants(pet)
    local rolled, usedFamilies = {}, {}
    local profile
    pcall(function()
        if profileStore:IsReady() then profile = profileStore:Get() end
    end)
    local fallbackPool = simulatedSuperEnchantWeights
    if type(enchantData) == "table" then
        for _, entry in pairs(enchantData) do
            if type(entry) == "table" and entry.IsSuperOnly == true
                and (tonumber(entry.Weight) or 0) > 0 then
                fallbackPool = enchantData
                break
            end
        end
    end
    for _ = 1, pet.Shiny == true and 2 or 1 do
        local enchantId
        if type(profile) == "table" and type(enchantModule) == "table"
            and type(enchantModule.GetUnusedEnchant) == "function" then
            local ok, result = pcall(function()
                return enchantModule:GetUnusedEnchant(profile, rolled, pet.Name, true)
            end)
            if ok and type(result) == "string" then enchantId = result end
        end
        if not enchantId then
            local pool, totalWeight = {}, 0
            for id, entry in pairs(fallbackPool) do
                local weight = type(entry) == "table" and entry.IsSuperOnly == true
                    and tonumber(entry.Weight) or (type(entry) == "number" and entry or nil)
                local family = type(id) == "string" and id:gsub("%-plus$", "")
                if family and weight and weight > 0 and not usedFamilies[family] then
                    totalWeight += weight
                    table.insert(pool, {id = id, threshold = totalWeight})
                end
            end
            if totalWeight > 0 then
                local pick = math.random() * totalWeight
                for _, candidate in ipairs(pool) do
                    if pick <= candidate.threshold then
                        enchantId = candidate.id
                        break
                    end
                end
            end
        end
        if not enchantId then break end
        usedFamilies[enchantId:gsub("%-plus$", "")] = true
        table.insert(rolled, {Id = enchantId, Level = 1})
    end
    return rolled
end

local function makeSimulation(input, forceSuper)
    local name = tostring(input or ""):match("^%s*(.-)%s*$"):gsub("%s+", " ")
    local flags = {}
    local function lookup(value)
        for petName, info in pairs(petData) do
            if type(petName) == "string" and petName:lower() == value:lower() and type(info) == "table" then
                return petName, info
            end
        end
    end
    local canonical, info = lookup(name)
    while not info do
        local prefix, rest = name:match("^(%a+)%s+(.+)$")
        local flag = prefix and ({shiny="Shiny", mythic="Mythic", xl="XL", super="Super"})[prefix:lower()]
        if not flag then return nil, "Pet not found. Enter a name from the game's pet data." end
        flags[flag], name = true, rest
        canonical, info = lookup(name)
    end
    local stored = findStoredPet({}, canonical, flags.Shiny == true, flags.Mythic == true, flags.XL == true)
    local pet = stored and table.clone(stored) or {}
    pet.Name, pet.Id = canonical, "Simulation"
    pet.Shiny, pet.Mythic, pet.XL = flags.Shiny == true, flags.Mythic == true, flags.XL == true
    pet.Super = (forceSuper == true and info.Rarity == "Legendary")
        or flags.Super == true or info.Super == true or info.SuperLegendary == true
        or info.Rarity == "Super Legendary" or getFlag(stored, "Super") or getFlag(stored, "SuperLegendary")
    if pet.Super then
        pet.Enchants = rollSimulatedSuperEnchants(pet)
        pet.Enchantments = nil
    elseif not pet.Enchants and not pet.Enchantments then
        pet.Enchants = info.Enchants or info.Enchantments
    end
    return pet, info
end

local function formatRenoaOdds(oneIn)
    oneIn = tonumber(oneIn)
    if not oneIn or oneIn <= 0 or oneIn == math.huge then return "N/A" end
    local suffixes = {{1e15, "Q"}, {1e12, "T"}, {1e9, "B"}, {1e6, "M"}, {1e3, "K"}}
    for _, suffix in ipairs(suffixes) do
        if oneIn >= suffix[1] then
            return string.format("%.3g", oneIn / suffix[1]) .. suffix[2]
        end
    end
    return runShrineDonation(math.floor(oneIn + 0.5))
end

local function getRenoaPetIcon(name, gameIcon, shiny, mythic, xl)
    if shiny or mythic or xl then return gameIcon end
    local slug = tostring(name):lower():gsub("[^%w]+", "-"):gsub("^%-", ""):gsub("%-$", "")
    return "https://cdn.demand.gg/i/bgsi/pets/" .. slug .. "/256.webp"
end

local function build(pet, options)
    options = options or {}
    local name, info, rarity, super, shiny, mythic, xl = describe(pet, options.info)
    local gameIcon = sendPetWebhook(info, shiny, mythic)
    local variants = {}
    if shiny then table.insert(variants, "Shiny") end
    if mythic then table.insert(variants, "Mythic") end
    if super then table.insert(variants, "Super") end
    if xl then table.insert(variants, "XL") end
    local displayName = options.hideUsername and "Hidden" or player.Name
    local title = displayName .. " hatched a "
        .. (#variants > 0 and table.concat(variants, " ") .. " " or "") .. name
    local fields = {}
    local thumbnail = getRenoaPetIcon(name, gameIcon, shiny, mythic, xl)
    local iconDescription
    if super then
        local enchantSource = options.simulated and {Enchants = pet.Enchants} or pet
        local _, enchantNames = getWebhookSuperLegendaryEnchantText(
            enchantSource, name, shiny, mythic, xl
        )
        thumbnail = getEnchantedSuperWebhookIcon(gameIcon, enchantNames)
        iconDescription = getSuperEnchantIconDescription(enchantNames)
    else
        local oneIn, chanceKnown = getHatchOdds(pet, name, info, shiny, mythic, xl)
        local existing = getPetVariantName(name, pet)
        local origin = getPetOrigin(info)
        if origin == "Unknown" then
            origin = getWebhookHatchEggName(pet, name, info)
        end
        table.insert(fields, {
            name = "Pet Info",
            value = "Chance : 1/" .. (chanceKnown and formatRenoaOdds(oneIn) or "N/A")
                .. "\nExist : " .. (existing and runShrineDonation(existing) or "N/A")
                .. "\nOrigin : " .. origin,
            inline = false,
        })
    end
    local debugStats = type(options.debugStats) == "table" and options.debugStats or {}
    table.insert(fields, {
        name = "Stats",
        value = table.concat({
            tostring(debugStats.TotalLuck or "N/A"),
            tostring(debugStats.InfinityLuck or "N/A"),
            tostring(debugStats.SecretLuck or "N/A"),
            tostring(debugStats.HatchSpeed or "N/A"),
        }, "\n"),
        inline = false,
    })
    local color = super and 0x1E90FF or (rarity == "Secret" and 0x808080 or 0xFF0000)
    local embed = {
        description = "# **" .. title .. "**",
        color = color,
        fields = fields,
        thumbnail = not xl and thumbnail and {url = thumbnail, description = iconDescription} or nil,
        image = xl and thumbnail and {url = thumbnail, description = iconDescription} or nil,
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    }
    local envelope = {embeds = {embed}}
    local userId = getRebirthMachineCost(options.userId)
    if userId then
        envelope.content = "<@" .. userId .. ">"
        envelope.allowed_mentions = {users = {userId}, parse = {}}
    end
    return envelope, embed
end
return {Build = build, Render = function(envelope) return envelope end,
    NormalizeURL = normalizeDiscordWebhookV2Url, Describe = describe, GetId = getPetId,
    MakeSimulation = makeSimulation, GetOdds = function(pet, name, info, shiny, mythic, xl)
        return getHatchOdds(pet, name, info, shiny, mythic, xl)
    end}
end)()
-- End hatch webhook helper.



-- ======================================
-- FORMAT
-- ======================================
local function formatNum(n)
    if not n then return "0" end
    if n>=1e9 then return string.format("%.1fB",n/1e9)
    elseif n>=1e6 then return string.format("%.1fM",n/1e6)
    elseif n>=1e3 then return string.format("%.1fK",n/1e3)
    else return tostring(n) end
end

local function formatExist(n)
    if not n then return "0" end
    local s = tostring(math.floor(n))
    return s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end

-- ======================================
-- BUFF TIMER
-- ======================================
local function getBuffTime(buffName)
    local playerGui = player:FindFirstChild("PlayerGui")
    if playerGui then
        local screenGui = playerGui:FindFirstChild("ScreenGui")
        if screenGui then
            local buffs = screenGui:FindFirstChild("Buffs")
            if buffs then
                for _, buff in ipairs(buffs:GetChildren()) do
                    if buff.Name == buffName then
                        local button = buff:FindFirstChild("Button")
                        if button then
                            local label = button:FindFirstChild("Label")
                            if label and label.Text ~= "" then
                                local text = label.Text
                                if buffName == "Lucky" then
                                    if text:find("^%d+:%d+$") then
                                    else
                                        return text
                                    end
                                else
                                    return text
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return "N/A"
end

local function getBuffTimesForEmbed()
    local buffs = {
        {"Secret Elixir", "Secret Elixir"},
        {"Ultra Infinity Elixir", "Ultra Infinity Elixir"},
        {"Infinity Elixir", "Infinity Elixir"},
        {"Lucky Potion", "Lucky"},
        {"Speed Potion", "Speed"},
        {"Mythic Potion", "Mythic"},
    }
    local lines = {}
    for _, buff in ipairs(buffs) do
        local time = getBuffTime(buff[2])
        if time and time ~= "N/A" and time ~= "0s" then
            table.insert(lines, buff[1] .. ": " .. time)
        end
    end
    if #lines == 0 then return "No active buffs" end
    return table.concat(lines, "\n")
end

-- ======================================
-- DEBUG STATS
-- ======================================
local function getDebugStats()
    local stats = {
        TotalLuck = "N/A",
        InfinityLuck = "N/A",
        SecretLuck = "N/A",
        HatchSpeed = "N/A",
    }
    pcall(function() Remote:FireServer("SetSetting", "Debug", true) end)
    task.wait(0.5)
    local playerGui = player:FindFirstChild("PlayerGui")
    if playerGui then
        for _, obj in ipairs(playerGui:GetDescendants()) do
            if obj:IsA("TextLabel") then
                local text = obj.Text
                text = text:gsub("<[^>]+>", "")
                if stats.TotalLuck == "N/A" and text:find("Lucky +", 1, true) then stats.TotalLuck = text end
                if stats.InfinityLuck == "N/A" and text:find("Ultra Infinity Luck", 1, true) then stats.InfinityLuck = text end
                if stats.SecretLuck == "N/A" and text:find("Secret/Infinity Luck", 1, true) then stats.SecretLuck = text end
                if stats.HatchSpeed == "N/A" and text:find("Hatch Speed", 1, true) then stats.HatchSpeed = text end
            end
        end
    end
    return stats
end

-- ======================================
-- WEBHOOK SYSTEM
-- ======================================
local hatchQueue={}
local onlineQueue={}
local publicQueue={}
local rareEggQueue={}
local hatchProcessing=false
local onlineProcessing=false
local publicProcessing=false
local rareEggProcessing=false

local function sendToWebhook(queue, url)
    if url == "" then return end
    while isCurrentWebhookGeneration() and #queue > 0 do
        local p = table.remove(queue, 1)
        pcall(function()
            request({
                Url = p.flags == 32768 and HatchWebhook.NormalizeURL(url) or url,
                Method = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body = HttpService:JSONEncode(p)
            })
        end)
        task.wait(1)
    end
end

local function processHatch() if not hatchProcessing then hatchProcessing = true task.spawn(function() sendToWebhook(hatchQueue, HATCH_WEBHOOK_URL) hatchProcessing = false end) end end
local function processPublic() if not publicProcessing then publicProcessing = true task.spawn(function() sendToWebhook(publicQueue, PUBLIC_WEBHOOK_URL) publicProcessing = false end) end end
local function processOnline() if not onlineProcessing then onlineProcessing = true task.spawn(function() sendToWebhook(onlineQueue, ONLINE_WEBHOOK_URL) onlineProcessing = false end) end end
local function processRareEgg() if not rareEggProcessing then rareEggProcessing = true task.spawn(function() sendToWebhook(rareEggQueue, HATCH_WEBHOOK_URL) rareEggProcessing = false end) end end

-- ======================================
-- STUCK DETECTION + REJOIN
-- ======================================
local lastHatchesForStuck = 0
local zeroHatchCount = 0
local stuckNotified = false
local isRejoining = false
local ZERO_WINDOW_THRESHOLD = 3

local leaderstats = player:FindFirstChild("leaderstats")
if leaderstats then
    for _, stat in ipairs(leaderstats:GetChildren()) do
        if stat.Name:find("Hatches") then lastHatchesForStuck = tonumber(stat.Value) or 0 end
    end
end

task.spawn(function()
    while true do
        task.wait(120)
        if ONLINE_WEBHOOK_URL == "" then continue end
        if isRejoining then continue end
        if not autoRejoinEnabled then continue end
        
        local currentHatches = 0
        local leaderstats = player:FindFirstChild("leaderstats")
        if leaderstats then
            for _, stat in ipairs(leaderstats:GetChildren()) do
                if stat.Name:find("Hatches") then currentHatches = tonumber(stat.Value) or 0 end
            end
        end
        
        local hatchesInWindow = currentHatches - lastHatchesForStuck
        lastHatchesForStuck = currentHatches
        
        if hatchesInWindow == 0 then
            zeroHatchCount = zeroHatchCount + 1
            
            if zeroHatchCount >= ZERO_WINDOW_THRESHOLD and not stuckNotified then
                stuckNotified = true
                isRejoining = true
                
                local pingMsg = ""
                if DISCORD_USER_ID ~= "" then
                    pingMsg = "<@" .. DISCORD_USER_ID .. "> Trying to rejoin, Please Still keep an eye on your roblox!"
                else
                    pingMsg = "Trying to rejoin, Please Still keep an eye on your roblox!"
                end
                
                table.insert(onlineQueue, {
                    content = pingMsg,
                    embeds = {{
                        title = "⚠️ STUCK DETECTED - REJOINING!",
                        description = "**" .. player.Name .. "** has no hatches for " .. (zeroHatchCount * 2) .. " minutes! Rejoining...",
                        color = 0xFF0000,
                        footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
                    }}
                })
                processOnline()
                
                task.spawn(function()
                    task.wait(5)
                    pcall(function()
                        TeleportService:Teleport(game.PlaceId, player)
                    end)
                end)
            end
        else
            zeroHatchCount = 0
            stuckNotified = false
            isRejoining = false
        end
    end
end)

-- ======================================
-- REGULAR ONLINE PING
-- ======================================
local startTime = os.time()
local lastPingTime = os.time()
local lastHatchesForPing = 0
local regularStuckNotified = false

local leaderstats2 = player:FindFirstChild("leaderstats")
if leaderstats2 then
    for _, stat in ipairs(leaderstats2:GetChildren()) do
        if stat.Name:find("Hatches") then lastHatchesForPing = tonumber(stat.Value) or 0 end
    end
end

task.spawn(function()
    while true do
        task.wait(1800)
        if ONLINE_WEBHOOK_URL == "" then continue end
        if isRejoining then continue end
        
        local elapsed = os.time() - startTime
        local hours = math.floor(elapsed / 3600)
        local minutes = math.floor((elapsed % 3600) / 60)
        local data = LocalData:Get()
        local coins = data and formatNum(data.Coins or 0) or "0"
        local gems = data and formatNum(data.Gems or 0) or "0"
        local leaderstats = player:FindFirstChild("leaderstats")
        local bubbles = "0"
        local currentHatches = 0
        if leaderstats then
            for _, stat in ipairs(leaderstats:GetChildren()) do
                if stat.Name:find("Bubble") then bubbles = formatNum(stat.Value) end
                if stat.Name:find("Hatches") then currentHatches = tonumber(stat.Value) or 0 end
            end
        end
        
        local timeSinceLastPing = (os.time() - lastPingTime) / 60
        local hatchesSinceLastPing = currentHatches - lastHatchesForPing
        local perMin = timeSinceLastPing > 0 and math.floor(hatchesSinceLastPing / timeSinceLastPing) or 0
        local perHour = perMin * 60
        lastHatchesForPing = currentHatches
        lastPingTime = os.time()
        
        local debugStats = getDebugStats()
        
        local fragData = data and data.Fragments
        local fragmentText = "N/A"
        if fragData then
            fragmentText = 
                "Green: " .. (fragData.Green or 0) .. "/250\n" ..
                "Blue: " .. (fragData.Blue or 0) .. "/250\n" ..
                "Purple: " .. (fragData.Purple or 0) .. "/250\n" ..
                "Rainbow: " .. (fragData.Rainbow or 0) .. "/250"
        end

        local isStuck = false
        if autoRejoinEnabled then
            isStuck = (perMin == 0 and perHour == 0)
        end
        
        local pingMsg = ""
        local embedColor = 3447003
        
        if isStuck and not regularStuckNotified then
            if DISCORD_USER_ID ~= "" then
                pingMsg = "<@" .. DISCORD_USER_ID .. "> Please check your roblox!"
            else
                pingMsg = "⚠️ Please check your roblox!"
            end
            embedColor = 0xFF0000
            regularStuckNotified = true
        elseif not isStuck then
            regularStuckNotified = false
        end

        table.insert(onlineQueue, {
            content = pingMsg,
            embeds = {{
                title = isStuck and "⚠️ STUCK DETECTED!" or "Still Online!",
                description =
                    "**" .. player.Name .. "** is " .. (isStuck and "STUCK!" or "still online!") .. "\n\n" ..
                    "Online: " .. hours .. "h " .. minutes .. "m\n" ..
                    "Coins: " .. coins .. "\nGems: " .. gems .. "\nBubbles: " .. bubbles .. "\n\n" ..
                    "**Hatch Rate**\nPer Minute: " .. perMin .. "\nPer Hour: " .. perHour .. "\n\n" ..
                    "**Fragments**\n" .. fragmentText .. "\n\n" ..
                    "**Stats**\n" .. debugStats.TotalLuck .. "\n" .. debugStats.InfinityLuck .. "\n" .. debugStats.SecretLuck .. "\n" .. debugStats.HatchSpeed,
                color = embedColor,
                footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
            }}
        })
        processOnline()
    end
end)

-- ======================================
-- INVENTORY FULL DETECTOR
-- ======================================
local wasFullNotified = false

task.spawn(function()
    while true do
        task.wait(3)

        local pg = player:FindFirstChild("PlayerGui")
        local sg = pg and pg:FindFirstChild("ScreenGui")
        local prompt = sg and sg:FindFirstChild("Prompt")

        if prompt and prompt.Visible then
            local topTitle = prompt.Frame
                and prompt.Frame:FindFirstChild("Top")
                and prompt.Frame.Top:FindFirstChild("Title")
                and prompt.Frame.Top.Title:FindFirstChild("Label")

            local isFullPopup = topTitle and topTitle.Text == "No space!"

            if isFullPopup then
                local ownedLabel = prompt.Frame
                    and prompt.Frame:FindFirstChild("Gamepass")
                    and prompt.Frame.Gamepass:FindFirstChild("Buy")
                    and prompt.Frame.Gamepass.Buy:FindFirstChild("Owned")

                local hasDigitalStorage = ownedLabel and ownedLabel.Visible and ownedLabel.Text == "Owned"

                if not wasFullNotified and not hasDigitalStorage then
                    wasFullNotified = true

                    if HATCH_WEBHOOK_URL ~= "" then
                        local pingMsg = ""
                        if DISCORD_USER_ID ~= "" then
                            pingMsg = "<@" .. DISCORD_USER_ID .. "> "
                        end

                        table.insert(hatchQueue, {
                            content = pingMsg .. "⚠️ Inventory Full!",
                            embeds = {{
                                title = "⚠️ INVENTORY FULL!",
                                description = "**" .. player.Name .. "**'s pet inventory is full!\n\nHatching is blocked until pets are cleared.\n\nConsider unlocking **Digital Storage** to avoid this.",
                                color = 0xFF0000,
                                footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
                            }}
                        })
                        processHatch()

                        getgenv().ActivityStatus.current = "⚠️ Inventory Full!"
                        getgenv().ActivityStatus.trigger = true
                    end
                end
            end
        else
            wasFullNotified = false
        end
    end
end)

-- ======================================
-- RARE EGG SCANNER
-- ======================================
task.spawn(function()
    local initData = LocalData:Get()
    if initData and initData.Powerups then
        for eggName, _ in pairs(RARE_EGGS) do
            rareEggsSeen[eggName] = initData.Powerups[eggName] or 0
        end
    end
    
    while true do
        task.wait(5)
        local data = LocalData:Get()
        if data and data.Powerups then
            for eggName, eggInfo in pairs(RARE_EGGS) do
                local currentCount = data.Powerups[eggName] or 0
                local lastCount = rareEggsSeen[eggName] or 0
                
                if currentCount > lastCount then
                    local petLines = {}
                    for _, pet in ipairs(eggInfo.pets) do
                        table.insert(petLines, "• " .. pet.name .. " [" .. pet.rarity .. "] | " .. pet.chance .. "%")
                    end
                    local petListStr = table.concat(petLines, "\n")
                    
                    local displayName = hideUsername and "Hidden" or player.Name
                    local pingMsg = ""
                    if DISCORD_USER_ID ~= "" then
                        pingMsg = "<@" .. DISCORD_USER_ID .. ">"
                    end
                    
                    table.insert(rareEggQueue, {
                        content = pingMsg,
                        embeds = {{
                            title = "🔥 RARE EGG OBTAINED! 🔥",
                            description = "**" .. displayName .. "** just got a **" .. eggInfo.displayName .. "**!\n\n**Contents:**\n" .. petListStr,
                            color = eggInfo.color,
                            thumbnail = { url = eggInfo.imageURL },
                            fields = {
                                { name = "Source", value = "Pickup Collection", inline = true },
                                { name = "Rarity", value = "Secret", inline = true },
                            },
                            footer = { text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S") },
                        }},
                    })
                    processRareEgg()
                    
                    table.insert(publicQueue, {
                        embeds = {{
                            title = "🔥 RARE EGG OBTAINED! 🔥",
                            description = "Someone just got a **" .. eggInfo.displayName .. "**!\n\n**Contents:**\n" .. petListStr,
                            color = eggInfo.color,
                            thumbnail = { url = eggInfo.imageURL },
                            fields = {
                                { name = "Source", value = "Pickup Collection", inline = true },
                                { name = "Rarity", value = "Secret", inline = true },
                            },
                            footer = { text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S") },
                        }},
                    })
                    processPublic()
                    
                    getgenv().ActivityStatus.current = "Got " .. eggInfo.displayName .. "!"
                    getgenv().ActivityStatus.trigger = true
                end
                
                rareEggsSeen[eggName] = currentCount
            end
        end
    end
end)

-- ======================================
-- FULL INVENTORY SCANNER
-- ======================================
local knownPets = {}
local inventoryScanCount = 0
local function inventoryPetId(pet, key)
    if type(pet) ~= "table" then return nil end
    return HatchWebhook.GetId(pet) or (type(key) == "string" and key) or nil
end

local initData = LocalData:Get()
if initData and initData.Pets then
    for key, pet in pairs(initData.Pets) do
        local id = inventoryPetId(pet, key)
        if id then knownPets[tostring(id)] = true end
    end
end

task.spawn(function()
    while isCurrentWebhookGeneration() do
        task.wait(5)
        if not isCurrentWebhookGeneration() then break end
        local data = LocalData:Get()
        if data and data.Pets then
            inventoryScanCount = inventoryScanCount + 1
            -- Drop IDs of pets no longer in inventory; prevents unbounded tracking.
            -- Refresh at most once per 5 minutes, not every 5-second poll.
            if inventoryScanCount % 60 == 0 then
                local currentIds = {}
                for key, storedPet in pairs(data.Pets) do
                    local storedId = inventoryPetId(storedPet, key)
                    if storedId then currentIds[tostring(storedId)] = true end
                end
                for oldId in pairs(knownPets) do
                    if not currentIds[oldId] then knownPets[oldId] = nil end
                end
            end
            for key, pet in pairs(data.Pets) do
                local id = inventoryPetId(pet, key)
                if not id or knownPets[tostring(id)] then continue end
                local name, info, rarity, isSuper, isShiny, isMythic, isXL = HatchWebhook.Describe(pet)
                if not isSuper and rarity ~= "Secret" and rarity ~= "Celestial"
                    and rarity ~= "Infinity" and rarity ~= "Void" then continue end
                knownPets[tostring(id)] = true
                local origin = getPetOrigin(info)
                if shouldSkipPet(origin, rarity) then continue end
                local shouldSendPrivate = not SKIP_PRIVATE_PETS[name]
                local threshold = getThreshold()
                local isInfinityOrVoid = rarity == "Infinity" or rarity == "Void"
                if threshold and not isSuper and not isXL and not isInfinityOrVoid
                    and not isOriginBypass(origin, rarity) then
                    local oneIn, known = HatchWebhook.GetOdds(pet, name, info, isShiny, isMythic, isXL)
                    if known and oneIn <= threshold then
                        shouldSendPrivate = false
                    end
                end
                if not (shouldSendPrivate and HATCH_WEBHOOK_URL ~= "") and PUBLIC_WEBHOOK_URL == "" then
                    continue
                end
                local ok, payload, embed = pcall(HatchWebhook.Build, pet, {
                    info = info, hideUsername = hideUsername,
                    userId = shouldSendPrivate and DISCORD_USER_ID or "",
                    petId = id,
                    debugStats = getDebugStats(),
                })
                if not ok then
                    warn("[Webhook] Hatch formatting failed: " .. tostring(payload))
                    continue
                end
                if shouldSendPrivate and HATCH_WEBHOOK_URL ~= "" then
                    table.insert(hatchQueue, payload)
                    processHatch()
                end
                if PUBLIC_WEBHOOK_URL ~= "" then
                    -- Keep the existing public feed anonymous when it is configured.
                    local publicEmbed = table.clone(embed)
                    publicEmbed.fields = table.clone(embed.fields)
                    local visibleName = hideUsername and "Hidden" or player.Name
                    local titlePrefix = "# **" .. visibleName
                    if type(publicEmbed.description) == "string"
                        and publicEmbed.description:sub(1, #titlePrefix) == titlePrefix then
                        publicEmbed.description = "# **Hidden" .. publicEmbed.description:sub(#titlePrefix + 1)
                    end
                    table.insert(publicQueue, HatchWebhook.Render({embeds = {publicEmbed}}))
                    processPublic()
                end
            end
        end
    end
end)

-- ======================================
-- 4X EGG SCANNER
-- ======================================
local was4xPlushieActive = false

task.spawn(function()
    while true do
        task.wait(10)
        if not rareEggNotify then continue end
        
        -- FindFirstChild recursive avoids allocating workspace:GetDescendants() every poll.
        local fourXObject = workspace:FindFirstChild("4x Luck Plushie Egg", true)
        local fourXFound = fourXObject ~= nil and fourXObject:IsA("Model")
        
        if fourXFound and not was4xPlushieActive then
            was4xPlushieActive = true
            if HATCH_WEBHOOK_URL ~= "" then
                pcall(function() request({Url = HATCH_WEBHOOK_URL, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode({content = (DISCORD_USER_ID ~= "" and "<@"..DISCORD_USER_ID.."> " or "") .. "4x Egg Has Spawned!", embeds = {{title = "4x Egg Spawned!", description = "Go hatch it now!", color = 0xFF4500, footer = {text = "Good Luck Hatching! | Afbq Hub"}}}})}) end)
            end
        elseif not fourXFound then was4xPlushieActive = false end
    end
end)

-- ======================================
-- ANIMATION TOGGLE
-- ======================================
local success, mod = pcall(function() return require(ReplicatedStorage.Client.Effects.HatchEgg) end)
if success and mod then
    local originalPlay = mod.Play
    mod.Play = newcclosure(function(self, data)
        if getgenv().animationHidden then return end
        return originalPlay(self, data)
    end)
end

-- ======================================
-- UI
-- ======================================
WebhookTab:Section({ Title = "Webhook Settings" })

WebhookTab:Input({
    Title = "Hatch Webhook URL",
    Value = HATCH_WEBHOOK_URL,
    Placeholder = "https://discord.com/api/webhooks/...",
    Callback = function(v)
        HATCH_WEBHOOK_URL = v
        settings.webhook.hatchURL = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Input({
    Title = "Online Ping Webhook URL",
    Value = ONLINE_WEBHOOK_URL,
    Placeholder = "https://discord.com/api/webhooks/...",
    Callback = function(v)
        ONLINE_WEBHOOK_URL = v
        settings.webhook.onlineURL = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Input({
    Title = "Discord User ID",
    Value = DISCORD_USER_ID,
    Placeholder = "Discord_User_ID",
    Callback = function(v)
        DISCORD_USER_ID = v
        settings.webhook.userId = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Section({ Title = "Simulate Pet Hatch" })

local simulatedPetName = ""
local simulationSending = false
local simulateSuperLegendary = settings.webhook.simulateSuperLegendary ~= false
WebhookTab:Input({
    Title = "Pet Name",
    Value = "",
    Placeholder = "Classic Noob / Super Classic Noob",
    Callback = function(value)
        simulatedPetName = value
    end,
})
WebhookTab:Toggle({
    Title = "Simulate Super Legendary",
    Desc = "On by default for Legendary pets; turn off to test a regular hatch.",
    Value = simulateSuperLegendary,
    Callback = function(value)
        simulateSuperLegendary = value == true
        settings.webhook.simulateSuperLegendary = simulateSuperLegendary
        saveHubSettings()
    end,
})

local simulationStatus = WebhookTab:Paragraph({
    Title = "Simulation Status",
    Desc = "Enter a pet name, then send to your Hatch Webhook URL. Supports Shiny, Mythic, XL, and Super prefixes.",
})

WebhookTab:Button({
    Title = "Send Hatch Message",
    Callback = function()
        if simulationSending then return end
        local url = tostring(HATCH_WEBHOOK_URL or ""):match("^%s*(.-)%s*$")
        if url == "" then
            simulationStatus:SetDesc("Set your Hatch Webhook URL first.")
            return
        end
        local pet, info = HatchWebhook.MakeSimulation(simulatedPetName, simulateSuperLegendary)
        if not pet then
            simulationStatus:SetDesc(info)
            return
        end
        simulationSending = true
        simulationStatus:SetDesc("Fetching pet data and sending hatch message...")
        task.spawn(function()
            local ok, result = pcall(function()
                local payload = HatchWebhook.Build(pet, {
                    info = info, hideUsername = hideUsername, userId = DISCORD_USER_ID,
                    simulated = true, debugStats = getDebugStats(),
                })
                local response = request({
                    Url = url,
                    Method = "POST",
                    Headers = {["Content-Type"] = "application/json"},
                    Body = HttpService:JSONEncode(payload),
                })
                local status = type(response) == "table" and tonumber(response.StatusCode or response.status_code)
                if not status then return "No HTTP response received. Check your webhook URL." end
                if status < 200 or status >= 300 then
                    return "Discord rejected the message (HTTP " .. status .. ")."
                end
                return "Sent hatch message for " .. (pet.Super and "Super " or "") .. pet.Name .. "."
            end)
            simulationSending = false
            simulationStatus:SetDesc(ok and result or "Could not build or send the hatch message. Try again.")
            if not ok then warn("[Webhook] Hatch simulation failed: " .. tostring(result)) end
        end)
    end,
})

WebhookTab:Section({ Title = "Odds Threshold (Private Only)" })

WebhookTab:Paragraph({
    Title = "How it works",
    Desc = "Only sends private webhook if pet is RARER than this. Format: 10B = 1/10B, 100M = 1/100M, 1T = 1/1T. Leave empty to send ALL pets. Does NOT affect: Super Legendary, XL, Infinity, Void pets (always send).",
})

WebhookTab:Paragraph({
    Title = "Origin Bypass",
    Desc = "Rebirth(Cel+Inf), Bounty, Season(Cel+Inf+Void), Comp, Leaderboard — always send regardless of threshold.",
})

WebhookTab:Input({
    Title = "Only Notify Above (e.g., 10B)",
    Value = oddsThresholdInput,
    Placeholder = "10B / 100M / 1T (empty = off)",
    Callback = function(v)
        oddsThresholdInput = v
        settings.webhook.oddsThreshold = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Section({ Title = "Settings" })

WebhookTab:Toggle({
    Title = "Hide Username",
    Desc = "Shows 'Hidden' instead of your name",
    Value = hideUsername,
    Callback = function(v)
        hideUsername = v
        settings.webhook.hideUsername = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Toggle({
    Title = "On/Off Rare Egg Notification",
    Desc = "Alerts for 4x Egg spawn",
    Value = rareEggNotify,
    Callback = function(v)
        rareEggNotify = v
        settings.webhook.rareEggNotify = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Toggle({
    Title = "Auto Rejoin When Stuck",
    Desc = "Rejoins automatically after 6 min of no hatches",
    Value = autoRejoinEnabled,
    Callback = function(v)
        autoRejoinEnabled = v
        settings.webhook.autoRejoin = v
        getgenv().HubSettings.webhook = settings.webhook
        saveHubSettings()
    end,
})

WebhookTab:Section({ Title = "Status" })

WebhookTab:Paragraph({
    Title = "Active",
    Desc = "Tracking: Secret, Celestial, Infinity, Void, Super Legendary, XL\nAlerts: 4x Egg, Rare Inventory Eggs (VOID EGG??, Shadow Realm Egg), Inventory Full\nOnline ping: Every 30 minutes\nStuck detection: Every 2 min, rejoin after 6 min\nFragments + Stats + Buff Times\nOdds Threshold: Private only, XL & Super exempt\nInfinity/Void: ALWAYS notify\nHatch layout: classic Renoa embeds\nSuper icons: game pet image with enchant badges",
})

WebhookTab:Paragraph({
    Title = "Ping Status",
    Desc = DISCORD_USER_ID ~= "" and ("ON <@" .. DISCORD_USER_ID .. ">") or "OFF",
})

print("[Webhook] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Webhook.Lua")
        else warn("[Hub] Failed: Webhook.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Auto.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- AUTO TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local AutoTab = Window:Tab({ Title = "Auto", Icon = "zap" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local constants = require(ReplicatedStorage.Shared.Constants)
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)

local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent

local function fire(action, ...)
    if RE then RE:FireServer(action, ...) end
end

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.auto then settings.auto = {} end
local autoSettings = settings.auto

-- ======================================
-- SETTINGS
-- ======================================
local presentEnabled = false
local bubbleEnabled = false
local sellEnabled = false
local powerOrbEnabled = false
local orbEnabled = false
local pickupEnabled = false
local boxEnabled = false
local presentThread = nil
local bubbleThread = nil
local sellThread = nil
local powerOrbThread = nil
local orbThread = nil
local boxThread = nil

local originalRadius = constants.DefaultPickupRadius
local BUBBLE_CAP = 650000000
local SELL_POS = Vector3.new(77, 6, -113)

-- Rune
local rune1Type = "Luck"
local rune1Tier = "1"
local rune1Amount = autoSettings.luckRuneAmount or 200
local rune1Running = false
local rune1Thread = nil

local rune2Type = "Secret"
local rune2Tier = "1"
local rune2Amount = autoSettings.secretRuneAmount or 200
local rune2Running = false
local rune2Thread = nil

local rune3Type = "Bubble"
local rune3Tier = "1"
local rune3Amount = autoSettings.bubbleRuneAmount or 200
local rune3Running = false
local rune3Thread = nil

-- Fragment
local fragRunning = false
local fragThread = nil

-- Playtime
local playtimeRunning = false
local playtimeThread = nil

-- Daily streak
local dailyRunning = false
local dailyThread = nil
local forfeitRunning = false
local forfeitThread = nil

-- Fishing
local fishRunning = false

-- Mastery
local MASTERY_CATEGORIES = {"Buffs", "Pets", "Rifts", "Shops", "Minigames"}
local MASTERY_MAX = {
    Buffs = 25,
    Pets = 23,
    Rifts = 4,
    Shops = 11,
    Minigames = 8,
}
local selectedMastery = autoSettings.selectedMastery or "Buffs"
local masteryRunning = false
local masteryThread = nil

local allMasteryRunning = false
local allMasteryThread = nil

-- ======================================
-- GET BOXES
-- ======================================
local function getBoxes()
    local boxes = {}
    local data = LocalData:Get()
    if data and data.Powerups then
        for name, amount in pairs(data.Powerups) do
            if (name:find("Box") or name:find("Crate") or name:find("Giftbox") or name:find("Present")) and amount > 0 then
                table.insert(boxes, name)
            end
        end
    end
    if #boxes == 0 then
        boxes = {"Mystery Box", "Golden Crate", "Wooden Crate"}
    end
    table.sort(boxes)
    return boxes
end

local boxList = getBoxes()
local selectedBox = autoSettings.selectedBox or boxList[1] or "Mystery Box"

-- ======================================
-- FUNCTIONS
-- ======================================
local function getRoot()
    local char = player.Character
    if char then return char:FindFirstChild("HumanoidRootPart") end
end

local function getBubbles()
    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        for _, stat in ipairs(leaderstats:GetChildren()) do
            if stat.Name:find("Bubble") then
                return tonumber(stat.Value) or 0
            end
        end
    end
    return 0
end

local function collectAllPresents()
    local rendered = workspace:FindFirstChild("Rendered")
    if not rendered then return 0 end
    local presentRain = rendered:FindFirstChild("PresentRain")
    if not presentRain then return 0 end
    local root = getRoot()
    local previousPos = root and root.Position or nil
    local collected = 0
    for _, model in ipairs(presentRain:GetChildren()) do
        if model:IsA("Model") then
            for _, part in ipairs(model:GetChildren()) do
                if part:IsA("BasePart") then
                    local root = getRoot()
                    if root then
                        root.CFrame = CFrame.new(part.Position + Vector3.new(0, 2, 0))
                        collected = collected + 1
                        task.wait(0.02)
                    end
                    break
                end
            end
        end
    end
    if previousPos then
        local root = getRoot()
        if root then root.CFrame = CFrame.new(previousPos) end
    end
    return collected
end

-- ======================================
-- START/STOP FUNCTIONS
-- ======================================
local function startAutoPresent()
    if presentThread then return end
    presentEnabled = true
    local wasCollecting = false
    presentThread = task.spawn(function()
        while presentEnabled do
            if getgenv().questActive then
                task.wait(0.5)
                continue
            end
            
            local count = collectAllPresents()
            if count > 0 then
                if not wasCollecting then
                    getgenv().ActivityStatus.current = "Collecting Presents (" .. count .. " found)"
                    getgenv().ActivityStatus.trigger = true
                    wasCollecting = true
                end
            else
                if wasCollecting then
                    getgenv().ActivityStatus.current = "Done collecting presents"
                    getgenv().ActivityStatus.trigger = true
                    wasCollecting = false
                end
            end
            task.wait(0.5)
        end
    end)
end

local function stopAutoPresent()
    presentEnabled = false
    if presentThread then task.cancel(presentThread); presentThread = nil end
end

local function startAutoBubble()
    if bubbleThread then return end
    bubbleEnabled = true
    bubbleThread = task.spawn(function()
        while bubbleEnabled do
            pcall(function() fire("BlowBubble") end)
            task.wait(0.01)
        end
    end)
end

local function stopAutoBubble()
    bubbleEnabled = false
    if bubbleThread then task.cancel(bubbleThread); bubbleThread = nil end
end

local function startAutoSell()
    if sellThread then return end
    sellEnabled = true
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local returnCFrame = root and root.CFrame or nil
    
    sellThread = task.spawn(function()
        local needsSell = false
        
        while sellEnabled do
            local bubbles = getBubbles()
            
            if bubbles >= BUBBLE_CAP then
                needsSell = true
            elseif bubbles < 100000000 then
                needsSell = false
            end
            
            if needsSell and bubbles >= BUBBLE_CAP then
                local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                
                if root then root.CFrame = CFrame.new(SELL_POS) end
                task.wait(0.2)
                
                for i = 1, 3 do
                    local before = getBubbles()
                    pcall(function() fire("SellBubble") end)
                    task.wait(0.3)
                    local after = getBubbles()
                    if after < before then break end
                end
                
                if returnCFrame and root then
                    root.CFrame = returnCFrame
                    root.Velocity = Vector3.zero
                    root.RotVelocity = Vector3.zero
                end
                task.wait(3)
            end
            task.wait(1)
        end
    end)
end

local function stopAutoSell()
    sellEnabled = false
    if sellThread then task.cancel(sellThread); sellThread = nil end
end

local function startAutoFragment()
    if fragThread then return end
    fragRunning = true
    fragThread = task.spawn(function()
        while fragRunning do
            pcall(function() RE:FireServer("UseFragment", "Green", 1) end)
            pcall(function() RE:FireServer("UseFragment", "Blue", 1) end)
            pcall(function() RE:FireServer("UseFragment", "Purple", 1) end)
            pcall(function() RE:FireServer("UseFragment", "Rainbow", 1) end)
            task.wait(2)
        end
    end)
end

local function stopAutoFragment()
    fragRunning = false
    if fragThread then task.cancel(fragThread); fragThread = nil end
end

local function startAutoGoldenOrb()
    if orbThread then return end
    orbEnabled = true
    orbThread = task.spawn(function()
        while orbEnabled do
            pcall(function() fire("UseGoldenOrb") end)
            task.wait(1)
        end
    end)
end

local function stopAutoGoldenOrb()
    orbEnabled = false
    if orbThread then task.cancel(orbThread); orbThread = nil end
end

local function startAutoPlaytime()
    if playtimeThread then return end
    playtimeRunning = true
    playtimeThread = task.spawn(function()
        while playtimeRunning do
            pcall(function() RE:FireServer("ClaimAllPlaytime") end)
            task.wait(60)
        end
    end)
end

local function stopAutoPlaytime()
    playtimeRunning = false
    if playtimeThread then task.cancel(playtimeThread); playtimeThread = nil end
end

local function startAutoBox()
    if boxThread then return end
    boxEnabled = true
    boxThread = task.spawn(function()
        local VIM = game:GetService("VirtualInputManager")
        while boxEnabled do
            local data = LocalData:Get()
            local amount = data and data.Powerups and data.Powerups[selectedBox] or 0
            if amount > 0 then
                local openAmount = math.min(amount, 25)
                getgenv().ActivityStatus.current = "Opening " .. selectedBox .. " x" .. openAmount
                getgenv().ActivityStatus.trigger = true
                pcall(function() fire("UseGift", selectedBox, openAmount) end)
                for i = 1, openAmount do
                    if not boxEnabled then break end
                    VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                    VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                end
                task.wait(0.1)
            else
                task.wait(5)
            end
        end
    end)
end

local function stopAutoBox()
    boxEnabled = false
    if boxThread then task.cancel(boxThread); boxThread = nil end
end

local function startAutoDaily()
    if dailyThread then return end
    dailyRunning = true
    dailyThread = task.spawn(function()
        while dailyRunning do
            local playerGui = player:FindFirstChild("PlayerGui")
            
            if playerGui then
                local screenGui = playerGui:FindFirstChild("ScreenGui")
                if screenGui then
                    local hud = screenGui:FindFirstChild("HUD")
                    if hud then
                        local left = hud:FindFirstChild("Left")
                        if left then
                            local buttons = left:FindFirstChild("Buttons")
                            if buttons then
                                local dailyBtn = buttons:FindFirstChild("DailyRewards")
                                if dailyBtn then
                                    local btn = dailyBtn:FindFirstChild("Button")
                                    if btn then firesignal(btn.Activated) end
                                end
                            end
                        end
                    end
                end
            end
            
            task.wait(0.5)
            
            local streakText = "Unknown"
            if playerGui then
                local screenGui = playerGui:FindFirstChild("ScreenGui")
                if screenGui then
                    local dailyRewards = screenGui:FindFirstChild("DailyRewards")
                    if dailyRewards then
                        local shop = dailyRewards:FindFirstChild("Shop")
                        if shop then
                            local streak = shop:FindFirstChild("Streak")
                            if streak then
                                local label = streak:FindFirstChild("Label")
                                if label then streakText = label.Text end
                            end
                        end
                    end
                end
            end
            
            local claimed = false
            if playerGui then
                local screenGui = playerGui:FindFirstChild("ScreenGui")
                if screenGui then
                    local dailyRewards = screenGui:FindFirstChild("DailyRewards")
                    if dailyRewards then
                        local login = dailyRewards:FindFirstChild("Login")
                        if login then
                            local loginFrame = login:FindFirstChild("Frame")
                            if loginFrame then
                                local claim = loginFrame:FindFirstChild("Claim")
                                if claim then
                                    local claimBtn = claim:FindFirstChild("Button")
                                    if claimBtn and claimBtn.Visible then
                                        firesignal(claimBtn.Activated)
                                        claimed = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
            
            pcall(function() RE:FireServer("DailyRewardClaimStars") end)
            claimed = true
            
            task.wait(0.3)
            
            if playerGui then
                local screenGui = playerGui:FindFirstChild("ScreenGui")
                if screenGui then
                    local hud = screenGui:FindFirstChild("HUD")
                    if hud then
                        local left = hud:FindFirstChild("Left")
                        if left then
                            local buttons = left:FindFirstChild("Buttons")
                            if buttons then
                                local dailyBtn = buttons:FindFirstChild("DailyRewards")
                                if dailyBtn then
                                    local btn = dailyBtn:FindFirstChild("Button")
                                    if btn then firesignal(btn.Activated) end
                                end
                            end
                        end
                    end
                end
            end
            
            if claimed then
                getgenv().ActivityStatus.current = "Signed in for your Daily Streak! (" .. streakText .. ")"
                getgenv().ActivityStatus.trigger = true
                print("[Auto] Daily streak claimed! (" .. streakText .. ")")
            end
            
            task.wait(86400)
        end
    end)
end

local function stopAutoDaily()
    dailyRunning = false
    if dailyThread then task.cancel(dailyThread); dailyThread = nil end
end

local function startAutoFishing()
    fishRunning = true
    getgenv().ActivityStatus.current = "Starting Fishing quest..."
    getgenv().ActivityStatus.trigger = true
    
    getgenv().RdotAfishingConfig = {
        Mode = "Quest",
        Zone = "Fisher's Island",
    }
    loadstring(game:HttpGet("https://raw.githubusercontent.com/IRdotAI/Rcash-Hub/main/random-shit/autofish.lua"))()
    
    task.wait(1)
    local camera = workspace.CurrentCamera
    if camera then
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root then
            camera.CameraType = Enum.CameraType.Scriptable
            local forward = root.CFrame.LookVector
            local right = root.CFrame.RightVector
            local leftPos = root.Position + (-right * 10) + (forward * 5)
            camera.CFrame = CFrame.new(root.Position + Vector3.new(0, 2, 0), leftPos)
            task.wait(0.3)
            camera.CameraType = Enum.CameraType.LockFirstPerson
        end
    end
end

local function stopAutoFishing()
    fishRunning = false
    getgenv().ActivityStatus.current = "Done Fishing Quest"
    getgenv().ActivityStatus.trigger = true
    
    getgenv().RdotAfishingConfig = {
        Mode = "Off",
        Zone = "Fisher's Island",
        Enabled = false
    }
    getgenv().RdotAfishingStop = true
    task.wait(0.5)
    if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
        player.Character.HumanoidRootPart.CFrame = player.Character.HumanoidRootPart.CFrame + Vector3.new(0, 50, 0)
    end
end

-- ======================================
-- MASTERY
-- ======================================
local function startAutoMastery()
    if masteryThread then return end
    masteryRunning = true
    masteryThread = task.spawn(function()
        while masteryRunning do
            local data = LocalData:Get()
            local current = (data and data.MasteryLevels and data.MasteryLevels[selectedMastery]) or 0
            local max = MASTERY_MAX[selectedMastery] or 0

            -- Already maxed? Fire webhook once and stop
            if current >= max then
                getgenv().ActivityStatus.current = "🔒 " .. selectedMastery .. " Mastery is MAXED!"
                getgenv().ActivityStatus.trigger = true
                masteryRunning = false
                break
            end

            -- Fire upgrade
            pcall(function()
                RE:FireServer("UpgradeMastery", selectedMastery)
            end)
            task.wait(2)
        end
    end)
end

local function stopAutoMastery()
    masteryRunning = false
    if masteryThread then task.cancel(masteryThread); masteryThread = nil end
end

local function startAllMastery()
    if allMasteryThread then return end
    allMasteryRunning = true
    allMasteryThread = task.spawn(function()
        while allMasteryRunning do
            local allMaxed = true

            for _, cat in ipairs(MASTERY_CATEGORIES) do
                if not allMasteryRunning then break end

                local data = LocalData:Get()
                local current = (data and data.MasteryLevels and data.MasteryLevels[cat]) or 0
                local max = MASTERY_MAX[cat] or 0

                if current < max then
                    allMaxed = false

                    pcall(function()
                        RE:FireServer("UpgradeMastery", cat)
                    end)
                    task.wait(1.5)
                end
            end

            -- If everything maxed, stop silently
            if allMaxed then
                allMasteryRunning = false
                break
            end
        end
    end)
end

local function stopAllMastery()
    allMasteryRunning = false
    if allMasteryThread then task.cancel(allMasteryThread); allMasteryThread = nil end
end

-- ======================================
-- UI - PRESENT RAIN
-- ======================================
AutoTab:Section({ Title = "Present Rain" })

AutoTab:Toggle({
    Title = "Auto Collect Presents",
    Desc = "Collects all presents in the Present Rain event",
    Value = autoSettings.presentRain or false,
    Callback = function(v)
        autoSettings.presentRain = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoPresent() else stopAutoPresent() end
    end,
})

-- ======================================
-- UI - RUNE / FRAGMENT
-- ======================================
AutoTab:Section({ Title = "Auto Rune/Fragment" })

AutoTab:Dropdown({
    Title = "Luck Rune Tier",
    Values = {"Luck Tier 1", "Luck Tier 2", "Luck Tier 3"},
    Value = autoSettings.luckRuneTier or "Luck Tier 1",
    Callback = function(v)
        local split = string.split(v, " ")
        rune1Type = split[1]
        rune1Tier = split[3]
        autoSettings.luckRuneTier = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
    end,
})

AutoTab:Input({
    Title = "Luck Rune Amount",
    Value = tostring(rune1Amount),
    Placeholder = "200",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            rune1Amount = n
            autoSettings.luckRuneAmount = n
            getgenv().HubSettings.auto = autoSettings
            saveHubSettings()
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use Luck Rune",
    Desc = "Uses specified amount once",
    Value = false,
    Callback = function(v)
        rune1Running = v
        if v then
            rune1Thread = task.spawn(function()
                getgenv().ActivityStatus.current = "Using " .. rune1Type .. " Rune " .. rune1Amount
                getgenv().ActivityStatus.trigger = true
                pcall(function() RE:FireServer("UseRune", rune1Type, tonumber(rune1Tier), rune1Amount) end)
                rune1Running = false
            end)
        else
            if rune1Thread then task.cancel(rune1Thread) end
        end
    end,
})

AutoTab:Dropdown({
    Title = "Secret Rune Tier",
    Values = {"Secret Tier 1", "Secret Tier 2", "Secret Tier 3"},
    Value = autoSettings.secretRuneTier or "Secret Tier 1",
    Callback = function(v)
        local split = string.split(v, " ")
        rune2Type = split[1]
        rune2Tier = split[3]
        autoSettings.secretRuneTier = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
    end,
})

AutoTab:Input({
    Title = "Secret Rune Amount",
    Value = tostring(rune2Amount),
    Placeholder = "200",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            rune2Amount = n
            autoSettings.secretRuneAmount = n
            getgenv().HubSettings.auto = autoSettings
            saveHubSettings()
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use Secret Rune",
    Desc = "Uses specified amount once",
    Value = false,
    Callback = function(v)
        rune2Running = v
        if v then
            rune2Thread = task.spawn(function()
                getgenv().ActivityStatus.current = "Using " .. rune2Type .. " Rune " .. rune2Amount
                getgenv().ActivityStatus.trigger = true
                pcall(function() RE:FireServer("UseRune", rune2Type, tonumber(rune2Tier), rune2Amount) end)
                rune2Running = false
            end)
        else
            if rune2Thread then task.cancel(rune2Thread) end
        end
    end,
})

AutoTab:Dropdown({
    Title = "Bubble Rune Tier",
    Values = {"Bubble Tier 1", "Bubble Tier 2", "Bubble Tier 3"},
    Value = autoSettings.bubbleRuneTier or "Bubble Tier 1",
    Callback = function(v)
        local split = string.split(v, " ")
        rune3Type = split[1]
        rune3Tier = split[3]
        autoSettings.bubbleRuneTier = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
    end,
})

AutoTab:Input({
    Title = "Bubble Rune Amount",
    Value = tostring(rune3Amount),
    Placeholder = "200",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            rune3Amount = n
            autoSettings.bubbleRuneAmount = n
            getgenv().HubSettings.auto = autoSettings
            saveHubSettings()
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use Bubble Rune",
    Desc = "Uses specified amount once",
    Value = false,
    Callback = function(v)
        rune3Running = v
        if v then
            rune3Thread = task.spawn(function()
                getgenv().ActivityStatus.current = "Using " .. rune3Type .. " Rune " .. rune3Amount
                getgenv().ActivityStatus.trigger = true
                pcall(function() RE:FireServer("UseRune", rune3Type, tonumber(rune3Tier), rune3Amount) end)
                rune3Running = false
            end)
        else
            if rune3Thread then task.cancel(rune3Thread) end
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use All Fragment",
    Desc = "Uses 1 of each fragment every 2 seconds",
    Value = autoSettings.autoFragment or false,
    Callback = function(v)
        autoSettings.autoFragment = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoFragment() else stopAutoFragment() end
    end,
})

-- ======================================
-- UI - AUTO
-- ======================================
AutoTab:Section({ Title = "Auto" })

AutoTab:Toggle({
    Title = "Auto Blow Bubble",
    Desc = "Blows bubble 100 times per second",
    Value = autoSettings.autoBubble or false,
    Callback = function(v)
        autoSettings.autoBubble = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoBubble() else stopAutoBubble() end
    end,
})

AutoTab:Toggle({
    Title = "Auto Sell Bubble",
    Desc = "Sells when Bubbles reach 650M (returns after)",
    Value = autoSettings.autoSell or false,
    Callback = function(v)
        autoSettings.autoSell = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoSell() else stopAutoSell() end
    end,
})

AutoTab:Toggle({
    Title = "Auto Daily Streak",
    Desc = "Claims daily rewards every 24 hours",
    Value = autoSettings.dailyStreak or false,
    Callback = function(v)
        autoSettings.dailyStreak = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoDaily() else stopAutoDaily() end
    end,
})

AutoTab:Toggle({
    Title = "Auto Forfeit Streak",
    Desc = "Resets your daily streak (one-time)",
    Value = autoSettings.autoForfeit or false,
    Callback = function(v)
        forfeitRunning = v
        autoSettings.autoForfeit = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then
            forfeitThread = task.spawn(function()
                local playerGui = player:FindFirstChild("PlayerGui")
                local hasStreak = false
                if playerGui then
                    local screenGui = playerGui:FindFirstChild("ScreenGui")
                    if screenGui then
                        local dailyRewards = screenGui:FindFirstChild("DailyRewards")
                        if dailyRewards then
                            local streak = dailyRewards:FindFirstChild("Streak")
                            if streak then
                                local label = streak:FindFirstChild("Label")
                                if label and label.Text ~= "" and label.Text ~= "0" then
                                    hasStreak = true
                                end
                            end
                        end
                    end
                end
                
                if hasStreak then
                    pcall(function() RE:FireServer("DailyRewardsForfeitStreak") end)
                    getgenv().ActivityStatus.current = "Forfeited Daily Streak!"
                    getgenv().ActivityStatus.trigger = true
                end
                
                forfeitRunning = false
            end)
        else
            if forfeitThread then task.cancel(forfeitThread) end
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Claim XL Index",
    Desc = "Claims XL Index rewards automatically",
    Value = autoSettings.autoXLIndex or false,
    Callback = function(v)
        autoSettings.autoXLIndex = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then
            task.spawn(function()
                local XLIndexTasks = require(ReplicatedStorage.Shared.Data.XLIndexTasks)
                local totalTasks = 0
                for _ in pairs(XLIndexTasks) do totalTasks = totalTasks + 1 end
                
                while v do
                    local data = LocalData:Get()
                    local claimed = data and data.XLIndexClaimed
                    local beforeCount = claimed and #claimed or 0
                    
                    if beforeCount < totalTasks then
                        pcall(function() RE:FireServer("ClaimXLIndexRewards") end)
                        task.wait(1)
                        
                        local data2 = LocalData:Get()
                        local afterClaimed = data2 and data2.XLIndexClaimed
                        local afterCount = afterClaimed and #afterClaimed or 0
                        
                        if afterCount > beforeCount then
                            getgenv().ActivityStatus.current = "Claimed XL Index Reward! (" .. afterCount .. "/" .. totalTasks .. ")"
                            getgenv().ActivityStatus.trigger = true
                            task.wait(5)
                        else
                            task.wait(600)
                        end
                    else
                        break
                    end
                end
            end)
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use Power Orb",
    Desc = "Uses Power Orb on 13 hardcoded pet IDs (one-time)",
    Value = false,
    Callback = function(v)
        powerOrbEnabled = v
        if v then
            powerOrbThread = task.spawn(function()
                local petIDs = {
                    "a0a3c245-ff67-4723-b85c-5d141d0a9649",
                    "2ac153c7-11b7-49c1-85e3-354f80941818",
                    "bd2d105a-1fcb-4e81-a420-80224d8830ad",
                    "10ee81b6-f9c3-4ec3-a829-9b2f868b6400",
                    "8a69932e-e1bf-4f0f-b23d-16d2c0449eb",
                    "d89b08da-0523-4598-9640-eae1cd880e70",
                    "a67d8c44-1c52-4787-8f55-81bb9bdafa",
                    "16a93d1f-a19a-4057-860b-bcf0c227d2kd",
                    "ac52d576-fcbe-4502-9753-57e271a16e00",
                    "742c65af-b0e9-43e5-b107-0e3a3fd6e57",
                    "d4142051-aecc-4c3f-8339-149f4cbb95a7",
                    "4a9c203f-8d7e-49ae-abe1-e07bb7559980",
                    "1b809029-dee6-4eb4-8414-7139037kb19",
                }
                for i = 1, #petIDs do
                    if not powerOrbEnabled then break end
                    pcall(function() fire("UsePowerOrb", petIDs[i]) end)
                    task.wait(0.5)
                end
                powerOrbEnabled = false
            end)
        else
            if powerOrbThread then task.cancel(powerOrbThread) end
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Use Golden Orb",
    Desc = "Uses Golden Orb every 1 second",
    Value = autoSettings.autoGoldenOrb or false,
    Callback = function(v)
        autoSettings.autoGoldenOrb = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoGoldenOrb() else stopAutoGoldenOrb() end
    end,
})

AutoTab:Toggle({
    Title = "Auto Collect Pickup",
    Desc = "Sets pickup radius to infinite (re-equip a pet to apply)",
    Value = autoSettings.autoPickup or false,
    Callback = function(v)
        pickupEnabled = v
        autoSettings.autoPickup = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then
            constants.DefaultPickupRadius = math.huge
        else
            constants.DefaultPickupRadius = originalRadius
        end
    end,
})

AutoTab:Toggle({
    Title = "Auto Playtime",
    Desc = "Claims playtime rewards every 60 seconds",
    Value = autoSettings.autoPlaytime or false,
    Callback = function(v)
        autoSettings.autoPlaytime = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoPlaytime() else stopAutoPlaytime() end
    end,
})

-- ======================================
-- UI - AUTO MASTERY
-- ======================================
AutoTab:Section({ Title = "Auto Mastery" })

AutoTab:Dropdown({
    Title = "Select Mastery",
    Values = MASTERY_CATEGORIES,
    Value = selectedMastery,
    Callback = function(v)
        selectedMastery = v
        autoSettings.selectedMastery = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
    end,
})

AutoTab:Toggle({
    Title = "Auto Upgrade Mastery",
    Desc = "Upgrades selected mastery until maxed (auto-stops)",
    Value = autoSettings.autoMastery or false,
    Callback = function(v)
        autoSettings.autoMastery = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoMastery() else stopAutoMastery() end
    end,
})

AutoTab:Toggle({
    Title = "Auto Upgrade ALL Mastery",
    Desc = "Cycles through all masteries silently (Buffs → Pets → Rifts → Shops → Minigames)",
    Value = autoSettings.autoAllMastery or false,
    Callback = function(v)
        autoSettings.autoAllMastery = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAllMastery() else stopAllMastery() end
    end,
})

-- ======================================
-- UI - AUTO OPEN BOX
-- ======================================
AutoTab:Section({ Title = "Auto Open Box" })

AutoTab:Dropdown({
    Title = "Select Box",
    Values = boxList,
    Value = selectedBox,
    Callback = function(v)
        selectedBox = v
        autoSettings.selectedBox = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
    end,
})

local boxListParagraph = AutoTab:Paragraph({
    Title = "Box List",
    Desc = "Boxes loaded. Click Rescan to refresh.",
})

AutoTab:Button({
    Title = "Re Scan Boxes",
    Desc = "Refresh the list of available boxes",
    Callback = function()
        boxList = getBoxes()
        selectedBox = boxList[1] or "Mystery Box"
        local text = "Found " .. #boxList .. " boxes"
        pcall(function() boxListParagraph:SetDesc(text) end)
    end,
})

AutoTab:Toggle({
    Title = "Auto Open Box (don't use near egg)",
    Desc = "Opens selected box 25 at a time",
    Value = autoSettings.autoOpenBox or false,
    Callback = function(v)
        autoSettings.autoOpenBox = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoBox() else stopAutoBox() end
    end,
})

-- ======================================
-- UI - FISHING
-- ======================================
AutoTab:Section({ Title = "Fishing" })

AutoTab:Paragraph({
    Title = "Instructions",
    Desc = "After you turn it on, go first person POV and look to your left side, then you can leave it.",
})

AutoTab:Toggle({
    Title = "Auto Fishing Quest",
    Desc = "Loads external auto-fishing script",
    Value = autoSettings.autoFishing or false,
    Callback = function(v)
        autoSettings.autoFishing = v
        getgenv().HubSettings.auto = autoSettings
        saveHubSettings()
        if v then startAutoFishing() else stopAutoFishing() end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1)
    
    if autoSettings.presentRain then startAutoPresent() end
    if autoSettings.autoBubble then startAutoBubble() end
    if autoSettings.autoSell then startAutoSell() end
    if autoSettings.autoFragment then startAutoFragment() end
    if autoSettings.dailyStreak then startAutoDaily() end
    if autoSettings.autoGoldenOrb then startAutoGoldenOrb() end
    if autoSettings.autoPlaytime then startAutoPlaytime() end
    if autoSettings.autoOpenBox then startAutoBox() end
    if autoSettings.autoFishing then startAutoFishing() end
    if autoSettings.autoMastery then startAutoMastery() end
    if autoSettings.autoAllMastery then startAllMastery() end
    
    if autoSettings.autoPickup then
        pickupEnabled = true
        constants.DefaultPickupRadius = math.huge
    end
end)
        end)
        if ok then print("[Hub] Loaded: Auto.Lua")
        else warn("[Hub] Failed: Auto.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Eggs.Lua \ --
    do
        local ok, err = xpcall(function()
-- ================================================
-- EGGS TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local EggsTab = Window:Tab({ Title = "Eggs", Icon = "egg" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local player = Players.LocalPlayer

-- ======================================
-- DATA MODULES
-- ======================================
local SecretBountyUtil = require(ReplicatedStorage.Shared.Utils.Stats.SecretBountyUtil)
local XLEggUtil = require(ReplicatedStorage.Shared.Utils.XLEggUtil)
local Rifts = require(ReplicatedStorage.Shared.Data.Rifts)
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)
local RemoteFunction = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteFunction
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.eggs then settings.eggs = {} end
local eggSettings = settings.eggs

-- ======================================
-- INVENTORY EGGS LIST
-- ======================================
local function getInventoryEggs()
    local eggs = {}
    local data = LocalData:Get()
    if data and data.Powerups then
        for name, amount in pairs(data.Powerups) do
            if name:find("Egg") and amount > 0 and name ~= "Royal Egg" then
                table.insert(eggs, name)
            end
        end
    end
    if #eggs == 0 then
        eggs = {"Dominus Egg", "Stellaris Egg", "Neon Crystal Egg"}
    end
    table.sort(eggs)
    return eggs
end

-- Shared chunk/render scanner; no permanent coordinate cache.
local scannedEggNames = {}
local function scanAndDiscoverEggs()
    local names = EggScanner.GetNames(true)
    local current, added = {}, 0
    for _, name in ipairs(names) do
        current[name] = true
        if not scannedEggNames[name] then added = added + 1 end
    end
    scannedEggNames = current
    return added
end

-- ======================================
-- VARIABLES
-- ======================================
local HATCH_AMOUNT = eggSettings.hatchAmount or 12
local selectedEgg = eggSettings.selectedEgg or EggScanner.GetNames()[1] or ""
local currentBountyPet = "Unknown"
local currentBountyEgg = "Unknown"
local currentBountyChance = "Unknown"

local corruptShadowEnabled = eggSettings.autoCorruptShadow or false
local overlordEnabled = eggSettings.autoOverlord or false
local fourXEnabled = eggSettings.auto4x or false
local shadowEnabled = eggSettings.autoShadow or false
local doodleEnabled = eggSettings.autoDoodle or false
local autoHatchEnabled = eggSettings.autoHatch or false
local spamEEnabled = eggSettings.autoSpamE or false
local hideAnimEnabled = eggSettings.hideAnim or false
local inventoryEnabled = false
local bountyEnabled = eggSettings.autoBounty or false
local riftEnabled = eggSettings.autoRiftBounty or false
local xlBountyRunning = false

local corruptShadowThread = nil
local overlordThread = nil
local fourXThread = nil
local shadowThread = nil
local doodleThread = nil
local autoHatchThread = nil
local spamEThread = nil
local inventoryThread = nil
local bountyThread = nil
local riftThread = nil
local xlBountyThread = nil

local inventoryEggList = getInventoryEggs()
local selectedInventoryEgg = eggSettings.inventoryEgg or inventoryEggList[1] or "Dominus Egg"

local lastTeleportTime = 0

local selectedXLEgg = ""

local function getXLEggs()
    local eggs = {}
    pcall(function()
        local xlEggs = XLEggUtil:GetEggs()
        if xlEggs then
            for _, egg in ipairs(xlEggs) do
                table.insert(eggs, egg)
            end
        end
    end)
    if #eggs == 0 then
        eggs = {"Rainbow Egg", "Crystal Ore Egg"}
    end
    return eggs
end

local xlEggList = getXLEggs()
selectedXLEgg = xlEggList[1]

-- ======================================
-- FUNCTIONS
-- ======================================
local function getRoot()
    local char = player.Character
    if char then return char:FindFirstChild("HumanoidRootPart") end
end

local function getDistance(pos)
    local root = getRoot()
    if root and pos then
        return (root.Position - pos).Magnitude
    end
    return 999999
end

local function eggNameToKey(name)
    return name:lower():gsub("%s+", "-")
end

-- ======================================
-- HIGHEST LUCK RIFT
-- ======================================
local function getRiftLuck(rift)
    local display = rift:FindFirstChild("Display")
    if display then
        local surfaceGui = display:FindFirstChild("SurfaceGui")
        if surfaceGui then
            for _, child in ipairs(surfaceGui:GetDescendants()) do
                if child:IsA("TextLabel") and child.Name == "Luck" then
                    local luck = child.Text:match("x(%d+)")
                    if luck then
                        return tonumber(luck)
                    end
                end
            end
        end
    end
    return 0
end

local function getHighestLuckRift(riftName)
    local riftFolder = workspace:FindFirstChild("Rendered")
    if riftFolder then
        riftFolder = riftFolder:FindFirstChild("Rifts")
        if riftFolder then
            local bestRift = nil
            local bestLuck = 0
            
            for _, rift in ipairs(riftFolder:GetChildren()) do
                if rift.Name == riftName then
                    local luck = getRiftLuck(rift)
                    if luck > bestLuck then
                        bestLuck = luck
                        bestRift = rift
                    end
                end
            end
            
            return bestRift, bestLuck
        end
    end
    return nil, 0
end

local function teleportToBestRift(eggName)
    local riftKey = eggNameToKey(eggName)
    local bestRift, bestLuck = getHighestLuckRift(riftKey)
    if bestRift then
        local spawn = bestRift:FindFirstChild("EggPlatformSpawn")
        if spawn then
            local part = spawn:FindFirstChild("Part")
            if part then
                local root = getRoot()
                if root then
                    root.CFrame = CFrame.new(part.Position + Vector3.new(0, 5, 0))
                    root.Velocity = Vector3.zero
                    root.RotVelocity = Vector3.zero
                    return bestLuck
                end
            end
        end
    end
    return 0
end

local function teleportToEgg(eggName)
    return EggScanner.Teleport(eggName)
end

local function isRiftExists(riftName)
    local riftFolder = workspace:FindFirstChild("Rendered")
    if riftFolder then
        riftFolder = riftFolder:FindFirstChild("Rifts")
        if riftFolder and riftFolder:FindFirstChild(riftName) then
            return true
        end
    end
    return false
end

local function getRiftPositionByName(riftName)
    local riftFolder = workspace:FindFirstChild("Rendered")
    if riftFolder then
        local rifts = riftFolder:FindFirstChild("Rifts")
        if rifts then
            local rift = rifts:FindFirstChild(riftName)
            if rift then
                local spawn = rift:FindFirstChild("EggPlatformSpawn")
                if spawn then
                    local part = spawn:FindFirstChild("Part")
                    if part then return part.Position end
                end
                for _, child in ipairs(rift:GetDescendants()) do
                    if child:IsA("BasePart") then
                        return child.Position
                    end
                end
            end
        end
    end
    return nil
end

local function teleportToRiftSafely(riftName)
    local riftPos = getRiftPositionByName(riftName)
    if not riftPos then
        pcall(function() Remote:FireServer("TeleportToRift", riftName) end)
        return
    end
    
    local root = getRoot()
    if not root then return end
    
    root.CFrame = CFrame.new(riftPos + Vector3.new(0, 5, 0))
    root.Velocity = Vector3.zero
    root.RotVelocity = Vector3.zero
end

local function getAllEggNames()
    return EggScanner.GetNames()
end

local function summonBountyRift()
    local world = EggScanner.GetWorld(currentBountyEgg)
    if not world then
        warn("[Eggs] Cannot resolve world for bounty egg: " .. tostring(currentBountyEgg))
        return false
    end
    return pcall(function()
        RemoteFunction:InvokeServer("SummonRift", {
            Type = "Egg", Name = currentBountyEgg, Time = 5, Luck = 5, World = world,
        })
    end)
end

local function updateBountyInfo()
    local ok, bounty = pcall(function()
        return SecretBountyUtil:Get()
    end)
    if ok and bounty then
        currentBountyPet = bounty.Name or "Unknown"
        currentBountyEgg = bounty.Egg or "Unknown"
        currentBountyChance = bounty.Chance and "1/" .. tostring(math.floor(1/bounty.Chance)) or "Unknown"
        return true
    end
    return false
end

local function getTimeUntilReset()
    local sign = workspace:FindFirstChild("Worlds")
    if sign then
        sign = sign:FindFirstChild("The Overworld")
        if sign then
            sign = sign:FindFirstChild("SecretBounty")
            if sign then
                local label = sign:FindFirstChild("Counter")
                if label then
                    label = label:FindFirstChild("Display")
                    if label then
                        label = label:FindFirstChild("SurfaceGui")
                        if label then
                            label = label:FindFirstChild("Label")
                            if label then
                                return label.Text
                            end
                        end
                    end
                end
            end
        end
    end
    return "Unknown"
end

-- Repeat the same hatch request used by Auto Hatch without simulating input.
local function startSpamE()
    if spamEThread then return end
    spamEThread = task.spawn(function()
        while spamEEnabled do
            local eggToHatch
            if getgenv().questActive and getgenv().questEgg then
                eggToHatch = getgenv().questEgg
            elseif bountyEnabled then
                eggToHatch = currentBountyEgg
            else
                eggToHatch = selectedEgg
            end
            if type(eggToHatch) == "string" and eggToHatch ~= "" and eggToHatch ~= "Unknown" then
                pcall(function() Remote:FireServer("HatchEgg", eggToHatch, HATCH_AMOUNT) end)
            end
            task.wait(0.1)
        end
        spamEThread = nil
    end)
end

local function stopSpamE()
    spamEEnabled = false
    if spamEThread then
        task.cancel(spamEThread)
        spamEThread = nil
    end
end

-- ======================================
-- 4X EGG DETECTION
-- ======================================
local function find4xEgg()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Model") and obj.Name:lower():find("4x") then
            return obj
        end
    end
    return nil
end

-- ======================================
-- UI - SPECIAL EGGS
-- ======================================
EggsTab:Section({ Title = "------- Special Eggs -------" })

EggsTab:Toggle({
    Title = "Auto CorruptShadow Rift",
    Desc = "Priority 1 — Hatching Dark Rift Egg",
    Value = corruptShadowEnabled,
    Callback = function(v)
        corruptShadowEnabled = v
        eggSettings.autoCorruptShadow = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            corruptShadowThread = task.spawn(function()
                while corruptShadowEnabled do
                    if isRiftExists("corruptshadow-rift") then
                        getgenv().questActive = true
                        getgenv().questEgg = "Dark Rift Egg"
                        getgenv().ActivityStatus.current = "Doing CorruptShadow Rift right now"
                        getgenv().ActivityStatus.trigger = true
                        teleportToRiftSafely("corruptshadow-rift")
                        lastTeleportTime = tick()
                        task.wait(0.3)
                        while corruptShadowEnabled and isRiftExists("corruptshadow-rift") do
                            getgenv().questActive = true
                            getgenv().questEgg = "Dark Rift Egg"
                            if tick() - lastTeleportTime >= 3 then
                                teleportToRiftSafely("corruptshadow-rift")
                                lastTeleportTime = tick()
                            end
                            pcall(function() Remote:FireServer("HatchEgg", "Dark Rift Egg", HATCH_AMOUNT) end)
                            task.wait(0.05)
                        end
                        getgenv().ActivityStatus.current = "Finished CorruptShadow Rift"
                        getgenv().ActivityStatus.trigger = true
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                    end
                    task.wait(1)
                end
            end)
        else
            if corruptShadowThread then task.cancel(corruptShadowThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Overlord Rift",
    Desc = "Priority 2 — Hatching Overlord Egg",
    Value = overlordEnabled,
    Callback = function(v)
        overlordEnabled = v
        eggSettings.autoOverlord = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            overlordThread = task.spawn(function()
                while overlordEnabled do
                    if isRiftExists("overlord-rift") and not isRiftExists("corruptshadow-rift") then
                        getgenv().questActive = true
                        getgenv().questEgg = "Overlord Egg"
                        getgenv().ActivityStatus.current = "Doing Overlord Rift right now"
                        getgenv().ActivityStatus.trigger = true
                        teleportToRiftSafely("overlord-rift")
                        lastTeleportTime = tick()
                        task.wait(0.3)
                        while overlordEnabled and isRiftExists("overlord-rift") do
                            getgenv().questActive = true
                            getgenv().questEgg = "Overlord Egg"
                            if tick() - lastTeleportTime >= 3 then
                                teleportToRiftSafely("overlord-rift")
                                lastTeleportTime = tick()
                            end
                            pcall(function() Remote:FireServer("HatchEgg", "Overlord Egg", HATCH_AMOUNT) end)
                            task.wait(0.05)
                        end
                        getgenv().ActivityStatus.current = "Finished Overlord Rift"
                        getgenv().ActivityStatus.trigger = true
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                    end
                    task.wait(1)
                end
            end)
        else
            if overlordThread then task.cancel(overlordThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto 4x Egg",
    Desc = "Priority 3 — Hatching 4x Luck Egg (auto-detects event name)",
    Value = fourXEnabled,
    Callback = function(v)
        fourXEnabled = v
        eggSettings.auto4x = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            fourXThread = task.spawn(function()
                local current4x = nil
                local last4xTeleport = 0
                while fourXEnabled do
                    if not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") then
                        local egg = find4xEgg()
                        if egg then
                            current4x = egg
                            getgenv().questActive = true
                            getgenv().questEgg = egg.Name
                            getgenv().ActivityStatus.current = "Doing 4x " .. egg.Name .. " right now"
                            getgenv().ActivityStatus.trigger = true

                            local now = tick()
                            if now - last4xTeleport >= 3 then
                                local root = getRoot()
                                if root then
                                    local ok, pivot = pcall(function() return egg:GetPivot() end)
                                    if ok and pivot then
                                        root.CFrame = CFrame.new(pivot.Position + Vector3.new(0, 5, 0))
                                        root.Velocity = Vector3.zero
                                        root.RotVelocity = Vector3.zero
                                    end
                                end
                                last4xTeleport = now
                            end

                            pcall(function() Remote:FireServer("HatchEgg", egg.Name, HATCH_AMOUNT) end)
                            task.wait(0.05)
                        else
                            if current4x then
                                getgenv().ActivityStatus.current = "Finished 4x Egg"
                                getgenv().ActivityStatus.trigger = true
                                getgenv().questActive = false
                                getgenv().questEgg = nil
                                current4x = nil
                            end
                            task.wait(1)
                        end
                    else
                        current4x = nil
                        task.wait(1)
                    end
                end
            end)
        else
            if fourXThread then task.cancel(fourXThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Shadow Rift",
    Desc = "Priority 4 — Hatching Dark Rift Egg",
    Value = shadowEnabled,
    Callback = function(v)
        shadowEnabled = v
        eggSettings.autoShadow = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            shadowThread = task.spawn(function()
                while shadowEnabled do
                    local fourXExists = find4xEgg() ~= nil
                    if isRiftExists("shadow-rift") and not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") and not fourXExists then
                        getgenv().questActive = true
                        getgenv().questEgg = "Dark Rift Egg"
                        getgenv().ActivityStatus.current = "Doing Shadow Rift right now"
                        getgenv().ActivityStatus.trigger = true
                        teleportToRiftSafely("shadow-rift")
                        lastTeleportTime = tick()
                        task.wait(0.3)
                        while shadowEnabled and isRiftExists("shadow-rift") do
                            getgenv().questActive = true
                            getgenv().questEgg = "Dark Rift Egg"
                            if tick() - lastTeleportTime >= 3 then
                                teleportToRiftSafely("shadow-rift")
                                lastTeleportTime = tick()
                            end
                            pcall(function() Remote:FireServer("HatchEgg", "Dark Rift Egg", HATCH_AMOUNT) end)
                            task.wait(0.05)
                        end
                        getgenv().ActivityStatus.current = "Finished Shadow Rift"
                        getgenv().ActivityStatus.trigger = true
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                    end
                    task.wait(1)
                end
            end)
        else
            if shadowThread then task.cancel(shadowThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Doodle Rift",
    Desc = "Priority 5 — Hatching Doodle Egg",
    Value = doodleEnabled,
    Callback = function(v)
        doodleEnabled = v
        eggSettings.autoDoodle = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            doodleThread = task.spawn(function()
                while doodleEnabled do
                    local fourXExists = find4xEgg() ~= nil
                    if isRiftExists("doodle-rift") and not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") and not isRiftExists("shadow-rift") and not fourXExists then
                        getgenv().questActive = true
                        getgenv().questEgg = "Doodle Egg"
                        getgenv().ActivityStatus.current = "Doing Doodle Rift right now"
                        getgenv().ActivityStatus.trigger = true
                        teleportToRiftSafely("doodle-rift")
                        lastTeleportTime = tick()
                        task.wait(0.3)
                        while doodleEnabled and isRiftExists("doodle-rift") do
                            getgenv().questActive = true
                            getgenv().questEgg = "Doodle Egg"
                            if tick() - lastTeleportTime >= 3 then
                                teleportToRiftSafely("doodle-rift")
                                lastTeleportTime = tick()
                            end
                            pcall(function() Remote:FireServer("HatchEgg", "Doodle Egg", HATCH_AMOUNT) end)
                            task.wait(0.05)
                        end
                        getgenv().ActivityStatus.current = "Finished Doodle Rift"
                        getgenv().ActivityStatus.trigger = true
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                    end
                    task.wait(1)
                end
            end)
        else
            if doodleThread then task.cancel(doodleThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

-- ======================================
-- UI - HATCH SELECTED EGG (DYNAMIC DROPDOWN)
-- ======================================
EggsTab:Section({ Title = "------- Hatch Selected Egg -------" })

-- Initial scan
scanAndDiscoverEggs()
local initialEggNames = getAllEggNames()
if not table.find(initialEggNames, selectedEgg) then
    selectedEgg = initialEggNames[1] or ""
end

-- Create dropdown ONCE
local eggDropdown = EggsTab:Dropdown({
    Title = "Select Egg",
    Values = initialEggNames,
    Value = selectedEgg,
    Callback = function(v)
        selectedEgg = v
        eggSettings.selectedEgg = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
    end,
})

local eggListParagraph = EggsTab:Paragraph({
    Title = "Egg List",
    Desc = #initialEggNames .. " eggs found. Rescan after new eggs load.",
})

EggsTab:Button({
    Title = "Re Scan The Egg Dropdown",
    Desc = "Scans game chunks and rendered eggs for current locations",
    Callback = function()
        local newCount = scanAndDiscoverEggs()
        local newEggs = getAllEggNames()
        eggDropdown:Refresh(newEggs)
        if not table.find(newEggs, selectedEgg) then selectedEgg = newEggs[1] or "" end
        eggDropdown:Select(selectedEgg)
        eggSettings.selectedEgg = selectedEgg
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        local text = "Found " .. #newEggs .. " eggs"
        if newCount > 0 then
            text = text .. " (" .. newCount .. " new discovered!)"
        end
        pcall(function() eggListParagraph:SetDesc(text) end)
        print("[Eggs] Rescan: " .. text)
    end,
})

EggsTab:Input({
    Title = "Hatch Amount",
    Value = tostring(HATCH_AMOUNT),
    Placeholder = "12",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            HATCH_AMOUNT = n
            eggSettings.hatchAmount = n
            getgenv().HubSettings.eggs = eggSettings
            saveHubSettings()
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Hatch (Teleport + Hatch)",
    Desc = "Hatches selected egg (pauses when special rift or quest is active)",
    Value = autoHatchEnabled,
    Callback = function(v)
        autoHatchEnabled = v
        eggSettings.autoHatch = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            autoHatchThread = task.spawn(function()
                local wasActive = false
                local currentLuck = 0
                local lastCheckTime = 0
                local riftExists = false
                local lastEgg = ""
                
                while autoHatchEnabled do
                    while getgenv().questActive and autoHatchEnabled do
                        wasActive = false
                        task.wait(0.5)
                    end
                    
                    local now = tick()
                    if now - lastCheckTime >= 5 or selectedEgg ~= lastEgg then
                        lastCheckTime = now
                        lastEgg = selectedEgg
                        local riftKey = eggNameToKey(selectedEgg)
                        riftExists = isRiftExists(riftKey)
                        if riftExists then
                            currentLuck = teleportToBestRift(selectedEgg)
                        end
                    end
                    
                    if riftExists then
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching " .. selectedEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        pcall(function() Remote:FireServer("HatchEgg", selectedEgg, HATCH_AMOUNT) end)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching " .. selectedEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(selectedEgg) then
                            pcall(function() Remote:FireServer("HatchEgg", selectedEgg, HATCH_AMOUNT) end)
                        end
                        task.wait(0.05)
                    end
                end
            end)
        else
            if autoHatchThread then task.cancel(autoHatchThread) end
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Spam E",
    Desc = "Repeatedly hatches the selected, bounty, or quest egg without simulating keypresses",
    Value = spamEEnabled,
    Callback = function(v)
        spamEEnabled = v
        eggSettings.autoSpamE = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then startSpamE() else stopSpamE() end
    end,
})

EggsTab:Toggle({
    Title = "Hide Hatch Animation",
    Desc = "Hides the hatch animation for better performance",
    Value = hideAnimEnabled,
    Callback = function(v)
        hideAnimEnabled = v
        eggSettings.hideAnim = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        getgenv().animationHidden = v
    end,
})

-- ======================================
-- UI - INVENTORY EGG
-- ======================================
EggsTab:Section({ Title = "------- Inventory Egg -------" })

EggsTab:Dropdown({
    Title = "Select Inventory Egg",
    Values = inventoryEggList,
    Value = selectedInventoryEgg,
    Callback = function(v)
        selectedInventoryEgg = v
        eggSettings.inventoryEgg = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
    end,
})

local invListParagraph = EggsTab:Paragraph({
    Title = "Inventory Eggs",
    Desc = "Inventory eggs loaded. Click Rescan to refresh.",
})

EggsTab:Button({
    Title = "Re Scan Inventory Eggs",
    Desc = "Refresh the inventory egg list",
    Callback = function()
        inventoryEggList = getInventoryEggs()
        selectedInventoryEgg = inventoryEggList[1]
        local text = "Found " .. #inventoryEggList .. " inventory eggs"
        pcall(function() invListParagraph:SetDesc(text) end)
        print("[Eggs] Inventory Rescan: " .. text)
    end,
})

EggsTab:Toggle({
    Title = "Auto Open Inventory Egg",
    Desc = "Automatically opens selected inventory egg",
    Value = false,
    Callback = function(v)
        inventoryEnabled = v
        if v then
            inventoryThread = task.spawn(function()
                while inventoryEnabled do
                    pcall(function() Remote:FireServer("HatchPowerupEgg", selectedInventoryEgg, HATCH_AMOUNT) end)
                    task.wait(0.5)
                end
            end)
        else
            if inventoryThread then task.cancel(inventoryThread) end
        end
    end,
})

-- ======================================
-- UI - BOUNTY HATCH
-- ======================================
updateBountyInfo()

EggsTab:Section({ Title = "------- Bounty Hatch -------" })

local bountyPetParagraph = EggsTab:Paragraph({
    Title = "Bounty Pet: " .. currentBountyPet,
    Desc = "Egg: " .. currentBountyEgg .. " | Chance: " .. currentBountyChance,
})

local bountyResetParagraph = EggsTab:Paragraph({
    Title = "Resets in: " .. getTimeUntilReset(),
    Desc = "Automatically updates",
})

local function refreshBountyLabels()
    updateBountyInfo()
    pcall(function() 
        bountyPetParagraph:SetTitle("Bounty Pet: " .. currentBountyPet)
        bountyPetParagraph:SetDesc("Egg: " .. currentBountyEgg .. " | Chance: " .. currentBountyChance)
    end)
    pcall(function() bountyResetParagraph:SetTitle("Resets in: " .. getTimeUntilReset()) end)
end

EggsTab:Toggle({
    Title = "Auto Bounty (Teleport + Hatch)",
    Desc = "Hatches current bounty egg (pauses when special rift or quest is active)",
    Value = bountyEnabled,
    Callback = function(v)
        bountyEnabled = v
        eggSettings.autoBounty = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            refreshBountyLabels()
            bountyThread = task.spawn(function()
                local wasActive = false
                local currentLuck = 0
                local lastCheckTime = 0
                local riftExists = false
                local lastEgg = ""
                
                while bountyEnabled do
                    while getgenv().questActive and bountyEnabled do
                        wasActive = false
                        task.wait(0.5)
                    end
                    
                    refreshBountyLabels()
                    
                    local now = tick()
                    if now - lastCheckTime >= 5 or currentBountyEgg ~= lastEgg then
                        lastCheckTime = now
                        lastEgg = currentBountyEgg
                        local riftKey = eggNameToKey(currentBountyEgg)
                        riftExists = isRiftExists(riftKey)
                        if riftExists then
                            currentLuck = teleportToBestRift(currentBountyEgg)
                        end
                    end
                    
                    if riftExists then
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        pcall(function() Remote:FireServer("HatchEgg", currentBountyEgg, HATCH_AMOUNT) end)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(currentBountyEgg) then
                            pcall(function() Remote:FireServer("HatchEgg", currentBountyEgg, HATCH_AMOUNT) end)
                        end
                        task.wait(0.05)
                    end
                end
            end)
        else
            if bountyThread then task.cancel(bountyThread) end
        end
    end,
})

EggsTab:Toggle({
    Title = "Auto Summon Rift for Bounty",
    Desc = "Summons bounty rift every 31 minutes",
    Value = riftEnabled,
    Callback = function(v)
        riftEnabled = v
        eggSettings.autoRiftBounty = v
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
        if v then
            refreshBountyLabels()
            summonBountyRift()
            riftThread = task.spawn(function()
                while riftEnabled do
                    task.wait(1860)
                    refreshBountyLabels()
                    summonBountyRift()
                end
            end)
        else
            if riftThread then task.cancel(riftThread) end
        end
    end,
})

-- ======================================
-- UI - XL EGG BOUNTY
-- ======================================
EggsTab:Section({ Title = "------- XL Egg Bounty -------" })

EggsTab:Dropdown({
    Title = "Select XL Egg",
    Values = xlEggList,
    Value = selectedXLEgg,
    Callback = function(v)
        selectedXLEgg = v
    end,
})

EggsTab:Button({
    Title = "Re Scan XL Eggs",
    Callback = function()
        xlEggList = getXLEggs()
        selectedXLEgg = xlEggList[1]
        print("[XL Bounty] Found " .. #xlEggList .. " XL eggs")
    end,
})

EggsTab:Toggle({
    Title = "Auto XL Bounty (Teleport + Hatch)",
    Desc = "Hatches XL bounty eggs automatically",
    Value = false,
    Callback = function(v)
        xlBountyRunning = v
        if v then
            xlBountyThread = task.spawn(function()
                local wasActive = false
                local currentLuck = 0
                local lastCheckTime = 0
                local riftExists = false
                local lastEgg = ""
                
                while xlBountyRunning do
                    while getgenv().questActive and xlBountyRunning do
                        wasActive = false
                        task.wait(0.5)
                    end
                    
                    local now = tick()
                    if now - lastCheckTime >= 5 or selectedXLEgg ~= lastEgg then
                        lastCheckTime = now
                        lastEgg = selectedXLEgg
                        local riftKey = eggNameToKey(selectedXLEgg)
                        riftExists = isRiftExists(riftKey)
                        if riftExists then
                            currentLuck = teleportToBestRift(selectedXLEgg)
                        end
                    end
                    
                    if riftExists then
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching XL Bounty: " .. selectedXLEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        pcall(function() Remote:FireServer("HatchEgg", selectedXLEgg, HATCH_AMOUNT) end)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching XL Bounty: " .. selectedXLEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(selectedXLEgg) then
                            pcall(function() Remote:FireServer("HatchEgg", selectedXLEgg, HATCH_AMOUNT) end)
                        end
                        task.wait(0.05)
                    end
                end
            end)
        else
            if xlBountyThread then task.cancel(xlBountyThread) end
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    
    if corruptShadowEnabled then
        corruptShadowThread = task.spawn(function()
            while corruptShadowEnabled do
                if isRiftExists("corruptshadow-rift") then
                    getgenv().questActive = true
                    getgenv().questEgg = "Dark Rift Egg"
                    getgenv().ActivityStatus.current = "Doing CorruptShadow Rift right now"
                    getgenv().ActivityStatus.trigger = true
                    teleportToRiftSafely("corruptshadow-rift")
                    lastTeleportTime = tick()
                    task.wait(0.3)
                    while corruptShadowEnabled and isRiftExists("corruptshadow-rift") do
                        getgenv().questActive = true
                        getgenv().questEgg = "Dark Rift Egg"
                        if tick() - lastTeleportTime >= 3 then
                            teleportToRiftSafely("corruptshadow-rift")
                            lastTeleportTime = tick()
                        end
                        pcall(function() Remote:FireServer("HatchEgg", "Dark Rift Egg", HATCH_AMOUNT) end)
                        task.wait(0.05)
                    end
                    getgenv().ActivityStatus.current = "Finished CorruptShadow Rift"
                    getgenv().ActivityStatus.trigger = true
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                end
                task.wait(1)
            end
        end)
    end
    
    if overlordEnabled then
        overlordThread = task.spawn(function()
            while overlordEnabled do
                if isRiftExists("overlord-rift") and not isRiftExists("corruptshadow-rift") then
                    getgenv().questActive = true
                    getgenv().questEgg = "Overlord Egg"
                    getgenv().ActivityStatus.current = "Doing Overlord Rift right now"
                    getgenv().ActivityStatus.trigger = true
                    teleportToRiftSafely("overlord-rift")
                    lastTeleportTime = tick()
                    task.wait(0.3)
                    while overlordEnabled and isRiftExists("overlord-rift") do
                        getgenv().questActive = true
                        getgenv().questEgg = "Overlord Egg"
                        if tick() - lastTeleportTime >= 3 then
                            teleportToRiftSafely("overlord-rift")
                            lastTeleportTime = tick()
                        end
                        pcall(function() Remote:FireServer("HatchEgg", "Overlord Egg", HATCH_AMOUNT) end)
                        task.wait(0.05)
                    end
                    getgenv().ActivityStatus.current = "Finished Overlord Rift"
                    getgenv().ActivityStatus.trigger = true
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                end
                task.wait(1)
            end
        end)
    end
    
    if fourXEnabled then
        fourXThread = task.spawn(function()
            local current4x = nil
            local last4xTeleport = 0
            while fourXEnabled do
                if not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") then
                    local egg = find4xEgg()
                    if egg then
                        current4x = egg
                        getgenv().questActive = true
                        getgenv().questEgg = egg.Name
                        getgenv().ActivityStatus.current = "Doing 4x " .. egg.Name .. " right now"
                        getgenv().ActivityStatus.trigger = true

                        local now = tick()
                        if now - last4xTeleport >= 3 then
                            local root = getRoot()
                            if root then
                                local ok, pivot = pcall(function() return egg:GetPivot() end)
                                if ok and pivot then
                                    root.CFrame = CFrame.new(pivot.Position + Vector3.new(0, 5, 0))
                                    root.Velocity = Vector3.zero
                                    root.RotVelocity = Vector3.zero
                                end
                            end
                            last4xTeleport = now
                        end

                        pcall(function() Remote:FireServer("HatchEgg", egg.Name, HATCH_AMOUNT) end)
                        task.wait(0.05)
                    else
                        if current4x then
                            getgenv().ActivityStatus.current = "Finished 4x Egg"
                            getgenv().ActivityStatus.trigger = true
                            getgenv().questActive = false
                            getgenv().questEgg = nil
                            current4x = nil
                        end
                        task.wait(1)
                    end
                else
                    current4x = nil
                    task.wait(1)
                end
            end
        end)
    end
    
    if shadowEnabled then
        shadowThread = task.spawn(function()
            while shadowEnabled do
                local fourXExists = find4xEgg() ~= nil
                if isRiftExists("shadow-rift") and not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") and not fourXExists then
                    getgenv().questActive = true
                    getgenv().questEgg = "Dark Rift Egg"
                    getgenv().ActivityStatus.current = "Doing Shadow Rift right now"
                    getgenv().ActivityStatus.trigger = true
                    teleportToRiftSafely("shadow-rift")
                    lastTeleportTime = tick()
                    task.wait(0.3)
                    while shadowEnabled and isRiftExists("shadow-rift") do
                        getgenv().questActive = true
                        getgenv().questEgg = "Dark Rift Egg"
                        if tick() - lastTeleportTime >= 3 then
                            teleportToRiftSafely("shadow-rift")
                            lastTeleportTime = tick()
                        end
                        pcall(function() Remote:FireServer("HatchEgg", "Dark Rift Egg", HATCH_AMOUNT) end)
                        task.wait(0.05)
                    end
                    getgenv().ActivityStatus.current = "Finished Shadow Rift"
                    getgenv().ActivityStatus.trigger = true
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                end
                task.wait(1)
            end
        end)
    end
    
    if doodleEnabled then
        doodleThread = task.spawn(function()
            while doodleEnabled do
                local fourXExists = find4xEgg() ~= nil
                if isRiftExists("doodle-rift") and not isRiftExists("corruptshadow-rift") and not isRiftExists("overlord-rift") and not isRiftExists("shadow-rift") and not fourXExists then
                    getgenv().questActive = true
                    getgenv().questEgg = "Doodle Egg"
                    getgenv().ActivityStatus.current = "Doing Doodle Rift right now"
                    getgenv().ActivityStatus.trigger = true
                    teleportToRiftSafely("doodle-rift")
                    lastTeleportTime = tick()
                    task.wait(0.3)
                    while doodleEnabled and isRiftExists("doodle-rift") do
                        getgenv().questActive = true
                        getgenv().questEgg = "Doodle Egg"
                        if tick() - lastTeleportTime >= 3 then
                            teleportToRiftSafely("doodle-rift")
                            lastTeleportTime = tick()
                        end
                        pcall(function() Remote:FireServer("HatchEgg", "Doodle Egg", HATCH_AMOUNT) end)
                        task.wait(0.05)
                    end
                    getgenv().ActivityStatus.current = "Finished Doodle Rift"
                    getgenv().ActivityStatus.trigger = true
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                end
                task.wait(1)
            end
        end)
    end
    
    if autoHatchEnabled then
        autoHatchThread = task.spawn(function()
            local wasActive = false
            local currentLuck = 0
            local lastCheckTime = 0
            local riftExists = false
            local lastEgg = ""
            
            while autoHatchEnabled do
                while getgenv().questActive and autoHatchEnabled do
                    wasActive = false
                    task.wait(0.5)
                end
                
                local now = tick()
                if now - lastCheckTime >= 5 or selectedEgg ~= lastEgg then
                    lastCheckTime = now
                    lastEgg = selectedEgg
                    local riftKey = eggNameToKey(selectedEgg)
                    riftExists = isRiftExists(riftKey)
                    if riftExists then
                        currentLuck = teleportToBestRift(selectedEgg)
                    end
                end
                
                if riftExists then
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching " .. selectedEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    pcall(function() Remote:FireServer("HatchEgg", selectedEgg, HATCH_AMOUNT) end)
                    task.wait(0.05)
                else
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching " .. selectedEgg
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    if teleportToEgg(selectedEgg) then
                        pcall(function() Remote:FireServer("HatchEgg", selectedEgg, HATCH_AMOUNT) end)
                    end
                    task.wait(0.05)
                end
            end
        end)
    end
    
    if spamEEnabled then startSpamE() end
    
    if hideAnimEnabled then
        getgenv().animationHidden = true
    end
    
    if bountyEnabled then
        refreshBountyLabels()
        bountyThread = task.spawn(function()
            local wasActive = false
            local currentLuck = 0
            local lastCheckTime = 0
            local riftExists = false
            local lastEgg = ""
            
            while bountyEnabled do
                while getgenv().questActive and bountyEnabled do
                    wasActive = false
                    task.wait(0.5)
                end
                
                refreshBountyLabels()
                
                local now = tick()
                if now - lastCheckTime >= 5 or currentBountyEgg ~= lastEgg then
                    lastCheckTime = now
                    lastEgg = currentBountyEgg
                    local riftKey = eggNameToKey(currentBountyEgg)
                    riftExists = isRiftExists(riftKey)
                    if riftExists then
                        currentLuck = teleportToBestRift(currentBountyEgg)
                    end
                end
                
                if riftExists then
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    pcall(function() Remote:FireServer("HatchEgg", currentBountyEgg, HATCH_AMOUNT) end)
                    task.wait(0.05)
                else
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    if teleportToEgg(currentBountyEgg) then
                        pcall(function() Remote:FireServer("HatchEgg", currentBountyEgg, HATCH_AMOUNT) end)
                    end
                    task.wait(0.05)
                end
            end
        end)
    end
    
    if riftEnabled then
        refreshBountyLabels()
        summonBountyRift()
        riftThread = task.spawn(function()
            while riftEnabled do
                task.wait(1860)
                refreshBountyLabels()
                summonBountyRift()
            end
        end)
    end
end)

print("[Eggs] Loaded!")
        end, function(err)
            return debug.traceback(tostring(err), 2)
        end)
        if ok then print("[Hub] Loaded: Eggs.Lua")
        else warn("[Hub] Failed: Eggs.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Rift.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- RIFT TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local RiftTab = Window:Tab({ Title = "Rift", Icon = "layers" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local RemoteFunction = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteFunction
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.rift then settings.rift = {} end
local riftSettings = settings.rift

-- ======================================
-- SETTINGS
-- ======================================
local WORLDS = {"The Overworld", "Minigame Paradise"}

local WORLD_EGGS = {
    ["The Overworld"] = {"Spikey Egg", "Magma Egg", "Crystal Egg", "Lunar Egg", "Void Egg", "Hell Egg", "Nightmare Egg", "Rainbow Egg", "Obsidian Egg"},
    ["Minigame Paradise"] = {"Mining Egg", "Cyber Egg", "Neon Egg"},
}

local selectedEggWorld = riftSettings.eggWorld or "The Overworld"
local selectedEgg = riftSettings.eggRift or "Spikey Egg"

local eggLoop = false
local eggThread = nil

-- Chest rift
local goldenRunning = false
local goldenThread = nil
local royalRunning = false
local royalThread = nil
local superRunning = false
local superThread = nil
local diceRunning = false
local diceThread = nil

-- World chest
local seasonRunning = false
local seasonThread = nil
local giantRunning = false
local giantThread = nil
local voidRunning = false
local voidThread = nil
local ticketRunning = false
local ticketThread = nil
local claimAllRunning = false
local claimAllThread = nil

-- ======================================
-- FUNCTIONS
-- ======================================
local function summonAndOpen(riftKey, world, chestName)
    -- 1. Summon rift
    pcall(function()
        RemoteFunction:InvokeServer("SummonRift", {
            ["Time"] = 5,
            ["Type"] = "Chest",
            ["Name"] = riftKey,
            ["World"] = world
        })
    end)
    task.wait(3)

    -- 2. Find spawned rift
    local rendered = workspace:FindFirstChild("Rendered")
    local rifts = rendered and rendered:FindFirstChild("Rifts")
    local rift = rifts and rifts:FindFirstChild(riftKey)

    if not rift then return end

    getgenv().ActivityStatus.current = "Teleporting to " .. chestName
    getgenv().ActivityStatus.trigger = true

    -- 3. Get Chest.Inner position
    local chest = rift:FindFirstChild("Chest")
    local inner = chest and chest:FindFirstChild("Inner")
    if not inner then return end

    local chestPos = inner.Position

    -- 4. Teleport directly onto Chest.Inner
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if root then
        root.CFrame = CFrame.new(chestPos + Vector3.new(0, 3, 0))
        root.Velocity = Vector3.zero
        root.RotVelocity = Vector3.zero
    end
    task.wait(0.5)

    getgenv().ActivityStatus.current = "Opening " .. chestName
    getgenv().ActivityStatus.trigger = true

    -- 5. Fire unlock 5 times (chest opens, rift shell stays)
    for i = 1, 5 do
        pcall(function()
            Remote:FireServer("UnlockRiftChest", riftKey, false)
        end)
        task.wait(0.5)
    end
end

-- ======================================
-- UI - EGG RIFT
-- ======================================
RiftTab:Section({ Title = "Egg Rift" })

RiftTab:Dropdown({
    Title = "Egg World",
    Values = WORLDS,
    Value = selectedEggWorld,
    Callback = function(v)
        selectedEggWorld = v
        selectedEgg = WORLD_EGGS[selectedEggWorld][1]
        riftSettings.eggWorld = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
    end,
})

RiftTab:Dropdown({
    Title = "Egg",
    Values = WORLD_EGGS[selectedEggWorld],
    Value = selectedEgg,
    Callback = function(v)
        selectedEgg = v
        riftSettings.eggRift = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
    end,
})

RiftTab:Toggle({
    Title = "Auto Egg Rift",
    Desc = "Summons the selected egg rift every 31 minutes",
    Value = riftSettings.autoEggRift or false,
    Callback = function(v)
        eggLoop = v
        riftSettings.autoEggRift = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()

        if v then
            eggThread = task.spawn(function()
                while eggLoop do
                    pcall(function()
                        RemoteFunction:InvokeServer("SummonRift", {
                            Type = "Egg",
                            Name = selectedEgg,
                            Time = 5,
                            Luck = 5,
                            World = selectedEggWorld
                        })
                    end)
                    task.wait(1860)
                end
            end)
        else
            eggLoop = false
            if eggThread then task.cancel(eggThread) end
        end
    end,
})

-- ======================================
-- UI - AUTO WORLD CHEST
-- ======================================
RiftTab:Section({ Title = "Auto World Chest" })

RiftTab:Toggle({
    Title = "Auto Season Chest",
    Value = riftSettings.autoSeasonChest or false,
    Callback = function(v)
        seasonRunning = v
        riftSettings.autoSeasonChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            seasonThread = task.spawn(function()
                while seasonRunning do
                    pcall(function() Remote:FireServer("UnlockEventChest", "Season Chest", false) end)
                    task.wait(1)
                end
            end)
        else
            if seasonThread then task.cancel(seasonThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Giant Chest",
    Value = riftSettings.autoGiantChest or false,
    Callback = function(v)
        giantRunning = v
        riftSettings.autoGiantChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            giantThread = task.spawn(function()
                while giantRunning do
                    pcall(function() Remote:FireServer("ClaimChest", "Giant Chest") end)
                    task.wait(1)
                end
            end)
        else
            if giantThread then task.cancel(giantThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Void Chest",
    Value = riftSettings.autoVoidChest or false,
    Callback = function(v)
        voidRunning = v
        riftSettings.autoVoidChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            voidThread = task.spawn(function()
                while voidRunning do
                    pcall(function() Remote:FireServer("ClaimChest", "Void Chest") end)
                    task.wait(1)
                end
            end)
        else
            if voidThread then task.cancel(voidThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Ticket Chest",
    Value = riftSettings.autoTicketChest or false,
    Callback = function(v)
        ticketRunning = v
        riftSettings.autoTicketChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            ticketThread = task.spawn(function()
                while ticketRunning do
                    pcall(function() Remote:FireServer("ClaimChest", "Ticket Chest") end)
                    task.wait(1)
                end
            end)
        else
            if ticketThread then task.cancel(ticketThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Claim All",
    Desc = "Opens all world chests at once",
    Value = riftSettings.autoClaimAllChest or false,
    Callback = function(v)
        claimAllRunning = v
        riftSettings.autoClaimAllChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            claimAllThread = task.spawn(function()
                while claimAllRunning do
                    pcall(function() Remote:FireServer("UnlockEventChest", "Season Chest", false) end)
                    pcall(function() Remote:FireServer("ClaimChest", "Giant Chest") end)
                    pcall(function() Remote:FireServer("ClaimChest", "Void Chest") end)
                    pcall(function() Remote:FireServer("ClaimChest", "Ticket Chest") end)
                    task.wait(1)
                end
            end)
        else
            if claimAllThread then task.cancel(claimAllThread) end
        end
    end,
})

-- ======================================
-- UI - AUTO CHEST RIFT
-- ======================================
RiftTab:Section({ Title = "Auto Chest Rift" })

RiftTab:Toggle({
    Title = "Auto Golden Chest",
    Desc = "Summons + opens Golden Chest",
    Value = riftSettings.autoGoldenChest or false,
    Callback = function(v)
        goldenRunning = v
        riftSettings.autoGoldenChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            goldenThread = task.spawn(function()
                while goldenRunning do
                    summonAndOpen("golden-chest", "The Overworld", "Golden Chest")
                    task.wait(1860)
                end
            end)
        else
            if goldenThread then task.cancel(goldenThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Royal Chest",
    Desc = "Summons + opens Royal Chest",
    Value = riftSettings.autoRoyalChest or false,
    Callback = function(v)
        royalRunning = v
        riftSettings.autoRoyalChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            royalThread = task.spawn(function()
                while royalRunning do
                    summonAndOpen("royal-chest", "The Overworld", "Royal Chest")
                    task.wait(1860)
                end
            end)
        else
            if royalThread then task.cancel(royalThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Super Chest",
    Desc = "Summons + opens Super Chest",
    Value = riftSettings.autoSuperChest or false,
    Callback = function(v)
        superRunning = v
        riftSettings.autoSuperChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            superThread = task.spawn(function()
                while superRunning do
                    summonAndOpen("super-chest", "The Overworld", "Super Chest")
                    task.wait(1860)
                end
            end)
        else
            if superThread then task.cancel(superThread) end
        end
    end,
})

RiftTab:Toggle({
    Title = "Auto Dice Chest",
    Desc = "Summons + opens Dice Chest",
    Value = riftSettings.autoDiceChest or false,
    Callback = function(v)
        diceRunning = v
        riftSettings.autoDiceChest = v
        getgenv().HubSettings.rift = riftSettings
        saveHubSettings()
        if v then
            diceThread = task.spawn(function()
                while diceRunning do
                    summonAndOpen("dice-rift", "Minigame Paradise", "Dice Chest")
                    task.wait(1860)
                end
            end)
        else
            if diceThread then task.cancel(diceThread) end
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)

    -- Auto Egg Rift
    if riftSettings.autoEggRift then
        eggLoop = true
        eggThread = task.spawn(function()
            while eggLoop do
                pcall(function()
                    RemoteFunction:InvokeServer("SummonRift", {
                        Type = "Egg",
                        Name = selectedEgg,
                        Time = 5,
                        Luck = 5,
                        World = selectedEggWorld
                    })
                end)
                task.wait(1860)
            end
        end)
    end

    -- World Chests
    if riftSettings.autoSeasonChest then
        seasonRunning = true
        seasonThread = task.spawn(function()
            while seasonRunning do
                pcall(function() Remote:FireServer("UnlockEventChest", "Season Chest", false) end)
                task.wait(1)
            end
        end)
    end

    if riftSettings.autoGiantChest then
        giantRunning = true
        giantThread = task.spawn(function()
            while giantRunning do
                pcall(function() Remote:FireServer("ClaimChest", "Giant Chest") end)
                task.wait(1)
            end
        end)
    end

    if riftSettings.autoVoidChest then
        voidRunning = true
        voidThread = task.spawn(function()
            while voidRunning do
                pcall(function() Remote:FireServer("ClaimChest", "Void Chest") end)
                task.wait(1)
            end
        end)
    end

    if riftSettings.autoTicketChest then
        ticketRunning = true
        ticketThread = task.spawn(function()
            while ticketRunning do
                pcall(function() Remote:FireServer("ClaimChest", "Ticket Chest") end)
                task.wait(1)
            end
        end)
    end

    if riftSettings.autoClaimAllChest then
        claimAllRunning = true
        claimAllThread = task.spawn(function()
            while claimAllRunning do
                pcall(function() Remote:FireServer("UnlockEventChest", "Season Chest", false) end)
                pcall(function() Remote:FireServer("ClaimChest", "Giant Chest") end)
                pcall(function() Remote:FireServer("ClaimChest", "Void Chest") end)
                pcall(function() Remote:FireServer("ClaimChest", "Ticket Chest") end)
                task.wait(1)
            end
        end)
    end

    -- Chest Rifts
    if riftSettings.autoGoldenChest then
        goldenRunning = true
        goldenThread = task.spawn(function()
            while goldenRunning do
                summonAndOpen("golden-chest", "The Overworld", "Golden Chest")
                task.wait(1860)
            end
        end)
    end

    if riftSettings.autoRoyalChest then
        royalRunning = true
        royalThread = task.spawn(function()
            while royalRunning do
                summonAndOpen("royal-chest", "The Overworld", "Royal Chest")
                task.wait(1860)
            end
        end)
    end

    if riftSettings.autoSuperChest then
        superRunning = true
        superThread = task.spawn(function()
            while superRunning do
                summonAndOpen("super-chest", "The Overworld", "Super Chest")
                task.wait(1860)
            end
        end)
    end

    if riftSettings.autoDiceChest then
        diceRunning = true
        diceThread = task.spawn(function()
            while diceRunning do
                summonAndOpen("dice-rift", "Minigame Paradise", "Dice Chest")
                task.wait(1860)
            end
        end)
    end

    print("[Rift] Auto-started saved toggles!")
end)

print("[Rift] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Rift.Lua")
        else warn("[Hub] Failed: Rift.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Event.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- EVENT TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local EventTab = Window:Tab({ Title = "Event", Icon = "calendar" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Pets = require(ReplicatedStorage.Shared.Data.Pets)
local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent
local HttpService = game:GetService("HttpService")

local RemoteContainer = ReplicatedStorage.Shared.Framework.Network.Remote
local RemoteFunction = RemoteContainer.RemoteFunction
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)

local request = http_request or request or (syn and syn.request)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.event then settings.event = {} end
local eventSettings = settings.event

-- ======================================
-- SETTINGS
-- ======================================
local selectedEvents = eventSettings.selectedEvents or {"Luck Event"}
if type(selectedEvents) == "string" then
    selectedEvents = {selectedEvents}
end

local eventRunning = false
local eventThread = nil

local autoHatchRiftEnabled = eventSettings.autoHatchRift or false
local autoHatchRiftThread = nil
local autoSummonRiftEnabled = eventSettings.autoSummonRift or false
local autoSummonRiftThread = nil

local HATCH_AMOUNT = 12
local riftName = "cloud-rift"
local riftEgg = "Cloudy Rift Egg"
local riftWorld = "The Overworld"

local EVENTS = {
    "Luck Event", "Shiny Event", "Mythic Event", "Celestial Event",
    "Secret Event", "Infinity Event", "XL Event", "Super Palooza"
}

-- ======================================
-- HALLOWEEN UPGRADES
-- ======================================
local HALLOWEEN_UPGRADES = {
    "Currency",
    "Luck",
    "SecretLuck",
    "InfinityLuck",
    "AutoRebirth",
}

local selectedUpgrades = eventSettings.selectedUpgrades or {}
if type(selectedUpgrades) == "string" then selectedUpgrades = {selectedUpgrades} end

-- ======================================
-- REBIRTH SHOP (14 items — hw26rebirth-shop)
-- ======================================
local REBIRTH_SHOP_ITEMS = {
    "Lucky Lvl 7",
    "Speed Lvl 7",
    "Mythic Lvl 7",
    "Infinity Elixir x25",
    "Secret Elixir x25",
    "Ultra Infinity Elixir x25",
    "Purple Fragment",
    "Rainbow Fragment",
    "Shrine Ticket",
    "Sinister Elixir Lvl 4 x10",
    "Luck Rune Tier 3 x3",
    "Secret Rune Tier 3 x3",
    "Bubbles Rune Tier 3 x3",
    "XL Eerie Pumpkin",
}

local selectedRebirthItems = eventSettings.selectedRebirthItems or {}
if type(selectedRebirthItems) == "string" then selectedRebirthItems = {selectedRebirthItems} end

-- ======================================
-- EVENT SHOP (12 items — spooky-shop)
-- ======================================
local EVENT_SHOP_ITEMS = {
    "Sinister Elixir Lvl 4",
    "Shadow Crystal",
    "Lucky Lvl 7",
    "Speed Lvl 7",
    "Mythic Lvl 7",
    "Infinity Elixir",
    "Secret Elixir",
    "Ultra Infinity Elixir",
    "Green Fragment",
    "Blue Fragment",
    "Boost Crystal",
    "Creepy Hydra",
}

local selectedShopItems = eventSettings.selectedShopItems or {}
if type(selectedShopItems) == "string" then selectedShopItems = {selectedShopItems} end

-- ======================================
-- THREAD HANDLES
-- ======================================
local halloweenUpgradeBuying = false
local halloweenUpgradeThread = nil
local rebirthShopBuying = false
local rebirthShopThread = nil
local eventShopBuying = false
local eventShopThread = nil
local halloweenRebirthAuto = false
local halloweenRebirthThread = nil

-- ======================================
-- EVENT BOARD READER
-- ======================================
local function getAllActiveEvents()
    local events = {}
    local playerGui = player:FindFirstChild("PlayerGui")
    if playerGui then
        local screenGui = playerGui:FindFirstChild("ScreenGui")
        if screenGui then
            local eventBoard = screenGui:FindFirstChild("EventBoard")
            if eventBoard then
                local activeEvents = eventBoard:FindFirstChild("Frame") and eventBoard.Frame:FindFirstChild("Main") and eventBoard.Frame.Main:FindFirstChild("ActiveEvents")
                if activeEvents then
                    local container = activeEvents:FindFirstChild("Container")
                    if container then
                        local list = container:FindFirstChild("List")
                        if list then
                            for _, child in ipairs(list:GetChildren()) do
                                if child:IsA("Frame") and child.Name ~= "UIListLayout" and child.Name ~= "UIPadding" then
                                    local frame = child:FindFirstChild("Frame")
                                    if frame then
                                        local title = frame:FindFirstChild("Title")
                                        if title then
                                            local eventLabel = title:FindFirstChild("Event")
                                            if eventLabel then
                                                local eventText = eventLabel.Text
                                                if eventText and eventText ~= "" then
                                                    table.insert(events, eventText)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return events
end

local function getActiveEventDisplay()
    local events = getAllActiveEvents()
    if #events == 0 then return "No Event" end
    return table.concat(events, ", ")
end

-- ======================================
-- SPAWNABLE RIFT FUNCTIONS
-- ======================================
local function isRiftExists(riftName)
    local riftFolder = workspace:FindFirstChild("Rendered")
    if riftFolder then
        riftFolder = riftFolder:FindFirstChild("Rifts")
        if riftFolder and riftFolder:FindFirstChild(riftName) then
            return true
        end
    end
    return false
end

local function getRiftLuck(rift)
    local display = rift:FindFirstChild("Display")
    if display then
        local surfaceGui = display:FindFirstChild("SurfaceGui")
        if surfaceGui then
            for _, child in ipairs(surfaceGui:GetDescendants()) do
                if child:IsA("TextLabel") and child.Name == "Luck" then
                    local luck = child.Text:match("x(%d+)")
                    if luck then
                        return tonumber(luck)
                    end
                end
            end
        end
    end
    return 0
end

local function getHighestLuckRift(riftName)
    local riftFolder = workspace:FindFirstChild("Rendered")
    if riftFolder then
        riftFolder = riftFolder:FindFirstChild("Rifts")
        if riftFolder then
            local bestRift = nil
            local bestLuck = 0
            
            for _, rift in ipairs(riftFolder:GetChildren()) do
                if rift.Name == riftName then
                    local luck = getRiftLuck(rift)
                    if luck > bestLuck then
                        bestLuck = luck
                        bestRift = rift
                    end
                end
            end
            
            return bestRift, bestLuck
        end
    end
    return nil, 0
end

local function teleportToBestRift(riftName)
    local bestRift, bestLuck = getHighestLuckRift(riftName)
    if bestRift then
        local spawn = bestRift:FindFirstChild("EggPlatformSpawn")
        if spawn then
            local part = spawn:FindFirstChild("Part")
            if part then
                local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                if root then
                    root.CFrame = CFrame.new(part.Position + Vector3.new(0, 5, 0))
                    root.Velocity = Vector3.zero
                    root.RotVelocity = Vector3.zero
                    return bestLuck
                end
            end
        end
    end
    return 0
end

local function summonRift()
    pcall(function()
        RemoteFunction:InvokeServer("SummonRift", {
            Type = "Egg",
            Name = riftEgg,
            Time = 5,
            Luck = 5,
            World = riftWorld
        })
    end)
end

-- ======================================
-- SUMMON WEBHOOK
-- ======================================
local lastSummonState = ""

local function sendSummonWebhook(success)
    local webhookURL = settings.activity and settings.activity.webhookURL or ""
    local discordID = settings.activity and settings.activity.userId or ""
    
    if webhookURL == "" then return end
    if not request then return end
    
    local content = ""
    local color = 0
    
    if success then
        content = "Summon Cloud Rift Success✅"
        color = 0x00FF00
    else
        if discordID ~= "" then
            content = "Failed Summoning Cloud Rift❌ <@" .. discordID .. ">"
        else
            content = "Failed Summoning Cloud Rift❌"
        end
        color = 0xFF0000
    end
    
    if content == lastSummonState then return end
    lastSummonState = content
    
    pcall(function()
        request({
            Url = webhookURL,
            Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = HttpService:JSONEncode({
                content = content,
                allowed_mentions = {parse = {"users"}},
                embeds = {{
                    title = success and "✅ Rift Summoned" or "❌ Summon Failed",
                    description = "**" .. player.Name .. "**",
                    color = color,
                    footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
                }}
            })
        })
    end)
end

-- ======================================
-- TRUE SECRET DETECTION
-- ======================================
local function isTrueSecret(info)
    if not info then return false end
    if info.Rarity ~= "Secret" then return false end
    if info.Celestial then return false end
    if info.Infinity then return false end
    if info.Void then return false end
    return true
end

-- ======================================
-- SKY ALTAR FUNCTIONS
-- ======================================
local function getSkyAltarPets()
    local groups = {
        Celestial = {
            Normal = {}, Shiny = {}, Mythic = {}, ShinyMythic = {}, XL = {},
        },
        Secret = {
            Normal = {}, Shiny = {}, Mythic = {}, ShinyMythic = {}, XL = {},
        },
    }
    
    local data = LocalData:Get()
    if data and data.Pets then
        for _, pet in pairs(data.Pets) do
            if not pet.Locked then
                local info = Pets[pet.Name]
                if info and info.Egg == "Stratus Egg" then
                    local variantGroup = "Normal"
                    if pet.XL then
                        variantGroup = "XL"
                    elseif pet.Shiny and pet.Mythic then
                        variantGroup = "ShinyMythic"
                    elseif pet.Mythic then
                        variantGroup = "Mythic"
                    elseif pet.Shiny then
                        variantGroup = "Shiny"
                    end
                    
                    if info.Celestial then
                        table.insert(groups.Celestial[variantGroup], pet)
                    elseif isTrueSecret(info) then
                        table.insert(groups.Secret[variantGroup], pet)
                    end
                end
            end
        end
    end
    
    return groups
end

local function getCooldownText()
    local playerGui = player:FindFirstChild("PlayerGui")
    if playerGui then
        local skyAltar = playerGui:FindFirstChild("ScreenGui") and playerGui.ScreenGui:FindFirstChild("SkyAltar")
        if skyAltar then
            local cooldown = skyAltar:FindFirstChild("Frame") and skyAltar.Frame:FindFirstChild("Main") and skyAltar.Frame.Main:FindFirstChild("Cooldown")
            if cooldown then
                local current = cooldown:FindFirstChild("Current")
                if current then
                    return current.Text
                end
            end
        end
    end
    return nil
end

local function parseCooldown(text)
    if not text then return nil end
    local minutes, seconds = text:match("(%d+):(%d+)")
    if minutes and seconds then
        return tonumber(minutes) * 60 + tonumber(seconds)
    end
    local secondsOnly = text:match("(%d+)s")
    if secondsOnly then
        return tonumber(secondsOnly)
    end
    return nil
end

local function useSkyAltar(pets)
    local playerGui = player:FindFirstChild("PlayerGui")
    local skyAltar = playerGui and playerGui:FindFirstChild("ScreenGui") and playerGui.ScreenGui:FindFirstChild("SkyAltar")
    
    if skyAltar then
        skyAltar.Visible = true
        task.wait(0.5)
        
        local payload = {}
        for i = 1, 3 do
            table.insert(payload, tostring(pets[i].Id))
        end
        
        local ok = pcall(function()
            RemoteFunction:InvokeServer("UseRebirthMachine", "SkyAltar", payload)
        end)
        
        task.wait(2)
        
        skyAltar.Visible = false
        
        return ok
    end
    return false
end

-- ======================================
-- UI - EVENT BOARD
-- ======================================
EventTab:Section({ Title = "Event Board" })

local activeEventParagraph = EventTab:Paragraph({
    Title = "Active: " .. getActiveEventDisplay(),
    Desc = "Updates every 15 min or when event changes",
})

local lastEventDisplay = getActiveEventDisplay()
local lastEventUpdate = tick()
local EVENT_UPDATE_INTERVAL = 900

task.spawn(function()
    while true do
        task.wait(30)
        
        local display = getActiveEventDisplay()
        local now = tick()
        
        local shouldUpdateUI = (now - lastEventUpdate) >= EVENT_UPDATE_INTERVAL
        local eventChanged = (display ~= lastEventDisplay)
        
        if eventChanged then
            pcall(function() activeEventParagraph:SetTitle("Active: " .. display) end)
            lastEventDisplay = display
            lastEventUpdate = now
            
            if display == "No Event" then
                getgenv().ActivityStatus.current = "Event Board = No Event (removed)"
            else
                getgenv().ActivityStatus.current = "Event Board = " .. display .. " (activated)"
            end
            getgenv().ActivityStatus.trigger = true
        elseif shouldUpdateUI then
            pcall(function() activeEventParagraph:SetTitle("Active: " .. display) end)
            lastEventUpdate = now
        end
    end
end)

EventTab:Dropdown({
    Title = "Select Events (Multi-Select)",
    Values = EVENTS,
    Value = selectedEvents,
    Multi = true,
    Callback = function(v)
        if type(v) == "table" then
            selectedEvents = v
        else
            selectedEvents = {v}
        end
        eventSettings.selectedEvents = selectedEvents
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
    end,
})

EventTab:Toggle({
    Title = "Auto Add Event",
    Desc = "Adds selected events to the Event Board every 15 minutes",
    Value = eventSettings.autoAddEvent or false,
    Callback = function(v)
        eventRunning = v
        eventSettings.autoAddEvent = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            eventThread = task.spawn(function()
                while eventRunning do
                    for _, eventName in ipairs(selectedEvents) do
                        if not eventRunning then break end
                        local value = type(eventName) == "table" and eventName[1] or eventName
                        pcall(function() RE:FireServer("PurchaseEventBoard", value) end)
                        task.wait(1)
                    end
                    task.wait(900)
                end
            end)
        else
            if eventThread then task.cancel(eventThread) end
        end
    end,
})

-- ======================================
-- UI - EVENT CHEST
-- ======================================
EventTab:Section({ Title = "Event Chest" })

local halloweenChestClaiming = false
local halloweenChestThread = nil

EventTab:Toggle({
    Title = "Auto Claim Halloween Chest",
    Desc = "Claims Halloween Chest when cooldown is ready",
    Value = eventSettings.autoClaimHalloweenChest or false,
    Callback = function(v)
        halloweenChestClaiming = v
        eventSettings.autoClaimHalloweenChest = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            halloweenChestThread = task.spawn(function()
                while halloweenChestClaiming do
                    local data = LocalData:Get()
                    local cooldowns = data and data.Cooldowns
                    local cd = cooldowns and cooldowns["Halloween Chest"]

                    if cd and os.time() >= cd then
                        pcall(function()
                            Remote:FireServer("ClaimChest", "Halloween Chest")
                        end)
                    end
                    task.wait(5)
                end
            end)
        else
            if halloweenChestThread then task.cancel(halloweenChestThread) end
        end
    end,
})

-- ======================================
-- UI - HALLOWEEN UPGRADES
-- ======================================
EventTab:Section({ Title = "Halloween Upgrades" })

EventTab:Dropdown({
    Title = "Select Upgrades (Multi-Select)",
    Values = HALLOWEEN_UPGRADES,
    Value = selectedUpgrades,
    Multi = true,
    Callback = function(v)
        if type(v) == "table" then
            selectedUpgrades = v
        else
            selectedUpgrades = {v}
        end
        eventSettings.selectedUpgrades = selectedUpgrades
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
    end,
})

EventTab:Toggle({
    Title = "Auto Buy Selected Upgrades",
    Desc = "Buys the selected Halloween upgrades continuously",
    Value = eventSettings.autoBuyUpgrades or false,
    Callback = function(v)
        halloweenUpgradeBuying = v
        eventSettings.autoBuyUpgrades = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            halloweenUpgradeThread = task.spawn(function()
                while halloweenUpgradeBuying do
                    for _, upgrade in ipairs(selectedUpgrades) do
                        if not halloweenUpgradeBuying then break end
                        local value = type(upgrade) == "table" and upgrade[1] or upgrade
                        pcall(function() RE:FireServer("BuyHalloween26Upgrade", value) end)
                        task.wait(0.5)
                    end
                    task.wait(5)
                end
            end)
        else
            if halloweenUpgradeThread then task.cancel(halloweenUpgradeThread) end
        end
    end,
})

-- ======================================
-- UI - REBIRTH SHOP
-- ======================================
EventTab:Section({ Title = "Rebirth Shop" })

EventTab:Dropdown({
    Title = "Select Items (Multi-Select)",
    Values = REBIRTH_SHOP_ITEMS,
    Value = selectedRebirthItems,
    Multi = true,
    Callback = function(v)
        if type(v) == "table" then
            selectedRebirthItems = v
        else
            selectedRebirthItems = {v}
        end
        eventSettings.selectedRebirthItems = selectedRebirthItems
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
    end,
})

EventTab:Toggle({
    Title = "Auto Buy Selected Items",
    Desc = "Buys the selected Rebirth shop items continuously",
    Value = eventSettings.autoBuyRebirthShop or false,
    Callback = function(v)
        rebirthShopBuying = v
        eventSettings.autoBuyRebirthShop = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            rebirthShopThread = task.spawn(function()
                while rebirthShopBuying do
                    for _, item in ipairs(selectedRebirthItems) do
                        if not rebirthShopBuying then break end
                        local value = type(item) == "table" and item[1] or item
                        local slotIndex = nil
                        for i, name in ipairs(REBIRTH_SHOP_ITEMS) do
                            if name == value then slotIndex = i; break end
                        end
                        if slotIndex then
                            pcall(function() RE:FireServer("BuyShopItem", "hw26rebirth-shop", slotIndex, false) end)
                            task.wait(0.5)
                        end
                    end
                    task.wait(5)
                end
            end)
        else
            if rebirthShopThread then task.cancel(rebirthShopThread) end
        end
    end,
})

-- ======================================
-- UI - EVENT SHOP
-- ======================================
EventTab:Section({ Title = "Event Shop" })

EventTab:Dropdown({
    Title = "Select Items (Multi-Select)",
    Values = EVENT_SHOP_ITEMS,
    Value = selectedShopItems,
    Multi = true,
    Callback = function(v)
        if type(v) == "table" then
            selectedShopItems = v
        else
            selectedShopItems = {v}
        end
        eventSettings.selectedShopItems = selectedShopItems
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
    end,
})

EventTab:Toggle({
    Title = "Auto Buy Selected Items",
    Desc = "Buys the selected Event shop items continuously",
    Value = eventSettings.autoBuyShop or false,
    Callback = function(v)
        eventShopBuying = v
        eventSettings.autoBuyShop = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            eventShopThread = task.spawn(function()
                while eventShopBuying do
                    for _, item in ipairs(selectedShopItems) do
                        if not eventShopBuying then break end
                        local value = type(item) == "table" and item[1] or item
                        local slotIndex = nil
                        for i, name in ipairs(EVENT_SHOP_ITEMS) do
                            if name == value then slotIndex = i; break end
                        end
                        if slotIndex then
                            pcall(function() RE:FireServer("BuyShopItem", "spooky-shop", slotIndex, true) end)
                            task.wait(0.5)
                        end
                    end
                    task.wait(5)
                end
            end)
        else
            if eventShopThread then task.cancel(eventShopThread) end
        end
    end,
})

-- ======================================
-- UI - HALLOWEEN REBIRTH
-- ======================================
EventTab:Section({ Title = "Halloween Rebirth" })

EventTab:Toggle({
    Title = "Auto Halloween Rebirth",
    Desc = "Rebirths when progress is full",
    Value = eventSettings.autoHalloweenRebirth or false,
    Callback = function(v)
        halloweenRebirthAuto = v
        eventSettings.autoHalloweenRebirth = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            halloweenRebirthThread = task.spawn(function()
                while halloweenRebirthAuto do
                    local playerGui = player:FindFirstChild("PlayerGui")
                    local sg = playerGui and playerGui:FindFirstChild("ScreenGui")
                    local hr = sg and sg:FindFirstChild("HalloweenRebirth")

                    if hr then
                        local ok, progressLabel = pcall(function()
                            return hr.Frame.Inner.Frame.Progress.Info.Label
                        end)

                        if ok and progressLabel and progressLabel.Text then
                            local currStr, maxStr = progressLabel.Text:match("([%d,]+)%s*/%s*([%d,]+)")
                            if currStr and maxStr then
                                local currClean = currStr:gsub(",", "")
                                local maxClean = maxStr:gsub(",", "")
                                local current = tonumber(currClean)
                                local max = tonumber(maxClean)

                                if current and max and current >= max then
                                    local rebirthBtn = hr.Frame
                                        and hr.Frame:FindFirstChild("Inner")
                                        and hr.Frame.Inner:FindFirstChild("Frame")
                                        and hr.Frame.Inner.Frame:FindFirstChild("Buttons")
                                        and hr.Frame.Inner.Frame.Buttons:FindFirstChild("Rebirth")
                                        and hr.Frame.Inner.Frame.Buttons.Rebirth:FindFirstChild("Button")

                                    if rebirthBtn and (rebirthBtn:IsA("TextButton") or rebirthBtn:IsA("ImageButton")) then
                                        pcall(function() firesignal(rebirthBtn.Activated) end)
                                    else
                                        pcall(function()
                                            RE:FireServer("Halloween Rebirth")
                                        end)
                                    end
                                    task.wait(3)
                                end
                            end
                        end
                    end
                    task.wait(2)
                end
            end)
        else
            if halloweenRebirthThread then task.cancel(halloweenRebirthThread) end
        end
    end,
})

-- ======================================
-- UI - NONE (Spawnable Special Rift)
-- ======================================
EventTab:Section({ Title = "None" })

EventTab:Toggle({
    Title = "Auto Hatch",
    Desc = "Hatches Cloudy Rift Egg automatically",
    Value = autoHatchRiftEnabled,
    Callback = function(v)
        autoHatchRiftEnabled = v
        eventSettings.autoHatchRift = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            autoHatchRiftThread = task.spawn(function()
                local wasActive = false
                local currentLuck = 0
                local lastCheckTime = 0
                local riftExists = false
                
                while autoHatchRiftEnabled do
                    while getgenv().questActive and autoHatchRiftEnabled do
                        wasActive = false
                        task.wait(0.5)
                    end
                    
                    local higherPriorityActive = false
                    if isRiftExists("corruptshadow-rift") or isRiftExists("overlord-rift") or isRiftExists("shadow-rift") or isRiftExists("doodle-rift") then
                        higherPriorityActive = true
                    end
                    
                    if higherPriorityActive then
                        wasActive = false
                        riftExists = false
                        task.wait(1)
                        continue
                    end
                    
                    local now = tick()
                    if now - lastCheckTime >= 5 then
                        lastCheckTime = now
                        riftExists = isRiftExists(riftName)
                        if riftExists then
                            currentLuck = teleportToBestRift(riftName)
                        end
                    end
                    
                    if riftExists then
                        if getgenv().questActive then continue end
                        
                        getgenv().questActive = true
                        getgenv().questEgg = riftEgg
                        
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Hatching " .. riftEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        
                        pcall(function() RE:FireServer("HatchEgg", riftEgg, HATCH_AMOUNT) end)
                        task.wait(0.05)
                    else
                        if wasActive then
                            getgenv().ActivityStatus.current = "Rift gone, waiting..."
                            getgenv().ActivityStatus.trigger = true
                            wasActive = false
                        end
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                        task.wait(1)
                    end
                end
            end)
        else
            if autoHatchRiftThread then task.cancel(autoHatchRiftThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
        end
    end,
})

EventTab:Toggle({
    Title = "Auto Summon",
    Desc = "Summons Cloudy Rift every 55 minutes",
    Value = autoSummonRiftEnabled,
    Callback = function(v)
        autoSummonRiftEnabled = v
        eventSettings.autoSummonRift = v
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if v then
            autoSummonRiftThread = task.spawn(function()
                while autoSummonRiftEnabled do
                    getgenv().ActivityStatus.current = "Summoning " .. riftName
                    getgenv().ActivityStatus.trigger = true
                    
                    summonRift()
                    task.wait(5)
                    
                    if isRiftExists(riftName) then
                        sendSummonWebhook(true)
                    else
                        sendSummonWebhook(false)
                    end
                    
                    task.wait(3300)
                end
            end)
        else
            if autoSummonRiftThread then task.cancel(autoSummonRiftThread) end
        end
    end,
})

-- ======================================
-- UI - NONE (Event Altar)
-- ======================================
EventTab:Section({ Title = "None" })

EventTab:Paragraph({
    Title = "⚠️ Warning",
    Desc = "Make sure to LOCK your Rainshine if you don't want it to be used!",
})

EventTab:Paragraph({
    Title = "Priority",
    Desc = "Celestial (Rainshine) > Secret (Empyrean Bolt). Groups by variant: Normal, Shiny, Mythic, ShinyMythic, XL.",
})

local altarTrackerParagraph = EventTab:Paragraph({
    Title = "Last Used: None",
    Desc = "Waiting for first conversion",
})

local altarEnabled = false
local altarThread = nil

EventTab:Toggle({
    Title = "Auto Event Altar",
    Value = false,
    Callback = function(v)
        altarEnabled = v
        if v then
            altarThread = task.spawn(function()
                while altarEnabled do
                    local cooldownText = getCooldownText()
                    local cooldownSeconds = parseCooldown(cooldownText)
                    
                    if cooldownSeconds and cooldownSeconds > 0 then
                        pcall(function() altarTrackerParagraph:SetDesc("Cooldown: " .. cooldownText) end)
                        task.wait(math.min(cooldownSeconds + 5, 60))
                    else
                        local groups = getSkyAltarPets()
                        local selectedPets = {}
                        local mode = ""
                        
                        if #groups.Celestial.Normal >= 3 then
                            selectedPets = groups.Celestial.Normal
                            mode = "Celestial Normal"
                        elseif #groups.Celestial.Shiny >= 3 then
                            selectedPets = groups.Celestial.Shiny
                            mode = "Celestial Shiny"
                        elseif #groups.Celestial.Mythic >= 3 then
                            selectedPets = groups.Celestial.Mythic
                            mode = "Celestial Mythic"
                        elseif #groups.Celestial.ShinyMythic >= 3 then
                            selectedPets = groups.Celestial.ShinyMythic
                            mode = "Celestial Shiny Mythic"
                        elseif #groups.Celestial.XL >= 3 then
                            selectedPets = groups.Celestial.XL
                            mode = "Celestial XL"
                        elseif #groups.Secret.Normal >= 3 then
                            selectedPets = groups.Secret.Normal
                            mode = "Secret Normal"
                        elseif #groups.Secret.Shiny >= 3 then
                            selectedPets = groups.Secret.Shiny
                            mode = "Secret Shiny"
                        elseif #groups.Secret.Mythic >= 3 then
                            selectedPets = groups.Secret.Mythic
                            mode = "Secret Mythic"
                        elseif #groups.Secret.ShinyMythic >= 3 then
                            selectedPets = groups.Secret.ShinyMythic
                            mode = "Secret Shiny Mythic"
                        elseif #groups.Secret.XL >= 3 then
                            selectedPets = groups.Secret.XL
                            mode = "Secret XL"
                        end
                        
                        if #selectedPets >= 3 then
                            pcall(function() altarTrackerParagraph:SetTitle("Converting: " .. mode) end)
                            local success = useSkyAltar(selectedPets)
                            if success then
                                getgenv().ActivityStatus.current = "Event Altar used (" .. mode .. ")"
                                getgenv().ActivityStatus.trigger = true
                                task.wait(10)
                            else
                                task.wait(5)
                            end
                        else
                            pcall(function() altarTrackerParagraph:SetDesc("Not enough pets (same variant)") end)
                            task.wait(60)
                        end
                    end
                end
            end)
        else
            if altarThread then task.cancel(altarThread) end
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    
    if eventSettings.autoAddEvent then
        eventRunning = true
        eventThread = task.spawn(function()
            while eventRunning do
                for _, eventName in ipairs(selectedEvents) do
                    if not eventRunning then break end
                    local value = type(eventName) == "table" and eventName[1] or eventName
                    pcall(function() RE:FireServer("PurchaseEventBoard", value) end)
                    task.wait(1)
                end
                task.wait(900)
            end
        end)
    end
    
    if eventSettings.autoClaimHalloweenChest then
        halloweenChestClaiming = true
        halloweenChestThread = task.spawn(function()
            while halloweenChestClaiming do
                local data = LocalData:Get()
                local cooldowns = data and data.Cooldowns
                local cd = cooldowns and cooldowns["Halloween Chest"]
                if cd and os.time() >= cd then
                    pcall(function() Remote:FireServer("ClaimChest", "Halloween Chest") end)
                end
                task.wait(5)
            end
        end)
    end
    
    if eventSettings.autoBuyUpgrades then
        halloweenUpgradeBuying = true
        halloweenUpgradeThread = task.spawn(function()
            while halloweenUpgradeBuying do
                for _, upgrade in ipairs(selectedUpgrades) do
                    if not halloweenUpgradeBuying then break end
                    local value = type(upgrade) == "table" and upgrade[1] or upgrade
                    pcall(function() RE:FireServer("BuyHalloween26Upgrade", value) end)
                    task.wait(0.5)
                end
                task.wait(5)
            end
        end)
    end
    
    if eventSettings.autoBuyRebirthShop then
        rebirthShopBuying = true
        rebirthShopThread = task.spawn(function()
            while rebirthShopBuying do
                for _, item in ipairs(selectedRebirthItems) do
                    if not rebirthShopBuying then break end
                    local value = type(item) == "table" and item[1] or item
                    local slotIndex = nil
                    for i, name in ipairs(REBIRTH_SHOP_ITEMS) do
                        if name == value then slotIndex = i; break end
                    end
                    if slotIndex then
                        pcall(function() RE:FireServer("BuyShopItem", "hw26rebirth-shop", slotIndex, false) end)
                        task.wait(0.5)
                    end
                end
                task.wait(5)
            end
        end)
    end
    
    if eventSettings.autoBuyShop then
        eventShopBuying = true
        eventShopThread = task.spawn(function()
            while eventShopBuying do
                for _, item in ipairs(selectedShopItems) do
                    if not eventShopBuying then break end
                    local value = type(item) == "table" and item[1] or item
                    local slotIndex = nil
                    for i, name in ipairs(EVENT_SHOP_ITEMS) do
                        if name == value then slotIndex = i; break end
                    end
                    if slotIndex then
                        pcall(function() RE:FireServer("BuyShopItem", "spooky-shop", slotIndex, true) end)
                        task.wait(0.5)
                    end
                end
                task.wait(5)
            end
        end)
    end
    
    if eventSettings.autoHalloweenRebirth then
        halloweenRebirthAuto = true
        halloweenRebirthThread = task.spawn(function()
            while halloweenRebirthAuto do
                local playerGui = player:FindFirstChild("PlayerGui")
                local sg = playerGui and playerGui:FindFirstChild("ScreenGui")
                local hr = sg and sg:FindFirstChild("HalloweenRebirth")
                if hr then
                    local ok, progressLabel = pcall(function()
                        return hr.Frame.Inner.Frame.Progress.Info.Label
                    end)
                    if ok and progressLabel and progressLabel.Text then
                        local currStr, maxStr = progressLabel.Text:match("([%d,]+)%s*/%s*([%d,]+)")
                        if currStr and maxStr then
                            local currClean = currStr:gsub(",", "")
                            local maxClean = maxStr:gsub(",", "")
                            local current = tonumber(currClean)
                            local max = tonumber(maxClean)
                            if current and max and current >= max then
                                local rebirthBtn = hr.Frame
                                    and hr.Frame:FindFirstChild("Inner")
                                    and hr.Frame.Inner:FindFirstChild("Frame")
                                    and hr.Frame.Inner.Frame:FindFirstChild("Buttons")
                                    and hr.Frame.Inner.Frame.Buttons:FindFirstChild("Rebirth")
                                    and hr.Frame.Inner.Frame.Buttons.Rebirth:FindFirstChild("Button")
                                if rebirthBtn and (rebirthBtn:IsA("TextButton") or rebirthBtn:IsA("ImageButton")) then
                                    pcall(function() firesignal(rebirthBtn.Activated) end)
                                else
                                    pcall(function() RE:FireServer("Halloween Rebirth") end)
                                end
                                task.wait(3)
                            end
                        end
                    end
                end
                task.wait(2)
            end
        end)
    end
    
    if eventSettings.autoHatchRift then
        autoHatchRiftEnabled = true
        autoHatchRiftThread = task.spawn(function()
            local wasActive = false
            local currentLuck = 0
            local lastCheckTime = 0
            local riftExists = false
            
            while autoHatchRiftEnabled do
                while getgenv().questActive and autoHatchRiftEnabled do
                    wasActive = false
                    task.wait(0.5)
                end
                
                local higherPriorityActive = false
                if isRiftExists("corruptshadow-rift") or isRiftExists("overlord-rift") or isRiftExists("shadow-rift") or isRiftExists("doodle-rift") then
                    higherPriorityActive = true
                end
                
                if higherPriorityActive then
                    wasActive = false
                    riftExists = false
                    task.wait(1)
                    continue
                end
                
                local now = tick()
                if now - lastCheckTime >= 5 then
                    lastCheckTime = now
                    riftExists = isRiftExists(riftName)
                    if riftExists then
                        currentLuck = teleportToBestRift(riftName)
                    end
                end
                
                if riftExists then
                    if getgenv().questActive then continue end
                    getgenv().questActive = true
                    getgenv().questEgg = riftEgg
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Hatching " .. riftEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    pcall(function() RE:FireServer("HatchEgg", riftEgg, HATCH_AMOUNT) end)
                    task.wait(0.05)
                else
                    if wasActive then
                        getgenv().ActivityStatus.current = "Rift gone, waiting..."
                        getgenv().ActivityStatus.trigger = true
                        wasActive = false
                    end
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                    task.wait(1)
                end
            end
        end)
    end
    
    if eventSettings.autoSummonRift then
        autoSummonRiftEnabled = true
        autoSummonRiftThread = task.spawn(function()
            while autoSummonRiftEnabled do
                getgenv().ActivityStatus.current = "Summoning " .. riftName
                getgenv().ActivityStatus.trigger = true
                summonRift()
                task.wait(5)
                if isRiftExists(riftName) then
                    sendSummonWebhook(true)
                else
                    sendSummonWebhook(false)
                end
                task.wait(3300)
            end
        end)
    end
end)

print("[Event] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Event.Lua")
        else warn("[Hub] Failed: Event.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Enchant.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- ENCHANT TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local EnchantTab = Window:Tab({ Title = "Enchant", Icon = "sparkles" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Pets = require(ReplicatedStorage.Shared.Data.Pets)

local RemoteContainer = ReplicatedStorage.Shared.Framework.Network.Remote
local RemoteFunction = RemoteContainer.RemoteFunction
local RemoteEvent = RemoteContainer.RemoteEvent

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.enchant then settings.enchant = {} end
local enchantSettings = settings.enchant

-- ======================================
-- SETTINGS
-- ======================================
local TARGET_ENCHANTS = {
    { Id = enchantSettings.slot1 or "ultra-roller" },
    { Id = enchantSettings.slot2 or "secret-hunter" }
}
local COOLDOWN = 0.5
local enchantRunning = false
local enchantThread = nil
local monitorRunning = false
local monitorThread = nil

local ALL_ENCHANTS = {}
local ENCHANT_DISPLAY = {}

local EnchantsData = require(ReplicatedStorage.Shared.Data.Enchants)
for id, data in pairs(EnchantsData) do
    if not id:find("^super-") or id == "super-burst" or id == "super-duplication" then
        table.insert(ALL_ENCHANTS, id)
        ENCHANT_DISPLAY[id] = data.DisplayName or id
    end
end
table.sort(ALL_ENCHANTS)

-- ======================================
-- FUNCTIONS
-- ======================================
local function findPetById(petId)
    local data = LocalData:Get()
    if not (data and data.Pets) then return nil end
    for _, pet in pairs(data.Pets) do
        if pet and pet.Id == petId then return pet end
    end
    return nil
end

local function isPetEnchantable(pet)
    if not pet then return false end
    if pet.Super then return false end
    local info = Pets[pet.Name]
    if info and info.Rarity then
        local rarity = info.Rarity
        if rarity:find("Secret") or rarity:find("Celestial") or rarity:find("Infinity") or rarity:find("Void") or rarity:find("Legendary") then
            return true
        end
    end
    return false
end

local function getEquippedPets()
    local pets = {}
    local data = LocalData:Get()
    if data and data.Teams and data.Pets then
        local teamNum = data.TeamEquipped or 1
        local team = data.Teams[teamNum]
        if team and team.Pets then
            for _, equippedId in ipairs(team.Pets) do
                local pet = findPetById(equippedId)
                if pet and isPetEnchantable(pet) then
                    table.insert(pets, pet)
                end
            end
        end
    end
    return pets
end

local function isSecretOnly(enchantId)
    local data = EnchantsData[enchantId]
    return data and data.IsSecretOnly
end

local function enchantSingleSlot(petId, targetSlot, targetEnchantId)
    local targetIsSecret = isSecretOnly(targetEnchantId)
    
    while enchantRunning do
        local pet = findPetById(petId)
        if not pet then return false end
        
        local currentEnchant = (pet.Enchants or {})[targetSlot]
        if currentEnchant and currentEnchant.Id == targetEnchantId then
            return true
        end
        
        local otherSlot = (targetSlot == 1) and 2 or 1
        local otherEnchant = (pet.Enchants or {})[otherSlot]
        if otherEnchant and otherEnchant.Id == targetEnchantId then
            return false
        end
        
        if targetIsSecret then
            local lockSlot = (targetSlot == 1) and 2 or 1
            RemoteEvent:FireServer("UseShadowCrystal", petId, lockSlot)
        else
            RemoteEvent:FireServer("RerollEnchant", petId, targetSlot)
        end
        task.wait(COOLDOWN)
    end
    return false
end

local function checkEnchantStatus()
    local pets = getEquippedPets()
    local missing = {slot1 = 0, slot2 = 0}
    
    for _, pet in ipairs(pets) do
        local enchants = pet.Enchants or {}
        
        local slot1Enchant = enchants[1]
        if not (slot1Enchant and slot1Enchant.Id == TARGET_ENCHANTS[1].Id) then
            missing.slot1 = missing.slot1 + 1
        end
        
        local slot2Enchant = enchants[2]
        if not (slot2Enchant and slot2Enchant.Id == TARGET_ENCHANTS[2].Id) then
            missing.slot2 = missing.slot2 + 1
        end
    end
    
    return missing
end

local function reEnchantMissingSlots(missing)
    local pets = getEquippedPets()
    if #pets == 0 then return end
    
    if missing.slot1 > 0 then
        for i, pet in ipairs(pets) do
            if not enchantRunning then break end
            local enchants = pet.Enchants or {}
            local slot1Enchant = enchants[1]
            if not (slot1Enchant and slot1Enchant.Id == TARGET_ENCHANTS[1].Id) then
                enchantSingleSlot(pet.Id, 1, TARGET_ENCHANTS[1].Id)
                task.wait(0.5)
            end
        end
    end
    
    if missing.slot2 > 0 then
        for i, pet in ipairs(pets) do
            if not enchantRunning then break end
            local enchants = pet.Enchants or {}
            local slot2Enchant = enchants[2]
            if not (slot2Enchant and slot2Enchant.Id == TARGET_ENCHANTS[2].Id) then
                enchantSingleSlot(pet.Id, 2, TARGET_ENCHANTS[2].Id)
                task.wait(0.5)
            end
        end
    end
end

local function startMonitor()
    while monitorRunning do
        task.wait(10)
        
        if enchantRunning then
            local missing = checkEnchantStatus()
            if missing.slot1 > 0 or missing.slot2 > 0 then
                reEnchantMissingSlots(missing)
            end
        end
    end
end

-- ======================================
-- ENCHANT RUNNER (reusable for callback + auto-start)
-- ======================================
local function startEnchant()
    if enchantRunning then return end
    enchantRunning = true
    monitorRunning = true
    
    getgenv().ActivityStatus.current = "Auto Enchanting with " .. ENCHANT_DISPLAY[TARGET_ENCHANTS[1].Id] .. " + " .. ENCHANT_DISPLAY[TARGET_ENCHANTS[2].Id]
    getgenv().ActivityStatus.trigger = true
    
    monitorThread = task.spawn(startMonitor)
    
    enchantThread = task.spawn(function()
        local pets = getEquippedPets()
        
        for i, pet in ipairs(pets) do
            if not enchantRunning then break end
            enchantSingleSlot(pet.Id, 1, TARGET_ENCHANTS[1].Id)
            if i < #pets then task.wait(0.5) end
        end
        
        if enchantRunning then
            for i, pet in ipairs(pets) do
                if not enchantRunning then break end
                enchantSingleSlot(pet.Id, 2, TARGET_ENCHANTS[2].Id)
                if i < #pets then task.wait(0.5) end
            end
        end
    end)
end

local function stopEnchant()
    enchantRunning = false
    monitorRunning = false
    if enchantThread then task.cancel(enchantThread); enchantThread = nil end
    if monitorThread then task.cancel(monitorThread); monitorThread = nil end
end

-- ======================================
-- UI
-- ======================================
EnchantTab:Section({ Title = "Manual Enchant" })

EnchantTab:Paragraph({
    Title = "Smart Currency",
    Desc = "Auto-detects Shadow Crystal or Gems based on enchant type.",
})

EnchantTab:Paragraph({
    Title = "⚠️ Warning",
    Desc = "Make sure to check your Pets Enchant. If Secret Hunter is in Slot 1 but some pets already have it on Slot 2, it will roll endlessly!",
})

EnchantTab:Dropdown({
    Title = "Slot 1 Enchant",
    Values = ALL_ENCHANTS,
    Value = TARGET_ENCHANTS[1].Id,
    Callback = function(v)
        TARGET_ENCHANTS[1].Id = v
        enchantSettings.slot1 = v
        getgenv().HubSettings.enchant = enchantSettings
        saveHubSettings()
    end,
})

EnchantTab:Dropdown({
    Title = "Slot 2 Enchant",
    Values = ALL_ENCHANTS,
    Value = TARGET_ENCHANTS[2].Id,
    Callback = function(v)
        TARGET_ENCHANTS[2].Id = v
        enchantSettings.slot2 = v
        getgenv().HubSettings.enchant = enchantSettings
        saveHubSettings()
    end,
})

EnchantTab:Toggle({
    Title = "Auto Enchant All Equipped (Monitor Mode)",
    Desc = "Continuously monitors and re-enchants pets when enchants are lost",
    Value = enchantSettings.autoEnchant or false,
    Callback = function(v)
        enchantSettings.autoEnchant = v
        getgenv().HubSettings.enchant = enchantSettings
        saveHubSettings()
        if v then
            startEnchant()
        else
            stopEnchant()
        end
    end,
})

-- ======================================
-- SIMPLE ENCHANT (PRESETS)
-- ======================================
EnchantTab:Section({ Title = "Simple Enchant" })

EnchantTab:Paragraph({
    Title = "Presets",
    Desc = "If you use these, wait until it finishes enchanting and check your Shadow Crystal count.",
})

local function RunEnchant(primary, secondary, item1, item2)
    getgenv().Settings = {
        Enchanting = {
            Enabled = true,
            PRIMARY_ENCHANTS = primary,
            SECONDARY_ENCHANTS = secondary,
            FIRST_SLOT_ITEM_TO_USE = item1,
            SECOND_SLOT_ITEM_TO_USE = item2,
            AUTO_SWITCH_TO_ORBS = true,
            PRIORITIZE_PRIMARY = true
        }
    }
    loadstring(game:HttpGet("https://raw.githubusercontent.com/issascripts/bgsi/refs/heads/main/coolestautoenchantintown.lua"))()
end

EnchantTab:Button({
    Title = "Secret Hunter + Ultra Roller",
    Desc = "Shadow Crystal + Shadow Crystal",
    Callback = function()
        RunEnchant({"Secret Hunter","Ultra Roller"}, {"Secret Hunter","Ultra Roller"}, "Shadow Crystal", "Shadow Crystal")
    end,
})

EnchantTab:Button({
    Title = "Ultra Roller + High Roller",
    Desc = "Shadow Crystal + Gems",
    Callback = function()
        RunEnchant({"High Roller","Ultra Roller"}, {"High Roller","Ultra Roller"}, "Shadow Crystal", "Gems")
    end,
})

EnchantTab:Button({
    Title = "Shiny Seeker + Ultra Roller",
    Desc = "Shadow Crystal + Shadow Crystal",
    Callback = function()
        RunEnchant({"Shiny Seeker","Ultra Roller"}, {"Shiny Seeker","Ultra Roller"}, "Shadow Crystal", "Shadow Crystal")
    end,
})

EnchantTab:Section({ Title = "Bubbler Enchanter" })

EnchantTab:Button({
    Title = "Team Up V + Bubbler V",
    Desc = "Gems + Gems",
    Callback = function()
        RunEnchant({"Team Up V","Bubbler V"}, {"Team Up V","Bubbler V"}, "Gems", "Gems")
    end,
})

EnchantTab:Button({
    Title = "Determination + Bubbler V",
    Desc = "Shadow Crystal + Gems",
    Callback = function()
        RunEnchant({"Determination","Bubbler V"}, {"Determination","Bubbler V"}, "Shadow Crystal", "Gems")
    end,
})

EnchantTab:Section({ Title = "Currency Enchanter" })

EnchantTab:Button({
    Title = "Team Up V + Looter V",
    Desc = "Gems + Gems",
    Callback = function()
        RunEnchant({"Team Up V","Looter V"}, {"Team Up V","Looter V"}, "Gems", "Gems")
    end,
})

EnchantTab:Button({
    Title = "Determination + Looter V",
    Desc = "Shadow Crystal + Gems",
    Callback = function()
        RunEnchant({"Determination","Looter V"}, {"Determination","Looter V"}, "Shadow Crystal", "Gems")
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    
    -- Auto Enchant (Monitor Mode)
    if enchantSettings.autoEnchant then
        startEnchant()
    end
    
    print("[Enchant] Auto-started saved toggles!")
end)

print("[Enchant] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Enchant.Lua")
        else warn("[Hub] Failed: Enchant.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Potion.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- POTION TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local PotionTab = Window:Tab({ Title = "Potions", Icon = "flask-conical" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)

local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.potions then settings.potions = {} end
local potionSettings = settings.potions

-- ======================================
-- NORMAL POTION
-- ======================================
local NORMAL_POTIONS = {"Lucky", "Speed", "Mythic", "Coins", "Tickets"}
local NORMAL_LEVELS = {1, 2, 3, 4, 5, 6, 7}

local normalOptions = {}
for _, name in ipairs(NORMAL_POTIONS) do
    for _, level in ipairs(NORMAL_LEVELS) do
        table.insert(normalOptions, name .. " " .. level)
    end
end

local selectedNormal = potionSettings.normalSelected or "Lucky 1"
local normalAmount = potionSettings.normalAmount or 250
local normalRunning = false
local normalThread = nil

-- ======================================
-- SPECIAL POTION
-- ======================================
local SPECIAL_POTIONS = {"Infinity Elixir", "Ultra Infinity Elixir", "Egg Elixir", "Star Elixir", "Secret Elixir"}

local selectedSpecial = potionSettings.specialSelected or "Infinity Elixir"
local specialAmount = potionSettings.specialAmount or 250
local specialRunning = false
local specialThread = nil

-- ======================================
-- EVENT POTION
-- ======================================
local eventPotions = {}
local selectedEvent = potionSettings.eventSelected or ""
local eventAmount = potionSettings.eventAmount or 250
local eventRunning = false
local eventThread = nil

local function getEventPotions()
    local events = {}
    local normalSpecial = {
        Lucky=true, Speed=true, Mythic=true, Coins=true, Tickets=true,
        ["Infinity Elixir"]=true, ["Ultra Infinity Elixir"]=true,
        ["Egg Elixir"]=true, ["Star Elixir"]=true, ["Secret Elixir"]=true
    }
    local data = LocalData:Get()
    if data and data.Potions then
        for _, potion in pairs(data.Potions) do
            local name = potion.Name
            if not normalSpecial[name] and potion.Amount > 0 then
                if not table.find(events, name) then
                    table.insert(events, name)
                end
            end
        end
    end
    if #events == 0 then
        events = {"Festive Elixir", "Carnival Elixir", "Heaven Elixir"}
    end
    table.sort(events)
    return events
end

eventPotions = getEventPotions()
if selectedEvent == "" then selectedEvent = eventPotions[1] or "" end

-- ======================================
-- UI - NORMAL POTION
-- ======================================
PotionTab:Section({ Title = "Normal Potion" })

PotionTab:Dropdown({
    Title = "Select Potion",
    Values = normalOptions,
    Value = selectedNormal,
    Callback = function(v)
        selectedNormal = v
        potionSettings.normalSelected = v
        getgenv().HubSettings.potions = potionSettings
        saveHubSettings()
    end,
})

PotionTab:Input({
    Title = "Amount (Max 250)",
    Value = tostring(normalAmount),
    Placeholder = "250",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            normalAmount = math.min(n, 250)
            potionSettings.normalAmount = normalAmount
            getgenv().HubSettings.potions = potionSettings
            saveHubSettings()
        end
    end,
})

PotionTab:Toggle({
    Title = "Auto Use Normal Potion",
    Desc = "Uses the selected potion continuously",
    Value = potionSettings.normalRunning or false,
    Callback = function(v)
        normalRunning = v
        potionSettings.normalRunning = v
        getgenv().HubSettings.potions = potionSettings
        saveHubSettings()
        if v then
            getgenv().ActivityStatus.current = "Start Auto use " .. selectedNormal
            getgenv().ActivityStatus.trigger = true
            
            normalThread = task.spawn(function()
                while normalRunning do
                    local parts = {}
                    for part in string.gmatch(selectedNormal, "%S+") do
                        table.insert(parts, part)
                    end
                    local potionName = table.concat(parts, " ", 1, #parts - 1)
                    local level = tonumber(parts[#parts]) or 1
                    
                    local data = LocalData:Get()
                    local actualAmount = normalAmount
                    if data and data.Potions then
                        for _, potion in pairs(data.Potions) do
                            if potion.Name == potionName and potion.Level == level then
                                if potion.Amount < normalAmount then
                                    actualAmount = potion.Amount
                                end
                                break
                            end
                        end
                    end
                    
                    if actualAmount > 0 then
                        pcall(function() RE:FireServer("UsePotion", potionName, level, actualAmount) end)
                    end
                    task.wait(0.1)
                end
            end)
        else
            if normalThread then task.cancel(normalThread) end
            getgenv().ActivityStatus.current = "Stopped Auto use " .. selectedNormal
            getgenv().ActivityStatus.trigger = true
        end
    end,
})

-- ======================================
-- UI - SPECIAL POTION
-- ======================================
PotionTab:Section({ Title = "Special Potion" })

PotionTab:Dropdown({
    Title = "Select Potion",
    Values = SPECIAL_POTIONS,
    Value = selectedSpecial,
    Callback = function(v)
        selectedSpecial = v
        potionSettings.specialSelected = v
        getgenv().HubSettings.potions = potionSettings
        saveHubSettings()
    end,
})

PotionTab:Input({
    Title = "Amount (Max 250)",
    Value = tostring(specialAmount),
    Placeholder = "250",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            specialAmount = math.min(n, 250)
            potionSettings.specialAmount = specialAmount
            getgenv().HubSettings.potions = potionSettings
            saveHubSettings()
        end
    end,
})

PotionTab:Toggle({
    Title = "Auto Use Special Potion",
    Desc = "Uses the selected special elixir continuously",
    Value = potionSettings.specialRunning or false,
    Callback = function(v)
        specialRunning = v
        potionSettings.specialRunning = v
        getgenv().HubSettings.potions = potionSettings
        saveHubSettings()
        if v then
            getgenv().ActivityStatus.current = "Start Auto use " .. selectedSpecial
            getgenv().ActivityStatus.trigger = true
            
            specialThread = task.spawn(function()
                while specialRunning do
                    local data = LocalData:Get()
                    local actualAmount = specialAmount
                    if data and data.Potions then
                        for _, potion in pairs(data.Potions) do
                            if potion.Name == selectedSpecial then
                                if potion.Amount < specialAmount then
                                    actualAmount = potion.Amount
                                end
                                break
                            end
                        end
                    end
                    
                    if actualAmount > 0 then
                        pcall(function() RE:FireServer("UsePotion", selectedSpecial, 1, actualAmount) end)
                    end
                    task.wait(0.1)
                end
            end)
        else
            if specialThread then task.cancel(specialThread) end
            getgenv().ActivityStatus.current = "Stopped Auto use " .. selectedSpecial
            getgenv().ActivityStatus.trigger = true
        end
    end,
})

-- ======================================
-- UI - EVENT POTION
-- ======================================
PotionTab:Section({ Title = "Event Potion" })

if #eventPotions > 0 then
    PotionTab:Dropdown({
        Title = "Select Event Potion",
        Values = eventPotions,
        Value = selectedEvent,
        Callback = function(v)
            selectedEvent = v
            potionSettings.eventSelected = v
            getgenv().HubSettings.potions = potionSettings
            saveHubSettings()
        end,
    })

    PotionTab:Input({
        Title = "Amount (Max 250)",
        Value = tostring(eventAmount),
        Placeholder = "250",
        Callback = function(v)
            local n = tonumber(v)
            if n then
                eventAmount = math.min(n, 250)
                potionSettings.eventAmount = eventAmount
                getgenv().HubSettings.potions = potionSettings
                saveHubSettings()
            end
        end,
    })

    PotionTab:Button({
        Title = "Re Scan Event Potions",
        Desc = "Refresh the list of detected event potions",
        Callback = function()
            eventPotions = getEventPotions()
            selectedEvent = eventPotions[1] or ""
            print("[Potions] Found " .. #eventPotions .. " event potions")
        end,
    })

    PotionTab:Toggle({
        Title = "Auto Use Event Potion",
        Desc = "Uses the selected event potion continuously",
        Value = potionSettings.eventRunning or false,
        Callback = function(v)
            eventRunning = v
            potionSettings.eventRunning = v
            getgenv().HubSettings.potions = potionSettings
            saveHubSettings()
            if v then
                getgenv().ActivityStatus.current = "Start Auto use " .. selectedEvent
                getgenv().ActivityStatus.trigger = true
                
                eventThread = task.spawn(function()
                    while eventRunning do
                        local data = LocalData:Get()
                        local actualAmount = eventAmount
                        local potionLevel = 1
                        if data and data.Potions then
                            for _, potion in pairs(data.Potions) do
                                if potion.Name == selectedEvent then
                                    potionLevel = potion.Level
                                    if potion.Amount < eventAmount then
                                        actualAmount = potion.Amount
                                    end
                                    break
                                end
                            end
                        end
                        
                        if actualAmount > 0 then
                            pcall(function() RE:FireServer("UsePotion", selectedEvent, potionLevel, actualAmount) end)
                        end
                        task.wait(0.1)
                    end
                end)
            else
                if eventThread then task.cancel(eventThread) end
                getgenv().ActivityStatus.current = "Stopped Auto use " .. selectedEvent
                getgenv().ActivityStatus.trigger = true
            end
        end,
    })
else
    PotionTab:Paragraph({
        Title = "No Event Potions Detected",
        Desc = "Click the rescan button to look for event potions in your inventory.",
    })

    PotionTab:Button({
        Title = "Re Scan Event Potions",
        Callback = function()
            eventPotions = getEventPotions()
            selectedEvent = eventPotions[1] or ""
            print("[Potions] Found " .. #eventPotions .. " event potions")
        end,
    })
end

print("[Potions] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Potion.Lua")
        else warn("[Hub] Failed: Potion.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Pets.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- PETS TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local PetTab = Window:Tab({ Title = "Pets", Icon = "paw-print" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Pets = require(ReplicatedStorage.Shared.Data.Pets)
local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent

local NetworkRemote = ReplicatedStorage:WaitForChild("Shared")
    :WaitForChild("Framework")
    :WaitForChild("Network")
    :WaitForChild("Remote")
    :WaitForChild("RemoteFunction")

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.pets then settings.pets = {} end
local petSettings = settings.pets

-- ======================================
-- DELETE FUNCTION (BULK)
-- ======================================
local function deletePet(petId, amount)
    pcall(function()
        RE:FireServer("DeletePet", petId, amount, false)
    end)
end

-- ======================================
-- TRUE SECRET DETECTION
-- ======================================
local function isTrueSecret(info)
    if not info then return false end
    if info.Rarity ~= "Secret" then return false end
    if info.Celestial then return false end
    if info.Infinity then return false end
    if info.Void then return false end
    return true
end

-- ======================================
-- AUTO DELETE T3 LEGENDARY
-- ======================================
local autoDeleteT3Enabled = petSettings.autoDeleteT3 or false
local autoDeleteT3Thread = nil

local TARGET_EGGS = {
    "Void Egg", "Neon Egg", "Lava Egg",
    "Vine Egg", "Atlantis Egg", "Classic Egg",
}

local function isT3Legendary(pet, info)
    if not info or not info.Egg then return false end
    if not table.find(TARGET_EGGS, info.Egg) then return false end
    if pet.Super then return false end
    if pet.Locked then return false end
    if not info.Rarity then return false end
    if not info.Rarity:find("Legendary") then return false end
    if info.Rarity:find("Super") then return false end
    return true
end

-- ======================================
-- AUTO DELETE BY RARITY
-- ======================================
local autoDeleteRarityEnabled = petSettings.autoDeleteRarity or false
local autoDeleteRarityThread = nil

local DELETE_RARITIES = {"Common", "Unique", "Rare", "Epic", "Legendary"}

local function shouldDeleteByRarity(pet, info)
    if not info or not info.Rarity then return false end
    if pet.Super then return false end
    if pet.Locked then return false end
    
    for _, rarity in ipairs(DELETE_RARITIES) do
        if info.Rarity == rarity then
            return true
        end
    end
    
    return false
end

-- ======================================
-- REBIRTH MACHINE
-- ======================================
local fuserActive = false
local loopThread = nil
local targetPetNamesString = ""
local selectedVariant = "Normal"

local fuseAllActive = false
local fuseAllThread = nil

local function isCorrectVariant(pet)
    if selectedVariant == "Shiny Mythic" then
        return (pet.Shiny and pet.Mythic)
    elseif selectedVariant == "Shiny" then
        return pet.Shiny and not pet.Mythic
    elseif selectedVariant == "Mythic" then
        return pet.Mythic and not pet.Shiny
    else
        return not pet.Shiny and not pet.Mythic
    end
end

local function getVariantPriority(pet)
    if pet.Shiny and pet.Mythic then return 4
    elseif pet.Mythic and not pet.Shiny then return 3
    elseif pet.Shiny and not pet.Mythic then return 2
    else return 1 end
end

local function fusionLoop()
    while fuserActive do
        task.wait(2.5)
        
        if targetPetNamesString == "" then continue end
        
        local targetNames = {}
        for chunk in string.gmatch(targetPetNamesString, "[^,]+") do
            local clean = string.lower(string.gsub(chunk, "^%s*(.-)%s*$", "%1"))
            if clean ~= "" then table.insert(targetNames, clean) end
        end
        
        local data = LocalData:Get()
        if not data or not data.Pets then continue end
        
        local matching = {}
        for _, pet in pairs(data.Pets) do
            if not pet.Locked then
                if isCorrectVariant(pet) then
                    local name = string.lower(pet.Name)
                    for _, t in ipairs(targetNames) do
                        if name:find(t) then
                            table.insert(matching, pet)
                            break
                        end
                    end
                end
            end
        end
        
        if #matching >= 5 then
            table.sort(matching, function(a, b)
                return getVariantPriority(a) < getVariantPriority(b)
            end)
            
            local payload = {}
            for i = 1, 5 do
                table.insert(payload, tostring(matching[i].Id))
            end
            
            pcall(function()
                NetworkRemote:InvokeServer("UseRebirthMachine", "RebirthMachine", payload)
            end)
            task.wait(1.5)
        end
    end
end

-- ======================================
-- UI - AUTO DELETE PET
-- ======================================
PetTab:Section({ Title = "Auto Delete Pet" })

PetTab:Paragraph({
    Title = "⚠️ Note",
    Desc = "First toggle only deletes T3 Legendary from perm egg THAT CAN be Super Legendary (Safe Tested many times 🔥)",
})

PetTab:Toggle({
    Title = "Auto Delete T3 Legendary",
    Desc = "Deletes all T3 Legendary pets in bulk",
    Value = autoDeleteT3Enabled,
    Callback = function(v)
        autoDeleteT3Enabled = v
        petSettings.autoDeleteT3 = v
        getgenv().HubSettings.pets = petSettings
        saveHubSettings()
        
        if v then
            autoDeleteT3Thread = task.spawn(function()
                while autoDeleteT3Enabled do
                    local data = LocalData:Get()
                    
                    if data and data.Pets then
                        for _, pet in pairs(data.Pets) do
                            if not autoDeleteT3Enabled then break end
                            
                            local info = Pets[pet.Name]
                            if isT3Legendary(pet, info) then
                                local amount = pet.Amount or 1
                                deletePet(pet.Id, amount)
                                task.wait(0.5)
                            end
                        end
                    end
                    
                    task.wait(10)
                end
            end)
        else
            if autoDeleteT3Thread then task.cancel(autoDeleteT3Thread) end
        end
    end,
})

PetTab:Toggle({
    Title = "Auto Delete Rarity",
    Desc = "Deletes Common, Unique, Rare, Epic, Legendary pets",
    Value = autoDeleteRarityEnabled,
    Callback = function(v)
        autoDeleteRarityEnabled = v
        petSettings.autoDeleteRarity = v
        getgenv().HubSettings.pets = petSettings
        saveHubSettings()
        
        if v then
            autoDeleteRarityThread = task.spawn(function()
                while autoDeleteRarityEnabled do
                    local data = LocalData:Get()
                    
                    if data and data.Pets then
                        for _, pet in pairs(data.Pets) do
                            if not autoDeleteRarityEnabled then break end
                            
                            local info = Pets[pet.Name]
                            if shouldDeleteByRarity(pet, info) then
                                local amount = pet.Amount or 1
                                deletePet(pet.Id, amount)
                                task.wait(0.5)
                            end
                        end
                    end
                    
                    task.wait(10)
                end
            end)
        else
            if autoDeleteRarityThread then task.cancel(autoDeleteRarityThread) end
        end
    end,
})

-- ======================================
-- UI - REBIRTH MACHINE
-- ======================================
PetTab:Section({ Title = "Rebirth Machine" })

PetTab:Input({
    Title = "Pet Names (comma separated)",
    Value = "",
    Placeholder = "doggy, cat, ufo",
    Callback = function(v)
        targetPetNamesString = v
    end,
})

PetTab:Dropdown({
    Title = "Variant",
    Values = {"Normal", "Shiny", "Mythic", "Shiny Mythic"},
    Value = "Normal",
    Callback = function(v)
        selectedVariant = v
    end,
})

PetTab:Toggle({
    Title = "Auto Rebirth Machine",
    Desc = "Uses the Rebirth Machine with specified pet names",
    Value = false,
    Callback = function(v)
        fuserActive = v
        if v then
            loopThread = task.spawn(fusionLoop)
        else
            fuserActive = false
            if loopThread then
                task.cancel(loopThread)
                loopThread = nil
            end
        end
    end,
})

-- ======================================
-- UI - REBIRTH MACHINE (ALL UNLOCKED)
-- ======================================
PetTab:Section({ Title = "Rebirth Machine (All Unlocked)" })

PetTab:Paragraph({
    Title = "⚠️ Warning",
    Desc = "Make sure to Lock all Valuable Pets before using this. Only uses TRUE Secret pets (NOT Celestial, Infinity, Void). XL pets are EXCLUDED.",
})

local trackerParagraph = PetTab:Paragraph({
    Title = "Last Used: None",
    Desc = "Waiting for first use...",
})

PetTab:Toggle({
    Title = "Auto Rebirth Machine (All Unlocked Pets)",
    Desc = "Uses all unlocked True Secret pets (grouped by variant)",
    Value = false,
    Callback = function(v)
        fuseAllActive = v
        if v then
            pcall(function() 
                trackerParagraph:SetTitle("Last Used: None")
                trackerParagraph:SetDesc("Waiting for first use...")
            end)
            
            fuseAllThread = task.spawn(function()
                local lastPrint = ""
                local wasActive = false
                while fuseAllActive do
                    task.wait(5)
                    
                    local data = LocalData:Get()
                    if not data or not data.Pets then
                        wasActive = false
                        continue
                    end
                    
                    local groups = {Normal = {}, Shiny = {}, Mythic = {}, ShinyMythic = {}}
                    for _, pet in pairs(data.Pets) do
                        if not pet.Locked and not pet.XL then
                            local info = Pets[pet.Name]
                            if isTrueSecret(info) then
                                if pet.Shiny and pet.Mythic then
                                    table.insert(groups.ShinyMythic, pet)
                                elseif pet.Shiny then
                                    table.insert(groups.Shiny, pet)
                                elseif pet.Mythic then
                                    table.insert(groups.Mythic, pet)
                                else
                                    table.insert(groups.Normal, pet)
                                end
                            end
                        end
                    end
                    
                    local selectedGroup = nil
                    if #groups.Normal >= 5 then selectedGroup = groups.Normal
                    elseif #groups.Shiny >= 5 then selectedGroup = groups.Shiny
                    elseif #groups.Mythic >= 5 then selectedGroup = groups.Mythic
                    elseif #groups.ShinyMythic >= 5 then selectedGroup = groups.ShinyMythic
                    end
                    
                    if selectedGroup then
                        local beforeCount = 0
                        for _, _ in pairs(data.Pets) do beforeCount = beforeCount + 1 end
                        
                        local payload = {}
                        local usedWithVariant = {}
                        for i = 1, 5 do
                            local pet = selectedGroup[i]
                            table.insert(payload, tostring(pet.Id))
                            local variant = "Normal"
                            if pet.Shiny and pet.Mythic then variant = "Shiny Mythic"
                            elseif pet.Shiny then variant = "Shiny"
                            elseif pet.Mythic then variant = "Mythic" end
                            table.insert(usedWithVariant, variant .. " " .. pet.Name)
                        end
                        
                        local text = table.concat(usedWithVariant, ", ")
                        
                        pcall(function() 
                            trackerParagraph:SetTitle("Last Used: " .. text)
                            trackerParagraph:SetDesc("Used 5 pets")
                        end)
                        
                        pcall(function()
                            NetworkRemote:InvokeServer("UseRebirthMachine", "RebirthMachine", payload)
                        end)
                        
                        task.wait(1.5)
                        
                        local data2 = LocalData:Get()
                        local afterCount = 0
                        if data2 and data2.Pets then
                            for _, _ in pairs(data2.Pets) do afterCount = afterCount + 1 end
                        end
                        
                        if afterCount < beforeCount then
                            if text ~= lastPrint or not wasActive then
                                getgenv().ActivityStatus.current = "Rebirth Machine used: " .. text
                                getgenv().ActivityStatus.trigger = true
                                wasActive = true
                                lastPrint = text
                            end
                        else
                            wasActive = false
                        end
                        
                        task.wait(10)
                    else
                        wasActive = false
                    end
                end
            end)
        else
            fuseAllActive = false
            if fuseAllThread then
                task.cancel(fuseAllThread)
                fuseAllThread = nil
            end
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    
    -- Auto Delete T3 Legendary
    if petSettings.autoDeleteT3 then
        autoDeleteT3Enabled = true
        autoDeleteT3Thread = task.spawn(function()
            while autoDeleteT3Enabled do
                local data = LocalData:Get()
                
                if data and data.Pets then
                    for _, pet in pairs(data.Pets) do
                        if not autoDeleteT3Enabled then break end
                        
                        local info = Pets[pet.Name]
                        if isT3Legendary(pet, info) then
                            local amount = pet.Amount or 1
                            deletePet(pet.Id, amount)
                            task.wait(0.5)
                        end
                    end
                end
                
                task.wait(10)
            end
        end)
    end
    
    -- Auto Delete Rarity
    if petSettings.autoDeleteRarity then
        autoDeleteRarityEnabled = true
        autoDeleteRarityThread = task.spawn(function()
            while autoDeleteRarityEnabled do
                local data = LocalData:Get()
                
                if data and data.Pets then
                    for _, pet in pairs(data.Pets) do
                        if not autoDeleteRarityEnabled then break end
                        
                        local info = Pets[pet.Name]
                        if shouldDeleteByRarity(pet, info) then
                            local amount = pet.Amount or 1
                            deletePet(pet.Id, amount)
                            task.wait(0.5)
                        end
                    end
                end
                
                task.wait(10)
            end
        end)
    end
    
    print("[Pets] Auto-started saved toggles!")
end)

print("[Pets] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Pets.Lua")
        else warn("[Hub] Failed: Pets.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Shrine.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- SHRINE TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local ShrineTab = Window:Tab({ Title = "Shrine", Icon = "landmark" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

local RemoteFunction = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteFunction
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)
local RemoteEvent = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)

local request = http_request or request or (syn and syn.request)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.shrine then settings.shrine = {} end
local shrineSettings = settings.shrine
local ItemUtil = require(ReplicatedStorage.Shared.Utils.Stats.ItemUtil)
local ShrineUtil = require(ReplicatedStorage.Shared.Utils.ShrineUtil)
local DreamerShrineUtil = require(ReplicatedStorage.Shared.Utils.DreamerShrineUtil)
local Time = require(ReplicatedStorage.Shared.Framework.Utilities.Math.Time)
local shrineGeneration = (tonumber(getgenv().RenoaShrineGeneration) or 0) + 1
getgenv().RenoaShrineGeneration = shrineGeneration
local function isCurrentShrineGeneration()
    return getgenv().RenoaShrineGeneration == shrineGeneration
end

-- ======================================
-- SETTINGS
-- ======================================
local bubbleEnabled = false
local dreamerEnabled = false
local permEnabled = false

local bubbleThread = nil
local dreamerThread = nil
local permThread = nil

local CHECK_INTERVAL = 15

-- Bubble Shrine potion list (no dropdown, hardcoded)
local BUBBLE_POTION_OPTIONS = {}
do
    local POTION_TYPES = {"Lucky", "Speed", "Coins", "Mythic", "Tickets"}
    local POTION_LEVELS = {1, 2, 3}
    for _, name in ipairs(POTION_TYPES) do
        for _, level in ipairs(POTION_LEVELS) do
            table.insert(BUBBLE_POTION_OPTIONS, { Name = name, Level = level })
        end
    end
end

local BUBBLE_AMOUNT = 500
local DREAMER_AMOUNT = 15

-- Notification dedupe
local bubbleNotified = false
local dreamerNotified = false

-- Perm Shrine
local permSelectedPotion = shrineSettings.permPotion or "Lucky 6"
local permSelectedEgg = shrineSettings.permEgg or "Cyber Egg"
local permTargetBuff = shrineSettings.permTargetBuff or "Luck"
local permRerollEnabled = shrineSettings.permReroll or false
local permRerollNotified = false

-- ======================================
-- FUNCTIONS
-- ======================================
local function getPermShrineData()
    local data = LocalData:Get()
    if data and data.PermanentShrine then
        return data.PermanentShrine
    end
    return nil
end

local function getPermShrineRemaining()
    local shrine = getPermShrineData()
    if shrine and shrine.StartTime and shrine.StartTime > 0 then
        local currentTime = os.time()
        local elapsed = currentTime - shrine.StartTime
        local totalDuration = 12 * 3600
        return math.max(0, totalDuration - elapsed)
    end
    return 0
end

local function getPermShrineBuff()
    local shrine = getPermShrineData()
    return shrine and shrine.Buff or "Unknown"
end

local function getPermShrineXP()
    local shrine = getPermShrineData()
    return shrine and shrine.XPOffered or 0
end

local function forceShrineUIVisible()
    local playerGui = player:FindFirstChild("PlayerGui")
    local screenGui = playerGui and playerGui:FindFirstChild("ScreenGui")
    local shrineUI = screenGui and screenGui:FindFirstChild("PermanentShrine")
    
    if shrineUI and not shrineUI.Visible then
        shrineUI.Visible = true
        return true
    end
    return false
end

local function donatePermShrine(potionName)
    local parts = {}
    for part in string.gmatch(potionName, "%S+") do
        table.insert(parts, part)
    end
    local name = table.concat(parts, " ", 1, #parts - 1)
    local level = tonumber(parts[#parts]) or 6
    
    local currentXP = getPermShrineXP()
    
    if currentXP >= 1000000 then return true end
    
    local neededXP = 1000000 - currentXP
    local xpPerPotion = 2500
    local amountNeeded = math.ceil(neededXP / xpPerPotion)
    
    forceShrineUIVisible()
    task.wait(0.5)
    
    pcall(function()
        RemoteFunction:InvokeServer("DonateToPermanentShrine", name, level, amountNeeded)
    end)
    task.wait(2)
    
    return getPermShrineXP() >= 1000000
end

local function claimPermShrineBuff(eggName)
    forceShrineUIVisible()
    task.wait(0.5)
    
    pcall(function()
        RemoteEvent:FireServer("ClaimPermanentShrineBuff", eggName)
    end)
end

local function rerollPermShrine()
    forceShrineUIVisible()
    task.wait(0.5)
    
    pcall(function()
        RemoteEvent:FireServer("RerollPermanentShrine")
    end)
end

-- ======================================
-- DONATION READINESS (same profile timers as larplite)
-- ======================================
local function getDonationData(stateKey, shrineUtil)
    if not LocalData:IsReady() then return nil end
    local data = LocalData:Get()
    local state = type(data) == "table" and data[stateKey]
    if type(state) ~= "table" then return nil end
    local now = Time.now()
    local interval = tonumber(shrineUtil.DONATION_INTERVAL) or 3600
    if now < (tonumber(state.LastDonationTime) or 0) + interval then return nil end
    local remaining = math.max(0, (tonumber(state.ShrineBlessingEndTime) or 0) - now)
    if remaining >= 86400 then return nil end
    return data
end

local function getOwnedAmount(data, item)
    local ok, amount = pcall(ItemUtil.GetOwnedAmount, ItemUtil, data, item)
    return ok and math.max(0, math.floor(tonumber(amount) or 0)) or 0
end

-- ======================================
-- INVENTORY SCAN FOR BUBBLE SHRINE
-- ======================================
local function findBubblePotion(data)
    local bestPotion, bestAmount = nil, 0
    for _, option in ipairs(BUBBLE_POTION_OPTIONS) do
        local item = {Type = "Potion", Name = option.Name, Level = option.Level}
        local amount = math.min(BUBBLE_AMOUNT, getOwnedAmount(data, item))
        if amount > bestAmount then
            bestPotion, bestAmount = item, amount
        end
        if bestAmount == BUBBLE_AMOUNT then break end
    end
    if bestPotion then bestPotion.Amount = bestAmount end
    return bestPotion
end

-- ======================================
-- WEBHOOK NOTIFY
-- ======================================
local function notifyUser(shrineName, message)
    local webhookURL = settings.webhook and settings.webhook.onlineURL or ""
    local discordID = settings.webhook and settings.webhook.userId or ""
    
    if webhookURL == "" then return end
    if not request then return end
    
    local pingMsg = ""
    if discordID ~= "" then
        pingMsg = "<@" .. discordID .. "> "
    end
    
    pcall(function()
        request({
            Url = webhookURL,
            Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = HttpService:JSONEncode({
                content = pingMsg .. message,
                allowed_mentions = {parse = {"users"}},
                embeds = {{
                    title = "⚠️ " .. shrineName .. " Out of Stock",
                    description = "**" .. player.Name .. "** - " .. message,
                    color = 0xFF0000,
                    footer = {text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S")}
                }}
            })
        })
    end)
end

-- ======================================
-- BUBBLE SHRINE LOOP
-- ======================================
local function bubbleLoop()
    while bubbleEnabled and isCurrentShrineGeneration() do
        local ok, err = pcall(function()
            local data = getDonationData("BubbleShrine", ShrineUtil)
            if not data then return end
            local potion = findBubblePotion(data)
            if potion then
                bubbleNotified = false
                if Remote:InvokeServer("DonateToShrine", potion) == true then
                    getgenv().ActivityStatus.current = "Donated " .. potion.Amount .. " " .. potion.Name .. " " .. potion.Level .. " to Bubble Shrine"
                    getgenv().ActivityStatus.trigger = true
                else
                    warn("[Shrine] Bubble Shrine donation was rejected; will retry when eligible.")
                end
            elseif not bubbleNotified then
                bubbleNotified = true
                notifyUser("Bubble Shrine", "No eligible level 1-3 potions are available to donate.")
            end
        end)
        if not ok then warn("[Shrine] Bubble Shrine check failed: " .. tostring(err)) end
        task.wait(CHECK_INTERVAL)
    end
end

-- ======================================
-- DREAMER SHRINE LOOP
-- ======================================
local function dreamerLoop()
    while dreamerEnabled and isCurrentShrineGeneration() do
        local ok, err = pcall(function()
            local data = getDonationData("DreamerShrine", DreamerShrineUtil)
            if not data then return end
            local amount = math.min(DREAMER_AMOUNT, getOwnedAmount(data, {Type = "Powerup", Name = "Dream Shard"}))
            if amount > 0 then
                dreamerNotified = false
                if Remote:InvokeServer("DonateToDreamerShrine", amount) == true then
                    getgenv().ActivityStatus.current = "Donated " .. amount .. " Dream Shards to Dreamer Shrine"
                    getgenv().ActivityStatus.trigger = true
                else
                    warn("[Shrine] Dreamer Shrine donation was rejected; will retry when eligible.")
                end
            elseif not dreamerNotified then
                dreamerNotified = true
                notifyUser("Dreamer Shrine", "No Dream Shards are available to donate.")
            end
        end)
        if not ok then warn("[Shrine] Dreamer Shrine check failed: " .. tostring(err)) end
        task.wait(CHECK_INTERVAL)
    end
end

-- ======================================
-- UI - BUBBLE SHRINE
-- ======================================
ShrineTab:Section({ Title = "Bubble Shrine" })

ShrineTab:Paragraph({
    Title = "How it works",
    Desc = "Donates up to 500 owned Lucky/Speed/Coins/Mythic/Tickets potions, levels 1-3, when the cooldown is ready and the blessing timer has room. Pings your online webhook when out of eligible potions.",
})

ShrineTab:Toggle({
    Title = "Auto Bubble Shrine",
    Desc = "Keeps the blessing timer topped up when donations are allowed; checks immediately, then every 15 seconds.",
    Value = shrineSettings.autoBubble or false,
    Callback = function(v)
        bubbleEnabled = v == true
        shrineSettings.autoBubble = bubbleEnabled
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
        if v then
            if bubbleThread then task.cancel(bubbleThread); bubbleThread = nil end
            bubbleNotified = false
            bubbleThread = task.spawn(bubbleLoop)
        else
            if bubbleThread then task.cancel(bubbleThread); bubbleThread = nil end
        end
    end,
})

-- ======================================
-- UI - DREAMER SHRINE
-- ======================================
ShrineTab:Section({ Title = "Dreamer Shrine" })

ShrineTab:Paragraph({
    Title = "How it works",
    Desc = "Donates up to 15 owned Dream Shards when the cooldown is ready and the blessing timer has room. Pings your online webhook when out of shards.",
})

ShrineTab:Toggle({
    Title = "Auto Dreamer Shrine",
    Desc = "Keeps the blessing timer topped up when donations are allowed; checks immediately, then every 15 seconds.",
    Value = shrineSettings.autoDreamer or false,
    Callback = function(v)
        dreamerEnabled = v == true
        shrineSettings.autoDreamer = dreamerEnabled
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
        if v then
            if dreamerThread then task.cancel(dreamerThread); dreamerThread = nil end
            dreamerNotified = false
            dreamerThread = task.spawn(dreamerLoop)
        else
            if dreamerThread then task.cancel(dreamerThread); dreamerThread = nil end
        end
    end,
})

-- ======================================
-- UI - PERM SHRINE
-- ======================================
ShrineTab:Section({ Title = "Perm Shrine" })

local permInfoParagraph = ShrineTab:Paragraph({
    Title = "Current Buff Info",
    Desc = "Buff: None | Egg: None | XP: 0/1M",
})

task.spawn(function()
    while true do
        task.wait(10)
        local shrine = getPermShrineData()
        if shrine then
            local buff = shrine.Buff or "None"
            local egg = shrine.Egg or "None"
            local xp = shrine.XPOffered or 0
            local remaining = getPermShrineRemaining()
            
            local timeText = ""
            if remaining > 0 then
                local hours = math.floor(remaining / 3600)
                local minutes = math.floor((remaining % 3600) / 60)
                timeText = " | " .. hours .. "h " .. minutes .. "m"
            end
            
            pcall(function() 
                permInfoParagraph:SetTitle("Current Buff: " .. tostring(buff))
                permInfoParagraph:SetDesc("Egg: " .. tostring(egg) .. " | XP: " .. tostring(xp) .. "/1M" .. timeText)
            end)
        end
    end
end)

ShrineTab:Dropdown({
    Title = "Donate Potion (Level 6 Only)",
    Values = {"Lucky 6", "Speed 6", "Coins 6", "Mythic 6", "Tickets 6"},
    Value = permSelectedPotion,
    Callback = function(v)
        permSelectedPotion = v
        shrineSettings.permPotion = v
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
    end,
})

ShrineTab:Dropdown({
    Title = "Egg",
    Values = {"Common Egg", "Cyber Egg", "Nightmare Egg", "Neon Egg", "Atlantis Egg", "Lava Egg", "Icy Egg", "Rainbow Egg", "Mining Egg", "Vine Egg", "Classic Egg"},
    Value = permSelectedEgg,
    Callback = function(v)
        permSelectedEgg = v
        shrineSettings.permEgg = v
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
    end,
})

ShrineTab:Dropdown({
    Title = "Target Buff",
    Values = {"Luck", "Secret", "Infinity", "Mythic", "Shiny"},
    Value = permTargetBuff,
    Callback = function(v)
        permTargetBuff = v
        shrineSettings.permTargetBuff = v
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
    end,
})

ShrineTab:Toggle({
    Title = "Reroll Until Target Buff",
    Desc = "Keeps rerolling until the target buff is obtained",
    Value = permRerollEnabled,
    Callback = function(v)
        permRerollEnabled = v
        shrineSettings.permReroll = v
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
        if not v then
            permRerollNotified = false
        end
    end,
})

ShrineTab:Toggle({
    Title = "Auto Perm Shrine",
    Desc = "Automatically donates + claims + rerolls Perm Shrine",
    Value = shrineSettings.autoPermShrine or false,
    Callback = function(v)
        permEnabled = v
        shrineSettings.autoPermShrine = v
        getgenv().HubSettings.shrine = shrineSettings
        saveHubSettings()
        
        if v then
            permRerollNotified = false
            
            permThread = task.spawn(function()
                forceShrineUIVisible()
                task.wait(1)
                
                while permEnabled do
                    local remaining = getPermShrineRemaining()
                    local currentBuff = getPermShrineBuff()
                    local currentXP = getPermShrineXP()
                    
                    if remaining > 0 then
                        if permRerollEnabled and currentBuff ~= permTargetBuff then
                            getgenv().ActivityStatus.current = "Rerolling for " .. permTargetBuff .. " (current: " .. currentBuff .. ")"
                            getgenv().ActivityStatus.trigger = true
                            
                            forceShrineUIVisible()
                            rerollPermShrine()
                            task.wait(3)
                            
                            local newBuff = getPermShrineBuff()
                            if newBuff == currentBuff then
                                if not permRerollNotified then
                                    permRerollNotified = true
                                    
                                    local discordID = settings.activity and settings.activity.userId or ""
                                    local pingMsg = ""
                                    if discordID ~= "" then
                                        pingMsg = "<@" .. discordID .. "> "
                                    end
                                    
                                    getgenv().ActivityStatus.current = pingMsg .. "Perm Shrine: Out of rerolls! Final buff: " .. currentBuff
                                    getgenv().ActivityStatus.trigger = true
                                end
                                task.wait(30)
                            end
                        elseif currentBuff == permTargetBuff then
                            getgenv().ActivityStatus.current = "Perm Shrine got target buff: " .. currentBuff .. "!"
                            getgenv().ActivityStatus.trigger = true
                            
                            task.wait(math.min(remaining + 5, 300))
                            permRerollNotified = false
                        else
                            task.wait(math.min(remaining + 5, 300))
                        end
                    else
                        getgenv().ActivityStatus.current = "Perm Shrine: Starting new cycle"
                        getgenv().ActivityStatus.trigger = true
                        
                        forceShrineUIVisible()
                        task.wait(1)
                        
                        local xp = getPermShrineXP()
                        if xp < 1000000 then
                            getgenv().ActivityStatus.current = "Donating " .. permSelectedPotion .. " to Perm Shrine"
                            getgenv().ActivityStatus.trigger = true
                            
                            donatePermShrine(permSelectedPotion)
                            task.wait(3)
                        end
                        
                        getgenv().ActivityStatus.current = "Claiming Perm Shrine for " .. permSelectedEgg
                        getgenv().ActivityStatus.trigger = true
                        
                        forceShrineUIVisible()
                        task.wait(1)
                        claimPermShrineBuff(permSelectedEgg)
                        task.wait(5)
                        
                        permRerollNotified = false
                    end
                    
                    task.wait(2)
                end
            end)
        else
            if permThread then task.cancel(permThread) end
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    if not isCurrentShrineGeneration() then return end
    
    if shrineSettings.autoBubble and not bubbleThread then
        bubbleEnabled = true
        bubbleNotified = false
        bubbleThread = task.spawn(bubbleLoop)
    end
    
    if shrineSettings.autoDreamer and not dreamerThread then
        dreamerEnabled = true
        dreamerNotified = false
        dreamerThread = task.spawn(dreamerLoop)
    end
    
    if shrineSettings.autoPermShrine then
        permEnabled = true
        permRerollNotified = false
        
        permThread = task.spawn(function()
            forceShrineUIVisible()
            task.wait(1)
            
            while permEnabled do
                local remaining = getPermShrineRemaining()
                local currentBuff = getPermShrineBuff()
                local currentXP = getPermShrineXP()
                
                if remaining > 0 then
                    if permRerollEnabled and currentBuff ~= permTargetBuff then
                        getgenv().ActivityStatus.current = "Rerolling for " .. permTargetBuff .. " (current: " .. currentBuff .. ")"
                        getgenv().ActivityStatus.trigger = true
                        
                        forceShrineUIVisible()
                        rerollPermShrine()
                        task.wait(3)
                        
                        local newBuff = getPermShrineBuff()
                        if newBuff == currentBuff then
                            if not permRerollNotified then
                                permRerollNotified = true
                                
                                local discordID = settings.activity and settings.activity.userId or ""
                                local pingMsg = ""
                                if discordID ~= "" then
                                    pingMsg = "<@" .. discordID .. "> "
                                end
                                
                                getgenv().ActivityStatus.current = pingMsg .. "Perm Shrine: Out of rerolls! Final buff: " .. currentBuff
                                getgenv().ActivityStatus.trigger = true
                            end
                            task.wait(30)
                        end
                    elseif currentBuff == permTargetBuff then
                        getgenv().ActivityStatus.current = "Perm Shrine got target buff: " .. currentBuff .. "!"
                        getgenv().ActivityStatus.trigger = true
                        
                        task.wait(math.min(remaining + 5, 300))
                        permRerollNotified = false
                    else
                        task.wait(math.min(remaining + 5, 300))
                    end
                else
                    getgenv().ActivityStatus.current = "Perm Shrine: Starting new cycle"
                    getgenv().ActivityStatus.trigger = true
                    
                    forceShrineUIVisible()
                    task.wait(1)
                    
                    local xp = getPermShrineXP()
                    if xp < 1000000 then
                        getgenv().ActivityStatus.current = "Donating " .. permSelectedPotion .. " to Perm Shrine"
                        getgenv().ActivityStatus.trigger = true
                        
                        donatePermShrine(permSelectedPotion)
                        task.wait(3)
                    end
                    
                    getgenv().ActivityStatus.current = "Claiming Perm Shrine for " .. permSelectedEgg
                    getgenv().ActivityStatus.trigger = true
                    
                    forceShrineUIVisible()
                    task.wait(1)
                    claimPermShrineBuff(permSelectedEgg)
                    task.wait(5)
                    
                    permRerollNotified = false
                end
                
                task.wait(2)
            end
        end)
    end
end)

print("[Shrine] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Shrine.Lua")
        else warn("[Hub] Failed: Shrine.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Quest.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- QUEST TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local QuestTab = Window:Tab({ Title = "Quest", Icon = "scroll-text" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Pets = require(ReplicatedStorage.Shared.Data.Pets)
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)
local constants = require(ReplicatedStorage.Shared.Constants)
local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent
local HttpService = game:GetService("HttpService")

local request = http_request or request or (syn and syn.request)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.quest then settings.quest = {} end
local questSettings = settings.quest

-- ======================================
-- NOTES
-- ======================================
QuestTab:Section({ Title = "Notes" })

QuestTab:Paragraph({
    Title = "Note #1",
    Desc = "Please make sure you have 1 Pearl and 1 Ticket currency pet in your hatching team to make it easier.",
})

QuestTab:Paragraph({
    Title = "Note #2",
    Desc = "Make sure you have Wooden Crate, Steel Crate, Golden Crate, Classic Crate, or Galaxy Crate. BUT if you don't have any of these it's okay - it will just skip the pearl collect quest and continue to next quest.",
})

-- ======================================
-- TELEPORT LOCATIONS
-- ======================================
local COIN_AREA = Vector3.new(36, 15971, 41)
local GEM_AREA = Vector3.new(2286, 3158, 842)
local TICKET_AREA = Vector3.new(9888, 20089, 242)
local SEVENSEAS_SPAWN = Vector3.new(-23663, 7, -80)


local originalRadius = constants.DefaultPickupRadius
local PEARL_CRATES = {"Wooden Crate", "Steel Crate", "Golden Crate", "Classic Crate", "Galaxy Crate"}

-- ======================================
-- SETTINGS
-- ======================================
local seasonRunning = false
local seasonThread = nil
local globalRunning = false
local globalThread = nil
local claimRunning = false
local claimThread = nil
local HATCH_AMOUNT = questSettings.hatchAmount or 12
local COIN_CAP = 5000000000000
local skippedQuests = {}

-- Incentive claimer
local incentiveClaimRunning = false
local incentiveClaimThread = nil

-- ======================================
-- FUNCTIONS
-- ======================================
local function getRoot()
    local char = player.Character
    if char then return char:FindFirstChild("HumanoidRootPart") end
end

local function teleportTo(pos)
    local root = getRoot()
    if root then
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    end
end

local function savePosition()
    local root = getRoot()
    return root and root.Position or nil
end

local function restorePosition(pos)
    if pos then
        local root = getRoot()
        if root then
            root.CFrame = CFrame.new(pos)
        end
    end
end

local function getSellPosition()
    local overworld = workspace.Worlds["The Overworld"]
    if overworld then
        local sell = overworld:FindFirstChild("Sell")
        if sell then
            local ring = sell:FindFirstChild("Ring")
            if ring then
                return ring.Position
            end
        end
    end
    return Vector3.new(77, 6, -113)
end

local function getActiveQuests(filter)
    local data = LocalData:Get()
    local quests = {}
    if data and data.Quests then
        for _, quest in pairs(data.Quests) do
            if not quest.Claimed then
                local name = quest.Id or ""
                if name:find(filter) and not name:find("bubble") then
                    local task = quest.Tasks and quest.Tasks[1]
                    if task then
                        table.insert(quests, {
                            id = quest.Id,
                            type = task.Type,
                            amount = task.Amount or 0,
                            rarity = task.Rarity,
                            egg = task.Egg,
                            currency = task.Currency or (task.Item and task.Item.Currency),
                        })
                    end
                end
            end
        end
    end
    return quests
end

local function getAvailableCrate()
    local data = LocalData:Get()
    if data and data.Powerups then
        for _, crateName in ipairs(PEARL_CRATES) do
            local amount = data.Powerups[crateName] or 0
            if amount > 0 then
                return crateName, amount
            end
        end
    end
    return nil, 0
end

local function teleportToQuestEgg(name)
    for attempt = 1, 20 do
        if EggScanner.Teleport(name) then return true end
        task.wait(0.5)
    end
    warn("[Quest] No exact egg location found: " .. tostring(name))
    return false
end

local function completeQuest(quest)
    getgenv().questActive = true
    
    if quest.type == "Bubbles" then
        getgenv().questEgg = nil
        local prevPos = savePosition()
        local sellPos = getSellPosition()
        local root = getRoot()
        if root then root.CFrame = CFrame.new(sellPos) end
        task.wait(0.5)
        while true do
            pcall(function() Remote:FireServer("BlowBubble") end)
            task.wait(0.01)
            local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
            local stillActive = false
            for _, q in ipairs(newQuests) do
                if q.id == quest.id then stillActive = true; break end
            end
            if not stillActive then break end
        end
        restorePosition(prevPos)
        
    elseif quest.type == "Hatch" then
        if quest.egg then
            local eggName = quest.egg
            getgenv().questEgg = eggName
            local prevPos = savePosition()
            if not teleportToQuestEgg(eggName) then
                restorePosition(prevPos)
                getgenv().questActive = false
                getgenv().questEgg = nil
                return
            end
            task.wait(0.5)
            while true do
                pcall(function() Remote:InvokeServer("HatchEgg", eggName, HATCH_AMOUNT) end)
                task.wait(1)
                local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                local stillActive = false
                for _, q in ipairs(newQuests) do
                    if q.id == quest.id then stillActive = true; break end
                end
                if not stillActive then break end
            end
            restorePosition(prevPos)
        elseif quest.rarity then
            getgenv().questEgg = "Spikey Egg"
            local prevPos = savePosition()
            if not teleportToQuestEgg("Spikey Egg") then
                restorePosition(prevPos)
                getgenv().questActive = false
                getgenv().questEgg = nil
                return
            end
            task.wait(0.5)
            while true do
                pcall(function() Remote:InvokeServer("HatchEgg", "Spikey Egg", HATCH_AMOUNT) end)
                task.wait(1)
                local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                local stillActive = false
                for _, q in ipairs(newQuests) do
                    if q.id == quest.id then stillActive = true; break end
                end
                if not stillActive then break end
            end
            restorePosition(prevPos)
        else
            getgenv().questActive = false
            getgenv().questEgg = nil
            task.wait(5)
        end
        
    elseif quest.type == "Collect" then
        local curr = quest.currency or ""
        
        if curr:lower():find("pearl") then
            local crateName, crateAmount = getAvailableCrate()
            
            if crateName and crateAmount > 0 then
                getgenv().questEgg = nil
                local prevPos = savePosition()
                teleportTo(SEVENSEAS_SPAWN)
                task.wait(0.5)
                
                local VIM = game:GetService("VirtualInputManager")
                
                while true do
                    crateName, crateAmount = getAvailableCrate()
                    if not crateName then break end
                    
                    local openAmount = math.min(crateAmount, 10)
                    pcall(function() RE:FireServer("UseGift", crateName, openAmount) end)
                    
                    for i = 1, openAmount do
                        VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                        VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                        task.wait(0.02)
                    end
                    
                    task.wait(0.5)
                    
                    local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                    local stillActive = false
                    for _, q in ipairs(newQuests) do
                        if q.id == quest.id then stillActive = true; break end
                    end
                    if not stillActive then break end
                end
                
                restorePosition(prevPos)
            else
                skippedQuests[quest.id] = true
                getgenv().questActive = false
                getgenv().questEgg = nil
                task.wait(1)
                return
            end
            
        elseif curr:lower():find("gem") then
            getgenv().questEgg = nil
            local prevPos = savePosition()
            
            constants.DefaultPickupRadius = math.huge
            
            local orbThread = task.spawn(function()
                while getgenv().questActive do
                    pcall(function() Remote:FireServer("UseGoldenOrb") end)
                    task.wait(1)
                end
            end)
            
            local shopThread = task.spawn(function()
                while getgenv().questActive do
                    local shops = {"shadow-shop", "alien-shop", "shard-shop", "dice-shop"}
                    for _, shop in ipairs(shops) do
                        for item = 1, 3 do
                            pcall(function() RE:FireServer("BuyShopItem", shop, item, true) end)
                        end
                    end
                    task.wait(0.8)
                end
            end)
            
            teleportTo(GEM_AREA)
            
            while true do
                task.wait(3)
                local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                local stillActive = false
                for _, q in ipairs(newQuests) do
                    if q.id == quest.id then stillActive = true; break end
                end
                if not stillActive then break end
            end
            
            task.cancel(orbThread)
            task.cancel(shopThread)
            constants.DefaultPickupRadius = originalRadius
            restorePosition(prevPos)
            
        elseif curr:lower():find("ticket") then
            getgenv().questEgg = nil
            local prevPos = savePosition()
            constants.DefaultPickupRadius = math.huge
            
            local orbThread = task.spawn(function()
                while getgenv().questActive do
                    pcall(function() Remote:FireServer("UseGoldenOrb") end)
                    task.wait(1)
                end
            end)
            
            teleportTo(TICKET_AREA)
            
            while true do
                task.wait(3)
                local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                local stillActive = false
                for _, q in ipairs(newQuests) do
                    if q.id == quest.id then stillActive = true; break end
                end
                if not stillActive then break end
            end
            
            task.cancel(orbThread)
            constants.DefaultPickupRadius = originalRadius
            restorePosition(prevPos)
            
        else
            getgenv().questEgg = nil
            local prevPos = savePosition()
            
            constants.DefaultPickupRadius = math.huge
            
            local orbThread = task.spawn(function()
                while getgenv().questActive do
                    pcall(function() Remote:FireServer("UseGoldenOrb") end)
                    task.wait(1)
                end
            end)
            
            teleportTo(COIN_AREA)
            
            while true do
                local data = LocalData:Get()
                local coins = data and data.Coins or 0
                if coins >= COIN_CAP then
                    if teleportToQuestEgg("Rainbow Egg") then
                        task.wait(0.5)
                        for i = 1, 3 do
                            pcall(function() Remote:FireServer("HatchEgg", "Rainbow Egg", 12) end)
                            task.wait(1)
                        end
                    end
                    teleportTo(COIN_AREA)
                    task.wait(0.5)
                end
                task.wait(3)
                local newQuests = getActiveQuests(quest.id:match("^(.-)%d+$") or "")
                local stillActive = false
                for _, q in ipairs(newQuests) do
                    if q.id == quest.id then stillActive = true; break end
                end
                if not stillActive then break end
            end
            
            task.cancel(orbThread)
            constants.DefaultPickupRadius = originalRadius
            restorePosition(prevPos)
        end
    end
    
    getgenv().questActive = false
    getgenv().questEgg = nil
end

local function questLoop(filter)
    return function()
        while true do
            local quests = getActiveQuests(filter)
            if #quests == 0 then
                skippedQuests = {}
                getgenv().questActive = false
                getgenv().questEgg = nil
                task.wait(10)
                continue
            end
            
            local questToDo = nil
            for _, q in ipairs(quests) do
                local curr = q.currency or ""
                if q.type == "Hatch" and not q.egg and not q.rarity then
                elseif q.type == "Collect" and curr:lower():find("pearl") then
                    if not skippedQuests[q.id] then
                        questToDo = q
                        break
                    end
                else
                    questToDo = q
                    break
                end
            end
            
            if questToDo then
                getgenv().ActivityStatus.current = "Doing Season Pass now..."
                getgenv().ActivityStatus.trigger = true
                completeQuest(questToDo)
                getgenv().ActivityStatus.current = "Season Pass done!"
                getgenv().ActivityStatus.trigger = true
            else
                getgenv().questActive = false
                getgenv().questEgg = nil
                task.wait(30)
            end
        end
    end
end

-- ======================================
-- SEASON CLAIM FUNCTIONS
-- ======================================
local function getPetTrueRarity(petName)
    local info = Pets[petName]
    if not info then return nil end
    if info.Void then return "Void"
    elseif info.Infinity then return "Infinity"
    elseif info.Celestial then return "Celestial"
    end
    return nil
end

local function checkSeasonPremiumPet()
    local data = LocalData:Get()
    if not data or not data.Season then return nil end
    
    if data.Season.Premium then
        return nil
    end
    
    local currentLevel = data.Season.Level
    
    if data.Season.InfinityTiers then
        for _, tier in ipairs(data.Season.InfinityTiers) do
            if tier.Tier == currentLevel and tier.Premium and tier.Premium.Type == "Pet" then
                local rarity = getPetTrueRarity(tier.Premium.Name)
                if rarity then
                    return {
                        name = tier.Premium.Name,
                        rarity = rarity,
                        xl = tier.Premium.XL,
                        tier = tier.Tier,
                    }
                end
            end
        end
    end
    
    return nil
end

local function sendSeasonPremiumWebhook(premiumPet)
    local webhookURL = settings.activity and settings.activity.webhookURL or ""
    local discordID = settings.activity and settings.activity.userId or ""
    
    if webhookURL == "" then return end
    if not request then return end
    
    discordID = tostring(discordID):gsub("%s+", "")
    
    local rarityText = premiumPet.rarity
    if premiumPet.xl then rarityText = rarityText .. " XL" end
    
    local pingMsg = ""
    if discordID ~= "" then
        pingMsg = "<@" .. discordID .. "> "
    end
    
    local payload = {
        content = pingMsg .. "STOP! Premium Season Pet Found!",
        allowed_mentions = { parse = { "users" } },
        embeds = {
            {
                title = "PREMIUM SEASON PET FOUND!",
                description = "**Auto Claim has STOPPED!**\n\n**Pet:** " .. premiumPet.name .. "\n**Rarity:** " .. rarityText .. "\n**Tier:** " .. premiumPet.tier .. "\n\nBuy the Premium Pass before claiming to get this pet!",
                color = 0xFF0000,
                footer = { text = "Afbq Hub * " .. os.date("%Y-%m-%d %H:%M:%S") }
            }
        }
    }
    
    pcall(function()
        request({
            Url = webhookURL,
            Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = HttpService:JSONEncode(payload)
        })
    end)
end

-- ======================================
-- INCENTIVE REWARD CLAIMER
-- ======================================
local function claimIncentiveRewards()
    local pg = player:FindFirstChild("PlayerGui")
    local sg = pg and pg:FindFirstChild("ScreenGui")
    local gi = sg and sg:FindFirstChild("GlobalIncentive")
    
    if not gi then return end
    
    -- Do NOT toggle gi.Visible — button signals work even when hidden
    
    -- Claim Rewards track (Score-based) - 15 tiers
    local scroller = gi.Frame
        and gi.Frame:FindFirstChild("Content")
        and gi.Frame.Content:FindFirstChild("Rewards")
        and gi.Frame.Content.Rewards:FindFirstChild("ScrollingFrame")
    
    if scroller then
        for _, segment in ipairs(scroller:GetChildren()) do
            if segment.Name:find("^Segment") then
                for _, reward in ipairs(segment:GetChildren()) do
                    if reward.Name:find("^Reward") then
                        local claimBtn = reward:FindFirstChild("Cover")
                            and reward.Cover:FindFirstChild("Claim")
                            and reward.Cover.Claim:FindFirstChild("Button")
                        if claimBtn and claimBtn:IsA("ImageButton") then
                            pcall(function() firesignal(claimBtn.Activated) end)
                            task.wait(0.6)
                        end
                    end
                end
            end
        end
    end
    
    -- Claim Global track (Bubble-based) - 13 tiers
    local globalContent = gi:FindFirstChild("Global")
        and gi.Global:FindFirstChild("List")
        and gi.Global.List:FindFirstChild("Content")
        and gi.Global.List.Content:FindFirstChild("Rewards")
    
    if globalContent then
        for _, item in ipairs(globalContent:GetChildren()) do
            if item.Name == "Template" then
                local claimBtn = item:FindFirstChild("Claim")
                    and item.Claim:FindFirstChild("Button")
                if claimBtn and claimBtn:IsA("ImageButton") then
                    pcall(function() firesignal(claimBtn.Activated) end)
                    task.wait(0.6)
                end
            end
        end
    end
end

local function startIncentiveClaimer()
    if incentiveClaimThread then return end
    incentiveClaimRunning = true
    
    incentiveClaimThread = task.spawn(function()
        while incentiveClaimRunning do
            pcall(function() claimIncentiveRewards() end)
            task.wait(60)
        end
    end)
end

local function stopIncentiveClaimer()
    incentiveClaimRunning = false
    if incentiveClaimThread then
        task.cancel(incentiveClaimThread)
        incentiveClaimThread = nil
    end
end

-- ======================================
-- UI - SEASON PASS
-- ======================================
QuestTab:Section({ Title = "Season Pass" })

QuestTab:Input({
    Title = "Hatch Amount",
    Value = tostring(HATCH_AMOUNT),
    Placeholder = "12",
    Callback = function(v)
        local n = tonumber(v)
        if n then
            HATCH_AMOUNT = n
            questSettings.hatchAmount = n
            getgenv().HubSettings.quest = questSettings
            saveHubSettings()
        end
    end,
})

QuestTab:Toggle({
    Title = "Auto Season Quests",
    Desc = "Completes season quests automatically",
    Value = questSettings.autoSeason or false,
    Callback = function(v)
        seasonRunning = v
        questSettings.autoSeason = v
        getgenv().HubSettings.quest = questSettings
        saveHubSettings()
        if v then
            seasonThread = task.spawn(questLoop("challenge"))
        else
            if seasonThread then task.cancel(seasonThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
            constants.DefaultPickupRadius = originalRadius
        end
    end,
})

QuestTab:Paragraph({
    Title = "Auto Claim Season Pass Info",
    Desc = "Will STOP if there's a Celestial/Infinity/Void pet on Premium side! (Only works if you DON'T have Premium Pass)",
})

local seasonStatusParagraph = QuestTab:Paragraph({
    Title = "Season Auto Claim",
    Desc = "OFF",
})

QuestTab:Toggle({
    Title = "Auto Claim Season Pass",
    Desc = "Claims season rewards automatically",
    Value = claimRunning,
    Callback = function(v)
        claimRunning = v
        if v then
            pcall(function()
                seasonStatusParagraph:SetDesc("ON")
            end)
            
            claimThread = task.spawn(function()
                while claimRunning do
                    local playerGui = player:FindFirstChild("PlayerGui")
                    local screenGui = playerGui and playerGui:FindFirstChild("ScreenGui")
                    local seasonUI = screenGui and screenGui:FindFirstChild("Season")
                    if seasonUI and seasonUI.Visible then
                        seasonUI.Visible = false
                        task.wait(1.5)
                    end
                    
                    local premiumPet = checkSeasonPremiumPet()
                    
                    if premiumPet then
                        claimRunning = false
                        
                        local rarityText = premiumPet.rarity
                        if premiumPet.xl then rarityText = rarityText .. " XL" end
                        
                        getgenv().ActivityStatus.current = "Season Premium Pet: " .. premiumPet.name .. " [" .. rarityText .. "]!"
                        getgenv().ActivityStatus.trigger = true
                        
                        pcall(function()
                            seasonStatusParagraph:SetTitle("STOPPED")
                            seasonStatusParagraph:SetDesc(premiumPet.name .. " [" .. rarityText .. "] at Tier " .. premiumPet.tier)
                        end)
                        
                        sendSeasonPremiumWebhook(premiumPet)
                        break
                    end
                    
                    pcall(function() RE:FireServer("ClaimSeason") end)
                    task.wait(5)
                end
            end)
        else
            if claimThread then task.cancel(claimThread) end
            pcall(function()
                seasonStatusParagraph:SetTitle("Season Auto Claim")
                seasonStatusParagraph:SetDesc("OFF")
            end)
        end
    end,
})

-- ======================================
-- UI - GLOBAL INCENTIVE
-- ======================================
QuestTab:Section({ Title = "Global Incentive" })

QuestTab:Toggle({
    Title = "Auto Global Incentive",
    Desc = "Completes global incentive quests automatically",
    Value = questSettings.autoGlobal or false,
    Callback = function(v)
        globalRunning = v
        questSettings.autoGlobal = v
        getgenv().HubSettings.quest = questSettings
        saveHubSettings()
        if v then
            globalThread = task.spawn(function()
                while globalRunning do
                    local quests = getActiveQuests("global")
                    if #quests == 0 then
                        pcall(function() Remote:FireServer("ClaimGlobalIncentiveQuest") end)
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                        task.wait(60)
                    else
                        local questToDo = nil
                        for _, q in ipairs(quests) do
                            local curr = q.currency or ""
                            if q.type == "Collect" and curr:lower():find("pearl") then
                                if not skippedQuests[q.id] then
                                    questToDo = q
                                    break
                                end
                            elseif q.type == "Hatch" and not q.egg and not q.rarity then
                            else
                                questToDo = q
                                break
                            end
                        end
                        if questToDo then
                            getgenv().ActivityStatus.current = "Doing Global Incentive..."
                            getgenv().ActivityStatus.trigger = true
                            completeQuest(questToDo)
                            getgenv().ActivityStatus.current = "Global Incentive done!"
                            getgenv().ActivityStatus.trigger = true
                        else
                            getgenv().questActive = false
                            getgenv().questEgg = nil
                            task.wait(30)
                        end
                    end
                end
            end)
        else
            if globalThread then task.cancel(globalThread) end
            getgenv().questActive = false
            getgenv().questEgg = nil
            constants.DefaultPickupRadius = originalRadius
        end
    end,
})

QuestTab:Paragraph({
    Title = "Auto Claim Incentive Rewards Info",
    Desc = "Auto claims unlocked tiers on BOTH tracks (Score + Bubbles) every 60s. Works even if the event UI is hidden.",
})

QuestTab:Toggle({
    Title = "Auto Claim Incentive Rewards",
    Desc = "Loops every 60s - claims all currently unlocked tiers on both tracks",
    Value = questSettings.autoClaimIncentive or false,
    Callback = function(v)
        questSettings.autoClaimIncentive = v
        getgenv().HubSettings.quest = questSettings
        saveHubSettings()
        if v then
            startIncentiveClaimer()
        else
            stopIncentiveClaimer()
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLES
-- ======================================
task.spawn(function()
    task.wait(1.5)
    
    if questSettings.autoSeason then
        seasonRunning = true
        seasonThread = task.spawn(questLoop("challenge"))
    end
    
    if questSettings.autoGlobal then
        globalRunning = true
        globalThread = task.spawn(function()
            while globalRunning do
                local quests = getActiveQuests("global")
                if #quests == 0 then
                    pcall(function() Remote:FireServer("ClaimGlobalIncentiveQuest") end)
                    getgenv().questActive = false
                    getgenv().questEgg = nil
                    task.wait(60)
                else
                    local questToDo = nil
                    for _, q in ipairs(quests) do
                        local curr = q.currency or ""
                        if q.type == "Collect" and curr:lower():find("pearl") then
                            if not skippedQuests[q.id] then
                                questToDo = q
                                break
                            end
                        elseif q.type == "Hatch" and not q.egg and not q.rarity then
                        else
                            questToDo = q
                            break
                        end
                    end
                    if questToDo then
                        getgenv().ActivityStatus.current = "Doing Global Incentive..."
                        getgenv().ActivityStatus.trigger = true
                        completeQuest(questToDo)
                        getgenv().ActivityStatus.current = "Global Incentive done!"
                        getgenv().ActivityStatus.trigger = true
                    else
                        getgenv().questActive = false
                        getgenv().questEgg = nil
                        task.wait(30)
                    end
                end
            end
        end)
    end
    
    if questSettings.autoClaimIncentive then
        startIncentiveClaimer()
    end
end)

print("[Quest] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Quest.Lua")
        else warn("[Hub] Failed: Quest.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Diceboard.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- DICE BOARD TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local DiceBoardTab = Window:Tab({ Title = "Dice Board", Icon = "dice-5" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local Board = require(ReplicatedStorage.Client.Gui.Frames.Board)

-- ======================================
-- LOAD SAVED SETTINGS
-- ======================================
local settings = getgenv().HubSettings or {}
if not settings.diceboard then settings.diceboard = {} end
local diceSettings = settings.diceboard

-- ======================================
-- TILE TYPES
-- ======================================
local TILE_TYPES = {
    ["Chance"] = {5,13,25,29,32,36,39,40,44,50,53,55,60,61,62,72,76,78,79,83},
    ["Dice-Key"] = {19,21,34,47,80},
    ["Dice"] = {4,12,16,41,42,54,59},
    ["Giant-Dice"] = {69},
    ["Golden-Dice"] = {10,20,26,28,45,49,75,86},
    ["Infinity-Elixir"] = {17,64},
    ["Special-Egg"] = {27,57,63,71,82},
    ["Super-Ticket"] = {8,11,18,52,65,66},
    ["Basic"] = {1,6,7,9,14,15,22,23,24,30,31,35,37,48,51,56,58,67,68,70,73,74,81,84,85,87},
}

local targetTile = diceSettings.targetTile or "Chance"
local running = false
local thread = nil

-- ======================================
-- FUNCTIONS
-- ======================================
local function getNode()
    for name, piece in pairs(Board.Pieces) do
        if name == player.Name then
            local raw = piece.Node.Part
            if typeof(raw) == "number" then return raw
            elseif typeof(raw) == "string" then return tonumber(raw)
            elseif typeof(raw) == "Instance" then return tonumber(raw.Name)
            end
        end
    end
    return nil
end

local function getClosest(current, list)
    local closest = nil
    local dist = math.huge
    for _, num in ipairs(list) do
        local d = (num >= current) and (num - current) or (88 - current + num)
        if d < dist then
            dist = d
            closest = num
        end
    end
    return closest, dist
end

local function hasGoldenDice()
    if getgenv().remainingItems and getgenv().remainingItems["Golden Dice"] then
        return getgenv().remainingItems["Golden Dice"] > 0
    end
    return false
end

local function getBoardHUD()
    local ok, playerGui = pcall(function() return player.PlayerGui end)
    if not ok then return nil end
    local screenGui = playerGui:FindFirstChild("ScreenGui")
    if not screenGui then return nil end
    return screenGui:FindFirstChild("BoardHUD")
end

local function selectDice(diceName)
    local hud = getBoardHUD()
    if not hud then return false end
    local diceFrame = hud.Dice.Inventory:FindFirstChild(diceName)
    if not diceFrame then return false end
    local button = diceFrame:FindFirstChild("Button")
    if not button then return false end
    firesignal(button.Activated)
    return true
end

local function pressRoll()
    local hud = getBoardHUD()
    if not hud then return false end
    local rollButton = hud.Dice.Actions.Roll.Button
    if not rollButton then return false end
    firesignal(rollButton.Activated)
    return true
end

local function waitForNodeChange(oldNode, timeout)
    local elapsed = 0
    while elapsed < timeout do
        task.wait(0.3)
        elapsed = elapsed + 0.3
        local current = getNode()
        if current and current ~= oldNode then return current end
    end
    return getNode()
end

local function loop()
    while running do
        local node = getNode()
        if not node then
            task.wait(2)
            continue
        end

        local target, dist = getClosest(node, TILE_TYPES[targetTile])
        local goldenAvailable = hasGoldenDice()
        local diceName = "Dice"
        local waitTime = 2.5

        if goldenAvailable and dist <= 2 then
            diceName = "Golden Dice"
            waitTime = 1.5
        elseif dist >= 10 then
            diceName = "Giant Dice"
            waitTime = 4.5
        else
            diceName = "Dice"
            waitTime = 2.5
        end

        local selected = selectDice(diceName)
        if not selected then
            diceName = "Dice"
            waitTime = 2.5
            selectDice("Dice")
        end

        task.wait(0.3)
        pressRoll()
        waitForNodeChange(node, waitTime + 2)
        task.wait(1)
    end
end

-- ======================================
-- AUTO-START LOGIC
-- ======================================
local function startDiceLoop()
    if running then return end
    running = true
    if not getBoardHUD() then
        running = false
        return
    end
    thread = task.spawn(loop)
end

local function stopDiceLoop()
    running = false
    if thread then 
        task.cancel(thread)
        thread = nil
    end
end

-- ======================================
-- UI
-- ======================================
DiceBoardTab:Section({ Title = "Settings" })

DiceBoardTab:Dropdown({
    Title = "Target Tile",
    Values = {
        "Chance", "Dice-Key", "Dice", "Giant-Dice", "Golden-Dice",
        "Infinity-Elixir", "Special-Egg", "Super-Ticket", "Basic"
    },
    Value = targetTile,
    Callback = function(v)
        targetTile = v
        diceSettings.targetTile = v
        getgenv().HubSettings.diceboard = diceSettings
        saveHubSettings()
    end,
})

DiceBoardTab:Toggle({
    Title = "Auto Dice Board",
    Desc = "Automatically rolls dice to reach the target tile",
    Value = diceSettings.autoDice or false,
    Callback = function(v)
        diceSettings.autoDice = v
        getgenv().HubSettings.diceboard = diceSettings
        saveHubSettings()
        if v then
            startDiceLoop()
        else
            stopDiceLoop()
        end
    end,
})

-- ======================================
-- AUTO-START SAVED TOGGLE
-- ======================================
task.spawn(function()
    task.wait(1)
    if diceSettings.autoDice then
        startDiceLoop()
    end
end)

print("[Dice Board] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Diceboard.Lua")
        else warn("[Hub] Failed: Diceboard.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Trade.lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- TRADE TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local TradeTab = Window:Tab({ Title = "Trade", Icon = "arrow-left-right" })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local Remote = require(ReplicatedStorage.Shared.Framework.Network.Remote)

-- ======================================
-- SETTINGS
-- ======================================
local targetPlayerInput = nil
local targetPlayer = ""
local sendRunning = false
local sendThread = nil
local acceptRunning = false
local acceptThread = nil
local confirmRunning = false
local confirmThread = nil
local movePetRunning = false
local movePetThread = nil

-- ======================================
-- FUNCTIONS
-- ======================================
local function findPlayer(name)
    if name == "" then return nil end
    
    local exact = Players:FindFirstChild(name)
    if exact then return exact end
    
    local lowerName = name:lower()
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Name:lower() == lowerName then
            return p
        end
    end
    
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Name:lower():find(lowerName) then
            return p
        end
    end
    
    return nil
end

local function getTargetPlayerName()
    if targetPlayer ~= "" then return targetPlayer end
    return targetPlayer
end

-- ======================================
-- UI
-- ======================================
TradeTab:Section({ Title = "Trade" })

TradeTab:Paragraph({
    Title = "Info",
    Desc = "Only 1 player can be input, and send/accept trade only works with the player name you input.",
})

TradeTab:Input({
    Title = "Target Player Name",
    Value = "",
    Placeholder = "PlayerName123",
    Callback = function(v)
        targetPlayer = v
    end,
})

TradeTab:Toggle({
    Title = "Send Trade",
    Desc = "Sends trade request to target player",
    Value = false,
    Callback = function(v)
        sendRunning = v
        if v then
            sendThread = task.spawn(function()
                while sendRunning do
                    local name = getTargetPlayerName()
                    local target = findPlayer(name)
                    if target then
                        pcall(function()
                            Remote:FireServer("TradeRequest", target)
                        end)
                        print("[Trade] Sent request to " .. target.Name)
                    else
                        print("[Trade] Player not found: '" .. name .. "'")
                    end
                    task.wait(0.5)
                end
            end)
        else
            if sendThread then task.cancel(sendThread) end
        end
    end,
})

TradeTab:Toggle({
    Title = "Accept Trade",
    Desc = "Accepts trade request from target player",
    Value = false,
    Callback = function(v)
        acceptRunning = v
        if v then
            acceptThread = task.spawn(function()
                while acceptRunning do
                    local name = getTargetPlayerName()
                    local target = findPlayer(name)
                    if target then
                        pcall(function()
                            Remote:FireServer("TradeAcceptRequest", target)
                        end)
                        print("[Trade] Accepted request from " .. target.Name)
                    else
                        print("[Trade] Player not found: '" .. name .. "'")
                    end
                    task.wait(1)
                end
            end)
        else
            if acceptThread then task.cancel(acceptThread) end
        end
    end,
})

TradeTab:Toggle({
    Title = "Accept And Confirm",
    Desc = "Accepts and confirms trade automatically",
    Value = false,
    Callback = function(v)
        confirmRunning = v
        if v then
            confirmThread = task.spawn(function()
                while confirmRunning do
                    while movePetRunning do
                        task.wait(0.5)
                    end
                    pcall(function()
                        Remote:FireServer("TradeAccept")
                    end)
                    task.wait(0.3)
                    pcall(function()
                        Remote:FireServer("TradeConfirm")
                    end)
                    task.wait(0.3)
                end
            end)
        else
            if confirmThread then task.cancel(confirmThread) end
        end
    end,
})

TradeTab:Section({ Title = "Auto Move Pet" })

TradeTab:Paragraph({
    Title = "Auto Move Pet",
    Desc = "Adds all pets from your inventory to the trade (12 max).",
})

TradeTab:Toggle({
    Title = "Auto Move Pet",
    Value = false,
    Callback = function(v)
        movePetRunning = v
        if v then
            movePetThread = task.spawn(function()
                while movePetRunning do
                    pcall(function()
                        Remote:FireServer("TradeAccept")
                    end)
                    task.wait(1)
                    
                    local data = LocalData:Get()
                    local added = 0
                    local petNames = {}
                    if data and data.Pets then
                        for _, pet in pairs(data.Pets) do
                            if not pet.Locked and added < 12 then
                                pcall(function()
                                    Remote:FireServer("TradeAddPet", pet.Id .. ":0")
                                end)
                                table.insert(petNames, pet.Name)
                                added = added + 1
                                task.wait(0.15)
                            end
                            if added >= 12 then break end
                        end
                    end
                    
                    if #petNames > 0 then
                        getgenv().ActivityStatus.current = "Auto moving pets to trade: " .. table.concat(petNames, ", ")
                        getgenv().ActivityStatus.trigger = true
                    end
                    
                    task.wait(0.5)
                    pcall(function()
                        Remote:FireServer("TradeConfirm")
                    end)
                    
                    task.wait(3)
                end
            end)
        else
            if movePetThread then task.cancel(movePetThread) end
        end
    end,
})

print("[Trade] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Trade.lua")
        else warn("[Hub] Failed: Trade.lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Teleport.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- TELEPORT TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local TeleportTab = Window:Tab({ Title = "Teleport", Icon = "map-pin" })

local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- ======================================
-- TELEPORT LOCATIONS
-- ======================================
local OVERWORLD = {
    ["Spawn"] = Vector3.new(-1, 9, -22),
    ["Floating Island"] = Vector3.new(-16, 423, 143),
    ["Outer Space"] = Vector3.new(41, 2663, -7),
    ["Twilight"] = Vector3.new(-78, 6862, 88),
    ["The Void"] = Vector3.new(16, 10145, 151),
    ["Zen"] = Vector3.new(36, 15971, 41),
}

local MINIGAME = {
    ["Spawn"] = Vector3.new(9981, 26, 172),
    ["Dice Island"] = Vector3.new(9900, 2907, 208),
    ["Minecart Forest"] = Vector3.new(9882, 7682, 203),
    ["Robot Factory"] = Vector3.new(9887, 13409, 227),
    ["Hyperwave Island"] = Vector3.new(9885, 20089, 226),
}

local SEVENSEAS = {
    ["Spawn"] = Vector3.new(-23663, 7, -80),
    ["Blizzard Hill"] = Vector3.new(-21426, 6, -100923),
    ["Poison Jungle"] = Vector3.new(-19332, 6, 18763),
    ["Infernite Volcano"] = Vector3.new(-17253, 10, -20407),
    ["Lost Atlantis"] = Vector3.new(-13947, 8, -20432),
    ["Dream Island"] = Vector3.new(-21818, 7, -20524),
    ["Classic Island"] = Vector3.new(-41526, 8, -20509),
}

local SHADOW_REALM = Vector3.new(2335, 3158, 949)

-- ======================================
-- SETTINGS
-- ======================================
local unlockRunning = false
local unlockThread = nil

local overworldSelected = "Spawn"
local overworldRunning = false
local overworldThread = nil

local minigameSelected = "Spawn"
local minigameRunning = false
local minigameThread = nil

local sevenseasSelected = "Spawn"
local sevenseasRunning = false
local sevenseasThread = nil

-- ======================================
-- FUNCTIONS
-- ======================================
local function getRoot()
    local char = player.Character
    if char then return char:FindFirstChild("HumanoidRootPart") end
end

local function teleportTo(pos)
    local root = getRoot()
    if root then
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    end
end

-- ======================================
-- UI - AUTO UNLOCK
-- ======================================
TeleportTab:Section({ Title = "Auto Unlock" })

TeleportTab:Toggle({
    Title = "Auto Unlock All Islands",
    Desc = "Teleport to every island in order",
    Value = false,
    Callback = function(v)
        unlockRunning = v
        if v then
            unlockThread = task.spawn(function()
                while unlockRunning do
                    for name, pos in pairs(OVERWORLD) do
                        if not unlockRunning then break end
                        getgenv().ActivityStatus.current = "Teleported to " .. name .. " (Overworld)"
                        getgenv().ActivityStatus.trigger = true
                        teleportTo(pos)
                        task.wait(1.5)
                    end
                    for name, pos in pairs(MINIGAME) do
                        if not unlockRunning then break end
                        getgenv().ActivityStatus.current = "Teleported to " .. name .. " (Minigame Paradise)"
                        getgenv().ActivityStatus.trigger = true
                        teleportTo(pos)
                        task.wait(1.5)
                    end
                    for name, pos in pairs(SEVENSEAS) do
                        if not unlockRunning then break end
                        getgenv().ActivityStatus.current = "Teleported to " .. name .. " (Seven Seas)"
                        getgenv().ActivityStatus.trigger = true
                        teleportTo(pos)
                        task.wait(1.5)
                    end
                    task.wait(2)
                end
            end)
        else
            if unlockThread then task.cancel(unlockThread) end
        end
    end
})

TeleportTab:Button({
    Title = "Teleport to Shadow Realm (Unlock)",
    Desc = "Unlock Shadow Realm",
    Callback = function()
        getgenv().ActivityStatus.current = "Teleported to Shadow Realm"
        getgenv().ActivityStatus.trigger = true
        teleportTo(SHADOW_REALM)
    end
})

-- ======================================
-- UI - TELEPORT
-- ======================================
TeleportTab:Section({ Title = "Teleport" })

-- Overworld
local overworldOptions = {}
for name, _ in pairs(OVERWORLD) do
    table.insert(overworldOptions, name)
end
table.sort(overworldOptions)

TeleportTab:Dropdown({
    Title = "The Overworld",
    Values = overworldOptions,
    Value = overworldSelected,
    Callback = function(v)
        overworldSelected = v
    end
})

TeleportTab:Toggle({
    Title = "Auto Teleport Overworld",
    Value = false,
    Callback = function(v)
        overworldRunning = v
        if v then
            overworldThread = task.spawn(function()
                while overworldRunning do
                    getgenv().ActivityStatus.current = "Teleported to " .. overworldSelected .. " (Overworld)"
                    getgenv().ActivityStatus.trigger = true
                    teleportTo(OVERWORLD[overworldSelected])
                    task.wait(1.5)
                end
            end)
        else
            if overworldThread then task.cancel(overworldThread) end
        end
    end
})

-- Minigame
local minigameOptions = {}
for name, _ in pairs(MINIGAME) do
    table.insert(minigameOptions, name)
end
table.sort(minigameOptions)

TeleportTab:Dropdown({
    Title = "Minigame Paradise",
    Values = minigameOptions,
    Value = minigameSelected,
    Callback = function(v)
        minigameSelected = v
    end
})

TeleportTab:Toggle({
    Title = "Auto Teleport Minigame Paradise",
    Value = false,
    Callback = function(v)
        minigameRunning = v
        if v then
            minigameThread = task.spawn(function()
                while minigameRunning do
                    getgenv().ActivityStatus.current = "Teleported to " .. minigameSelected .. " (Minigame Paradise)"
                    getgenv().ActivityStatus.trigger = true
                    teleportTo(MINIGAME[minigameSelected])
                    task.wait(1.5)
                end
            end)
        else
            if minigameThread then task.cancel(minigameThread) end
        end
    end
})

-- Seven Seas
local sevenseasOptions = {}
for name, _ in pairs(SEVENSEAS) do
    table.insert(sevenseasOptions, name)
end
table.sort(sevenseasOptions)

TeleportTab:Dropdown({
    Title = "Seven Seas",
    Values = sevenseasOptions,
    Value = sevenseasSelected,
    Callback = function(v)
        sevenseasSelected = v
    end
})

TeleportTab:Toggle({
    Title = "Auto Teleport Seven Seas",
    Value = false,
    Callback = function(v)
        sevenseasRunning = v
        if v then
            sevenseasThread = task.spawn(function()
                while sevenseasRunning do
                    getgenv().ActivityStatus.current = "Teleported to " .. sevenseasSelected .. " (Seven Seas)"
                    getgenv().ActivityStatus.trigger = true
                    teleportTo(SEVENSEAS[sevenseasSelected])
                    task.wait(1.5)
                end
            end)
        else
            if sevenseasThread then task.cancel(sevenseasThread) end
        end
    end
})

TeleportTab:Button({
    Title = "Teleport to Shadow Realm",
    Desc = "Go to Shadow Realm",
    Callback = function()
        getgenv().ActivityStatus.current = "Teleported to Shadow Realm"
        getgenv().ActivityStatus.trigger = true
        teleportTo(SHADOW_REALM)
    end
})

print("[Teleport] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Teleport.Lua")
        else warn("[Hub] Failed: Teleport.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Other.Lua \ --
    do
        local ok, err = pcall(function()
-- ================================================
-- MISC / OTHER TAB (WINDUI VERSION)
-- ================================================
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local WindUI = getgenv().WindUI

local OtherTab = Window:Tab({ Title = "Misc", Icon = "settings" })

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RE = ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent
local Pets = require(ReplicatedStorage.Shared.Data.Pets)
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)

-- ======================================
-- STATS TRACKER
-- ======================================
local statsEnabled = false
local screenGui = nil
local frame = nil
local hatchedLabel = nil
local rateLabel = nil
local timeLabel = nil
local bestHatchLabel = nil

local startTime = 0
local startHatches = 0
local currentHatches = 0

local TRACKED_RARITIES = {"Secret", "Celestial", "Infinity", "Void"}
local seenPetIds = {}
local bestHatchReady = false
local bestHatchName = "None"
local bestHatchChance = math.huge
local bestHatchVariant = "Normal"
local bestHatchDisplay = "Best Hatch: None\nOdds: N/A"

local function getHatches()
    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        for _, stat in ipairs(leaderstats:GetChildren()) do
            if stat.Name:find("Hatches") then
                return tonumber(stat.Value) or 0
            end
        end
    end
    return 0
end

local function getChanceDisplay(chance)
    if chance >= 1 then return chance .. "%"
    elseif chance > 0 then
        local oneIn = 100 / chance
        if oneIn >= 1e9 then return "1/" .. string.format("%.0f", oneIn / 1e9) .. "B"
        elseif oneIn >= 1e6 then return "1/" .. string.format("%.1f", oneIn / 1e6) .. "M"
        elseif oneIn >= 1e3 then return "1/" .. string.format("%.1f", oneIn / 1e3) .. "K"
        else return "1/" .. string.format("%.0f", oneIn) end
    end
    return "Unknown"
end

local function checkForBestHatch()
    if not bestHatchReady then return end
    local data = LocalData:Get()
    if not data or not data.Pets then return end
    for _, pet in pairs(data.Pets) do
        if not seenPetIds[pet.Id] then
            seenPetIds[pet.Id] = true
            local info = Pets[pet.Name]
            if info and info.Rarity and info.Chance then
                local rarity = info.Rarity
                local isTracked = false
                for _, r in ipairs(TRACKED_RARITIES) do
                    if rarity:find(r) then isTracked = true; rarity = r; break end
                end
                if isTracked then
                    local chance = tonumber(info.Chance) or 0
                    if chance > 0 and chance < bestHatchChance then
                        bestHatchChance = chance
                        bestHatchName = pet.Name
                        if pet.Shiny and pet.Mythic then bestHatchVariant = "Shiny Mythic"
                        elseif pet.Shiny then bestHatchVariant = "Shiny"
                        elseif pet.Mythic then bestHatchVariant = "Mythic"
                        else bestHatchVariant = "Normal" end
                        local odds = getChanceDisplay(chance)
                        bestHatchDisplay = "Best Hatch: " .. bestHatchVariant .. " " .. bestHatchName .. "\nOdds: " .. odds
                        if bestHatchLabel then pcall(function() bestHatchLabel.Text = bestHatchDisplay end) end
                    end
                end
            end
        end
    end
end

local function updateStats()
    currentHatches = getHatches()
    local elapsed = os.clock() - startTime
    local minutes = elapsed / 60
    local hours = elapsed / 3600
    local hatchedSinceStart = currentHatches - startHatches
    local perMin = minutes > 0 and math.floor(hatchedSinceStart / minutes) or 0
    local perHour = hours > 0 and math.floor(hatchedSinceStart / hours) or 0
    local h = math.floor(elapsed / 3600)
    local m = math.floor((elapsed % 3600) / 60)
    local s = math.floor(elapsed % 60)
    local timeStr = string.format("%02d:%02d:%02d", h, m, s)
    if hatchedLabel then hatchedLabel.Text = "Hatched: " .. hatchedSinceStart end
    if rateLabel then rateLabel.Text = "Rate: " .. perMin .. "/min | " .. perHour .. "/hr" end
    if timeLabel then timeLabel.Text = "Time: " .. timeStr end
    checkForBestHatch()
end

local function createStatsUI()
    if screenGui then return end
    seenPetIds = {}
    local data = LocalData:Get()
    if data and data.Pets then
        for petId, _ in pairs(data.Pets) do seenPetIds[petId] = true end
    end
    bestHatchReady = true
    
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "StatsTracker"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = player:WaitForChild("PlayerGui")
    
    frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 200, 0, 135)
    frame.Position = UDim2.new(1, -210, 0, 10)
    frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    frame.BackgroundTransparency = 0.2
    frame.BorderSizePixel = 0
    frame.Parent = screenGui
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = frame
    
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -10, 0, 22)
    title.Position = UDim2.new(0, 5, 0, 5)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Text = "Stats Tracker"
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame
    
    hatchedLabel = Instance.new("TextLabel")
    hatchedLabel.Size = UDim2.new(1, -10, 0, 18)
    hatchedLabel.Position = UDim2.new(0, 5, 0, 28)
    hatchedLabel.BackgroundTransparency = 1
    hatchedLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    hatchedLabel.Text = "Hatched: 0"
    hatchedLabel.Font = Enum.Font.Gotham
    hatchedLabel.TextSize = 12
    hatchedLabel.TextXAlignment = Enum.TextXAlignment.Left
    hatchedLabel.Parent = frame
    
    rateLabel = Instance.new("TextLabel")
    rateLabel.Size = UDim2.new(1, -10, 0, 18)
    rateLabel.Position = UDim2.new(0, 5, 0, 47)
    rateLabel.BackgroundTransparency = 1
    rateLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    rateLabel.Text = "Rate: 0/min | 0/hr"
    rateLabel.Font = Enum.Font.Gotham
    rateLabel.TextSize = 12
    rateLabel.TextXAlignment = Enum.TextXAlignment.Left
    rateLabel.Parent = frame
    
    timeLabel = Instance.new("TextLabel")
    timeLabel.Size = UDim2.new(1, -10, 0, 18)
    timeLabel.Position = UDim2.new(0, 5, 0, 66)
    timeLabel.BackgroundTransparency = 1
    timeLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    timeLabel.Text = "Time: 00:00:00"
    timeLabel.Font = Enum.Font.Gotham
    timeLabel.TextSize = 12
    timeLabel.TextXAlignment = Enum.TextXAlignment.Left
    timeLabel.Parent = frame
    
    bestHatchLabel = Instance.new("TextLabel")
    bestHatchLabel.Size = UDim2.new(1, -10, 0, 36)
    bestHatchLabel.Position = UDim2.new(0, 5, 0, 88)
    bestHatchLabel.BackgroundTransparency = 1
    bestHatchLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
    bestHatchLabel.Text = "Best Hatch: None\nOdds: N/A"
    bestHatchLabel.Font = Enum.Font.Gotham
    bestHatchLabel.TextSize = 11
    bestHatchLabel.TextXAlignment = Enum.TextXAlignment.Left
    bestHatchLabel.RichText = true
    bestHatchLabel.Parent = frame
    
    local dragging = false
    local dragStart = nil
    local startPos = nil
    
    title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)
    
    title.InputEnded:Connect(function(input)
        dragging = false
    end)
    
    game:GetService("UserInputService").InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    
    task.spawn(function()
        while statsEnabled do
            updateStats()
            task.wait(1)
        end
    end)
end

local function destroyStatsUI()
    if screenGui then
        screenGui:Destroy()
        screenGui = nil
    end
end

-- ======================================
-- AUTO BUY SHOP
-- ======================================
local SHOP_ITEMS = {
    ["shadow-shop"] = {1, 2, 3},
    ["alien-shop"] = {1, 2, 3},
    ["shard-shop"] = {1, 2, 3},
    ["dice-shop"] = {1, 2, 3},
    ["traveling-merchant"] = {1, 2, 3},
}

local selectedShop = "shadow-shop"
local shopRunning = false
local shopThread = nil
local buyAllRunning = false
local buyAllThread = nil

local function buyShop(shopName)
    local items = SHOP_ITEMS[shopName]
    if items then
        for _, itemNum in ipairs(items) do
            pcall(function() RE:FireServer("BuyShopItem", shopName, itemNum, true) end)
        end
    end
end

-- ======================================
-- EFFECTS
-- ======================================
local function safeSet(obj, prop, value)
    pcall(function() obj[prop] = value end)
end

local function fpsJMX()
    setfpscap(120)
    Lighting.GlobalShadows = false
    Lighting.ShadowSoftness = 0
    Lighting.FogEnd = 9e9
    sethiddenproperty(Lighting, "Technology", "Compatibility")
    settings().Rendering.QualityLevel = 1
    if workspace.CurrentCamera then
        workspace.CurrentCamera:ClearAllChildren()
    end
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") and not v:IsA("MeshPart") then
            v.Material = Enum.Material.Plastic
            v.Reflectance = 0
            v.CastShadow = false
        end
        if v:IsA("MeshPart") then
            v.MeshId = ""
            v.TextureID = ""
        end
        if v:IsA("SpecialMesh") then
            v.MeshId = ""
            v.TextureId = ""
        end
        if v:IsA("ParticleEmitter") or v:IsA("Explosion") then
            v.Enabled = false
        end
        if v:IsA("Decal") then
            v.Texture = ""
        end
    end
    print("[FPS] JMX FPS Boost applied!")
end

local function fps1_DisableParticles()
    local count = 0
    for _, v in pairs(game:GetDescendants()) do
        if v:IsA("BasePart") then
            safeSet(v, "Material", Enum.Material.SmoothPlastic)
            count = count + 1
        end
        if v:IsA("ParticleEmitter") or v:IsA("Smoke") or v:IsA("Fire") or v:IsA("Sparkles") then
            safeSet(v, "Enabled", false)
            count = count + 1
        end
        if v:IsA("BloomEffect") or v:IsA("BlurEffect") or v:IsA("DepthOfFieldEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") then
            safeSet(v, "Enabled", false)
            count = count + 1
        end
        if v:IsA("Decal") or v:IsA("Texture") then
            safeSet(v, "Transparency", 1)
            count = count + 1
        end
        if v:IsA("Sky") then
            safeSet(v, "Parent", nil)
            count = count + 1
        end
        if count % 500 == 0 then task.wait(0.01) end
    end
    print("[FPS] Disabled " .. count .. " effects")
end

local function fps2_HidePets()
    local count = 0
    for _, v in pairs(game:GetDescendants()) do
        if v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") then
            if v.Enabled then
                v.Enabled = false
                count = count + 1
            end
        end
        if v:IsA("Model") and v.Parent and v.Parent.Name == "Pets" then
            for _, part in ipairs(v:GetDescendants()) do
                if part:IsA("BasePart") and part.Transparency < 1 then
                    part.Transparency = 1
                    count = count + 1
                end
            end
        end
        if count % 500 == 0 then task.wait(0.01) end
    end
    print("[FPS] Disabled " .. count .. " pet effects")
end

local function fps3_RemoveTextures()
    local count = 0
    for _, v in pairs(game:GetDescendants()) do
        if v:IsA("Decal") or v:IsA("Texture") then
            v.Texture = ""
            count = count + 1
        end
        if v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") or v:IsA("Sparkles") then
            if v.Enabled then
                v.Enabled = false
                count = count + 1
            end
        end
        if v:IsA("BasePart") and v.Material ~= Enum.Material.SmoothPlastic then
            v.Material = Enum.Material.SmoothPlastic
            count = count + 1
        end
        if v:IsA("BasePart") and v.CastShadow then
            v.CastShadow = false
            count = count + 1
        end
        if count % 1000 == 0 then task.wait(0.01) end
    end
    Lighting.GlobalShadows = false
    Lighting.Outlines = false
    print("[FPS] Disabled " .. count .. " effects")
end

local function fullBright()
    safeSet(Lighting, "Brightness", 5)
    safeSet(Lighting, "Ambient", Color3.fromRGB(255, 255, 255))
    safeSet(Lighting, "OutdoorAmbient", Color3.fromRGB(255, 255, 255))
    safeSet(Lighting, "FogEnd", math.huge)
end

-- ======================================
-- UI
-- ======================================
OtherTab:Section({ Title = "Stats Tracker" })

OtherTab:Toggle({
    Title = "Show Stats UI",
    Desc = "Shows a draggable stats overlay (Hatched, Rate, Time, Best Hatch)",
    Value = false,
    Callback = function(v)
        statsEnabled = v
        if v then
            startTime = os.clock()
            startHatches = getHatches()
            bestHatchName = "None"
            bestHatchChance = math.huge
            bestHatchVariant = "Normal"
            bestHatchDisplay = "Best Hatch: None\nOdds: N/A"
            seenPetIds = {}
            bestHatchReady = false
            createStatsUI()
        else
            destroyStatsUI()
        end
    end,
})

-- ======================================
-- UI - AUTO BUY SHOP
-- ======================================
OtherTab:Section({ Title = "Auto Buy Shop" })

OtherTab:Dropdown({
    Title = "Select Shop",
    Values = {"shadow-shop", "alien-shop", "shard-shop", "dice-shop", "traveling-merchant"},
    Value = selectedShop,
    Callback = function(v)
        selectedShop = v
    end,
})

OtherTab:Toggle({
    Title = "Auto Buy Selected Shop",
    Desc = "Buys all items from selected shop every 1 sec",
    Value = false,
    Callback = function(v)
        shopRunning = v
        if v then
            shopThread = task.spawn(function()
                while shopRunning do
                    buyShop(selectedShop)
                    task.wait(1)
                end
            end)
        else
            if shopThread then task.cancel(shopThread) end
        end
    end,
})

OtherTab:Toggle({
    Title = "Auto Buy All Shop",
    Desc = "Buys all items from ALL shops every 1 sec",
    Value = false,
    Callback = function(v)
        buyAllRunning = v
        if v then
            buyAllThread = task.spawn(function()
                while buyAllRunning do
                    for shopName, _ in pairs(SHOP_ITEMS) do
                        buyShop(shopName)
                    end
                    task.wait(1)
                end
            end)
        else
            if buyAllThread then task.cancel(buyAllThread) end
        end
    end,
})

OtherTab:Button({
    Title = "Reroll Shadow Shop Stock",
    Desc = "Free reroll of Shadow Shop",
    Callback = function()
        pcall(function() RE:FireServer("ShopFreeReroll", "shadow-shop") end)
        print("[Shop] Shadow Shop rerolled!")
    end,
})

OtherTab:Button({
    Title = "Reroll Traveling Merchant Stock",
    Desc = "Free reroll of Traveling Merchant",
    Callback = function()
        pcall(function() RE:FireServer("ShopFreeReroll", "traveling-merchant") end)
        print("[Shop] Traveling Merchant rerolled!")
    end,
})

-- ======================================
-- UI - EFFECTS
-- ======================================
OtherTab:Section({ Title = "Effects" })

OtherTab:Button({
    Title = "JMX FPS Boost (Aggressive)",
    Desc = "Maximum FPS boost — removes shadows, meshes, particles",
    Callback = function()
        fpsJMX()
    end,
})

OtherTab:Button({
    Title = "Disable Particles & Materials",
    Desc = "Removes particles, effects, and forces SmoothPlastic",
    Callback = function()
        fps1_DisableParticles()
    end,
})

OtherTab:Button({
    Title = "Hide Pets & Effects",
    Desc = "Hides all pet models and effects",
    Callback = function()
        fps2_HidePets()
    end,
})

OtherTab:Button({
    Title = "Remove Shadows & Textures",
    Desc = "Removes all decals, textures, and shadows",
    Callback = function()
        fps3_RemoveTextures()
    end,
})

OtherTab:Button({
    Title = "Click for Brightness",
    Desc = "Fullbright — makes everything visible",
    Callback = function()
        fullBright()
    end,
})

print("[Misc] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Other.Lua")
        else warn("[Hub] Failed: Other.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    -- // Embedded module: Guild.Lua \ --
    do
        local ok, err = pcall(function()

        end)
        if ok then print("[Hub] Loaded: Guild.Lua")
        else warn("[Hub] Failed: Guild.Lua | " .. tostring(err)) end
    end
    task.wait(0.3)

    print("[Hub] All repository modules initialized.")
end)
