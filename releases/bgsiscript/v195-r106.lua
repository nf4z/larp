local actualGlobals = (getgenv and getgenv()) or _G
local prior = rawget(actualGlobals, "_BGSI_TestHub")
if prior and prior.Revision == 106 and prior.UI and prior.UI.Window and prior.UI.ScreenGui and prior.UI.ScreenGui.Parent then
    prior.UI.Window:Open()
    return prior.UI.Window
end
if prior and prior.Starting and prior.Revision == 106 then
    warn("[TestHub] Already starting; please wait")
    return
end
if not game:IsLoaded() then game.Loaded:Wait() end
local sharedEnvironment = getfenv()
local private = setmetatable({}, {__index = sharedEnvironment})
private._G = private
private.getgenv = function() return private end
-- Auxiliary feature scripts inherit the same private runtime.
local originalLoadstring = loadstring
private.CompileSharedLibrary = function(source, name)
    local chunk,reason=originalLoadstring(source,name)
    if chunk then setfenv(chunk,sharedEnvironment) end
    return chunk,reason
end
private.LoadSharedLibrary = function(source,name)
    return assert(private.CompileSharedLibrary(source,name))()
end
private.loadstring = function(text, name)
    local chunk, err = originalLoadstring(text, name)
    if chunk then setfenv(chunk, private) end
    return chunk, err
end
local repairTopbar = (function()
-- Repair only this hub's older bundled TopbarPlus instance, before unloading it.
return function(module)
    if type(module)~="table" or type(module.getIcons)~="function" then return end
    local ok,icons=pcall(module.getIcons)
    if not ok or type(icons)~="table" then return end
    local owned=false
    for _,icon in pairs(icons) do
        if icon.iconModule and icon.iconModule.Name=="BgsiscriptTopbarPlus" then owned=true;break end
    end
    if not owned then return end
    local snapshot=table.clone(icons)
    for _,icon in pairs(snapshot) do
        for _,resource in pairs(icon) do
            if type(resource)=="table" then
                local meta=getmetatable(resource)
                local methods=type(meta)=="table" and meta.__index
                if type(methods)=="table" and type(methods.Cleanup)=="function" then
                    for name,method in pairs(table.clone(methods)) do
                        if type(name)=="string" and type(method)=="function" then
                            methods[name:sub(1,1):lower()..name:sub(2)]=method
                        end
                    end
                end
            end
        end
    end
    for _,icon in pairs(snapshot) do
        local widget=icon.widget
        if widget and widget:GetAttribute("MinimumWidth")==nil then
            -- Complete theme attributes before queued size calculations resume.
            pcall(function() icon:setTheme(module.baseTheme) end)
            pcall(function()
                if icon.isDestroyed then icon.janitor:Cleanup() else icon:destroy() end
            end)
        end
    end
end

end)()
pcall(repairTopbar, actualGlobals._BGSI_TopbarPlus)
if prior and prior.Unload then prior.Unload()
elseif prior and prior.UI then pcall(function() prior.UI:Destroy() end) end
local runtime = {Starting = true, Revision = 106, ScriptVersion = "v195", State = private}
-- The rarest real hatches this session (server-confirmed egg hatches only), for the Stats tab and stats panel.
do
    local session = {Top = {}, Count = 0, StartedAt = os.clock(), Listeners = {}}
    function session.Record(name, variant, oneIn, rarity, super, enchants)
        if type(oneIn) ~= "number" or oneIn ~= oneIn or oneIn <= 0 or oneIn == math.huge then return end
        session.Count += 1
        table.insert(session.Top, {Name = tostring(name), Variant = variant or "", OneIn = oneIn, Rarity = rarity, Super = super == true, Enchants = enchants, At = os.time()})
        table.sort(session.Top, function(a, b) return a.OneIn > b.OneIn end)
        while #session.Top > 5 do table.remove(session.Top) end
        for _, listener in ipairs(session.Listeners) do pcall(listener) end
    end
    runtime.SessionHatches = session
end
-- The summoned luck egg (4x, 5x, Admin Abuse...) as the game spawns it: workspace.SummonedEgg with a
-- live EggPlatformSpawn. Old detection matched any model with "4x" in its name, including dormant eggs.
do
    local cache, cachedAt = nil, -1
    local eggNames
    local function luckName(text)
        if type(text) ~= "string" then return nil end
        local lower = text:lower()
        local first = lower:find("%d+x luck")
        local last = first and lower:find("egg", first, true)
        return first and last and text:sub(first, last + 2) or nil
    end
    function runtime.FindLuckEgg()
        if os.clock() - cachedAt < 0.5 then return cache end
        cachedAt, cache = os.clock(), nil
        local summoned = workspace:FindFirstChild("SummonedEgg")
        local platform = summoned and summoned:FindFirstChild("EggPlatformSpawn")
        if not platform then return nil end
        local part = platform:IsA("BasePart") and platform or platform:FindFirstChildWhichIsA("BasePart", true)
        if not part then return nil end
        local hatchName, title, multiplier
        local list = summoned:GetDescendants()
        table.insert(list, 1, summoned)
        for _, instance in ipairs(list) do
            hatchName = hatchName or luckName(instance.Name)
            if instance:IsA("StringValue") then hatchName = hatchName or luckName(instance.Value) end
            if instance:IsA("TextLabel") or instance:IsA("TextButton") then
                local text = (tostring(instance.Text or ""):gsub("<[^>]->", ""))
                hatchName = hatchName or luckName(text)
                local lower = text:lower()
                multiplier = multiplier or tonumber(lower:match("x%s*(%d+)%s*luck")) or tonumber(lower:match("(%d+)x%s*luck"))
                if not title and instance.Name == "Title" and text:match("%S") then
                    title = (text:gsub("!+%s*$", "")):match("^%s*(.-)%s*$")
                end
            end
            for _, value in pairs(instance:GetAttributes()) do hatchName = hatchName or luckName(value) end
        end
        if not hatchName then
            if not eggNames then
                eggNames = {}
                pcall(function()
                    for name in pairs(require(game:GetService("ReplicatedStorage").Shared.Data.Eggs)) do table.insert(eggNames, name) end
                end)
            end
            for _, name in ipairs(eggNames) do hatchName = hatchName or luckName(name) end
        end
        hatchName = hatchName or "4x Luck Egg"
        multiplier = multiplier or tonumber(hatchName:lower():match("^(%d+)x")) or 4
        cache = {HatchName = hatchName, Title = (title and title ~= "") and title or hatchName, Multiplier = multiplier, Part = part}
        return cache
    end
end
actualGlobals._BGSI_TestHub = runtime
-- Owned runtime resources. Shared game modules keep their original task/Instance APIs.
local realTask, realInstance = task, Instance
runtime.Active = true
runtime.Threads = {}
runtime.Connections = {}
runtime.Instances = setmetatable({}, {__mode = "k"})
runtime.Restore = {}
local remembered = setmetatable({}, {__mode = "k"})
function runtime.Remember(object, property)
    local properties = remembered[object]
    if not properties then properties = {}; remembered[object] = properties end
    if properties[property] then return end
    local ok, value = pcall(function() return object[property] end)
    if not ok then return end
    properties[property] = true
    table.insert(runtime.Restore, function() object[property] = value end)
end
function runtime.Set(object, property, value)
    if not runtime.Active then return end
    runtime.Remember(object, property)
    pcall(function() object[property] = value end)
end
function runtime.DecorateVersionLabel(label)
    if not label or not label:IsA("TextLabel") or runtime.VersionLabel==label then return end
    runtime.VersionLabel=label
    local base=label.Text
    local suffix=" | "..runtime.ScriptVersion
    local writing=false
    local function update()
        if writing or not runtime.Active then return end
        local text=label.Text
        if text:sub(-#suffix)==suffix then text=text:sub(1,-#suffix-1) end
        base=text
        if text=="" then return end
        writing=true;label.Text=text..suffix;writing=false
    end
    runtime.Connect(label:GetPropertyChangedSignal("Text"),update)
    table.insert(runtime.Restore,function() label.Text=base end)
    update()
end
function runtime.EnableDebug(remote, player)
    if runtime.DebugRemembered then return end
    -- Read the authoritative setting before changing it; leave it alone if unknown.
    local ok, data = pcall(function()
        return require(game:GetService("ReplicatedStorage").Client.Framework.Services.LocalData):Get()
    end)
    if not ok or not data or not data.Settings or type(data.Settings.Debug) ~= "boolean" then return end
    runtime.DebugRemembered = true
    local original = data.Settings.Debug
    table.insert(runtime.Restore, function() remote:FireServer("SetSetting", "Debug", original) end)
    pcall(function() remote:FireServer("SetSetting", "Debug", true) end)
end
function runtime.Connect(signal, callback)
    local connection = signal:Connect(function(...)
        if runtime.Active then return callback(...) end
    end)
    table.insert(runtime.Connections, connection)
    return connection
end
local ownedTask = setmetatable({}, {__index = realTask})
local function schedule(method, ...)
    if not runtime.Active then return nil end
    local arguments = table.pack(...)
    local delay = method == "delay" and arguments[1] or nil
    local callbackIndex = method == "delay" and 2 or 1
    local callback = arguments[callbackIndex]
    local function run()
        if not runtime.Active then return end
        local thread = coroutine.running()
        runtime.Threads[thread] = true
        local result = table.pack(pcall(callback, table.unpack(arguments, callbackIndex + 1, arguments.n)))
        runtime.Threads[thread] = nil
        if not result[1] then warn("[@qtrzip] Worker: " .. tostring(result[2])) end
    end
    local thread
    if delay then thread = realTask.delay(delay, run) else thread = realTask[method](run) end
    if thread and coroutine.status(thread) ~= "dead" then runtime.Threads[thread] = true end
    return thread
end
for _, method in ipairs({"spawn", "defer", "delay"}) do
    ownedTask[method] = function(...) return schedule(method, ...) end
end
ownedTask.cancel = function(thread)
    runtime.Threads[thread] = nil
    return realTask.cancel(thread)
end
local ownedInstance = setmetatable({new = function(...)
    local object = realInstance.new(...)
    runtime.Instances[object] = true
    return object
end}, {__index = realInstance})
private.task = ownedTask
private.Instance = ownedInstance
function runtime.Unload()
    if not runtime.Active then return end
    private.RdotAfishingStop = true
    private.RdotAfishingConfig = {Enabled = false, Mode = "Off"}
    private.animationHidden = false
    runtime.Active = false
    if runtime.HatchEvents then runtime.HatchEvents:Destroy();runtime.HatchEvents=nil end
    local current = coroutine.running()
    for thread in pairs(runtime.Threads) do
        if thread ~= current then pcall(realTask.cancel, thread) end
    end
    table.clear(runtime.Threads)
    for _, connection in ipairs(runtime.Connections) do pcall(function() connection:Disconnect() end) end
    table.clear(runtime.Connections)
    if runtime.UI then pcall(function() runtime.UI:Destroy() end) end
    for i = #runtime.Restore, 1, -1 do pcall(runtime.Restore[i]) end
    table.clear(runtime.Restore)
    for object in pairs(runtime.Instances) do pcall(function() object:Destroy() end) end
    table.clear(runtime.Instances)
    table.clear(remembered)
    -- Retain the private environment and stop flags for auxiliary callbacks.
    -- Clearing its getgenv would make late callbacks touch another hub's globals.
    private.WindUI = nil; private.Window = nil; private.HubSettings = nil
    runtime.UI = nil; runtime.State = nil; runtime.VersionLabel = nil; runtime.Updater = nil; runtime.HasPendingWebhooks = nil; runtime.ConfigDiscovery = nil
    if actualGlobals._BGSI_TestHub == runtime then actualGlobals._BGSI_TestHub = nil end
end

local function start()
local task, Instance = ownedTask, ownedInstance
local function onTestHubUnload() runtime.Unload() end
local function onTestHubHatchDedupState()
    if type(actualGlobals._BGSI_HatchEventDedup)~="table" then actualGlobals._BGSI_HatchEventDedup={} end
    return actualGlobals._BGSI_HatchEventDedup
end
local function onTestHubGetTopbar()
    if actualGlobals._BGSI_TopbarPlus then return actualGlobals._BGSI_TopbarPlus end
    local storage = game:GetService("ReplicatedStorage")
    local reference = storage:FindFirstChild("TopbarPlusReference")
    local module
    if reference and reference.Value then
        local ok, result = pcall(require, reference.Value)
        if ok and type(result) == "table" and type(result.new) == "function" then module = result end
    end
    if not module then
        local source = game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/vendor/TopbarPlus/bundle-51dc730e6b052d2f.lua", true)
        module = private.LoadSharedLibrary(source, "@TopbarPlus")
    end
    assert(type(module) == "table" and type(module.new) == "function", "Invalid TopbarPlus module")
    actualGlobals._BGSI_TopbarPlus = module
    return module
end
local function onTestHubDecorateVersion(screen)
    local label=screen:FindFirstChild("VersionLabel")
    if label then runtime.DecorateVersionLabel(label)
    else runtime.Connect(screen.ChildAdded,function(child)
        if child.Name=="VersionLabel" then runtime.DecorateVersionLabel(child) end
    end) end
end
local function onTestHubSetupUpdates(tab)
    if runtime.Updater then return end
    if type(private.HubSettings.updates)~="table" then private.HubSettings.updates={} end
    local install=(function()
-- Small release-manifest polling; script sources are fetched only for an update.
return function(ctx)
    local options=ctx.Settings
    if options.enabled==nil then options.enabled=true end
    local updater={Busy=false,Failures=0,RetryDelay=120}
    local tab=ctx.Tab
    tab:Section({Title="Updates"})
    local status=tab:Paragraph({Title="Script "..ctx.Version,Desc="Auto update checks every 2 minutes."})
    local function show(message) if ctx.Active() then status:SetDesc(message) end end
    local function compile(source,revision,version)
        assert(type(source)=="string","Empty release response")
        local gotRevision,gotVersion=source:match('Revision = (%d+), ScriptVersion = "(v%d+)"')
        assert(tonumber(gotRevision)==revision and gotVersion==version,"Release metadata does not match its script")
        local chunk,reason=ctx.Compile(source,"@bgsiscript-"..version)
        assert(type(chunk)=="function",tostring(reason or "Release did not compile"))
        return chunk
    end
    function updater:Check(manual)
        if self.Busy or not ctx.Active() then return false,"busy" end
        self.Busy=true
        local ok,result=pcall(function()
            show("Checking for updates...")
            local release=ctx.Manifest()
            assert(type(release)=="table" and release.schema==1,"Invalid update manifest")
            assert(type(release.revision)=="number" and release.revision%1==0 and type(release.version)=="string","Invalid release version")
            assert(release.version:match('^v%d+$') and release.path=="releases/bgsiscript/"..release.version.."-r"..release.revision..".lua","Invalid release path")
            if release.revision<=ctx.Revision then show("Up to date: "..ctx.Version);return "current" end
            if not manual and not options.enabled then return "disabled" end
            if not ctx.CanApply(release.revision,manual) then show("The last update failed. Retrying later; manual checks are available.");return "cooldown" end
            if ctx.Busy and ctx.Busy() then show("Update ready; waiting for pending hatch notifications.");return "pending" end
            show("Downloading "..release.version.."...")
            local chunk=compile(ctx.Fetch(release.path),release.revision,release.version)
            -- Stage a known working rollback before allowing the current hub to unload.
            local rollback=compile(ctx.Fetch(ctx.CurrentPath),ctx.Revision,ctx.Version)
            if not ctx.Active() or (not manual and not options.enabled) then return "cancelled" end
            if ctx.Busy and ctx.Busy() then show("Update ready; waiting for pending hatch notifications.");return "pending" end
            ctx.Save()
            if not ctx.Queue(chunk,rollback,release.revision) then return "cancelled" end
            show("Updating to "..release.version.."...")
            return "queued"
        end)
        self.Busy=false
        if ok then
            self.Failures=0;self.RetryDelay=result=="pending" and 5 or (result=="cooldown" and 600 or 120)
            return true,result
        end
        self.Failures+=1;self.RetryDelay=math.min(900,120*2^math.min(self.Failures-1,3))
        show("Update check failed; current script kept running. "..tostring(result))
        return false,result
    end
    tab:Toggle({Title="Auto Update",Desc="Checks for new releases and reloads with your saved config.",Value=options.enabled,
        Callback=function(value)
            options.enabled=value;ctx.Save()
            show(value and "Auto update enabled. Checking for a release..." or "Auto update disabled.")
            if value then task.spawn(function() updater:Check(false) end) end
        end})
    tab:Button({Title="Check For Updates",Desc="Checks now, even when automatic updates are off.",Callback=function()
        if ctx.CheckLive then task.spawn(ctx.CheckLive) end
        updater:Check(true)
    end})
    task.spawn(function()
        task.wait(10)
        while ctx.Active() do
            if options.enabled then updater:Check(false) end
            task.wait(options.enabled and updater.RetryDelay or 5)
        end
    end)
    return updater
end

    end)()
    -- refs/heads/main: the plain /main/ raw URL can serve an old copy for many minutes.
    local prefix="https://raw.githubusercontent.com/nf4z/larp/refs/heads/main/"
    runtime.Updater=install({Tab=tab,Settings=private.HubSettings.updates,Version=runtime.ScriptVersion,Revision=runtime.Revision,
        CurrentPath="releases/bgsiscript/"..runtime.ScriptVersion.."-r"..runtime.Revision..".lua",
        Active=function() return runtime.Active and actualGlobals._BGSI_TestHub==runtime and not runtime.UpdateQueued end,
        Save=private.saveHubSettings,Compile=private.CompileSharedLibrary,
        CheckLive=function() if private.Hot then private.Hot.Check() end end,
        Busy=function() return runtime.HasPendingWebhooks and runtime.HasPendingWebhooks() end,
        Manifest=function()
            local response=game:HttpGet(prefix.."bgsiscript-version.json?check="..os.time(),true)
            return game:GetService("HttpService"):JSONDecode(response)
        end,
        Fetch=function(path) return game:HttpGet(prefix..path,true) end,
        CanApply=function(revision,manual)
            local failure=actualGlobals._BGSI_AutoUpdateFailure
            return manual or not failure or failure.revision~=revision or os.clock()>=failure.untilTime
        end,
        Queue=function(chunk,rollback,revision)
            if not runtime.Active or runtime.UpdateQueued or actualGlobals._BGSI_TestHub~=runtime then return false end
            runtime.UpdateQueued=true
            local function copy(value,seen)
                if type(value)~="table" then return value end
                seen=seen or {};if seen[value] then return seen[value] end
                local result={};seen[value]=result
                for key,item in pairs(value) do result[key]=copy(item,seen) end
                return result
            end
            local savedSettings=copy(private.SafeOriginal or private.HubSettings)
            local function handoff(target)
                actualGlobals._BGSI_UpdateSettings={revision=target,settings=copy(savedSettings)}
            end
            local oldWindow=runtime.UI and runtime.UI.Window
            local opened=not oldWindow or oldWindow.Opened
            local position=oldWindow and oldWindow.Native.Position
            local selected
            for _,tab in ipairs(oldWindow and oldWindow.Tabs or {}) do if tab.Page.Visible then selected=tab.Title end end
            -- Use the original scheduler so unloading owned workers cannot cancel the replacement.
            realTask.defer(function()
                if not runtime.Active or actualGlobals._BGSI_TestHub~=runtime then return end
                handoff(revision)
                local good,reason=pcall(chunk)
                actualGlobals._BGSI_UpdateSettings=nil
                local started=actualGlobals._BGSI_TestHub
                if good and (not started or started==runtime or started.Revision~=revision or not started.Active or not started.UI or not started.UI.Window) then
                    good=false;reason="The new release did not initialize its window"
                end
                if not good then
                    warn("[@qtrzip] Update failed, restoring previous release: "..tostring(reason))
                    local failed=actualGlobals._BGSI_TestHub
                    if failed and failed~=runtime and failed.Unload then pcall(failed.Unload) end
                    actualGlobals._BGSI_AutoUpdateFailure={revision=revision,untilTime=os.clock()+600}
                    runtime.UpdateQueued=false
                    handoff(runtime.Revision)
                    local restored,restoreError=pcall(rollback)
                    actualGlobals._BGSI_UpdateSettings=nil
                    if not restored then warn("[@qtrzip] Restore failed: "..tostring(restoreError));return end
                else actualGlobals._BGSI_AutoUpdateFailure=nil end
                local current=actualGlobals._BGSI_TestHub
                local window=current and current.UI and current.UI.Window
                if window then
                    if position then window.Native.Position=position end
                    if selected and window.TabsByTitle[selected] then window.TabsByTitle[selected]:Select() end
                    if not opened then window:Close() end
                end
            end)
            return true
        end,
    })
    -- Live modules update in the background; show what is running.
    local live=tab:Paragraph({Title="Live modules",Desc="Starting..."})
    private.LiveModulesChanged=function()
        if private.Hot then pcall(function() live:SetDesc(private.Hot.Describe()) end) end
    end
    private.LiveModulesChanged()
end
local function onTestHubSetupConfigs(tab)
    if runtime.ConfigDiscovery then return end
    local install=(function()
-- Read-only workspace discovery. Parsed values are discarded after metadata extraction.
return function(ctx)
    local detector={Records={},Selected=nil}
    local sections={auto=true,eggs=true,pets=true,webhook=true,rift=true,quest=true,potions=true,enchant=true,event=true,shrine=true,diceboard=true,activity=true,updates=true}
    local flat={autoHatch=true,autoBubble=true,selectedEgg=true,webhookURL=true,potionType=true,RebirthMachineEnabled=true,autoOpenMystery=true,lastSeenScriptVersion=true}
    local function basename(path) return path:gsub('\\','/'):match('([^/]+)$') or path end
    local function family(name)
        local key=name:lower()
        local account=key:match('^1rzhubliteconfig_(%d+)%.json$')
        if account then return 'Larplite',account end
        if key=='qtrzip_settings.json' then return '@qtrzip' end
    end
    local function candidate(name)
        local key=name:lower()
        return key:sub(-5)=='.json' and (family(name)~=nil or key:find('config',1,true)~=nil or key:find('settings',1,true)~=nil)
    end
    function detector:Scan()
        if type(ctx.Read)~='function' or type(ctx.Decode)~='function' then self.Records={};return {},'File reading is unavailable in this executor.' end
        local paths,limited
        if type(ctx.List)=='function' then
            for _,root in ipairs({'.',''}) do
                local ok,value=pcall(ctx.List,root)
                if ok and type(value)=='table' then
                    paths=paths or {}
                    for _,path in ipairs(value) do table.insert(paths,path) end
                end
            end
        end
        if not paths then
            paths={'qtrzip_settings.json'}
            if tonumber(ctx.UserId) then table.insert(paths,'1rzHubLiteConfig_'..tostring(ctx.UserId)..'.json') end
            limited=true
        end
        local records,seen={},{}
        for _,path in ipairs(paths) do
            if type(path)=='string' then
                local name=basename(path)
                if candidate(name) and not seen[name:lower()] then
                    seen[name:lower()]=true
                    local exists=true
                    if ctx.IsFile then
                        local ok,value=pcall(ctx.IsFile,path)
                        exists=ok and value==true
                        if not exists and path~=name then local good,found=pcall(ctx.IsFile,name);exists=good and found==true end
                    end
                    if exists then
                        local ok,raw=pcall(ctx.Read,path)
                        if not ok and path~=name then ok,raw=pcall(ctx.Read,name) end
                        if ok and type(raw)=='string' then
                            if raw:sub(1,3)=='\239\187\191' then raw=raw:sub(4) end
                            local kind,account=family(name)
                            local record={Name=name,Kind=kind or 'Unknown',Account=account,Current=name:lower()=='qtrzip_settings.json',Count=0,Sections={}}
                            if #raw>1024*1024 then record.Issue='File exceeds the 1 MB discovery limit.'
                            else
                                local decoded,data=pcall(ctx.Decode,raw)
                                if not decoded or type(data)~='table' then record.Issue='Invalid JSON settings object.'
                                else
                                    local flatMatches,nestedMatches=0,0
                                    for key,value in pairs(data) do
                                        record.Count+=1
                                        if flat[key] then flatMatches+=1 end
                                        if sections[key] and type(value)=='table' then nestedMatches+=1;table.insert(record.Sections,key) end
                                    end
                                    table.sort(record.Sections)
                                    if not kind and flatMatches>=2 then record.Kind='Larplite'
                                    elseif not kind and nestedMatches>=2 then record.Kind='Hub settings'
                                    elseif not kind then record.Issue='Unrecognized config format.' end
                                end
                            end
                            table.insert(records,record)
                            if #records>=200 then break end
                        elseif not limited then
                            local kind,account=family(name)
                            table.insert(records,{Name=name,Kind=kind or 'Unknown',Account=account,Current=name:lower()=='qtrzip_settings.json',Count=0,Sections={},Issue='Could not read this file.'})
                        end
                    end
                end
            end
        end
        table.sort(records,function(a,b)
            if a.Current~=b.Current then return a.Current==true end
            local ownA,ownB=a.Account==tostring(ctx.UserId),b.Account==tostring(ctx.UserId)
            if ownA~=ownB then return ownA end
            return a.Name:lower()<b.Name:lower()
        end)
        self.Records=records
        return records,limited and 'Workspace listing unavailable; checked known filenames only.' or nil
    end
    if not ctx.Tab then return detector end
    local tab=ctx.Tab
    tab:Section({Title='Detected Configs'})
    local summary=tab:Paragraph({Title='Workspace Configs',Desc='Scanning config filenames...'})
    local preview
    local picker=tab:Dropdown({Title='Config File',Values={},Callback=function(name) if preview then preview(name) end end})
    local format=tab:Paragraph({Title='Format',Desc='Select a detected config.'})
    local account=tab:Paragraph({Title='Account',Desc='No config selected.'})
    local details=tab:Paragraph({Title='Saved Settings',Desc='Detection is read-only; your active settings stay unchanged.'})
    preview=function(name)
        detector.Selected=name
        local selected
        for _,record in ipairs(detector.Records) do if record.Name==name then selected=record;break end end
        if not selected then
            format:SetDesc('No config selected.');account:SetDesc('No config selected.')
            details:SetDesc('Detection is read-only; your active settings stay unchanged.');return
        end
        format:SetDesc(selected.Kind..(selected.Issue and (' â€” '..selected.Issue) or (selected.Current and ' â€” active settings file' or ' â€” recognized format')))
        if selected.Account then
            account:SetDesc((selected.Account==tostring(ctx.UserId) and 'Current player: ' or 'Other account: ')..selected.Account)
        else account:SetDesc('Shared file; no account ID in its filename.') end
        local sectionText=#selected.Sections>0 and (' | Sections: '..table.concat(selected.Sections,', ')) or ''
        details:SetDesc(tostring(selected.Count)..' top-level keys'..sectionText..'. No settings applied.')
    end
    local function refresh()
        local records,note=detector:Scan()
        local values,selected={},nil
        for _,record in ipairs(records) do
            local title=record.Current and '@qtrzip (active)' or (record.Kind=='Larplite' and record.Account and ('Larplite | '..record.Account) or record.Name)
            table.insert(values,{Title=title,Value=record.Name})
            if record.Name==detector.Selected then selected=record.Name end
        end
        selected=selected or (records[1] and records[1].Name)
        picker:Refresh(values);picker:Select(selected,true);preview(selected)
        summary:SetDesc((#records>0 and ('Found '..#records..' config file(s).') or 'No config files detected.')..(note and (' '..note) or ''))
    end
    tab:Button({Title='Rescan Configs',Desc='Refresh compatible and config-like JSON files in the workspace root.',Callback=refresh})
    refresh()
    return detector
end

    end)()
    runtime.ConfigDiscovery=install({Tab=tab,UserId=game:GetService("Players").LocalPlayer.UserId,
        List=listfiles,Read=readfile,IsFile=isfile,
        Decode=function(text) return game:GetService("HttpService"):JSONDecode(text) end,
    })
end
local function onTestHubUiCreated(ui) runtime.UI = ui; private.WindUI = ui end
-- Lexical bindings survive executors whose task threads reset their environment.
local function getgenv() return private end
local loadstring = private.loadstring

-- // Services \\ --
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")

-- // Anti AFK \\ --
task.spawn(function()
    runtime.Connect(Players.LocalPlayer.Idled, function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

-- // Settings \\ --
local settingsFile = "qtrzip_settings.json"
local function saveHubSettings()
    if private.SafeMode then return end -- the real settings are kept for when Safe Mode is off
    pcall(function()
        writefile(settingsFile, HttpService:JSONEncode(getgenv().HubSettings))
    end)
end
private.saveHubSettings = saveHubSettings
local function loadHubSettings()
    local handoff=actualGlobals._BGSI_UpdateSettings
    if type(handoff)=="table" and handoff.revision==runtime.Revision and type(handoff.settings)=="table" then
        getgenv().HubSettings=handoff.settings
        actualGlobals._BGSI_UpdateSettings=nil
        return
    end
    local success, saved = pcall(function() return readfile(settingsFile) end)
    local decoded, settings
    if success and type(saved) == "string" then
        decoded, settings = pcall(function() return HttpService:JSONDecode(saved) end)
    end
    getgenv().HubSettings = decoded and type(settings) == "table" and settings or {}
end
loadHubSettings()

-- // Safe Mode \\ --
-- Pauses every automation on this account: the hub reloads with only its display, webhook and
-- update settings. The real settings are left alone and come back when it's turned off. It is kept
-- per account (all accounts share the settings file) and lasts through rejoins.
local safeFile = "QtrzipSafe_" .. tostring(Players.LocalPlayer.UserId) .. ".txt"
local function safeSettings(settings)
    local safe = {effects = {lowestQuality = false}}
    for _, key in ipairs({"intro", "webhook", "activity", "updates", "fleet"}) do safe[key] = settings[key] end
    return safe
end
do
    local safe = actualGlobals._BGSI_SafeMode
    if safe == nil then
        local ok, text = pcall(function() return readfile(safeFile) end)
        safe = ok and text == "on"
    end
    if safe == true then
        private.SafeMode, private.SafeOriginal = true, getgenv().HubSettings
        getgenv().HubSettings = safeSettings(private.SafeOriginal)
        print("[@qtrzip] Safe Mode is on: all automation is paused")
    end
end
-- This release's source, for reloading the hub.
function private.HubSource(sourceFile)
    local function usable(text)
        if type(text) ~= "string" or #text < 10000 then return nil end
        if tonumber(text:match('Revision = (%d+), ScriptVersion = "v%d+"')) ~= runtime.Revision then return nil end
        return originalLoadstring(text, "@qtrzip/fleet-reload")
    end
    local good, text = pcall(function() return isfile(sourceFile) and readfile(sourceFile) end)
    local chunk = good and usable(text)
    if chunk then return chunk end
    good, text = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/releases/bgsiscript/"
            .. runtime.ScriptVersion .. "-r" .. runtime.Revision .. ".lua", true)
    end)
    chunk = good and usable(text)
    if chunk then pcall(writefile, sourceFile, text) end
    return chunk
end
local safeBusy = false
function private.SetSafeMode(on)
    if safeBusy or runtime.UpdateQueued or on == (private.SafeMode == true) then return false end
    safeBusy = true
    local chunk = private.HubSource("QtrzipFleet_source.lua")
    if not chunk then
        safeBusy = false
        warn("[@qtrzip] Safe Mode: couldn't load the hub to restart it, try again")
        return false
    end
    if runtime.UpdateQueued then safeBusy = false; return false end
    runtime.UpdateQueued = true
    local settings = private.SafeOriginal or getgenv().HubSettings
    pcall(function() writefile(safeFile, on and "on" or "off") end)
    actualGlobals._BGSI_SafeMode = on
    -- The original scheduler: unloading cancels the hub's own threads.
    realTask.defer(function()
        runtime.Unload()
        actualGlobals._BGSI_UpdateSettings = {revision = runtime.Revision, settings = settings}
        local ok, reason = pcall(chunk)
        actualGlobals._BGSI_UpdateSettings = nil
        if not ok then warn("[@qtrzip] Safe Mode restart failed, run the script again: " .. tostring(reason)) end
    end)
    return true
end

-- // getgenv().bgsiSettings config \\ --
-- Optional executor-side config set before the loadstring. Recognised keys override the
-- saved qtrzip_settings.json values for this run (before any tab or worker reads them);
-- keys this script has no feature for are ignored. Changing a toggle in the UI still saves.
local function applyBgsiSettings()
    local cfg = rawget(actualGlobals, "bgsiSettings")
    if type(cfg) ~= "table" or private.SafeMode then return end
    local hub = getgenv().HubSettings
    local function section(name)
        if type(hub[name]) ~= "table" then hub[name] = {} end
        return hub[name]
    end
    local function sub(t, name) return type(t) == "table" and type(t[name]) == "table" and t[name] or {} end
    local function set(sec, key, value) if value ~= nil then section(sec)[key] = value end end
    local function bool(value) if type(value) == "boolean" then return value end end
    local function str(value) if type(value) == "string" and value ~= "" then return value end end
    local function num(value) if type(value) == "number" then return value end end
    local function has(list, value)
        if type(list) ~= "table" then return false end
        for _, v in ipairs(list) do if v == value then return true end end
        return false
    end
    local function enchantId(name) return (tostring(name):lower():gsub("%s+", "-")) end

    local hatching = sub(cfg, "HATCHING_SETTINGS")
    local webhook = sub(hatching, "WEBHOOK_SETTINGS")
    local rift = sub(hatching, "RIFT_SETTINGS")
    local quest = sub(cfg, "QUEST_SETTINGS")
    local guild = sub(cfg, "GUILD_SETTINGS")
    local potions = sub(cfg, "POTION_SETTINGS")
    local pets = sub(cfg, "PET_SETTINGS")
    local rebirth = sub(cfg, "REBIRTH_MACHINE_SETTINGS")
    local minigame = sub(cfg, "MINIGAME_SETTINGS")
    local enchant = sub(cfg, "ENCHANT_SETTINGS")
    local misc = sub(cfg, "MISC_SETTINGS")
    local christmas = sub(cfg, "CHRISTMAS_2026_EVENT_SETTINGS")
    local debug = sub(cfg, "DEBUG")

    set("updates", "enabled", bool(cfg.AUTO_UPDATE))

    -- Hatching
    set("eggs", "autoHatch", bool(hatching.OPEN_EGGS))
    set("eggs", "selectedEgg", str(hatching.EGG))
    set("eggs", "hideAnim", bool(debug.DISABLE_HATCH_ANIM))
    local bounty = str(hatching.AUTO_EGG_HUNTING)
    if hatching.AUTO_EGG_HUNTING ~= nil then set("eggs", "autoBounty", bounty ~= nil and bounty:lower() == "bounty") end
    local riftBounty = str(rift.AUTO_RIFT_EGG_HUNTING)
    if rift.AUTO_RIFT_EGG_HUNTING ~= nil then set("eggs", "autoRiftBounty", riftBounty ~= nil and riftBounty:lower() == "bounty") end
    set("webhook", "autoRejoin", bool(hatching.REJOIN_IF_NO_HATCHING))

    -- Webhook
    set("webhook", "hatchURL", str(webhook.WEBHOOK))
    set("webhook", "userId", str(webhook.DISCORD_ID))
    if type(webhook.ODDS) == "string" or type(webhook.ODDS) == "number" then set("webhook", "oddsThreshold", tostring(webhook.ODDS)) end
    set("webhook", "hideUsername", bool(webhook.HIDE_USERNAME))

    -- Rifts / chests
    if rift.LOOK_FOR_RIFTS == false then set("rift", "autoEggRift", false) end
    if type(misc.AUTO_CHEST_RIFT) == "boolean" then
        local chests = {["golden-chest"] = "autoGoldenChest", ["royal-chest"] = "autoRoyalChest",
            ["super-chest"] = "autoSuperChest", ["dice-rift"] = "autoDiceChest"}
        for id, key in pairs(chests) do
            set("rift", key, misc.AUTO_CHEST_RIFT and has(misc.RIFT_CHESTS_TO_FIND, id))
        end
    end

    -- Quests
    set("quest", "autoSeason", bool(quest.DO_SEASON_PASS_DAILY) or bool(quest.DO_SEASON_PASS_HOURLY))
    set("quest", "skipTicketPearl", bool(quest.SKIP_TICKET_PEARL_QUESTS))
    set("quest", "autoClaimSeason", bool(quest.CLAIM_SEASON_PASS))
    set("quest", "autoGlobal", bool(quest.DO_GLOBALINCENTIVE_HOURLY))
    set("quest", "autoClaimIncentive", bool(misc.CLAIM_GLOBALINCENTIVE))
    set("auto", "autoFishing", bool(quest.DO_SAILOR_QUEST))

    -- Guild
    set("guild", "autoQuests", bool(guild.DO_GUILD_QUEST))

    -- Potions: the hub runs one normal and one special potion at a time, so the first listed of each is used.
    if type(potions.POTIONS_TO_USE) == "table" then
        local usePotions = potions.USE_POTIONS ~= false
        local normal, special
        for _, name in ipairs(potions.POTIONS_TO_USE) do
            if not normal and has({"Lucky", "Speed", "Mythic", "Coins", "Tickets"}, name) then normal = name end
            if not special and type(name) == "string" and name:find("Elixir", 1, true) then special = name end
        end
        if normal then
            local saved = section("potions").normalSelected
            local level = type(saved) == "string" and saved:match("^" .. normal .. " (%d+)$") or "1"
            set("potions", "normalSelected", normal .. " " .. level)
        end
        if special then set("potions", "specialSelected", special) end
        set("potions", "normalRunning", usePotions and normal ~= nil)
        set("potions", "specialRunning", usePotions and special ~= nil)
    elseif potions.USE_POTIONS == false then
        set("potions", "normalRunning", false)
        set("potions", "specialRunning", false)
    end
    set("potions", "eventRunning", bool(potions.USE_EVENT_ELIXIRS))
    set("shrine", "autoBubble", bool(potions.CLAIM_BLESSING))

    -- Pets
    if type(pets.AUTO_DELETE) == "boolean" then set("pets", "autoDeleteRarity", pets.AUTO_DELETE) end

    set("superTeam", "auto", bool(pets.AUTO_EQUIP_SUPERS))
    if type(pets.SUPERS_TO_EQUIP) == "table" then set("superTeam", "picks", table.clone(pets.SUPERS_TO_EQUIP)) end

    -- Rebirth machine
    set("rebirthCombo", "auto", bool(rebirth.USE_REBIRTH_MACHINE))
    if type(rebirth.SECRETS_TO_FUSE) == "table" and #rebirth.SECRETS_TO_FUSE > 0 then
        set("rebirthCombo", "pets", rebirth.SECRETS_TO_FUSE)
    end
    if type(rebirth.FUSE_RARITY) == "table" and type(rebirth.FUSE_RARITY[1]) == "string" then
        set("rebirthCombo", "variant", rebirth.FUSE_RARITY[1])
    end

    -- Minigames / dice
    set("diceboard", "autoDice", bool(minigame.FOCUS_DICE))
    if minigame.INFINITY_ELIXIR == true then set("diceboard", "targetTile", "Infinity-Elixir") end

    -- Enchants: the Prio enchant (or first listed) fills slot 1, the next fills slot 2.
    set("enchant", "autoEnchant", bool(enchant.ENCHANT_PETS))
    if type(enchant.SECRET_PET_ENCHANTMENTS) == "table" then
        local names = {}
        for name, opts in pairs(enchant.SECRET_PET_ENCHANTMENTS) do
            if type(opts) == "table" and opts.Prio then table.insert(names, 1, name) else table.insert(names, name) end
        end
        if names[1] then set("enchant", "slot1", enchantId(names[1])) end
        if names[2] then set("enchant", "slot2", enchantId(names[2])) end
    end

    -- Misc
    set("auto", "autoPickup", bool(misc.PICKUP_ITEMS_WHILE_HATCHING))
    set("auto", "autoPlaytime", bool(misc.CLAIM_PLAYTIME))
    set("auto", "autoXLIndex", bool(misc.CLAIM_XL_INDEX_REWARDS))
    set("auto", "autoMastery", bool(misc.AUTO_MASTERY))
    set("auto", "autoBubble", bool(misc.BLOW_BUBBLES))
    set("auto", "autoSell", bool(misc.BLOW_BUBBLES))
    set("auto", "autoFragment", bool(misc.USE_SHARD_FRAGMENTS))
    set("auto", "presentRain", bool(misc.GIFT_RAIN))
    set("shrine", "autoPermShrine", bool(misc.USE_PERM_SHRINE))
    set("shrine", "permEgg", str(misc.PERM_SHRINE_EGG))
    set("shrine", "permReroll", bool(misc.REROLL_PERM_SHRINE))
    if type(misc.REROLL_PERM_SHRINE_BUFF) == "table" and type(misc.REROLL_PERM_SHRINE_BUFF[1]) == "string" then
        set("shrine", "permTargetBuff", misc.REROLL_PERM_SHRINE_BUFF[1])
    end
    if type(misc.AUTO_FISH) == "boolean" then set("fishing", "auto", misc.AUTO_FISH) end
    set("fishing", "autoSellWhenFull", bool(misc.AUTO_SELL_FISH))

    -- Christmas event
    set("christmas", "passClaim", bool(christmas.CLAIM_EVENT_REWARDS))
    set("christmas", "pass", bool(christmas.DO_CHRISTMAS_PASS_QUESTS))
    set("christmas", "passReset", bool(christmas.RESTART_CHRISTMAS_PASS))
    set("christmas", "rain", bool(christmas.CHRISTMAS_PRESENT_RAIN))
    set("christmas", "chest", bool(christmas.CLAIM_PEPPERMINT_CHEST))
    set("christmas", "chest", bool(christmas.CLAIM_CHRISTMAS_CHESTS))
    set("christmas", "upgrades", bool(christmas.AUTO_CHRISTMAS_UPGRADES))
    set("christmas", "eggPotions", bool(christmas.AUTO_COAL_GIFTBAG))
    set("christmas", "bellRefill", bool(christmas.REFILL_HOLIDAY_BELLS))
    set("christmas", "bellTarget", num(christmas.HOLIDAY_BELLS_TARGET))
    set("christmas", "bellFarm", bool(christmas.FARM_HOLIDAY_BELLS))
    set("christmas", "wreath", bool(christmas.WREATH_WHEEL))
    set("christmas", "holidayTrack", bool(christmas.CLAIM_HOLIDAY_TRACK))
    set("eggs", "rotateSwitch", bool(christmas.SWITCH_NAUGHTY_NICE))
    set("christmas", "gifts", bool(christmas.GRIND_HOUSES))
    set("shrine", "autoIce", bool(christmas.ICE_SHRINE))
    set("shrine", "iceEgg", str(christmas.ICE_SHRINE_SELECTED_EGG))
    set("shrine", "iceReroll", bool(christmas.REROLL_ICE_SHRINE))
    local iceBuff = christmas.REROLL_ICE_SHRINE_TILL_BUFF
    if type(iceBuff) == "table" then iceBuff = iceBuff[1] end
    set("shrine", "iceTargetBuff", str(iceBuff))
    local icePotion = str(christmas.ICE_SHRINE_POTION)
    if icePotion then
        -- "Mythic" means the evolved (level 7) potion; "Mythic 6" picks a level.
        local name, level = icePotion:match("^(.-)%s+(%d+)$")
        name = name or icePotion
        local canonical = ({lucky = "Lucky", luck = "Lucky", mythic = "Mythic", speed = "Speed",
            coins = "Coins", coin = "Coins", tickets = "Tickets", ticket = "Tickets"})[name:lower()] or name
        set("shrine", "icePotion", canonical .. " " .. (level or "7"))
    end
    local iceAmount = num(christmas.ICE_SHRINE_POTION_AMOUNT)
    if iceAmount and iceAmount > 0 then set("shrine", "iceAmount", math.floor(iceAmount)) end

    -- Shops: items may be display names ("Aurora Elixir") or saved item IDs; {} = buy everything.
    local function list(value) if type(value) == "table" then return value end end
    set("xmasGiftShop", "autoBuy", bool(christmas.BUY_CHRISTMAS_GIFTSHOP))
    set("xmasGiftShop", "items", list(christmas.CHRISTMAS_GIFTSHOP_ITEMS))
    set("xmasCandyShop", "autoBuy", bool(christmas.BUY_CANDYCANE_SHOP))
    set("xmasCandyShop", "items", list(christmas.CANDYCANE_SHOP_ITEMS))
    set("holidayShop", "autoBuy", bool(christmas.BUY_HOLIDAY_BELL_SHOP))
    set("holidayShop", "items", list(christmas.HOLIDAY_BELL_SHOP_ITEMS))
    set("darkMarketShop", "autoBuy", bool(misc.BUY_DARK_MARKET_SHOP))
    set("darkMarketShop", "items", list(misc.DARK_MARKET_ITEMS))

    -- Hatching extras
    set("eggs", "autoSpamE", bool(hatching.SPAM_E))
    set("eggs", "auto4x", bool(hatching.AUTO_5X_EGG))
    set("eggs", "hopLuckEgg", bool(hatching.HOP_FOR_LUCK_EGG))
    if hatching.HOP_FOR_LUCK_EGG == true and hatching.AUTO_5X_EGG == nil then set("eggs", "auto4x", true) end

    -- Webhook extras and activity notifications
    set("webhook", "showPetStats", bool(webhook.SHOW_PET_STATS))
    set("webhook", "rareEggNotify", bool(webhook.RARE_EGG_NOTIFY))
    set("activity", "enabled", bool(webhook.ACTIVITY_NOTIFICATIONS))
    set("activity", "webhookURL", str(webhook.ACTIVITY_WEBHOOK))

    -- Event board
    set("event", "autoAddEvent", bool(misc.USE_BOOST_CRYSTAL))
    if type(misc.EVENTS_TO_LOOK) == "table" and #misc.EVENTS_TO_LOOK > 0 then set("event", "selectedEvents", misc.EVENTS_TO_LOOK) end

    -- Daily streak and mystery boxes
    set("auto", "dailyStreak", bool(misc.DAILY_STREAK))
    set("auto", "autoForfeit", bool(misc.FORFEIT_STREAK))
    set("auto", "autoOpenBox", bool(misc.OPEN_MYSTERY_BOXES))
    set("auto", "selectedBoxes", list(misc.MYSTERY_BOXES_TO_OPEN))
    set("auto", "boxBatch", num(misc.MYSTERY_BOX_BATCH))
    set("auto", "boxDelay", num(misc.MYSTERY_BOX_DELAY))
    set("auto", "autoCondenseBoxes", bool(misc.CONDENSE_MYSTERY_BOX))
    set("auto", "condenserReserve", num(misc.CONDENSER_KEEP_GEMS))

    -- Fishing extras
    set("fishing", "autoEquipBestRod", bool(misc.FISH_EQUIP_BEST_ROD))
    set("fishing", "autoClaimIndex", bool(misc.FISH_CLAIM_INDEX))
    set("fishing", "autoProgress", bool(misc.FISH_BEST_ISLAND))
    set("fishing", "indexSweep", bool(misc.FISH_INDEX_SWEEP))
    set("fishing", "instantReel", bool(misc.FISH_INSTANT_REEL))

    -- Minigames and intro
    set("minigames", "autoCartEscape", bool(minigame.CART_ESCAPE))
    set("minigames", "cartDifficulty", str(minigame.CART_DIFFICULTY))
    set("intro", "enabled", bool(misc.SKIP_INTRO))
    set("effects", "lowGraphics", bool(misc.LOW_GRAPHICS))
    set("effects", "lowestQuality", bool(misc.LOWEST_QUALITY))
    set("effects", "fpsBoost", bool(misc.FPS_BOOST))
    set("effects", "noParticles", bool(misc.DISABLE_PARTICLES))
    set("effects", "hidePets", bool(misc.HIDE_PETS))
    set("effects", "noTextures", bool(misc.REMOVE_TEXTURES))
    set("effects", "fullBright", bool(misc.FULL_BRIGHT))

    print("[@qtrzip] Applied getgenv().bgsiSettings")
end
local okBgsi, bgsiError = pcall(applyBgsiSettings)
if not okBgsi then warn("[@qtrzip] bgsiSettings ignored: " .. tostring(bgsiError)) end

-- // Intro skip \\ --
-- How the game's intro works (Client.Gui.Animations.Intro): it clones Assets.Intro into
-- PlayerGui, disables PlayerGui.ScreenGui, waits for LocalData:IsReady(), then hooks the Play
-- button with ClickableButton (which adds a UIScale to Play.Button). Play runs finish(): it
-- re-enables ScreenGui, destroys the Intro gui and sets Intro.IsPlaying = false.
do
    -- On unless turned off; nothing is saved until the toggle is changed.
    local introSettings = type(getgenv().HubSettings.intro) == "table" and getgenv().HubSettings.intro or {}
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local function introModule()
        local ok, module = pcall(function()
            local source = ReplicatedStorage:FindFirstChild("Client")
            source = source and source:FindFirstChild("Gui")
            source = source and source:FindFirstChild("Animations")
            source = source and source:FindFirstChild("Intro")
            return source and require(source)
        end)
        return ok and type(module) == "table" and module or nil
    end
    local function playButton(intro)
        local play = intro and intro:FindFirstChild("Play")
        local button = play and play:FindFirstChild("Button")
        return button and button:IsA("GuiButton") and button or nil
    end
    -- Skippable once the game has hooked the Play button (it only does that after data loaded).
    local function introSkippable(intro)
        local button = playButton(intro)
        return button ~= nil and button:FindFirstChildOfClass("UIScale") ~= nil
    end
    local function introDone(playerGui)
        local intro = playerGui and playerGui:FindFirstChild("Intro")
        return not (intro and intro.Enabled)
    end
    -- Press Play: call the game's own Activated handler (works without a screen), falling
    -- back to firesignal for executors without getconnections.
    local function pressPlay(button)
        local called = false
        if type(getconnections) == "function" then
            pcall(function()
                for _, connection in ipairs(getconnections(button.Activated)) do
                    local fn = connection.Function
                    if type(fn) == "function" then task.spawn(pcall, fn); called = true
                    elseif connection.Fire then pcall(connection.Fire, connection); called = true end
                end
            end)
        end
        if not called and type(firesignal) == "function" then
            called = pcall(firesignal, button.Activated)
            if not called then called = pcall(firesignal, button.MouseButton1Click) end
        end
        return called
    end
    -- Last resort: do what the game's finish() does.
    local function finishIntro(playerGui, intro)
        pcall(function()
            local screen = playerGui:FindFirstChild("ScreenGui")
            if screen then screen.Enabled = true end
        end)
        pcall(function() intro.Enabled = false end)
        pcall(function() intro:Destroy() end)
        local module = introModule()
        if module then pcall(function() module.IsPlaying = false end) end
        pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
    end
    local introRunning = false
    local function startIntroSkip()
        if introRunning or introSettings.enabled == false then return end
        introRunning = true
        task.spawn(function()
            if not game:IsLoaded() then game.Loaded:Wait() end
            local player = Players.LocalPlayer
            local playerGui = player and player:WaitForChild("PlayerGui", 30)
            local deadline, seen = os.clock() + 240, false
            local seenAt, skippableAt, firstPress, lastPress, presses = nil, nil, nil, 0, 0
            while playerGui and runtime.Active and introSettings.enabled ~= false and os.clock() < deadline do
                local intro = playerGui:FindFirstChild("Intro")
                if intro and intro.Enabled then
                    seen = true
                    seenAt = seenAt or os.clock()
                    local now = os.clock()
                    if introSkippable(intro) then
                        skippableAt = skippableAt or now
                        -- Give the hook 1 s to settle, then press every 3 s (finish() takes ~2 s).
                        if now - skippableAt >= 1 and now - lastPress >= 3 and presses < 4 then
                            lastPress, presses = now, presses + 1
                            firstPress = firstPress or now
                            local ok = pressPlay(playerGui:FindFirstChild("Intro") and playButton(intro))
                            if presses == 1 then print("[startup] pressing Play on the loading screen" .. (ok and "" or " (no click API)")) end
                        end
                    end
                    -- Pressing didn't close it (or the game never hooked Play): finish it ourselves.
                    if (firstPress and now - firstPress >= 12) or (not firstPress and now - seenAt >= 90) then
                        finishIntro(playerGui, intro)
                        print("[startup] closed the loading screen directly")
                        break
                    end
                elseif seen or (intro and not intro.Enabled) then
                    break -- the intro is gone
                end
                task.wait(0.25)
            end
            -- Black-screen guard: once the loading screen is gone, the HUD must be on. The game's
            -- finish() fades a black frame in and out; if that was cut short, put things right.
            local guardUntil = os.clock() + 30
            while playerGui and runtime.Active and os.clock() < guardUntil do
                local intro = playerGui:FindFirstChild("Intro")
                local rejoining = playerGui:FindFirstChild("Rejoining")
                if not (intro and intro.Enabled) and not (rejoining and rejoining.Enabled) then
                    local screen = playerGui:FindFirstChild("ScreenGui")
                    if screen and not screen.Enabled then
                        pcall(function() screen.Enabled = true end)
                        pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
                        print("[startup] turned the HUD back on after the loading screen")
                    end
                    if intro then pcall(function() intro:Destroy() end) end
                    local module = introModule()
                    if module and module.IsPlaying then pcall(function() module.IsPlaying = false end) end
                end
                task.wait(1)
            end
            introRunning = false
        end)
    end
    private.IntroSettings = introSettings
    private.StartIntroSkip = startIntroSkip
    private.IntroDone = introDone
    private.IntroSkippable = introSkippable
    startIntroSkip()
end

-- // Wait for the game to finish loading \\ --
-- ZeroFarm starts the script as soon as the character spawns, before the game's client has
-- built PlayerGui.ScreenGui, loaded profile data or shown its loading screen. Game modules
-- required that early fail ("ScreenGui is not a valid member of PlayerGui"), so wait for each
-- stage first. Every stage has a timeout so a tab without the game's client scripts still runs.
do
    local executor = ""
    pcall(function() executor = tostring((identifyexecutor and identifyexecutor()) or "") end)
    private.IsZeroFarm = executor:find("ZeroPoint", 1, true) ~= nil
    local player = Players.LocalPlayer
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local introSettings = private.IntroSettings or {}
    local function stage(label, timeout, check)
        local deadline, announced = os.clock() + timeout, false
        while runtime.Active and os.clock() < deadline do
            local ok, ready = pcall(check)
            if ok and ready then
                if announced then print("[startup] " .. label .. " ready") end
                return true
            end
            if not announced then announced = true; print("[startup] waiting for " .. label .. "...") end
            task.wait(0.5)
        end
        print("[startup] " .. label .. " not ready after " .. timeout .. " s, continuing")
        return false
    end
    stage("game to load", 60, function() return game:IsLoaded() end)
    stage("character", 60, function()
        local character = player.Character
        return character and character:FindFirstChild("HumanoidRootPart") ~= nil
    end)
    local hasScreen = stage("PlayerGui.ScreenGui", 90, function()
        local playerGui = player:FindFirstChild("PlayerGui")
        return playerGui and playerGui:FindFirstChild("ScreenGui") ~= nil
    end)
    stage("profile data", 90, function()
        local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
        if type(LocalData.IsReady) == "function" and not LocalData:IsReady() then return false end
        local data = LocalData:Get()
        return type(data) == "table" and next(data) ~= nil
    end)
    -- Loading screen: with intro skip on, wait until it has closed; with it off, wait until
    -- it is skippable (the game hooked the Play button after loading data).
    if hasScreen then
        stage("loading screen", 120, function()
            local playerGui = player:FindFirstChild("PlayerGui")
            if private.IntroDone(playerGui) then return true end
            if introSettings.enabled ~= false then return false end
            return private.IntroSkippable(playerGui:FindFirstChild("Intro"))
        end)
    end
    task.wait(1)
    print("[startup] game ready" .. (private.IsZeroFarm and " (ZeroFarm)" or ""))
end

print("[@qtrzip] " .. tostring(runtime.ScriptVersion) .. " r" .. tostring(runtime.Revision) .. ": loading native game UI...")

local function buildNativeUI()
-- TestHub: a local UI adapter built from BGSI's own cloned visuals and item APIs.
-- No native control is reparented or connected to the game's setting remotes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local assets = ReplicatedStorage:WaitForChild("Assets", 15)
local shared = ReplicatedStorage:WaitForChild("Shared", 15)
assert(assets and shared, "[@qtrzip] Game assets did not load")
local function path(root, ...)
	for _, name in ipairs({...}) do root = root and root:FindFirstChild(name) end
	return root
end
local function safeRequire(module)
	if not module then return nil end
	local ok, result = pcall(require, module)
	return ok and result or nil
end
local guiModules = path(ReplicatedStorage, "Client", "Gui")
local guiFrame = safeRequire(path(guiModules, "GuiFrame"))
if guiFrame then
	guiFrame:Initialize("Inventory")
	guiFrame:Initialize("Settings")
end
local palette = assert(safeRequire(path(shared, "Palette")), "[@qtrzip] Shared.Palette unavailable")
local autoButtonColor = assert(safeRequire(path(guiModules, "Utils", "AutoButtonColor")), "[@qtrzip] Native button styling unavailable")
local playLocalSound = safeRequire(path(guiModules, "Utils", "PlayLocalSound"))
local popIn = safeRequire(path(ReplicatedStorage, "Client", "Framework", "Utilities", "Gui", "Animations", "PopIn"))
local dropdownComponent = assert(safeRequire(path(guiModules, "Components", "Dropdown")), "[@qtrzip] Native Dropdown component unavailable")
local itemUtil = safeRequire(path(shared, "Utils", "Stats", "ItemUtil"))
local constants = safeRequire(path(shared, "Constants")) or {}
local nativeScreen = playerGui:FindFirstChild("ScreenGui") or playerGui:WaitForChild("ScreenGui", 10)
-- Close native confirmation prompts (including event purchase confirmations),
-- without closing the event/shop frames themselves. runtime owns these signals.
local observedPromptScreen
local function closeNativePrompt(prompt)
	if not runtime.Active or typeof(prompt) ~= "Instance" or prompt.Name ~= "Prompt" then return end
	task.defer(function()
		if not runtime.Active or not prompt.Parent then return end
		local externalClose = prompt:FindFirstChild("ExternalClose")
		if externalClose and externalClose:IsA("BindableFunction") then
			pcall(externalClose.Invoke, externalClose)
		end
	end)
end
local function observePromptScreen(screen)
	if observedPromptScreen == screen or typeof(screen) ~= "Instance" then return end
	observedPromptScreen = screen
	runtime.Connect(screen.ChildAdded, closeNativePrompt)
	local prompt = screen:FindFirstChild("Prompt")
	if prompt then closeNativePrompt(prompt) end
end
if nativeScreen then observePromptScreen(nativeScreen) end
runtime.Connect(playerGui.ChildAdded, function(child)
	if child.Name == "ScreenGui" then observePromptScreen(child) end
end)
if guiFrame and guiFrame.Changed and type(guiFrame.Changed.Connect) == "function" then
	runtime.Connect(guiFrame.Changed, function(frameName)
		if type(frameName) ~= "string" or not string.find(string.lower(frameName), "prompt", 1, true) then return end
		task.defer(function()
			if runtime.Active and type(guiFrame.GetCurrentlyOpen) == "function"
				and guiFrame:GetCurrentlyOpen() == frameName then
				guiFrame:Close()
			end
		end)
	end)
end
local nativeInventory = assert(nativeScreen and (nativeScreen:FindFirstChild("Inventory") or nativeScreen:WaitForChild("Inventory", 15)), "[@qtrzip] ScreenGui.Inventory is not loaded")
local inventoryFrame = assert(path(nativeInventory, "Frame"), "[@qtrzip] Inventory.Frame is missing")
local nativeSettings = path(nativeScreen, "Settings", "Frame")
local nativeButton = path(inventoryFrame, "Tray", "Buttons", "Buttons", "Best", "Button")
local nativeRow, nativeCategory
local settingsList = path(nativeSettings, "Main", "ScrollingFrame")
if settingsList then
	for _, object in ipairs(settingsList:GetDescendants()) do
		if object:IsA("Frame") and object:FindFirstChild("Information") and object:FindFirstChild("Action") then
			nativeRow = object
			local category = object.Parent and object.Parent.Parent
			if category and category:FindFirstChild("Items") and category:FindFirstChild("Label") then nativeCategory = category end
			nativeButton = path(object, "Action", "Dropdown", "Button") or nativeButton
			break
		end
	end
end
assert(nativeRow, "[@qtrzip] Native Settings rows are not loaded; open game Settings once and rerun")
assert(nativeCategory, "[@qtrzip] Native Settings category template is unavailable")
assert(nativeButton, "[@qtrzip] Native action button is unavailable")
local prototypeDropdown = dropdownComponent.new(nativeButton, {Items = {"@qtrzip"}, DefaultValue = 1, Width = "Target", MaxItemsVisible = 6})
local dropdownShell = prototypeDropdown._floater:Clone()
local dropdownRow = prototypeDropdown._frames[1]:Clone()
prototypeDropdown:Destroy()
local textSample = nativeRow and nativeRow:FindFirstChildWhichIsA("TextLabel", true)
	or path(assets, "Intro", "Play", "Button", "Label")
local nativeFont = textSample and textSample.FontFace or Font.fromEnum(Enum.Font.FredokaOne)
local colors = {
	panel = Color3.fromRGB(13, 48, 91), card = Color3.fromRGB(23, 66, 111),
	muted = Color3.fromRGB(174, 210, 239), text = Color3.new(1, 1, 1),
	stroke = Color3.fromRGB(5, 27, 61), cyan = Color3.fromRGB(0, 216, 236),
	green = Color3.fromRGB(82, 255, 51), red = Color3.fromRGB(255, 99, 100),
}
local connections = {}
local library = { Version = "2026.11.05.20", Windows = {}, ModuleErrors = {} }
local function connect(signal, fn)
	local connection = signal:Connect(fn)
	table.insert(connections, connection)
	return connection
end
local function create(class, props, parent)
	local object = Instance.new(class)
	for key, value in pairs(props or {}) do object[key] = value end
	object.Parent = parent
	return object
end
local function corner(object, radius)
	local existing = object:FindFirstChildOfClass("UICorner")
	if existing then existing.CornerRadius = UDim.new(0, radius); return end
	create("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end
local function stroke(object, thickness, color)
	local existing = object:FindFirstChildOfClass("UIStroke")
	if existing then existing.Thickness = thickness; existing.Color = color; return end
	create("UIStroke", {Thickness = thickness, Color = color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, object)
end
local function cloneNative(source, zIndex)
	assert(source and source.Archivable, "[@qtrzip] Native template cannot be cloned")
	local object = source:Clone()
	local function clean(node, depth)
		if node:IsA("BaseScript") or node:IsA("ModuleScript") then node:Destroy(); return end
		if node:IsA("GuiObject") then
			node.ZIndex = (zIndex or 1) + depth
			node.Interactable = true
			node.Active = node:IsA("GuiButton") or node:IsA("TextBox") or node:IsA("ScrollingFrame")
		end
		if node:IsA("GuiButton") then
			for _, key in ipairs({"BaseAutoColor", "PressAutoColor", "EnterAutoColor", "Pressed", "ButtonActivated"}) do node:SetAttribute(key, nil) end
			node.Active = true
			node.Modal = false
		end
		if node:IsA("TextBox") then node.TextEditable = true end
		if node:IsA("UIScale") then node.Scale = 1 end
		for _, child in ipairs(node:GetChildren()) do clean(child, depth + 1) end
	end
	clean(object, 0)
	if object:IsA("GuiObject") then object.Visible = true end
	return object
end
local function clearContent(object)
	for _, child in ipairs(object:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
end
local function getLabel(object)
	local candidate = object:FindFirstChild("Label")
	if candidate and candidate:IsA("TextLabel") then return candidate end
	return object:FindFirstChildWhichIsA("TextLabel", true)
end
local function label(parent, text, size, color)
	return create("TextLabel", {
		BackgroundTransparency = 1, Text = tostring(text or ""), TextSize = size or 16,
		FontFace = nativeFont, TextColor3 = color or colors.text,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 0.7,
		TextStrokeColor3 = colors.stroke, ZIndex = parent.ZIndex + 1,
	}, parent)
end
local animatedButtons = setmetatable({}, {__mode = "k"})
local function animateButton(object)
	if animatedButtons[object] then return end
	local state = {Hover = false, Press = false}; animatedButtons[object] = state
	for _, child in ipairs(object:GetChildren()) do if child:IsA("UIScale") then child:Destroy() end end
	object.AnchorPoint = Vector2.new(0.5, 0.5); object.Position = UDim2.fromScale(0.5, 0.5)
	local scale = create("UIScale", {Scale = 1}, object)
	local function render()
		if state.Tween then state.Tween:Cancel() end
		state.Tween = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{Scale = state.Press and 0.985 or (state.Hover and 1.012 or 1)})
		state.Tween:Play()
	end
	local function sound(name) if playLocalSound then pcall(playLocalSound, name) end end
	connect(object.MouseEnter, function()
		if not object.Active or library.Destroyed then return end
		state.Hover = true; sound("ButtonHover"); render()
	end)
	connect(object.MouseLeave, function() state.Hover = false; state.Press = false; render() end)
	connect(object.MouseButton1Down, function()
		if not object.Active or library.Destroyed then return end
		state.Press = true; sound("ButtonRelease"); render()
	end)
	connect(object.MouseButton1Up, function()
		if not object.Active or library.Destroyed then return end
		state.Press = false; sound("ButtonPress"); render()
	end)
end

local function button(parent, text, colorName, prototype)
	local parentZ = parent:IsA("GuiObject") and parent.ZIndex or 1
	local result = cloneNative(prototype or nativeButton, parentZ + 2)
	result.Name = "QtrzipButton"
	result.Parent = parent
	local textLabel = assert(getLabel(result), "[@qtrzip] Native button label missing")
	textLabel.Text = text
	local function paint(name)
		autoButtonColor(result, palette.Button[name] or palette.Button.Blue)
	end
	paint(colorName or "Blue")
	animateButton(result)
	return result, textLabel, paint
end
local root = create("ScreenGui", {
	Name = "@qtrzip", ResetOnSpawn = false, DisplayOrder = 1000100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = false,
}, playerGui)
library.ScreenGui = root
if type(onTestHubUiCreated) == "function" then onTestHubUiCreated(library) end
if type(onTestHubDecorateVersion) == "function" then onTestHubDecorateVersion(nativeScreen) end
-- Compatibility names in afbq's setup; all overlays use the same private root.
library.NotificationGui, library.DropdownGui, library.TooltipGui = root, root, root
function library:SetParent(parent) root.Parent = parent end
local pickerGui = create("ScreenGui", {Name = "QtrzipPickers", ResetOnSpawn = false,
	DisplayOrder = root.DisplayOrder + 1, IgnoreGuiInset = root.IgnoreGuiInset, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, playerGui)
library.PickerGui = pickerGui
local overlay = create("Frame", {Name = "Overlay", BackgroundTransparency = 1, Active = false, Visible = false,
	Size = UDim2.fromScale(1, 1), ZIndex = 1}, pickerGui)

-- Data is required lazily, and only visible dropdown rows create icon instances.
local dataCache, descriptorCache, descriptorCount = {}, {}, 0
local ICON_CACHE_PATHS = {["Pets"] = "icon-cache/pets/c02db8e8a4af7f7a608a.json", ["Eggs"] = "icon-cache/eggs/6405213f97595ca11853.json", ["Potions"] = "icon-cache/potions/1a118864dde19ad30b7c.json", ["Powerups"] = "icon-cache/items/4bebc8dd6f09f2fa9c1c.json", ["Runes"] = "icon-cache/runes/94300c82e67fcacb74cd.json", ["Currency"] = "icon-cache/currencies/b46ca67766fa727be10e.json", ["PermanentBuffs"] = "icon-cache/buffs/bce297260a2649fb763f.json", ["Fish"] = "icon-cache/fish/a1203d66075786101cf9.json", ["FishingRods"] = "icon-cache/fishing/rods/201dab1dfd4e6c587b92.json", ["FishingBait"] = "icon-cache/fishing/bait/6dde680cade1243467e7.json", ["FishingBobbers"] = "icon-cache/fishing/bobbers/6977768e97a959ca43fb.json"}
local iconCatalogs, iconCatalogPending = {}, {}
local function cachedImage(category, name, variant)
	local catalog = iconCatalogs[category]
	if catalog then
		local record = catalog[name]
		if record and record.images then return record.images[variant or "Image"] or record.images.Normal end
	end
	local remotePath = ICON_CACHE_PATHS[category]
	if remotePath and not iconCatalogPending[category] then
		iconCatalogPending[category] = true
		task.spawn(function()
			local ok, result = pcall(function()
				local disk = "QtrzipIconCache/" .. remotePath:match("([^/]+)$")
				local function decode(source)
					local value = HttpService:JSONDecode(source)
					assert(value.schema == 1 and value.category == category and type(value.entries) == "table")
					return value.entries
				end
				if isfile and readfile then
					local valid, entries = pcall(function() if isfile(disk) then return decode(readfile(disk)) end end)
					if valid and entries then return entries end
				end
				local source = game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/" .. remotePath, true)
				local entries = decode(source)
				if makefolder and writefile then pcall(function() if not isfolder or not isfolder("QtrzipIconCache") then makefolder("QtrzipIconCache") end; writefile(disk, source) end) end
				return entries
			end)
			if ok then iconCatalogs[category] = result; table.clear(descriptorCache) end
		end)
	end
	local ready = iconCatalogs[category]
	local record = ready and ready[name]
	if record and record.images then return record.images[variant or "Image"] or record.images.Normal end
	return nil
end
local function data(name)
	if dataCache[name] == nil then dataCache[name] = safeRequire(path(shared, "Data", name)) or false end
	return dataCache[name] or nil
end
local lookupIndexes = {}
local function normalized(value) return tostring(value):lower():gsub("[%s%p]", "") end
local function findEntry(category, value)
	local entries = data(category)
	if not entries then return nil end
	entries = entries.Data or entries
	if entries[value] then return entries[value], value end
	local index = lookupIndexes[category]
	if not index then
		index = {}; lookupIndexes[category] = index
		for name, entry in pairs(entries) do
			if type(name) == "string" and type(entry) == "table" then index[normalized(name)] = name end
		end
	end
	local name = index[normalized(value)]
	return name and entries[name], name
end
local function resolve(value, context)
	if type(value) == "table" and value.Item then return {item = value.Item} end
	if type(value) == "table" and value.Icon then return {image = value.Icon} end
	local raw = tostring(type(value) == "table" and (value.Title or value.Value) or value)
	local key = tostring(context or "") .. ":" .. raw
	if descriptorCache[key] then return descriptorCache[key] end
	local descriptor
	local egg, eggName = findEntry("Eggs", raw)
	if egg then
		local image = egg.Image or cachedImage("Eggs", eggName)
		if type(image) == "string" and image ~= constants.UnknownImage and image ~= "" then descriptor = {image = image}
		else descriptor = {model = path(assets, "Eggs", eggName)} end
	end
	local rune, tier = raw:match("^(.-)%s+[Tt]ier%s*(%d+)$")
	if not descriptor and rune then
		local entry, name = findEntry("Runes", rune)
		if not entry then entry, name = findEntry("Runes", rune:gsub("%s*[Rr]une$", "")) end
		if entry then
			local tierData = entry.Tiers and entry.Tiers[tonumber(tier)]
			descriptor = {image = tierData and tierData.Icon or cachedImage("Runes", name, "Tier" .. tier),
				item = {Type = "Rune", Name = name, Tier = tonumber(tier)}}
		end
	end
	if not descriptor then
		for _, kind in ipairs({{"Potions", "Potion"}, {"Powerups", "Powerup"}, {"Pets", "Pet"}, {"PermanentBuffs", "PermanentBuff"}, {"FishingRods", "FishingRod"}, {"FishingBait", "Bait"}, {"FishingBobbers", "Bobber"}, {"Fish", "Fish"}}) do
			local entry, name = findEntry(kind[1], raw)
			local level
			if not entry and kind[2] == "Potion" then
				level = tonumber(raw:match("[Ll]evel%s*(%d+)$")) or tonumber(raw:match("%s+(%d+)$"))
				local base = raw:gsub("%s+[Ll]evel%s*%d+$", ""):gsub("%s+%d+$", "")
				entry, name = findEntry(kind[1], base)
			end
			if entry then
				local image = entry.Image or entry.Icon or (entry.Images and entry.Images.Normal) or cachedImage(kind[1], name)
				descriptor = {image = type(image) == "string" and image or nil, item = {Type = kind[2], Name = name, Level = level or 1}}
				break
			end
		end
	end
	if not descriptor then
		local currency, name = findEntry("Currency", raw)
		if currency then descriptor = {image = currency.Image or cachedImage("Currency", name), item = {Type = "Currency", Currency = name}} end
	end
	descriptor = descriptor or {fallback = raw:sub(1, 1):upper()}
	descriptorCount += 1
	if descriptorCount > 512 then table.clear(descriptorCache); descriptorCount = 1 end
	descriptorCache[key] = descriptor
	return descriptor
end

local function clearIcon(host)
	if itemUtil then pcall(itemUtil.UpdateIcon, itemUtil, host, nil) end
	for _, child in ipairs(host:GetChildren()) do child:Destroy() end
end
local function renderIcon(host, value, context)
	clearIcon(host)
	local descriptor = resolve(value, context)
	local image = create("ImageLabel", {
		Name = "Label", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit, ZIndex = host.ZIndex + 1,
	}, host)
	if type(descriptor.image) == "string" and descriptor.image ~= "" and descriptor.image ~= constants.UnknownImage then
		image.Image = descriptor.image; return
	end
	if descriptor.item and itemUtil then

		local ok = pcall(itemUtil.UpdateIcon, itemUtil, host, descriptor.item)
		if ok then image.Position = UDim2.fromScale(0.5, 0.5); return end
	end
	if descriptor.model then
		image.Visible = false
		local viewport = create("ViewportFrame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = host.ZIndex + 1,
			Ambient = Color3.fromRGB(210, 210, 210), LightColor = Color3.new(1, 1, 1)}, host)
		local world = create("WorldModel", {}, viewport)
		local clone = descriptor.model:Clone()
		for _, child in ipairs(clone:GetDescendants()) do
			if child:IsA("BaseScript") or child:IsA("ModuleScript") or child:IsA("ParticleEmitter") or child:IsA("Trail") then child:Destroy()
			elseif child:IsA("BasePart") then child.Anchored = true; child.CanCollide = false end
		end
		clone.Parent = world
		local cf, size
		if clone:IsA("Model") then cf, size = clone:GetBoundingBox() else cf, size = clone.CFrame, clone.Size end
		local distance = math.max(size.X, size.Y, size.Z) * 1.9
		local camera = create("Camera", {FieldOfView = 36, CFrame = CFrame.lookAt(cf.Position + Vector3.new(distance * 0.2, distance * 0.15, distance), cf.Position)}, viewport)
		viewport.CurrentCamera = camera
	elseif type(descriptor.image) == "string" and descriptor.image ~= "" then image.Image = descriptor.image
	else
		image.Visible = false
		local initial = label(host, descriptor.fallback or "?", 18, colors.cyan)
		initial.Size = UDim2.fromScale(1, 1); initial.TextXAlignment = Enum.TextXAlignment.Center
	end
end
library.ResolveIcon = resolve
library.RenderIcon = renderIcon

-- Keep the inventory's complete artwork and layout instead of rebuilding its shell.
-- The native Inventory wrapper contains the fullscreen dimmer/input backdrop.
-- Copy only its actual window into a fresh transparent, passive holder.
local function nativeSearchBox(parent, name, placeholder)
	-- A single compact field: no inventory wrapper, magnifier, or nested artwork.
	local shell = create("Frame", {Name = name, BackgroundColor3 = Color3.fromRGB(8, 75, 126),
		BorderSizePixel = 0, AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(0, 3),
		Size = UDim2.new(1, 0, 1, -6), ClipsDescendants = true, Active = false,
		ZIndex = parent.ZIndex + 1}, parent)
	corner(shell, 8); stroke(shell, 2, colors.stroke)
	local input = create("TextBox", {Name = "TextBox", BackgroundTransparency = 1, BorderSizePixel = 0,
		AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
		AutomaticSize = Enum.AutomaticSize.None, Text = "", PlaceholderText = placeholder or "Search...",
		ClearTextOnFocus = false, TextEditable = true, Active = true, Interactable = true,
		FontFace = nativeFont, TextSize = 20, TextScaled = false, TextWrapped = false, MultiLine = false,
		TextColor3 = colors.text, PlaceholderColor3 = colors.muted, TextTransparency = 0, TextStrokeTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.None, ClipsDescendants = true, ZIndex = shell.ZIndex + 1}, shell)
	return shell, input
end

local holder = create("Frame", {Name = "QtrzipHolder", BackgroundTransparency = 1, Active = false,
	Size = UDim2.fromScale(1, 1), ZIndex = 2}, root)
local panel = cloneNative(nativeSettings, 2)
panel.Parent = holder
panel.Name = "Window"; panel.Visible = true
for _, target in ipairs({holder, panel}) do
	for _, child in ipairs(target:GetChildren()) do
		if child:IsA("UIAspectRatioConstraint") or child:IsA("UISizeConstraint") then child:Destroy() end
	end
end
local baseWidth, baseHeight = 760, 532
local desiredWidth, desiredHeight = 600, 420
panel.Size = UDim2.fromOffset(baseWidth, baseHeight)
panel.AnchorPoint = Vector2.new(0.5, 0.5); panel.Position = UDim2.fromScale(0.5, 0.5)
local panelScale = panel:FindFirstChildOfClass("UIScale") or create("UIScale", {Scale = 1}, panel)
local header = assert(path(panel, "Top"), "[@qtrzip] Native Inventory.Top missing")
header.Active = true
header.AnchorPoint = Vector2.zero; header.Position = UDim2.fromOffset(0, 0)
local heading = path(header, "Title", "Title") or path(header, "Title")
if not (heading and heading:IsA("TextLabel")) then heading = getLabel(header) end
assert(heading, "[@qtrzip] Native Settings title missing")
heading.Text = ""; heading.Visible = false; heading.TextScaled = false
header.Size = UDim2.new(1, 0, 0, 64)
local titleHost = heading.Parent == header and heading or heading.Parent
titleHost.AnchorPoint = Vector2.zero; titleHost.Position = UDim2.fromOffset(16, 8); titleHost.Size = UDim2.new(1, -100, 0, 72)
if titleHost ~= heading then heading.Size = UDim2.fromScale(1, 1) end
titleHost.Visible = false
local dragHandle = create("Frame", {Name = "DragHandle", BackgroundTransparency = 1, Active = true,
	Position = UDim2.fromOffset(170, 0), Size = UDim2.new(1, -240, 0, 64), ZIndex = header.ZIndex + 12}, panel)
local close = assert(path(header, "Close", "Button"), "[@qtrzip] Native close button missing")
close.Parent.AnchorPoint = Vector2.new(1, 0)
close.Parent.Position = UDim2.new(1, -14, 0, 8); close.Parent.Size = UDim2.fromOffset(44, 44)
close.AnchorPoint = Vector2.zero; close.Position = UDim2.fromOffset(0, 0); close.Size = UDim2.fromScale(1, 1)
-- Keep a full-size click target and give the X a modest inset inside it.
if close:IsA("ImageButton") and type(close.Image) == "string" and close.Image ~= "" then
	create("ImageLabel", {Name = "CloseGlyph", BackgroundTransparency = 1,
		Image = close.Image, ImageColor3 = close.ImageColor3,
		ImageRectOffset = close.ImageRectOffset, ImageRectSize = close.ImageRectSize,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34), ScaleType = Enum.ScaleType.Fit,
		Active = false, ZIndex = close.ZIndex + 2}, close)
	close.ImageTransparency = 1
end
for _, child in ipairs(close:GetChildren()) do
	if (child:IsA("ImageLabel") or child:IsA("TextLabel")) and child.Name ~= "Background" then
		child.AnchorPoint = Vector2.new(0.5, 0.5); child.Position = UDim2.fromScale(0.5, 0.5)
		child.Size = UDim2.fromOffset(34, 34)
		if child:IsA("TextLabel") then child.TextScaled = false; child.TextSize = 34 end
	end
end
close.BackgroundTransparency = 0
corner(close, 10); stroke(close, 2, colors.stroke)
autoButtonColor(close, palette.Button.Red)
animateButton(close)

local topLeft = path(header, "Left")
if topLeft then
	for _, child in ipairs(topLeft:GetChildren()) do if child:IsA("GuiObject") then child.Visible = false end end
end
local tray = create("Frame", {Name = "ControlSearch", BackgroundTransparency = 1, ZIndex = panel.ZIndex + 5,
	AnchorPoint = Vector2.zero, Position = UDim2.new(0, 168, 1, -54), Size = UDim2.new(1, -190, 0, 40)}, panel)
local searchShell, search = nativeSearchBox(tray, "InventorySearch", "Search this tab...")
local body = assert(path(panel, "Main"), "[@qtrzip] Native Settings.Main missing")
local pagePrototype = path(body, "ScrollingFrame")
assert(pagePrototype and pagePrototype:IsA("ScrollingFrame"), "[@qtrzip] Native inventory scroll panel missing")
pagePrototype = cloneNative(pagePrototype, 3)
body.ScrollingFrame:Destroy()
body.AnchorPoint = Vector2.zero; body.Position = UDim2.fromOffset(168, 64); body.Size = UDim2.new(1, -184, 1, -126)
local side = assert(path(panel, "Sidebar"), "[@qtrzip] Native sidebar missing")
local nativeButtons = assert(side:FindFirstChild("Buttons"), "[@qtrzip] Native sidebar buttons missing")
local tabPrototypes = {}
for _, child in ipairs(nativeButtons:GetChildren()) do
	if child:IsA("GuiObject") and child:FindFirstChild("Button") then tabPrototypes[child.Name] = cloneNative(child, 4) end
end
local defaultTab = select(2, next(tabPrototypes))
assert(defaultTab, "[@qtrzip] Native sidebar tab template missing")
local sidebar = create("ScrollingFrame", {Name = "QtrzipTabs", BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3, ClipsDescendants = true, ZIndex = nativeButtons.ZIndex}, side)
nativeButtons.Visible = false
local nativeLayout = nativeButtons:FindFirstChildOfClass("UIListLayout")
local sidebarLayout = nativeLayout and nativeLayout:Clone() or create("UIListLayout", {}, nil)
sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder; sidebarLayout.Parent = sidebar
sidebarLayout.Padding = UDim.new(0, 6)
create("UIPadding", {PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, sidebar)
side.AnchorPoint = Vector2.zero; side.Position = UDim2.fromOffset(12, 64); side.Size = UDim2.new(0, 144, 1, -80)
local window = {Tabs = {}, Native = panel, Opened = true, TabsByTitle = {}, Scale = panelScale}
local resizeGrip = create("TextButton", {Name = "ResizeGrip", Text = "//", FontFace = nativeFont, TextSize = 22,
	TextColor3 = colors.text, BackgroundTransparency = 1, Size = UDim2.fromOffset(32, 32),
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), ZIndex = panel.ZIndex + 20}, panel)
window.DragHandle = dragHandle; window.ResizeGrip = resizeGrip; window.CloseButton = close
library.Window = window
local activeTab, popup, popupOwner
local function closePopup()
	if popup then popup.Visible = false end
	overlay.Visible = false
	if popupOwner then
		for _, icon in pairs(popupOwner.NativeIcons or {}) do clearIcon(icon) end
		popupOwner.NativeIcons = nil
		local chevron = popupOwner.Action and popupOwner.Action:FindFirstChild("Chevron")
		if chevron then chevron.Rotation = 0 end
		local nativePicker = popupOwner.NativePicker
		popupOwner.NativePicker = nil
		if nativePicker then nativePicker:Destroy(); popup = nil end
		for _, cell in ipairs(popupOwner.pool or {}) do clearIcon(cell.icon); cell.button.Visible = false end
		popupOwner.pool = nil
	end
	popupOwner = nil
end
local topbarLoading = false
local function ensureTopbar()
	if library.TopbarIcon then library.TopbarIcon:setEnabled(not window.Opened); return end
	if topbarLoading or library.Destroyed then return end
	topbarLoading = true
	task.spawn(function()
		local ok, Icon = pcall(function()
			assert(type(onTestHubGetTopbar) == "function", "TopbarPlus loader unavailable")
			return onTestHubGetTopbar()
		end)
		topbarLoading = false
		if library.Destroyed then return end
		if not ok then warn("[@qtrzip] TopbarPlus: " .. tostring(Icon) .. "; use K to reopen"); return end
		local icon
		local made, reason = pcall(function()
			icon = Icon.new(); library.TopbarIcon = icon
			icon:setName("Bgsiscript"):setLabel("@qtrzip"):align("Left")
			icon:setOrder(10):setCaption("Open hub [K]"):setDestroyOnRespawn(false)
		end)
		if not made then
			if icon then pcall(function() icon:destroy() end) end
			library.TopbarIcon = nil
			warn("[@qtrzip] TopbarPlus setup failed: " .. tostring(reason) .. "; use K to reopen")
			return
		end
		connect(icon.selected, function()
			if library.Destroyed then return end
			icon:deselect(); window:Open()
		end)
		icon:setEnabled(not window.Opened)
	end)
end
function window:Open()
	local wasOpen = self.Opened
	self.Opened = true; panel.Visible = true
	if library.TopbarIcon then library.TopbarIcon:setEnabled(false) end
	if not wasOpen and popIn then
		local target = panel.Position
		pcall(popIn, panel, UDim2.new(target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset + 12), target)
	end
	if activeTab then for _, control in ipairs(activeTab.Controls) do if control.UpdateIcon then control:UpdateIcon() end end end
end
function window:Close()
	closePopup(); self.Opened = false; panel.Visible = false; ensureTopbar()
	if activeTab then for _, control in ipairs(activeTab.Controls) do if control.Icon then clearIcon(control.Icon) end end end
end
function window:Toggle() if self.Opened then self:Close() else self:Open() end end
function window:SetToggleKey(key) self.ToggleKey = key end
function window:EditOpenButton(_) end
connect(close.Activated, function() window:Close() end)
local function status(message, failed)
	if failed then warn("[@qtrzip] " .. tostring(message)) end
end
function library:ModuleFailed(message)
	table.insert(self.ModuleErrors, message)
	status("Load error: " .. tostring(message), true)
end
function library:ModulesReady()
	if not self.UnloadControl then
		local misc = window:Tab({Title = "Misc"})
		if type(onTestHubSetupUpdates)=="function" then onTestHubSetupUpdates(misc) end
		misc:Section({Title = "Session"})
		self.UnloadControl = misc:Button({Title = "Unload Script", Desc = "Stops this hub and restores tracked local changes. Your config stays saved.", Callback = function()
			if type(onTestHubUnload) == "function" then onTestHubUnload() else library:Destroy() end
		end})
	end
	-- Startup diagnostics are recorded in ModuleErrors and the console.
end
local function invoke(control, value)
	if not control.Callback then return end
	task.spawn(function()
		local ok, err = pcall(control.Callback, value)
		if not ok then warn("[@qtrzip] " .. control.Title .. ": " .. tostring(err)); status("Error in " .. control.Title .. " (see console)", true) end
	end)
end
local function applyFilter()
	if not activeTab then return end
	local query = search.Text:lower()
	local section, sectionMatches
	for _, control in ipairs(activeTab.Controls) do
		if control.Kind == "Section" then
			if section then section.Frame.Visible = query == "" or sectionMatches end
			section = control; sectionMatches = false
			control.Frame.Visible = query == ""
		else
			local matches = query == "" or (control.Title .. " " .. control.Description):lower():find(query, 1, true) ~= nil
			control.Frame.Visible = matches
			sectionMatches = sectionMatches or matches
		end
	end
	if section then section.Frame.Visible = query == "" or sectionMatches end
end
connect(search:GetPropertyChangedSignal("Text"), applyFilter)
local controls = {}
local function resize()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	-- Window dimensions change independently of native font/control scale.
	local scale = math.max(0.25, math.min(600 / baseWidth, (viewport.X - 24) / baseWidth))
	local logicalHeight = math.clamp(desiredHeight / scale, 360, math.max(360, (viewport.Y - 60) / scale))
	panelScale.Scale = scale
	local logicalWidth = math.min(desiredWidth, viewport.X - 24) / scale
	panel.Size = UDim2.fromOffset(logicalWidth, logicalHeight)
	window.Width = logicalWidth * scale; window.Height = logicalHeight * scale
	for _, control in ipairs(controls) do if control.Layout then control:Layout(false) end end
	closePopup()
end
local cameraConnection
local function bindCamera()
	if cameraConnection then cameraConnection:Disconnect() end
	if workspace.CurrentCamera then cameraConnection = connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), resize) end
	resize()
end
connect(workspace:GetPropertyChangedSignal("CurrentCamera"), bindCamera)
bindCamera()
local drag, dragInput, dragStart, panelStart
local resizing, resizeInput, resizeStart, resizeWidth, resizeHeight
local function containsPoint(object, point)
	local p, s = object.AbsolutePosition, object.AbsoluteSize
	return point.X >= p.X and point.Y >= p.Y and point.X <= p.X + s.X and point.Y <= p.Y + s.Y
end
local function startDrag(input)
	drag = true; dragInput = input; dragStart = input.Position; panelStart = panel.Position
end
local function startResize(input)
	resizing = true; resizeInput = input; resizeStart = input.Position
	resizeWidth, resizeHeight = window.Width, window.Height; closePopup()
end
connect(dragHandle.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		startDrag(input)
	end
end)
connect(resizeGrip.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		startResize(input)
	end
end)
connect(UserInputService.InputChanged, function(input)
	if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input == resizeInput) then
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 600)
		local delta = input.Position - resizeStart
		desiredWidth = math.clamp(resizeWidth + delta.X, math.min(340, viewport.X - 24), math.max(340, viewport.X - 24))
		desiredHeight = math.clamp(resizeHeight + delta.Y, 240, math.max(240, viewport.Y - 60))
		resize(); return
	end
	if not drag then return end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= dragInput then return end
	local delta = input.Position - dragStart
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 600)
	local half = panel.AbsoluteSize / 2
	local center = Vector2.new(panelStart.X.Scale * viewport.X + panelStart.X.Offset + delta.X, panelStart.Y.Scale * viewport.Y + panelStart.Y.Offset + delta.Y)
	center = Vector2.new(math.clamp(center.X, half.X, math.max(half.X, viewport.X - half.X)), math.clamp(center.Y, half.Y, math.max(half.Y, viewport.Y - half.Y - 36)))
	panel.Position = UDim2.fromOffset(center.X, center.Y)
end)
connect(UserInputService.InputEnded, function(input)
	if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
	if input == resizeInput or input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
end)
connect(UserInputService.InputBegan, function(input, processed)
	if not processed and not UserInputService:GetFocusedTextBox() and input.KeyCode == (window.ToggleKey or Enum.KeyCode.K) then window:Toggle() end
	if input.KeyCode == Enum.KeyCode.Escape and popupOwner then closePopup() end
	local pointer = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	-- Route our own header/nav hit regions directly; native decorative children
	-- must not swallow dragging or selection before Activated reaches the button.
	if pointer and window.Opened and input.Position and not (popupOwner and containsPoint(popup, input.Position)) then
		if containsPoint(resizeGrip, input.Position) then startResize(input)
		elseif containsPoint(dragHandle, input.Position) then startDrag(input)
		elseif containsPoint(sidebar, input.Position) then
			for _, tab in ipairs(window.Tabs) do
				if tab.NavigationButton.Visible and containsPoint(tab.NavigationButton, input.Position) then tab:Select(); break end
			end
		end
	end
	if popupOwner and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local point = Vector2.new(input.Position.X, input.Position.Y)
		local function contains(object)
			local p, s = object.AbsolutePosition, object.AbsoluteSize
			return point.X >= p.X and point.Y >= p.Y and point.X <= p.X + s.X and point.Y <= p.Y + s.Y
		end
		if not contains(popup) and not contains(popupOwner.Action) then closePopup() end
	end
end)

local methods = {}
methods.__index = methods
function methods:SetTitle(text) self.Title = tostring(text); self.Label.Text = self.Title; applyFilter() end
function methods:SetDesc(text)
	self.Description = tostring(text)
	if self.Desc then self.Desc.Text = self.Description; self.Desc.Visible = self.Description ~= "" end
	self:Layout(false); applyFilter()
end
function methods:SetIcon(asset)
	local image = type(asset) == "string" and (asset:match("^rbxassetid://%d+$") or asset:match("^rbxasset://.+$")) or nil
	if image and not self.StatusIcon then
		self.StatusIcon = create("ImageLabel", {Name = "GameStatusIcon", BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0),
			Size = UDim2.fromOffset(40, 40), ScaleType = Enum.ScaleType.Fit,
			Active = false, ZIndex = self.Label.ZIndex}, self.Information)
	end
	if self.StatusIcon then self.StatusIcon.Image = image or ""; self.StatusIcon.Visible = image ~= nil end
	self:Layout(false)
end
function methods:Lock() self.Locked = true; if self.Action then self.Action.Active = false end end
function methods:Unlock() self.Locked = false; if self.Action then self.Action.Active = true end end
function methods:Layout(narrow)
	if self.Kind == "Section" then return end
	local actionable = self.Kind ~= "Paragraph" and self.Kind ~= "Section"
	local height = self.Description ~= "" and 88 or 50
	local width = (self.Kind == "Dropdown" or self.Kind == "Input") and 250 or (self.Kind == "Toggle" and 80 or 200)
	self.Frame.Size = UDim2.new(1, 0, 0, height)
	self.Information.AnchorPoint = Vector2.zero; self.Information.Position = UDim2.fromOffset(6, 4)
	self.Information.Size = UDim2.new(1, actionable and -width - 28 or -20, 1, -8)
	self.Information.ClipsDescendants = false
	local iconInset = self.StatusIcon and self.StatusIcon.Visible and 48 or 2
	self.Label.AnchorPoint = Vector2.zero; self.Label.Position = UDim2.fromOffset(iconInset, 0)
	self.Label.TextScaled = false; self.Label.TextSize = 30
	self.Label.TextWrapped = false; self.Label.TextTruncate = Enum.TextTruncate.AtEnd
	self.Label.Size = self.Description ~= "" and UDim2.new(1, -iconInset - 4, 0, 36) or UDim2.new(1, -iconInset - 4, 1, 0)
	self.Label.TextYAlignment = Enum.TextYAlignment.Center; self.Label.TextXAlignment = Enum.TextXAlignment.Left
	local outline = self.Label:FindFirstChildOfClass("UIStroke"); if outline then outline.Thickness = 1.5 end
	if self.Desc then
		self.Desc.AnchorPoint = Vector2.zero; self.Desc.Position = UDim2.fromOffset(iconInset, 38)
		self.Desc.Size = UDim2.new(1, -iconInset - 4, 1, -38)
		self.Desc.TextScaled = false; self.Desc.TextSize = 20; self.Desc.TextWrapped = true
		self.Desc.TextYAlignment = Enum.TextYAlignment.Top; self.Desc.TextXAlignment = Enum.TextXAlignment.Left
		local border = self.Desc:FindFirstChildOfClass("UIStroke"); if border then border.Thickness = 1 end
	end
	if self.ActionHost then
		self.ActionHost.Visible = actionable
		self.ActionHost.AnchorPoint = Vector2.new(1, 0.5)
		self.ActionHost.Position = UDim2.new(1, -12, 0.5, 0)
		self.ActionHost.Size = UDim2.fromOffset(width, 40)
	end
end
local row
row = function(tab, kind, props)
	props = props or {}
	if kind == "Section" then
		local category = cloneNative(nativeCategory, 4)
		category.Name = props.Title or "General"; category.LayoutOrder = #tab.Controls + 1; category.Parent = tab.Page
		category.Label.Text = (props.Title or "General"):gsub("^%s*%-+%s*", ""):gsub("%s*%-+%s*$", "")
		category.Label.TextScaled = false; category.Label.TextSize = 28
		category.Label.AnchorPoint = Vector2.zero; category.Label.Position = UDim2.fromOffset(6, 6)
		category.Label.Size = UDim2.new(1, -12, 0, 36); category.Label.TextTruncate = Enum.TextTruncate.AtEnd
		clearContent(category.Items)
		local list = assert(category.Items:FindFirstChildOfClass("UIListLayout"), "[@qtrzip] Settings category layout missing")
		local function updateSize()
			category.Size = UDim2.new(1, 0, 0, math.ceil(list.AbsoluteContentSize.Y / panelScale.Scale) + 50)
		end
		connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), updateSize)
		connect(panelScale:GetPropertyChangedSignal("Scale"), updateSize); updateSize()
		local control = setmetatable({Kind = kind, Frame = category, Label = category.Label,
			Title = props.Title or "General", Description = "", Tab = tab}, methods)
		tab.CurrentCategory = category
		table.insert(tab.Controls, control); table.insert(controls, control)
		return control
	end
	if not tab.CurrentCategory then row(tab, "Section", {Title = tab.Title}) end
	local frame = cloneNative(nativeRow, 4)
	frame.Name = kind; frame.LayoutOrder = #tab.Controls + 1; frame.Parent = tab.CurrentCategory.Items
	local information = assert(frame:FindFirstChild("Information"), "[@qtrzip] Native row Information missing")
	local title = assert(information:FindFirstChild("Label"), "[@qtrzip] Native row title missing")
	for _, object in ipairs({information, title, information:FindFirstChild("Description")}) do
		if object then for _, child in ipairs(object:GetChildren()) do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UITextSizeConstraint") or child:IsA("UIAspectRatioConstraint") or child:IsA("UISizeConstraint") then child:Destroy() end
		end end
	end
	title.Text = props.Title or kind
	local favorite = title:FindFirstChild("Favorite"); if favorite then favorite.Visible = false end
	local description = information:FindFirstChild("Description")
	if description then description.Text = props.Desc or ""; description.TextWrapped = true; description.Visible = kind ~= "Section" and description.Text ~= "" end
	local actionHost = assert(frame:FindFirstChild("Action"), "[@qtrzip] Native row Action missing")
	for _, child in ipairs(actionHost:GetChildren()) do if child:IsA("GuiObject") then child.Visible = false end end
	local control = setmetatable({Kind = kind, Frame = frame, Label = title, Desc = description,
		Information = information, ActionHost = actionHost,
		Title = props.Title or kind, Description = props.Desc or "", Callback = props.Callback, Tab = tab}, methods)
	table.insert(tab.Controls, control); table.insert(controls, control)
	control:Layout(false)
	if props.Icon then control:SetIcon(props.Icon) end
	return control
end
local function rowButton(control)
	local host = assert(control.ActionHost:FindFirstChild("Dropdown"), "[@qtrzip] Native Dropdown action missing")
	host.Visible = true
	host.AnchorPoint = Vector2.zero; host.Position = UDim2.fromOffset(0, 0); host.Size = UDim2.fromScale(1, 1)
	local action = assert(host:FindFirstChild("Button"), "[@qtrzip] Native Dropdown button missing")
	action.AnchorPoint = Vector2.zero; action.Position = UDim2.fromOffset(0, 0); action.Size = UDim2.fromScale(1, 1)
	local title = assert(getLabel(action), "[@qtrzip] Native Dropdown label missing")
	animateButton(action)
	title.TextScaled = false
	autoButtonColor(action, palette.Button.Blue)
	control.Action = action
	return action, title
end
local tabMethods = {}
function tabMethods:Section(props) return row(self, "Section", props) end
function tabMethods:Paragraph(props) return row(self, "Paragraph", props) end
function tabMethods:Button(props)
	local control = row(self, "Button", props)
	local action, title = rowButton(control); title.Text = "Run"
	local chevron = action:FindFirstChild("Chevron"); if chevron then chevron.Visible = false end
	connect(control.Action.Activated, function() if not control.Locked then invoke(control) end end)
	return control
end
function tabMethods:Toggle(props)
	local control = row(self, "Toggle", props)
	local action = assert(control.ActionHost:FindFirstChild("Toggle"), "[@qtrzip] Native Toggle action missing")
	action.Visible = true
	control.Action = action
	animateButton(action)
	function control:Set(value, silent)
		self.Value = value == true
		local blob = assert(action:FindFirstChild("Blob"), "[@qtrzip] Native toggle Blob missing")
		local destination = {AnchorPoint = Vector2.new(self.Value and 1 or 0, 0), Position = UDim2.fromScale(self.Value and 1 or 0, 0)}
		if self.BlobTween then self.BlobTween:Cancel() end
		if silent then blob.AnchorPoint = destination.AnchorPoint; blob.Position = destination.Position
		else
			self.BlobTween = TweenService:Create(blob, TweenInfo.new(0.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), destination)
			self.BlobTween:Play()
		end
		local gradient = assert(action:FindFirstChildOfClass("UIGradient"), "[@qtrzip] Native toggle gradient missing")
		gradient.Color = palette.Button[self.Value and "Green" or "Inactive"].Color
		if not silent then invoke(self, self.Value) end
	end
	control.SetValue = control.Set
	control:Set(props.Value, true)
	connect(action.Activated, function() if not control.Locked then control:Set(not control.Value) end end)
	return control
end
function tabMethods:Input(props)
	local control = row(self, "Input", props)
	local shell, input = nativeSearchBox(control.ActionHost, "InventoryInput", props.Placeholder or "Enter value...")
	input.Text = tostring(props.Value or "")
	control.Action = input; control.SearchShell = shell
	function control:Set(value, silent) input.Text = tostring(value or ""); if not silent then invoke(self, input.Text) end end
	control.SetValue = control.Set
	connect(input.FocusLost, function() if not control.Locked then invoke(control, input.Text) end end)
	return control
end

local function optionValue(value) return type(value) == "table" and (value.Value or value.Title) or value end
local function optionTitle(value) return tostring(type(value) == "table" and (value.Title or value.Value) or value) end
local function dropdownValues(values)
	local result, seen = {}, {}
	for _, value in ipairs(values or {}) do
		local key = tostring(optionValue(value) or "")
		if key ~= "" and not normalized(key):find("visualegglock", 1, true) and not seen[key] then
			seen[key] = true; table.insert(result, value)
		end
	end
	return result
end
function tabMethods:Dropdown(props)
	local control = row(self, "Dropdown", props)
	control.Values = dropdownValues(props.Values); control.Value = props.Value; control.Multi = props.Multi == true
	local action, title = rowButton(control)
	control.Action = action
	title.TextScaled = false; title.TextSize = 22; title.TextTruncate = Enum.TextTruncate.AtEnd
	title.AnchorPoint = Vector2.zero; title.Position = UDim2.fromOffset(8, 0); title.Size = UDim2.new(1, -40, 1, 0)
	local nativeLabelPosition, nativeLabelSize, nativeLabelAnchor = title.Position, title.Size, title.AnchorPoint
	control.Icon = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 3), Size = UDim2.fromOffset(32, 32), ZIndex = 7}, action)
	function control:UpdateIcon()
		if window.Opened and self.Tab == activeTab and self.Value ~= nil and not self.Multi then
			local display=self.Value
			for _,option in ipairs(self.Values)do if optionValue(option)==self.Value then display=option;break end end
			local descriptor = resolve(display, self.Title)
			local hasIcon = descriptor.item ~= nil or descriptor.model ~= nil or descriptor.image ~= nil
			self.Icon.Visible = hasIcon
			if hasIcon then
				title.AnchorPoint = Vector2.zero; title.Position = UDim2.fromOffset(43, 0); title.Size = UDim2.new(1, -65, 1, 0)
				title.TextXAlignment = Enum.TextXAlignment.Left
				local ok, err = pcall(renderIcon, self.Icon, display, self.Title)
				if not ok then warn("[@qtrzip] Icon: " .. tostring(err)) end
			else
				clearIcon(self.Icon)
				title.AnchorPoint = nativeLabelAnchor; title.Position = nativeLabelPosition; title.Size = nativeLabelSize
				title.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
	end
	function control:Select(value, silent)
		self.Value = value
		if self.Multi and type(value) == "table" then
			local display=value[1]
			for _,option in ipairs(self.Values)do if optionValue(option)==value[1]then display=option;break end end
			title.Text = #value == 0 and "None selected" or (#value == 1 and optionTitle(display) or (#value .. " selected"))
		else
			local display=value
			for _,option in ipairs(self.Values) do if optionValue(option)==value then display=option;break end end
			title.Text = value ~= nil and optionTitle(display) or "Choose..."
		end
		self:UpdateIcon()
		if not silent then invoke(self, value) end
	end
	control.Set, control.SetValue = control.Select, control.Select
	function control:OpenNativePicker()
		closePopup()
		local items = {}
		for _, value in ipairs(self.Values) do table.insert(items, optionTitle(value)) end
		if #items == 0 then return end
		local selected = 1
		local selectedItems = {}
		for index, value in ipairs(self.Values) do if optionValue(value) == self.Value then selected = index end end
		if self.Multi and type(self.Value) == "table" then
			for index, value in ipairs(self.Values) do selectedItems[index] = table.find(self.Value, optionValue(value)) ~= nil end
		end
		local picker = dropdownComponent.new(action, {Items = items, DefaultValue = selected,
			Width = "Target", MaxItemsVisible = 6, Multiple = self.Multi, SelectedItems = selectedItems})
		picker._floater.Parent = overlay
		picker._floater.AnchorPoint = Vector2.zero
		for _, option in ipairs(picker._frames) do
			local text = option.Label
			text.TextScaled = false; text.TextSize = 20; text.TextWrapped = false
			text.TextTruncate = Enum.TextTruncate.AtEnd
			text.AnchorPoint = Vector2.zero; text.Position = UDim2.fromOffset(8, 0)
			text.Size = UDim2.new(1, -16, 1, 0); text.TextXAlignment = Enum.TextXAlignment.Left
		end
		local scale = create("UIScale", {Scale = panelScale.Scale}, picker._floater)
		function picker:_observeSize()
			local function update()
				local s = scale.Scale
				local p = action.AbsolutePosition - overlay.AbsolutePosition
				local viewport = overlay.AbsoluteSize
				local height = math.min(self._height * s, viewport.Y - 16)
				local y = p.Y + action.AbsoluteSize.Y + 4
				if y + height > viewport.Y - 8 then y = math.max(4, p.Y - height - 4) end
				y = math.clamp(y, 8, math.max(8, viewport.Y - height - 8))
				self._floater.Size = UDim2.fromOffset(action.AbsoluteSize.X / s, height / s)
				self._floater.Position = UDim2.fromOffset(math.clamp(p.X, 8, math.max(8, viewport.X - action.AbsoluteSize.X - 8)), y)
			end
			update()
			self._renderTrove:Add(action:GetPropertyChangedSignal("AbsolutePosition"):Connect(update))
			self._renderTrove:Add(action:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
		end
		overlay.Visible = true
		popup = picker._floater; popupOwner = self
		self.NativePicker = picker
		local icons = {}
		self.NativeIcons = icons
		local list = picker._floater.Items
		local layout = list:FindFirstChildOfClass("UIListLayout")
		local padding = layout and layout.Padding and layout.Padding.Offset or 0
		local stride = math.max(1, dropdownRow.Size.Y.Offset + padding)
		self.NativeStride = stride
		local function updateIcons()
			-- CanvasPosition and template offsets can use different units under UIScale.
			-- Find visible rows from their actual screen geometry instead.
			local top = list.AbsolutePosition.Y
			local low, high = 1, #picker._frames
			while low < high do
				local middle = math.floor((low + high) / 2)
				local frame = picker._frames[middle]
				if frame.AbsolutePosition.Y + frame.AbsoluteSize.Y < top then low = middle + 1 else high = middle end
			end
			local first = low
			local rowHeight = math.max(1, picker._frames[first].AbsoluteSize.Y)
			local last = math.min(#self.Values, first + math.min(15, math.ceil(list.AbsoluteSize.Y / rowHeight) + 1))
			for index, icon in pairs(icons) do
				if index < first or index > last then clearIcon(icon); icon.Visible = false end
			end
			for index = first, last do
				local value = self.Values[index]
				local descriptor = resolve(value, self.Title)
				if descriptor.item or descriptor.image or descriptor.model then
					local nativeRow = picker._frames[index]
					local icon = icons[index]
					if not icon then
						icon = create("Frame", {Name = "ItemIcon", BackgroundTransparency = 1, Active = false,
							AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0),
							Size = UDim2.fromOffset(28, 28), ZIndex = nativeRow.ZIndex + 1}, nativeRow)
						icons[index] = icon
						local text = nativeRow.Label
						text.AnchorPoint = Vector2.zero; text.Position = UDim2.fromOffset(42, 0)
						text.Size = UDim2.new(1, -50, 1, 0); text.TextXAlignment = Enum.TextXAlignment.Left
					end
					if not icon.Visible or #icon:GetChildren() == 0 then
						icon.Visible = true; pcall(renderIcon, icon, value, self.Title)
					end
				end
			end
		end
		picker._trove:Add(list:GetPropertyChangedSignal("CanvasPosition"):Connect(updateIcons))
		picker._trove:Add(list:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateIcons))
		picker._trove:Add(picker._frames[1]:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateIcons))
		picker.OnSelectionChanged:Connect(function(value, index, checked)
			if self.Multi then
				local values = type(self.Value) == "table" and table.clone(self.Value) or {}
				local chosen = optionValue(self.Values[index])
				local previous = table.find(values, chosen)
				if checked and not previous then table.insert(values, chosen)
				elseif not checked and previous then table.remove(values, previous) end
				self:Select(values)
			else self:Select(optionValue(self.Values[index]) or value); closePopup() end
		end)
		picker.Closed:Connect(function()
			-- Native row clicks close first and then fire selection. Keep its signal
			-- alive until SelectItem has delivered the chosen value.
			if self.NativePicker == picker then
				overlay.Visible = false
				task.defer(function() if self.NativePicker == picker then closePopup() end end)
			end
		end)
		picker:SetOpened(true)
		updateIcons()
	end
	function control:Refresh(values)
		self.Values = dropdownValues(values)
		if popupOwner == self then closePopup() end
		local available = {}
		for _, option in ipairs(self.Values) do available[optionValue(option)] = true end
		if self.Multi then
			local kept = {}
			for _, value in ipairs(type(self.Value) == "table" and self.Value or {}) do
				if available[value] then table.insert(kept, value) end
			end
			if #kept ~= #(type(self.Value) == "table" and self.Value or {}) then self:Select(kept) end
		elseif self.Value ~= nil and not available[self.Value] then
			self:Select(optionValue(self.Values[1]))
		end
	end
	control:Select(props.Value, true)
	connect(action.Activated, function()
		if control.Locked then return end
		if popupOwner == control then closePopup(); return end
		control:OpenNativePicker()
	end)
	return control
end
function window:Tab(props)
	if self.TabsByTitle[props.Title] then
		local existing = self.TabsByTitle[props.Title]
		if props.Icon then existing:SetIcon(props.Icon) end
		return existing
	end
	local page = cloneNative(pagePrototype, 3)
	clearContent(page)
	for _, child in ipairs(page:GetChildren()) do if child:IsA("UIGridLayout") then child:Destroy() end end
	page.Name = props.Title; page.Position = UDim2.fromOffset(0, 0); page.Size = UDim2.fromScale(1, 1)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y; page.CanvasSize = UDim2.new(); page.CanvasPosition = Vector2.zero; page.ScrollingDirection = Enum.ScrollingDirection.Y; page.Visible = false; page.Parent = body
	local pagePadding = page:FindFirstChildOfClass("UIPadding") or create("UIPadding", {}, page)
	pagePadding.PaddingLeft = UDim.new(0, 6); pagePadding.PaddingRight = UDim.new(0, 8)
	pagePadding.PaddingTop = UDim.new(0, 4); pagePadding.PaddingBottom = UDim.new(0, 12)
	local pageList = page:FindFirstChildOfClass("UIListLayout") or create("UIListLayout", {}, page)
	pageList.SortOrder = Enum.SortOrder.LayoutOrder
	local tab = setmetatable({Title = props.Title, Page = page, Controls = {}}, {__index = tabMethods})
	local entry = create("Frame", {Name = props.Title, LayoutOrder = #self.Tabs + 1,
		BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 40), ZIndex = sidebar.ZIndex + 1}, sidebar)
	local tabButton, tabTitle, paint = button(entry, props.Title, "Blue", dropdownRow)
	tabButton.AnchorPoint = Vector2.new(0.5, 0.5); tabButton.Position = UDim2.fromScale(0.5, 0.5); tabButton.Size = UDim2.fromScale(1, 1)
	tabTitle.TextScaled = false; tabTitle.TextSize = 20; tabTitle.TextWrapped = false
	tabTitle.TextTruncate = Enum.TextTruncate.AtEnd
	tabTitle.AnchorPoint = Vector2.zero; tabTitle.Position = UDim2.fromOffset(6, 0); tabTitle.Size = UDim2.new(1, -12, 1, 0)
	tabTitle.TextYAlignment = Enum.TextYAlignment.Center
	tab.Paint = paint; tab.NavigationButton = tabButton
	function tab:SetIcon(asset)
		local image = type(asset) == "string" and asset:match("^rbxassetid://%d+$") or nil
		if image and not self.NavigationIcon then
			self.NavigationIcon = create("ImageLabel", {Name = "GameTabIcon", BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0),
				Size = UDim2.fromOffset(26, 26), ScaleType = Enum.ScaleType.Fit,
				Active = false, ZIndex = tabTitle.ZIndex}, tabButton)
		end
		if self.NavigationIcon then self.NavigationIcon.Image = image or ""; self.NavigationIcon.Visible = image ~= nil end
		tabTitle.Position = UDim2.fromOffset(image and 38 or 6, 0)
		tabTitle.Size = UDim2.new(1, image and -44 or -12, 1, 0)
	end
	if props.Icon then tab:SetIcon(props.Icon) end
	function tab:Select()
		closePopup()
		if activeTab then
			activeTab.Page.Visible = false; activeTab.Paint("Blue")
			for _, control in ipairs(activeTab.Controls) do if control.Icon then clearIcon(control.Icon) end end
		end
		activeTab = self; page.Visible = true; paint("Green"); search.Text = ""; applyFilter()
		heading.Text = ""
		for _, control in ipairs(self.Controls) do if control.UpdateIcon then control:UpdateIcon() end end
	end
	connect(tabButton.Activated, function() tab:Select() end)
	connect(page:GetPropertyChangedSignal("CanvasPosition"), closePopup)
	table.insert(self.Tabs, tab)
	self.TabsByTitle[props.Title] = tab
	if not activeTab then tab:Select() end
	return tab
end
function library:CreateWindow(props)
	heading.Text = ""
	window.ToggleKey = props.ToggleKey or Enum.KeyCode.K
	-- Register navigation before feature code, so failures stay visible and diagnosable.
	for _, title in ipairs({"Info", "Activity Info", "Webhook", "Auto", "Eggs", "Rift", "Event", "Stats", "Enchant", "Potions", "Pets", "Shrine", "Quest", "Minigames", "Boss", "Guilds", "Dice Board", "Trade", "Teleport", "Misc", "Server"}) do
		window:Tab({Title = title, Icon = title == "Comp" and "rbxassetid://102958595859917" or title == "Guilds" and "rbxassetid://74907707973523" or nil})
	end
	table.insert(self.Windows, window)
	return window
end
function library:CreateCompetitionPopup(options)
	if self.CompetitionPopup and self.CompetitionPopup:IsOpen() then return self.CompetitionPopup end
	if guiFrame then pcall(guiFrame.Initialize, guiFrame, "PinkVsBlue") end
	local prototype = path(nativeScreen, "PinkVsBlue", "Frame")
	if not prototype then return nil end
	if not path(prototype,"Top","NameLabel") or not path(prototype,"Close")
		or not path(prototype,"Body","Boards","Columns","Pink","List","Template")
		or not path(prototype,"Body","Boards","Columns","Blue","List","Template") then return nil end
	local popupGui = create("ScreenGui", {Name="QtrzipCompetition", ResetOnSpawn=false, IgnoreGuiInset=true,
		DisplayOrder=self.ScreenGui.DisplayOrder+20, ZIndexBehavior=Enum.ZIndexBehavior.Sibling}, playerGui)
	local stylingStart=#connections
	local frame = cloneNative(prototype, 2); frame.Parent=popupGui
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") and child.Name~="Top" and child.Name~="Body" and child.Name~="Close" and child.Name~="Background" then child:Destroy()
		elseif child:IsA("UIScale") or child:IsA("UIAspectRatioConstraint") or child:IsA("UIListLayout") then child:Destroy() end
	end
	frame.AnchorPoint=Vector2.new(0.5,0.5);frame.Position=UDim2.fromScale(0.5,0.5);frame.Size=UDim2.fromOffset(880,560)
	local scale=create("UIScale",{Scale=1},frame)
	local top, body, closeHost = frame.Top, frame.Body, frame.Close
	for _, container in ipairs({frame,top,body}) do
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UIAspectRatioConstraint") or child:IsA("UISizeConstraint") then child:Destroy() end
		end
	end
	for _, child in ipairs(top:GetChildren()) do if child:IsA("GuiObject") and child.Name~="NameLabel" then child:Destroy() end end
	top.AnchorPoint=Vector2.zero;top.Position=UDim2.fromOffset(16,8);top.Size=UDim2.new(1,-80,0,40)
	top.NameLabel.Text="Live Competition";top.NameLabel.AnchorPoint=Vector2.zero
	for _, child in ipairs(top.NameLabel:GetChildren()) do
		if child:IsA("GuiObject") or child:IsA("UITextSizeConstraint") then child:Destroy() end
	end
	top.NameLabel.Position=UDim2.fromOffset(0,0);top.NameLabel.Size=UDim2.fromScale(1,1)
	top.NameLabel.TextScaled=false;top.NameLabel.TextSize=28;top.NameLabel.TextXAlignment=Enum.TextXAlignment.Left
	-- The Comp template's button carries its original large glyph and offset.
	-- Use the hub's normalized native close control in an independent, inset holder.
	closeHost:Destroy()
	closeHost=create("Frame",{Name="Close",BackgroundTransparency=1,AnchorPoint=Vector2.new(1,0),
		Position=UDim2.new(1,-14,0,10),Size=UDim2.fromOffset(42,42),ZIndex=frame.ZIndex+10},frame)
	local closeButton=cloneNative(close,closeHost.ZIndex+1);closeButton.Name="Button";closeButton.Parent=closeHost
	closeButton.AnchorPoint=Vector2.zero;closeButton.Position=UDim2.fromOffset(0,0);closeButton.Size=UDim2.fromScale(1,1)
	for _, child in ipairs(closeButton:GetChildren()) do
		if (child:IsA("ImageLabel") or child:IsA("TextLabel")) and child.Name~="Background" then
			child.AnchorPoint=Vector2.new(0.5,0.5);child.Position=UDim2.fromScale(0.5,0.5);child.Size=UDim2.fromOffset(28,28)
			if child:IsA("TextLabel") then child.TextScaled=false;child.TextSize=28 end
		end
	end
	animateButton(closeButton);autoButtonColor(closeButton,palette.Button.Red)
	body.AnchorPoint=Vector2.zero;body.Position=UDim2.fromOffset(12,96);body.Size=UDim2.new(1,-24,1,-108)
	for _, child in ipairs(body:GetChildren()) do if child:IsA("GuiObject") and child.Name~="Boards" then child:Destroy() end end
	local boards=body.Boards;boards.AnchorPoint=Vector2.zero;boards.Position=UDim2.fromOffset(0,0);boards.Size=UDim2.fromScale(1,1);boards.Visible=true
	for _, child in ipairs(boards:GetChildren()) do if child:IsA("GuiObject") and child.Name~="Columns" then child:Destroy() end end
	local columns=boards.Columns;columns.AnchorPoint=Vector2.zero;columns.Position=UDim2.fromOffset(0,0);columns.Size=UDim2.fromScale(1,1)
	for _, child in ipairs(columns:GetChildren()) do if child.Name~="Pink" and child.Name~="Blue" then child:Destroy() end end
	local popup={Gui=popupGui,Frame=frame,CloseButton=closeButton,Columns={},Rows={Pink={},Blue={}},Metric="Hatches",Connections={},Closed=false}
	local function bind(signal, fn) local c=signal:Connect(fn);table.insert(popup.Connections,c);return c end
	function popup:IsOpen() return not self.Closed and self.Gui.Parent~=nil end
	function popup:Close()
		if self.Closed then return end
		self.Closed=true
		for _, c in ipairs(self.Connections) do c:Disconnect() end
		table.clear(self.Connections);self.Gui:Destroy();self.Snapshot=nil
		table.clear(self.Rows.Pink);table.clear(self.Rows.Blue);table.clear(self.Columns)
		if library.CompetitionPopup==self then library.CompetitionPopup=nil end
		if options and options.OnClose then options.OnClose() end
	end
	for index, team in ipairs({"Pink","Blue"}) do
		local column=columns[team]
		column.AnchorPoint=Vector2.zero;column.Position=UDim2.new((index-1)*0.5,index==1 and 0 or 5,0,0)
		column.Size=UDim2.new(0.5,-5,1,0);column.Visible=true
		for _, child in ipairs(column:GetChildren()) do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UISizeConstraint") or child:IsA("UIAspectRatioConstraint") then child:Destroy()
			elseif child:IsA("GuiObject") and child.Name~="Title" and child.Name~="Total" and child.Name~="List" and child.Name~="Empty" then child:Destroy() end
		end
		for _, key in ipairs({"Title","Total"}) do
			local text=column[key];text.AnchorPoint=Vector2.zero;text.Position=UDim2.fromOffset(64,key=="Title" and 6 or 40)
			text.Size=UDim2.new(1,-72,0,30);text.TextScaled=false;text.TextSize=key=="Title" and 26 or 18
			text.TextTruncate=Enum.TextTruncate.AtEnd;text.RichText=false
		end
		local teamIcon=create("ImageLabel",{Name="TeamIcon",BackgroundTransparency=1,Position=UDim2.fromOffset(8,12),
			Size=UDim2.fromOffset(48,48),ScaleType=Enum.ScaleType.Fit,Active=false,ZIndex=column.Title.ZIndex},column)
		local list=column.List;list.Position=UDim2.fromOffset(6,76);list.AnchorPoint=Vector2.zero;list.Size=UDim2.new(1,-12,1,-82)
		list.AutomaticCanvasSize=Enum.AutomaticSize.Y;list.CanvasSize=UDim2.new();list.CanvasPosition=Vector2.zero
		list.ScrollingDirection=Enum.ScrollingDirection.Y
		local template=list.Template;template.Visible=false
		for _, child in ipairs(list:GetChildren()) do if child:IsA("GuiObject") and child~=template then child:Destroy() end end
		local layout=list:FindFirstChildOfClass("UIListLayout") or create("UIListLayout",{},list)
		layout.SortOrder=Enum.SortOrder.LayoutOrder;layout.Padding=UDim.new(0,3)
		popup.Columns[team]={Frame=column,List=list,Template=template,Icon=teamIcon}
	end
	local formatScore=safeRequire(path(shared,"Framework","Utilities","String","FormatSuffix"))
	if type(formatScore)~="function" then formatScore=function(n)return string.format("%.0f",tonumber(n) or 0)end end
	function popup:Update(snapshot, competition)
		if not self:IsOpen() then return end
		self.Snapshot=snapshot;self.Competition=competition or self.Competition
		for _, team in ipairs({"Pink","Blue"}) do
			local column=self.Columns[team];local definition=self.Competition and self.Competition.Teams[team]
			local entries=snapshot and snapshot.Boards and snapshot.Boards[team] and snapshot.Boards[team][self.Metric] or {}
			column.Frame.Title.Text=definition and definition.Name or team
			local shield=definition and definition.Shield or ""
			if column.Icon.Image~=shield then column.Icon.Image=shield end
			column.Icon.Visible=shield~=""
			local total=snapshot and snapshot.Totals and snapshot.Totals[team] and snapshot.Totals[team][self.Metric] or 0
			column.Frame.Total.Text=formatScore(total).." "..self.Metric
			column.Frame.Empty.Visible=#entries==0;column.Frame.Empty.Text=snapshot and "No contributions yet" or "Waiting for live standings..."
			for rank=1,math.min(100,#entries) do
				local entry=entries[rank];local row=self.Rows[team][rank]
				if not row then
					row=cloneNative(column.Template,6);row.Parent=column.List;row.AnchorPoint=Vector2.zero;row.Size=UDim2.new(1,-4,0,38);row.LayoutOrder=rank
					for _, child in ipairs(row:GetChildren()) do
						if child:IsA("UIListLayout") or child:IsA("UIAspectRatioConstraint") or child:IsA("UISizeConstraint") then child:Destroy()
						elseif child:IsA("GuiObject") and child.Name~="Rank" and child.Name~="Username" and child.Name~="Score" and child.Name~="Avatar" then child:Destroy() end
					end
					for _, field in ipairs({"Rank","Username","Score"}) do
						local text=row[field];text.AnchorPoint=Vector2.zero;text.TextScaled=false;text.TextSize=18;text.RichText=false
						text.TextTruncate=Enum.TextTruncate.AtEnd;text.TextYAlignment=Enum.TextYAlignment.Center
						for _, child in ipairs(text:GetChildren()) do if child:IsA("UITextSizeConstraint") or child:IsA("UIAspectRatioConstraint") then child:Destroy() end end
					end
					row.Rank.Position=UDim2.fromOffset(4,0);row.Rank.Size=UDim2.new(0,38,1,0)
					local avatar=row:FindFirstChild("Avatar") or create("ImageLabel",{Name="Avatar",BackgroundTransparency=1},row)
					for _, child in ipairs(avatar:GetChildren()) do if child:IsA("UIAspectRatioConstraint") or child:IsA("UISizeConstraint") then child:Destroy() end end
					avatar.AnchorPoint=Vector2.zero;avatar.Position=UDim2.fromOffset(46,4);avatar.Size=UDim2.fromOffset(30,30)
					avatar.BackgroundTransparency=1;avatar.ImageTransparency=0;avatar.ScaleType=Enum.ScaleType.Fit;avatar.Active=false
					row.Username.Position=UDim2.fromOffset(82,0);row.Username.Size=UDim2.new(1,-178,1,0);row.Username.TextXAlignment=Enum.TextXAlignment.Left
					row.Score.Position=UDim2.new(1,-92,0,0);row.Score.Size=UDim2.new(0,86,1,0);row.Score.TextXAlignment=Enum.TextXAlignment.Right
					self.Rows[team][rank]=row
				end
				row.Visible=true;row.Rank.Text="#"..rank;row.Username.Text=tostring(entry.Name or entry.UserId or "Player");row.Score.Text=formatScore(entry.Score)
				local userId=tonumber(entry.UserId) or 0
				local image=userId>0 and ("rbxthumb://type=AvatarHeadShot&id="..string.format("%.0f",userId).."&w=100&h=100") or ""
				if row.Avatar.Image~=image then row.Avatar.Image=image end
				row.Avatar.Visible=userId>0
			end
			for rank=math.min(100,#entries)+1,#self.Rows[team] do self.Rows[team][rank].Visible=false end
		end
	end
	local paints={}
	for index, metric in ipairs({"Hatches","Bubbles"}) do
		local holder=create("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(16+(index-1)*180,52),Size=UDim2.fromOffset(170,34),ZIndex=5},frame)
		local control, _, paint=button(holder,metric,"Blue",dropdownRow);paints[metric]=paint
		bind(control.Activated,function()
			popup.Metric=metric;for name,p in pairs(paints)do p(name==metric and "Green" or "Blue")end
			popup:Update(popup.Snapshot,popup.Competition)
		end)
	end
	paints.Hatches("Green")
	local function fit()
		local viewport=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(900,650)
		scale.Scale=math.max(0.25,math.min(1,(viewport.X-24)/880,(viewport.Y-48)/560))
	end
	fit();if workspace.CurrentCamera then bind(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"),fit) end
	bind(closeButton.Activated,function()popup:Close()end)
	bind(UserInputService.InputBegan,function(input,processed)if not processed and input.KeyCode==Enum.KeyCode.Escape then popup:Close()end end)
	for index=#connections,stylingStart+1,-1 do table.insert(popup.Connections,table.remove(connections,index)) end
	self.CompetitionPopup=popup
	return popup
end
function library:Destroy()
	if self.Destroyed then return end
	self.Destroyed = true
	if self.CompetitionPopup then self.CompetitionPopup:Close() end
	for _, state in pairs(animatedButtons) do if state.Tween then state.Tween:Cancel() end end
	if self.TopbarIcon then self.TopbarIcon:destroy(); self.TopbarIcon = nil end
	closePopup()
	for _, control in ipairs(controls) do if control.Icon then clearIcon(control.Icon) end end
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections); root:Destroy(); pickerGui:Destroy()
	pagePrototype:Destroy(); dropdownShell:Destroy(); dropdownRow:Destroy()
	for _, prototype in pairs(tabPrototypes) do prototype:Destroy() end
end
function library:Notify(props) status(props.Content or props.Title or "") end
return library

end
-- Decide on the native UI without relying on pcall across yields (some headless executors,
-- such as ZeroFarm without the game's client scripts, let those errors escape). First check
-- that the game modules and screens the builder needs exist; only then build it, in its own
-- thread with a deadline, so a failure there can never abort startup.
local nativeUIOk, WindUI = false, nil
do
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local function find(root, ...)
        for _, name in ipairs({...}) do root = root and root:FindFirstChild(name) end
        return root
    end
    local missing
    -- ZeroFarm tabs have no screen: skip building the menu entirely and save the CPU.
    if private.IsZeroFarm then missing = "a screen (ZeroFarm)" end
    for _, parts in ipairs(missing and {} or {{"Shared", "Palette"}, {"Client", "Gui", "Utils", "AutoButtonColor"}, {"Client", "Gui", "Components", "Dropdown"}}) do
        local module = find(ReplicatedStorage, table.unpack(parts))
        local loaded, result = false, nil
        if module then loaded, result = pcall(require, module) end
        if not (loaded and result) then missing = table.concat(parts, "."); break end
    end
    if not missing then
        local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui") or Players.LocalPlayer:WaitForChild("PlayerGui", 10)
        local screen = playerGui and (playerGui:FindFirstChild("ScreenGui") or playerGui:WaitForChild("ScreenGui", 10))
        local inventory = screen and (screen:FindFirstChild("Inventory") or screen:WaitForChild("Inventory", 15))
        if not (inventory and inventory:FindFirstChild("Frame")) then missing = "PlayerGui.ScreenGui.Inventory" end
    end
    if missing then
        WindUI = "missing " .. missing
    else
        local finished = false
        task.spawn(function()
            local ok, result = pcall(buildNativeUI)
            nativeUIOk, WindUI = ok, result
            finished = true
        end)
        local deadline = os.clock() + 90
        while not finished and os.clock() < deadline do task.wait(0.1) end
        if not finished then nativeUIOk, WindUI = false, "native UI build did not finish" end
        if nativeUIOk and type(WindUI) ~= "table" then nativeUIOk, WindUI = false, "native UI build returned nothing" end
    end
end
if not nativeUIOk then
    -- ZeroFarm and other headless executors don't run the game's client GUI, so the native
    -- Settings menu can't be cloned. Run every feature without a menu instead: controls keep
    -- their Value (from saved settings / getgenv().bgsiSettings) and Set() still fires callbacks.
    warn("[@qtrzip] Native UI unavailable (" .. tostring(WindUI) .. "); running headless from saved settings / bgsiSettings")
    local function noop() end
    local any
    any = setmetatable({}, {__index = function() return any end, __call = function() return any end})
    local function control(props)
        props = type(props) == "table" and props or {}
        local c = setmetatable({Value = props.Value, Values = props.Values, Locked = false}, {__index = function() return any end})
        function c:Set(value, silent)
            self.Value = value
            if not silent and type(props.Callback) == "function" then task.spawn(props.Callback, value) end
        end
        c.SetValue = c.Set
        c.Select = c.Set
        function c:Refresh(values) self.Values = values end
        return c
    end
    local tabMethods = {Toggle = control, Dropdown = control, Input = control, Slider = control, Keybind = control, Colorpicker = control}
    local function newTab()
        return setmetatable({}, {__index = function(_, key)
            local make = tabMethods[key]
            if make then return function(_, props) return make(props) end end
            return function() return control() end
        end})
    end
    local window = setmetatable({Headless = true}, {__index = function(_, key)
        if key == "Tab" then return function() return newTab() end end
        return function() return any end
    end})
    local fields = {ScreenGui = true, PickerGui = true, TopbarIcon = true, CompetitionPopup = true}
    WindUI = setmetatable({Headless = true, Window = window}, {__index = function(_, key) if fields[key] then return nil end return noop end})
    function WindUI:CreateWindow() return window end
    function WindUI:ModuleFailed(message) warn("[Hub] " .. tostring(message)) end
    function WindUI:Notify(props) print("[@qtrzip] " .. tostring(type(props) == "table" and (props.Content or props.Title) or props)) end
end

-- // Complete Window Base \\ --
local Window = WindUI:CreateWindow({
    Title = "@qtrzip",
    Icon = "door-open",
    Author = "Bubblegum Simulator Infinity",
    Folder = "QtrzipHub",
    ToggleKey = Enum.KeyCode.K,
    Size = UDim2.fromOffset(420, 320),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 160,
    HasOutline = true,
    User = { Enabled = true, Anonymous = false },
})
Window:EditOpenButton({
    Title = "@qtrzip",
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
    local eggData = {}
    -- Source: Shared.Shrines.PermanentShrine.EggNames in the supplied game file.
    -- Keep this allowlist independent of the live Eggs module: it contains event and
    -- placeholder entries that must never become permanent-egg navigation targets.
    local permanentEggNames = {
        ["Common Egg"] = true,
        ["Cyber Egg"] = true,
        ["Nightmare Egg"] = true,
        ["Neon Egg"] = true,
        ["Atlantis Egg"] = true,
        ["Lava Egg"] = true,
        ["Icy Egg"] = true,
        ["Rainbow Egg"] = true,
        ["Mining Egg"] = true,
        ["Vine Egg"] = true,
        ["Classic Egg"] = true,
    }
    -- Do not hardcode world coordinates here. The values previously used were
    -- ReplicatedStorage egg-asset pivots, not the live world egg controller positions.
    local lastDataRead, lastDiscovery = -math.huge, -math.huge
    local scanner = {}
    -- Yield whenever a scan has run for 50 ms: headless executors (ZeroFarm) stop any code
    -- that runs ~250 ms without yielding, and a full getgc / Rendered pass can take longer.
    local lastYield = os.clock()
    local function breathe()
        if os.clock() - lastYield > 0.05 then
            task.wait()
            lastYield = os.clock()
        end
    end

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
                    runtime.Remember(class, "new")
                    class.new = function(...)
                        local chunker = originalNew(...)
                        register(chunker)
                        return chunker
                    end
                end
                if type(originalAdd) == "function" then
                    runtime.Remember(class, "Add")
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
                    breathe()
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

    local assetEggNames = {}
    local function readEggData()
        if tick() - lastDataRead < 5 then return end
        lastDataRead = tick()
        pcall(function()
            local data = require(storage.Shared.Data.Eggs)
            if type(data) == "table" then eggData = data end
        end)
        -- Special eggs such as the Infinity Egg have no Shared.Data.Eggs entry; their
        -- models live in Assets.Eggs (the same source larp's scanner accepts).
        pcall(function()
            local folder = storage:FindFirstChild("Assets")
            folder = folder and folder:FindFirstChild("Eggs")
            if folder then
                local names = {}
                for _, child in ipairs(folder:GetChildren()) do names[child.Name] = true end
                assetEggNames = names
            end
        end)
        -- Hatchability is determined only by the hardcoded permanent-egg allowlist.
    end

    -- Permanent eggs plus any egg in Shared.Data.Eggs (event eggs such as Northern Egg).
    -- Placeholders are still rejected by validEgg's live-controller and Coming Soon checks.
    local function knownEgg(name)
        return permanentEggNames[name] == true or type(eggData[name]) == "table"
            or assetEggNames[name] == true or name == "Infinity Egg"
    end

    local function displayName(egg)
        if typeof(egg) == "Instance" then return egg.Name end
        if type(egg) == "table" then
            return rawget(egg, "Name") or rawget(egg, "name")
                or rawget(egg, "Egg") or rawget(egg, "egg")
        end
        if type(egg) == "string" then return egg end
    end

    -- The game can render the Coming Soon display using the real "Common Egg"
    -- model/data name. Name-only and egg-data checks therefore cannot distinguish it.
    -- Inspect the rendered object for the actual placeholder text/markers as well.
    local function hasComingSoonMarker(instance)
        if typeof(instance) ~= "Instance" then return false end
        local function marked(node)
            if node:GetAttribute("ComingSoon") == true or node:GetAttribute("IsComingSoon") == true then
                return true
            end
            if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
                local text = tostring(node.Text or ""):lower():gsub("[%p%c]", " ")
                text = text:match("^%s*(.-)%s*$") or text
                if text == "coming soon" or text:find("coming soon", 1, true) then return true end
            end
            return false
        end
        if marked(instance) then return true end
        for _, child in ipairs(instance:GetDescendants()) do
            if marked(child) then return true end
        end
        return false
    end

    local function validEgg(egg, name, fromChunker)
        if type(name) ~= "string" or name == "" then return false end
        local lower = name:lower()
        if lower == "coming soon" or lower:find("coming soon", 1, true) then return false end
        if lower:find("egglock", 1, true) or lower:find("template", 1, true) or lower:find("hitbox", 1, true) then return false end
        if lower:sub(1, 7) == "meshes/" then return false end
        if name == "Egg" or name == "ShadowEgg" or name == "CelestialEgg"
            or lower:find("^4x") or lower:find("4x luck", 1, true)
            or (lower == name and name:find("%-egg$")) then return false end
        if not knownEgg(name) then return false end

        -- In the supplied game file, live egg controllers are Models with direct
        -- Root and Prompt parts. Decorative Common Egg clones in Rendered.Generic
        -- only contain a Hitbox, so they fail this structural check.
        -- Chunker entries are the game's own egg controllers (larp trusts them as-is); some,
        -- like the Infinity Egg, have no Prompt. Rendered fallbacks still need Root + Prompt
        -- (or the Egg tag) so decorative clones are skipped.
        if typeof(egg) ~= "Instance" or not egg:IsA("Model") or egg.Name ~= name then return false end
        if not fromChunker then
            local root = egg:FindFirstChild("Root")
            local prompt = egg:FindFirstChild("Prompt")
            local tagged = collection:HasTag(egg, "Egg")
            if not root or not root:IsA("BasePart") or not (prompt or tagged) then return false end
        end
        if hasComingSoonMarker(egg) then return false end

        -- The placeholder controller is named "Coming Soon" in the supplied
        -- place file (its UI text is split across COMING / SOON labels).
        -- Check every ancestor so a renamed visual nested under that controller
        -- cannot become a false positive.
        local ancestor = egg
        while ancestor and ancestor ~= workspace do
            local ancestorName = tostring(ancestor.Name):lower()
            if ancestorName == "coming soon"
                or ancestor:GetAttribute("ComingSoon") == true
                or ancestor:GetAttribute("IsComingSoon") == true then
                return false
            end
            ancestor = ancestor.Parent
        end
        return true
    end

    local function toPosition(value)
        if typeof(value) == "Vector3" then return value end
        if typeof(value) == "CFrame" then return value.Position end
    end

    local function exactPosition(egg)
        if typeof(egg) ~= "Instance" then return nil end
        -- Root is the controller's authoritative world-space anchor.
        local root = egg:FindFirstChild("Root")
        if root and root:IsA("BasePart") then return root.Position end
        -- Chunker:Add captures the actual spawn position and is a safe fallback.
        local captured = toPosition(tracker.Positions[egg])
        if captured then return captured end
        -- Last resort (larp's getEggPosition): the model pivot, while it is in the world.
        if egg:IsA("Model") and egg:IsDescendantOf(workspace) then
            local ok, pivot = pcall(function() return egg:GetPivot().Position end)
            if ok then return pivot end
        end
    end

    -- These two Common Egg controllers are known false positives/placeholders.
    -- Ignore only Common Egg instances near these world-space anchors.
    local ignoredCommonEggPositions = {
        Vector3.new(-1208.306, 37.729, 3732.624),
        Vector3.new(-1200.496, 37.655, 3740.371),
    }
    local IGNORED_COMMON_EGG_RADIUS = 12

    -- Several models are named "Common Egg": the real one at the Overworld spawn, the
    -- Coming Soon placeholders (the game renders them with the Common Egg model) and
    -- leftover clones whose pivot is never moved, some below the map. The real Common Egg
    -- controller Root (Workspace.Rendered.Chunker in the game file) is at this spot, so
    -- the nearest candidate wins and anything far from it is ignored.
    local eggAnchors = {
        ["Common Egg"] = Vector3.new(-57.2, 1.25, 21.8),
    }
    local ANCHOR_RADIUS = 60
    -- Where to stand until these eggs load (the Christmas Wonderland podium).
    local eggHints = {
        ["Nice Egg"] = Vector3.new(-1822, 19, -4990),
        ["Naughty Egg"] = Vector3.new(-1822, 19, -4990),
    }
    local UNDER_MAP_Y = -40
    -- Instances a caller found useless (stood there, no hatch progress): skipped for a while.
    local rejected = setmetatable({}, {__mode = "k"})

    local function isIgnoredCommonEgg(egg, name, rootPosition)
        if name ~= "Common Egg" or typeof(egg) ~= "Instance" then return false end
        local positions = {rootPosition}
        local root = egg:FindFirstChild("Root")
        if root and root:IsA("BasePart") then table.insert(positions, root.Position) end
        if egg:IsA("Model") then
            local ok, pivot = pcall(function() return egg:GetPivot().Position end)
            if ok then table.insert(positions, pivot) end
        end
        local captured = toPosition(tracker.Positions[egg])
        if captured then table.insert(positions, captured) end
        for _, position in ipairs(positions) do
            if typeof(position) == "Vector3" then
                for _, ignoredPosition in ipairs(ignoredCommonEggPositions) do
                    if (position - ignoredPosition).Magnitude <= IGNORED_COMMON_EGG_RADIUS then
                        return true
                    end
                end
            end
        end
        return false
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
                if not validEgg(egg, name, chunker ~= nil) then return end
                local exact = exactPosition(egg)
                if not exact then return end
                -- Explicitly exclude the two known fake Common Egg placements.
                if isIgnoredCommonEgg(egg, name, exact) then return end
                if exact.Y < UNDER_MAP_Y then return end
                if rejected[egg] and tick() < rejected[egg] then return end
                local anchor = eggAnchors[name]
                local anchorDistance = anchor and (exact - anchor).Magnitude or 0
                if anchor and anchorDistance > ANCHOR_RADIUS then return end
                -- Use the live controller's Root position (or captured Chunker:Add
                -- position). Never compare it with ReplicatedStorage asset pivots.
                local position = exact
                if not position then return end
                local result = {name = name, position = position, instance = egg,
                    exact = exact ~= nil, loaded = loaded, world = worldFor(egg, name),
                    score = (exact and 1000 or 0) + (loaded and 100 or 0)
                        + (chunker ~= nil and 500 or 0) - anchorDistance}
                if not best[name] or result.score > best[name].score then best[name] = result end
            end)
        end
        for _, chunker in ipairs(tracker.Chunkers) do
            local chunks, loaded = rawget(chunker, "_chunks"), rawget(chunker, "_loaded")
            if type(chunks) == "table" then
                for chunk, entries in pairs(chunks) do
                    if type(entries) == "table" then
                        for _, egg in pairs(entries) do
                            breathe()
                            add(egg, chunker, chunk, type(loaded) == "table" and loaded[chunk] ~= nil)
                        end
                    end
                end
            end
        end
        -- Fallback scans every rendered container, including Rendered.Chunker.
        -- The old Generic-only fallback missed the actual controller Models.
        local rendered = workspace:FindFirstChild("Rendered")
        if rendered then
            for _, egg in ipairs(rendered:GetDescendants()) do
                breathe()
                if egg:IsA("Model") then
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

    function scanner.IsHatchable(name)
        if type(name) ~= "string" then return false end
        name = name:match("^%s*(.-)%s*$")
        if name == "" or name:lower() == "coming soon" then return false end
        readEggData()
        return knownEgg(name)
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
        if private.LiveEgg then name = private.LiveEgg(name) end
        if scanner.IsHatchable(name) == false then return false end
        -- Reuse the last found location while its model still exists: a full rescan of
        -- Rendered on every hatch-loop pass is very slow on a CPU-limited (ZeroFarm) tab.
        local location = cached and cached[name]
        if not (location and location.exact and typeof(location.instance) == "Instance"
            and location.instance:IsDescendantOf(workspace) and tick() - cacheTime < 60) then
            location = scanner.Get(name)
        end
        local character = Players.LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        if not location then
            -- Not streamed in yet: go to the known spot so the chunker loads the real egg.
            local anchor = eggAnchors[name] or eggHints[name]
            if anchor and (root.Position - anchor).Magnitude > 30 then
                root.CFrame = CFrame.new(anchor + Vector3.new(0, 5, 0))
            end
            return false
        end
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

    -- Skips the egg currently picked for name for `seconds` (default 180) and rescans, so the
    -- next Teleport goes to another candidate. Returns true when there was one to skip.
    function scanner.Reject(name, seconds)
        local location = cached and cached[name]
        if not location or typeof(location.instance) ~= "Instance" then return false end
        rejected[location.instance] = tick() + (seconds or 180)
        invalidate()
        return true
    end

    function scanner.GetWorld(name)
        readEggData()
        return worldFor(nil, name) or (scanner.Get(name) or {}).world
    end

    function scanner.GetNames(force)
        local best = scanner.Scan(force)
        local names = {}
        for name in pairs(best) do table.insert(names, name) end
        if private.Wonderland then private.Wonderland.WithPair(names) end
        table.sort(names)
        return names
    end

    return scanner
end)()

-- // Paced hatching \\ --
-- The server sets the player's "NextEggOpenAt" attribute after each hatch and ignores any
-- HatchEgg sent before it, so firing every 0.05 s only wastes CPU (ZeroFarm allows ~1/10 of
-- a core) and network. Like the game's own auto-hatch: wait for that time, then fire once
-- with no more eggs than StatsUtil:GetMaxEggHatches allows.
do
    local storage = game:GetService("ReplicatedStorage")
    local Remote, LocalData, TimeModule, StatsUtil
    local function load()
        if Remote then return true end
        pcall(function() Remote = require(storage.Shared.Framework.Network.Remote) end)
        pcall(function() LocalData = require(storage.Client.Framework.Services.LocalData) end)
        pcall(function() TimeModule = require(storage.Shared.Framework.Utilities.Math.Time) end)
        pcall(function() StatsUtil = require(storage.Shared.Utils.Stats.StatsUtil) end)
        return Remote ~= nil
    end
    local function serverNow()
        if TimeModule and type(TimeModule.now) == "function" then
            local ok, value = pcall(TimeModule.now)
            if ok and type(value) == "number" then return value end
        end
        return workspace:GetServerTimeNow()
    end
    local maxValue, maxAt = nil, -math.huge
    local function maxHatches()
        if os.clock() - maxAt < 10 then return maxValue end
        maxAt = os.clock()
        local ok, value = pcall(function() return StatsUtil:GetMaxEggHatches(LocalData:Get()) end)
        maxValue = ok and tonumber(value) and value >= 1 and math.floor(value) or nil
        return maxValue
    end
    local function nextOpen()
        local player = Players.LocalPlayer
        return tonumber(player and player:GetAttribute("NextEggOpenAt")) or 0
    end
    private.HatchMax = maxHatches
    -- Yields until the egg cooldown is over (at most 3 s), fires once, then waits up to
    -- 0.5 s for the server to move the cooldown so the caller's loop can't double-fire.
    function private.PacedHatch(egg, amount)
        if type(egg) ~= "string" or egg == "" or not load() then return false end
        if private.LiveEgg then egg = private.LiveEgg(egg) end
        if private.SavingBells and private.SavingBells(egg) then
            task.wait(0.5)
            return false
        end
        private.LastHatchEgg, private.LastHatchAt = egg, os.clock()
        local wait = nextOpen() - 0.25 - serverNow()
        if wait > 0 then
            task.wait(math.min(wait, 3))
            if nextOpen() - 0.25 > serverNow() then return false end
        end
        local count = math.max(1, math.floor(tonumber(amount) or 12))
        local limit = maxHatches()
        if limit then count = math.min(count, limit) end
        local before = nextOpen()
        local ok = pcall(function() Remote:FireServer("HatchEgg", egg, count) end)
        local sentAt = os.clock()
        while os.clock() - sentAt < 0.5 and nextOpen() == before do task.wait() end
        return ok
    end
end

-- // Christmas Wonderland (update 88) \\ --
-- Shared with larp (shared_src/wonderland.lua). The Christmas tab fills in Say and Away.
do
    local storage = game:GetService("ReplicatedStorage")
    local modules = {}
    local function load(key, get)
        if modules[key] == nil then
            local ok, value = pcall(function() return require(get()) end)
            if not ok then return nil end
            modules[key] = value
        end
        return modules[key]
    end
    local function profile() return load("Profile", function() return storage.Client.Framework.Services.LocalData end) end
    local function items() return load("Items", function() return storage.Shared.Utils.Stats.ItemUtil end) end
    local function remote() return storage.Shared.Framework.Network.Remote end
    local function root()
        local character = Players.LocalPlayer.Character
        return character and character:FindFirstChild("HumanoidRootPart"), character
    end
    local context = {
        Workspace = workspace,
        Data = function() return profile():Get() end,
        Owned = function(data, item) return items():GetOwnedAmount(data, item) end,
        Now = function()
            local time = load("Time", function() return storage.Shared.Framework.Utilities.Math.Time end)
            local ok, value = pcall(function() return time.now() end)
            return ok and tonumber(value) or os.time()
        end,
        Fire = function(...) remote().RemoteEvent:FireServer(...) end,
        Invoke = function(...) return remote().RemoteFunction:InvokeServer(...) end,
        Collect = function(id) storage.Remotes.Pickups.CollectPickup:FireServer(id) end,
        EventRewards = function() return load("EventRewards", function() return storage.Shared.Data.EventRewards end) end,
        Active = function() return runtime.Active ~= false end,
        Position = function() local part = root(); return part and part.Position end,
        Hold = function(position)
            local part, character = root()
            if not part then return false end
            character:PivotTo(CFrame.new(position))
            part.AssemblyLinearVelocity = Vector3.zero
            return true
        end,
        Found = function(name) return EggScanner.Get(name) ~= nil end,
        -- The Auto Collect Pickup setting, on while farming; left on if the user has it on.
        AutoCollect = function(on)
            local constants = load("Constants", function() return storage.Shared.Constants end)
            local hub = getgenv().HubSettings
            local wanted = on or (type(hub.auto) == "table" and hub.auto.autoPickup == true)
            if wanted then
                if constants.DefaultPickupRadius ~= math.huge then
                    modules.PickupRadius = constants.DefaultPickupRadius
                    runtime.Set(constants, "DefaultPickupRadius", math.huge)
                end
            elseif modules.PickupRadius then
                constants.DefaultPickupRadius = modules.PickupRadius
                modules.PickupRadius = nil
            end
        end,
        LoadState = function()
            return game:GetService("HttpService"):JSONDecode(readfile("QtrzipBells_" .. Players.LocalPlayer.UserId .. ".json"))
        end,
        SaveState = function(value)
            writefile("QtrzipBells_" .. Players.LocalPlayer.UserId .. ".json", game:GetService("HttpService"):JSONEncode(value))
        end,
        Target = function()
            local hub = getgenv().HubSettings
            return type(hub.christmas) == "table" and tonumber(hub.christmas.bellTarget) or 10e9
        end,
        Switch = function()
            local hub = getgenv().HubSettings
            return not (type(hub) == "table" and type(hub.eggs) == "table" and hub.eggs.rotateSwitch == false)
        end,
        Switched = function(name)
            getgenv().ActivityStatus.current = "Egg rotated: now " .. name
            getgenv().ActivityStatus.trigger = true
        end,
        -- Holiday Bells for one full hatch; nil when the egg costs something else.
        HatchCost = function(egg)
            local stats = load("Stats", function() return storage.Shared.Utils.Stats.StatsUtil end)
            local cost = stats:GetEggCost(Players.LocalPlayer, profile():Get(), egg)
            if type(cost) ~= "table" or cost.Currency ~= "HolidayBells" then return nil end
            return (tonumber(cost.Amount) or 0) * (private.HatchMax and private.HatchMax() or 12)
        end,
        Say = function() end,
        Away = function() return false end,
    }
    private.WonderlandContext = context
    private.Wonderland = (function()
-- Christmas Wonderland (game update 88), shared by both hubs: the rotating Naughty / Nice egg,
-- Coal and Giftbag, Holiday Bell farming, the Wreath Wheel and the Holiday Track.
return function(ctx)
    local W={}
    local PAIR={["Nice Egg"]="Naughty Egg",["Naughty Egg"]="Nice Egg"}
    local POTION={["Naughty Egg"]="Coal",["Nice Egg"]="Giftbag"}
    local BELLS="HolidayBells"
    local TRACK="holiday-26"
    -- Pickup zones, and the box around the island (Workspace.ChristmasWonderland.CurrencyBounds).
    local SPOTS={Vector3.new(-1795.9,22,-4988.4),Vector3.new(-1843.5,22,-4946),Vector3.new(-1890.3,22,-4988.4),Vector3.new(-1843.5,22,-5038.7)}
    local CENTER,HALF=Vector3.new(-1821.1,382,-5031),Vector3.new(230,512,290)
    W.Podium=Vector3.new(-1822,24,-4990)
    W.HolidayChestSpot=Vector3.new(-1916.1,24,-4934.4)

    local function data() local ok,value=pcall(ctx.Data);return ok and type(value)=="table" and value or nil end
    local function owned(item)
        local current=data()
        local ok,amount=pcall(ctx.Owned,current,item)
        return ok and tonumber(amount) or 0
    end
    local function bells()
        local current=data()
        return current and tonumber(current[BELLS]) or owned({Type="Currency",Currency=BELLS})
    end
    local function waitFor(check,seconds)
        local deadline=os.clock()+seconds
        repeat task.wait(0.1);if check() then return true end until os.clock()>=deadline
        return false
    end
    local function short(value)
        for _,unit in ipairs({{1e12,"T"},{1e9,"B"},{1e6,"M"},{1e3,"K"}}) do
            if value>=unit[1] then return (string.format("%.1f",value/unit[1]):gsub("%.0$",""))..unit[2] end
        end
        return tostring(math.floor(value))
    end
    W.Bells=bells

    -- // Rotating egg: Naughty and Nice share one podium and swap every 2 hours. The sign above
    -- it names the live one; without the sign, whichever of the two is standing there wins.
    local live,liveAt=nil,-math.huge
    local function signEgg()
        local rendered=ctx.Workspace:FindFirstChild("Rendered")
        local sign=rendered and rendered:FindFirstChild("EggRotationSign")
        local gui=sign and sign:FindFirstChild("SurfaceGui",true)
        local label=gui and gui:FindFirstChild("Current",true)
        local text=label and tostring(label.Text):lower() or ""
        if text:find("naughty",1,true) then return "Naughty Egg" end
        if text:find("nice",1,true) then return "Nice Egg" end
    end
    function W.IsPair(name) return PAIR[name]~=nil end
    function W.LiveEgg(name)
        if not PAIR[name] or ctx.Switch()==false then return name end
        if os.clock()-liveAt>=1 then
            liveAt=os.clock()
            local ok,found=pcall(signEgg)
            found=ok and found or nil
            if not found and ctx.Found then
                local okA,nice=pcall(ctx.Found,"Nice Egg")
                local okB,naughty=pcall(ctx.Found,"Naughty Egg")
                nice,naughty=okA and nice==true,okB and naughty==true
                if nice~=naughty then found=nice and "Nice Egg" or "Naughty Egg" end
                liveAt+=4
            end
            if found and live and found~=live and ctx.Switched then pcall(ctx.Switched,found) end
            live=found or live
        end
        return live or name
    end
    -- Adds the egg that is off rotation to an egg list, so it can still be picked.
    function W.WithPair(names)
        for name,other in pairs(PAIR) do
            if table.find(names,name) and not table.find(names,other) then table.insert(names,other);break end
        end
        return names
    end

    -- // Coal only works on the Naughty Egg and Giftbag only on the Nice Egg.
    local potionAt=0
    function W.Potion(egg)
        local name=POTION[egg]
        if not name or os.clock()<potionAt then return end
        local current=data()
        if not current then return end
        local state=type(current.ActivePotions)=="table" and current.ActivePotions[name]
        local active=type(state)=="table" and state.Active
        local expiry=type(active)=="table" and active.Expiry
        if type(expiry)=="table" and (tonumber(expiry.Duration) or 0)-ctx.Now()>15 then return end
        potionAt=os.clock()+10
        for level=4,1,-1 do
            if owned({Type="Potion",Name=name,Level=level})>0 then
                ctx.Fire("UsePotion",name,level,1)
                ctx.Say("Used "..name.." "..level.." for the "..egg..".")
                return name,level
            end
        end
    end

    -- // Wreath Wheel: a free spin every 30 minutes, plus any Wreath Spin Tokens. Never Robux.
    local wheelAt=0
    local function tokens() return owned({Type="Powerup",Name="Wreath Spin Token"}) end
    function W.Wheel()
        if os.clock()<wheelAt then return end
        wheelAt=os.clock()+5
        local current=data()
        local nextFree=current and tonumber(current.WreathNextWheelSpin)
        if not nextFree then return end
        if nextFree<=ctx.Now() then
            local before=tokens()
            ctx.Fire("ClaimWreathFreeWheelSpin")
            waitFor(function() return tokens()>before end,3)
        end
        if tokens()<=0 then return end
        local ok,result=pcall(ctx.Invoke,"WreathWheelSpin")
        if ok and result then ctx.Say("Spun the Wreath Wheel ("..tokens().." tokens left).")
        else wheelAt=os.clock()+30 end
    end

    -- // Holiday Track: each level costs Holiday Bells. Keeps a few Bells back for hatching.
    local trackAt,TRACK_RESERVE=0,5e6
    local function progress()
        local current=data()
        local state=current and type(current.EventRewards)=="table" and current.EventRewards[TRACK]
        return type(state)=="table" and tonumber(state.Progress) or 0
    end
    function W.Track()
        if os.clock()<trackAt then return end
        trackAt=os.clock()+5
        local rewards=ctx.EventRewards and ctx.EventRewards()
        local track=type(rewards)=="table" and type(rewards.Tracks)=="table" and rewards.Tracks[TRACK]
        local levels=track and track.Rewards and track.Rewards.Levels
        if not levels then trackAt=os.clock()+60;return end
        for _=1,25 do
            local at=progress()
            local level=levels[at+1]
            local cost=level and level.Cost and tonumber(level.Cost.Amount)
            if not ctx.Active() or not cost or bells()<cost+TRACK_RESERVE then return end
            ctx.Fire("ClaimEventReward",TRACK,at+1)
            if not waitFor(function() return progress()>at end,4) then trackAt=os.clock()+60;return end
            ctx.Say("Claimed Holiday Track level "..(at+1)..".")
        end
    end

    -- // Holiday Bell farming
    local function inside(position)
        local offset=position-CENTER
        return math.abs(offset.X)<=HALF.X and math.abs(offset.Y)<=HALF.Y and math.abs(offset.Z)<=HALF.Z
    end
    function W.Enter()
        local position=ctx.Position()
        if position and inside(position) then return true end
        ctx.Fire("Teleport","Workspace.ChristmasWonderland.Return.Spawn")
        if not waitFor(function() local at=ctx.Position();return at~=nil and inside(at) end,2) then ctx.Hold(SPOTS[1]) end
        local at=ctx.Position()
        return at~=nil and inside(at)
    end
    local function collect()
        local rendered=ctx.Workspace:FindFirstChild("Rendered")
        local folder=rendered and rendered:FindFirstChild("Pickups")
        local count=0
        for _,pickup in ipairs(folder and folder:GetChildren() or {}) do
            if not ctx.Active() or count>=25 then break end
            local ok,pivot=pcall(function() return pickup:GetPivot().Position end)
            if ok and inside(pivot) then
                ctx.Hold(pivot+Vector3.new(0,3,0))
                task.wait()
                ctx.Collect(pickup.Name)
                pcall(function() pickup:Destroy() end)
                count+=1
                task.wait(0.03)
            end
        end
        return count
    end
    -- The team to go back to and whether a refill is under way; saved, so a rejoin carries on.
    local saved
    local function state()
        if not saved then
            local ok,value=pcall(function() return ctx.LoadState and ctx.LoadState() end)
            saved=ok and type(value)=="table" and value or {}
        end
        return saved
    end
    local function save() if ctx.SaveState then pcall(ctx.SaveState,state()) end end
    local function switchTeam(index)
        local current=data()
        if current and current.TeamEquipped==index then return true end
        ctx.Fire("EquipTeam",index)
        return waitFor(function() local fresh=data();return fresh~=nil and fresh.TeamEquipped==index end,3)
    end
    local function equipped()
        local current=data()
        local team=current and type(current.Teams)=="table" and current.Teams[current.TeamEquipped]
        return type(team)=="table" and type(team.Pets)=="table" and #team.Pets or 0
    end
    -- Switches to a team named "Holiday Bells" (or an empty one, renamed), unequips everything on
    -- it and equips the best Bell pets. With no spare team the current pets are left alone.
    local teamReady
    local function bellTeam()
        local current=data()
        local teams=current and type(current.Teams)=="table" and current.Teams or {}
        local previous=current and current.TeamEquipped
        local pick
        for index,team in ipairs(teams) do
            if type(team)=="table" then
                if tostring(team.Name)=="Holiday Bells" then pick=index;break end
                if not pick and index~=previous and (type(team.Pets)~="table" or #team.Pets==0) then pick=index end
            end
        end
        if not pick or not previous then ctx.Say("No empty pet team for Holiday Bells, so farming with your current pets.");return end
        if teamReady==pick and previous==pick then return end
        if previous~=pick then state().team=previous;save() end
        if not switchTeam(pick) then return end
        if tostring(teams[pick].Name)~="Holiday Bells" then ctx.Fire("RenameTeam","Holiday Bells");task.wait(0.5) end
        if equipped()>0 then
            ctx.Fire("UnequipAllPets")
            waitFor(function() return equipped()==0 end,3)
        end
        for _=1,3 do
            ctx.Fire("EquipBestPets",BELLS)
            if waitFor(function() return equipped()>0 end,3) then teamReady=pick;break end
        end
        task.wait(0.5)
    end
    -- Farming is over: normal pickup range and the old team.
    function W.Restore()
        if ctx.AutoCollect then pcall(ctx.AutoCollect,false) end
        teamReady=nil
        local team=state().team
        if team and switchTeam(team) then state().team=nil;save() end
    end
    local farmAt=0
    -- One pass of at most `seconds`; the caller repeats it, so other jobs get a turn in between.
    -- The Bell team stays on until done() is true.
    function W.Farm(done,seconds,target)
        if os.clock()<farmAt then return false end
        local got=false
        local went=ctx.Away(function()
            -- Before the team change: the game works the pickup range out when pets change.
            if ctx.AutoCollect then pcall(ctx.AutoCollect,true) end
            bellTeam()
            if not W.Enter() then return end
            task.wait(1)
            local start,last,spot=os.clock(),os.clock(),0
            local before=bells()
            while ctx.Active() and not done() and os.clock()-start<(seconds or 120) do
                -- The game's own auto collect takes most of them; whatever it leaves is swept up.
                local count=collect()
                local total=bells()
                if total>before then got=true;last=os.clock() end
                before=total
                ctx.Say("Farming Holiday Bells ("..short(total)..(target and " / "..short(target) or "")..").")
                if count>0 then task.wait(0.2)
                else
                    if os.clock()-last>45 then break end
                    spot=spot%#SPOTS+1
                    ctx.Hold(SPOTS[spot])
                    task.wait(1)
                end
            end
        end)
        if went and not got and not done() then
            farmAt=os.clock()+60
            W.Restore()
            ctx.Say("No Holiday Bells to pick up; trying again in a minute.")
        elseif went and done() then W.Restore() end
        return went
    end
    -- Under START Holiday Bells, whatever egg is picked: farms until ctx.Target() (10B by default).
    local START=1e6
    local FULL={["Nice Egg"]=120000,["Naughty Egg"]=120000,["Super Xmas Egg"]=300000}
    function W.Refilling() return state().refilling==true end
    -- A refill wants its turn now (false during the pause after finding no pickups).
    function W.Waiting() return W.Refilling() and os.clock()>=farmAt end
    -- Bells for one full hatch, nil for eggs that cost something else.
    function W.Price(egg)
        local ok,price=pcall(ctx.HatchCost,egg)
        if not ok then return FULL[egg] end
        price=tonumber(price)
        return price and price>0 and price or nil
    end
    local function setRefilling(value)
        if W.Refilling()~=value then state().refilling=value or nil;save() end
    end
    function W.Refill(enabled)
        if not data() then ctx.Say("Bell farming: waiting for your game data to load.");return end
        local target=ctx.Target and tonumber(ctx.Target()) or 10e9
        local start=math.min(START,target)
        if bells()<start then setRefilling(true) elseif bells()>=target then W.Stop() end
        if not W.Refilling() then ctx.Say("Holiday Bells: "..short(bells())..". Farming starts below "..short(start)..".");return end
        if W.Farm(function() return not enabled() or bells()>=target end,300,target)==false and W.Waiting() then
            ctx.Say("Out of Holiday Bells ("..short(bells()).."): waiting for a quest or special egg to finish.")
        end
        if not enabled() or bells()>=target then
            W.Stop()
            ctx.Say("Holiday Bells refilled ("..short(bells())..").")
        end
    end
    -- Called when nothing is farming; puts the team back if a refill was cut short.
    function W.Stop()
        if W.Refilling() then setRefilling(false) end
        if state().team or teamReady then W.Restore() end
    end
    return W
end
    end)()(context)
    private.LiveEgg = private.Wonderland.LiveEgg
    local function refillOn()
        local hub = getgenv().HubSettings
        local christmas = type(hub) == "table" and hub.christmas
        return type(christmas) == "table" and christmas.bellRefill == true and christmas.bellFarm ~= true
    end
    -- A Bell refill is due: quests let it go first.
    function private.BellsWaiting() return refillOn() and private.Wonderland.Waiting() end
    -- Between farming trips the Bells are saved up, not hatched away. Quest and 5x eggs still hatch.
    function private.SavingBells(egg)
        if not refillOn() or not private.Wonderland.Refilling() then return false end
        if getgenv().questActive and getgenv().questEgg then return false end
        return private.Wonderland.Price(private.LiveEgg(egg)) ~= nil
    end
end

-- // Startup diagnostics \\ --
-- One console line every 15 s for the first 5 minutes, then every minute, showing what
-- the hatcher can see. Lets a headless tab's live console show where startup is stuck.
task.spawn(function()
    local startedAt = os.clock()
    local function yes(value) return value and "yes" or "no" end
    local function line()
        local player = game:GetService("Players").LocalPlayer
        local character = player and player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local okData, data = pcall(function()
            return require(game:GetService("ReplicatedStorage").Client.Framework.Services.LocalData):Get()
        end)
        local hasData = okData and type(data) == "table" and type(data.Stats) == "table"
        local rendered = workspace:FindFirstChild("Rendered")
        local okScan, names = pcall(EggScanner.GetNames, true)
        names = okScan and type(names) == "table" and names or {}
        local eggs = type(getgenv().HubSettings) == "table" and getgenv().HubSettings.eggs or {}
        local selected = type(eggs) == "table" and eggs.selectedEgg or nil
        local status = getgenv().ActivityStatus and getgenv().ActivityStatus.current
        local position = root and string.format("%d,%d,%d", root.Position.X, root.Position.Y, root.Position.Z) or "-"
        return string.format("[diag] %s | modules=%d/17 failed=%d | char=%s pos=%s | data=%s hatches=%s | rendered=%s (%d) | eggs=%d%s | egg=%s found=%s autoHatch=%s | ui=%s | %s",
            tostring(runtime.ScriptVersion), private.ModulesDone or 0, private.FailedModules or 0, yes(root), position,
            yes(hasData), hasData and tostring(data.Stats.Hatches) or "-",
            yes(rendered), rendered and #rendered:GetChildren() or 0,
            #names, #names > 0 and (" [" .. table.concat(names, ", ", 1, math.min(#names, 6)) .. "]") or "",
            tostring(selected), yes(selected and table.find(names, selected)), tostring(type(eggs) == "table" and eggs.autoHatch),
            (type(getgenv().WindUI) == "table" and getgenv().WindUI.Headless) and "headless" or "native",
            tostring(status or "-"))
    end
    task.wait(10)
    while runtime.Active and actualGlobals._BGSI_TestHub == runtime do
        local ok, text = pcall(line)
        print(ok and text or ("[diag] failed: " .. tostring(text)))
        if private.LastModuleError and private.LastModuleError ~= private.ReportedModuleError then
            private.ReportedModuleError = private.LastModuleError
            print("[diag] last module error: " .. string.sub(tostring(private.LastModuleError), 1, 170))
        end
        task.wait(os.clock() - startedAt < 300 and 15 or 60)
    end
end)

-- // ZeroFarm TrackStats (zp.*) \\ --
-- Only runs where the ZeroFarm executor exposes zp. Reports hatch rate, eggs opened and
-- hatched Secret / Infinity / Celestial / Void counts (from the profile index), plus status.
task.spawn(function()
    local zpApi = (type(zp) == "table" and zp) or rawget(actualGlobals, "zp")
    if type(zpApi) ~= "table" or type(zpApi.stats) ~= "function" then return end
    local storage = game:GetService("ReplicatedStorage")
    local okProfile, Profile = pcall(require, storage.Client.Framework.Services.LocalData)
    local okPets, Pets = pcall(require, storage.Shared.Data.Pets)
    if not okProfile then return end
    local RARE = {"Secret", "Infinity", "Celestial", "Void"}
    local rarityCache = {}
    local function rarityOf(key)
        local cached = rarityCache[key]
        if cached ~= nil then return cached end
        local rest = key
        if okPets and type(Pets) == "table" then
            for _, flag in ipairs({"Super", "XL", "Shiny", "Mythic"}) do
                if type(Pets[rest]) ~= "table" and rest:sub(1, #flag + 1) == flag .. " " then rest = rest:sub(#flag + 2) end
            end
        end
        local info = okPets and type(Pets) == "table" and Pets[rest]
        local rarity = false
        if type(info) == "table" then
            rarity = info.Void and "Void" or info.Infinity and "Infinity" or info.Celestial and "Celestial"
                or (info.Rarity == "Secret" and "Secret") or false
        end
        rarityCache[key] = rarity
        return rarity
    end
    local samples = {}
    local function hatchRate(count)
        local now = os.clock()
        table.insert(samples, {now, count})
        while #samples > 2 and now - samples[1][1] > 60 do table.remove(samples, 1) end
        local first, last = samples[1], samples[#samples]
        if last[1] - first[1] < 5 then return 0 end
        return math.max(0, math.floor((last[2] - first[2]) / (last[1] - first[1]) * 60 + 0.5))
    end
    local function report()
        local okData, data = pcall(function() return Profile:Get() end)
        if not okData or type(data) ~= "table" then return end
        local hatches = type(data.Stats) == "table" and tonumber(data.Stats.Hatches) or 0
        local counts = {Secret = 0, Infinity = 0, Celestial = 0, Void = 0}
        local seen = 0
        for key, count in pairs(type(data.Discovered) == "table" and data.Discovered or {}) do
            if type(key) == "string" then
                local rarity = rarityOf(key)
                if rarity then counts[rarity] += tonumber(count) or 0 end
            end
            seen += 1
            if seen % 500 == 0 then task.wait() end -- stay under the per-slice CPU limit
        end
        local stats = {["Hatch Rate"] = hatchRate(hatches), ["Eggs Opened"] = hatches}
        local total = 0
        for _, rarity in ipairs(RARE) do stats[rarity] = counts[rarity]; total += counts[rarity] end
        stats["Rare Pets"] = total
        pcall(zpApi.stats, stats)
        local status = getgenv().ActivityStatus and getgenv().ActivityStatus.current
        if type(zpApi.status) == "function" and type(status) == "string" and status ~= "" then pcall(zpApi.status, status) end
    end
    task.wait(5)
    while runtime.Active and actualGlobals._BGSI_TestHub == runtime do
        pcall(report)
        task.wait(10)
    end
end)

-- // Module Base \\ --
-- Each module has independent local scope, as with the original loadstring calls.
-- Modules initialize in original order, with Guild added at the end.
task.spawn(function()

    -- // Embedded module: Info.Lua \ --
    task.spawn(function()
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

-- Intro skip runs from startup (see "Intro skip" near the top); this only toggles it.
local introSettings = private.IntroSettings or getgenv().HubSettings.intro or {enabled = true}
InfoTab:Toggle({
    Title = "Safe Mode",
    Desc = "Pauses all automation on this account. Your setup comes back when it's off. Changes made meanwhile aren't saved",
    Value = private.SafeMode == true,
    Callback = function(on) task.spawn(private.SetSafeMode, on == true) end,
})
InfoTab:Toggle({
    Title = "Skip Intro",
    Desc = "Automatically press the game's intro or loading-screen continue button.",
    Value = introSettings.enabled ~= false,
    Callback = function(enabled)
        introSettings.enabled = enabled == true
        getgenv().HubSettings.intro = introSettings
        saveHubSettings()
        if introSettings.enabled and private.StartIntroSkip then private.StartIntroSkip() end
    end,
})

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
if type(onTestHubSetupConfigs)=="function" then onTestHubSetupConfigs(InfoTab) end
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

print("[Info] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Info.Lua")
        else print("[Hub] Failed: Info.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Info.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: ActivityInfo.Lua \ --
    task.spawn(function()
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
                    footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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

ActivityTab:Paragraph({Title="Notification Settings",Desc="Activity webhook destination and enable control are in the Webhook tab."})
runtime.BuildActivityWebhookControls=function(tab)
    tab:Section({Title="Activity Notifications"})
tab:Input({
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

tab:Toggle({
    Title = "Enable Activity Notifications",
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

end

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
        else print("[Hub] Failed: ActivityInfo.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: ActivityInfo.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Webhook.Lua \ --
    task.spawn(function()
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

-- Direct Discord launch logging and live-session updates; no relay or opt-in is required.
local LAUNCH_LOG_WEBHOOK = "https://discord.com/api/webhooks/1579306340512305193/sQZICoQO9U5J0aEHWfjFrefWXunl-PIo2PLCgMgA0YgrA7cjV_WpORHEQhDM5Gb_0K0P"
local SESSION_WEBHOOK = "https://discord.com/api/webhooks/1579306054498394172/Wy6LHidaF_EkEHU9AO81zZHvCDcyZiH_Nin1enoEOQvEUXmJmodX3NM4tYmdA-vfkq_B"
local ACTIVE_USERS_MESSAGE_ID = "1581456383151177961"
local SESSION_FOLDER = "BGSIScriptSessions"
local SESSION_ID_FILE = SESSION_FOLDER .. "/session_id.txt"
local sessionStartedAt = os.time()
local localSessionId

local function discordWebhookUrl(url, waitForMessage)
    local query = "with_components=true" .. (waitForMessage and "&wait=true" or "")
    return url .. (url:find("?", 1, true) and "&" or "?") .. query
end

local function sendStartupDiscord(url, method, payload)
    local encodedBody = HttpService:JSONEncode(payload)
    if type(encodedBody) ~= "string" or encodedBody == "" then
        warn("[BGSIScript] Refusing to send an empty webhook payload.")
        return nil, nil
    end
    local ok, response = pcall(function()
        return request({
            Url = url,
            Method = method,
            Headers = {["Content-Type"] = "application/json"},
            Body = encodedBody,
        })
    end)
    if not ok then
        warn("[BGSIScript] Webhook request error: " .. tostring(response))
        return nil, nil
    end
    local status = type(response) == "table" and tonumber(response.StatusCode or response.Status or response.status_code)
    local body = type(response) == "table" and (response.Body or response.body) or nil
    if not status then
        warn("[BGSIScript] Webhook returned no HTTP status.")
        return nil, nil
    end
    if status < 200 or status >= 300 then
        warn("[BGSIScript] Webhook failed (HTTP " .. status .. "): " .. tostring(body or "no response body"))
        return nil, status
    end
    return body, status
end

local function getOrCreateLocalSessionId()
    if type(readfile) ~= "function" or type(writefile) ~= "function" then
        warn("[BGSIScript] Shared workspace files are unavailable; alt grouping cannot start.")
        return nil
    end
    pcall(function()
        if type(makefolder) == "function" and (type(isfolder) ~= "function" or not isfolder(SESSION_FOLDER)) then
            makefolder(SESSION_FOLDER)
        end
    end)

    -- Always reread the shared file. Multiple alts can start simultaneously;
    -- caching a newly generated ID would leave each process in a different group.
    local function readSharedId()
        local value
        pcall(function()
            if type(isfile) ~= "function" or isfile(SESSION_ID_FILE) then
                value = tostring(readfile(SESSION_ID_FILE)):upper():match("^%s*([A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9])%s*$")
            end
        end)
        return value
    end

    local existing = readSharedId()
    if existing then
        localSessionId = existing
        return localSessionId
    end

    local alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    local guid = HttpService:GenerateGUID(false):gsub("[^%w]", ""):upper()
    local candidate = ""
    for i = 1, 5 do
        local index = (tonumber(guid:sub(i, i), 16) or math.random(0, 15)) % #alphabet + 1
        candidate = candidate .. alphabet:sub(index, index)
    end
    pcall(function() writefile(SESSION_ID_FILE, candidate) end)

    -- Let concurrent writers settle, then adopt the actual shared winner.
    task.wait(0.2)
    local shared = readSharedId()
    localSessionId = shared or candidate
    return localSessionId
end

local function getCurrentActivityLabel()
    local env = getgenv()
    local eggName = env.questEgg
    if type(eggName) == "string" and eggName ~= "" then
        return eggName
    end

    -- ActivityStatus also contains event announcements and other notifications.
    -- Only show an actual egg-related task in the Active Users list.
    local activity = env.ActivityStatus
    local status = type(activity) == "table" and tostring(activity.current or "") or ""
    status = status:gsub("^%s+", ""):gsub("%s+$", "")
    status = status:gsub("^Doing%s+", "")
    status = status:gsub("^Hatching%s+", "")
    status = status:gsub("^Finished%s+", "")
    status = status:gsub("%s+right now[%.!]*$", "")
    status = status:gsub("%s+%([%w%s]+%)$", "")
    if status:find("Egg", 1, true) then
        return status
    end
    return "Idle"
end

-- // Live modules \\ --
-- Background systems that draw nothing in the hub run as live modules. hot/manifest.json
-- lists each module's version and file; when a newer version is published it is downloaded,
-- compiled and swapped in while the hub keeps running: no menu reload, no stopped tasks.
-- Changes to the hub's UI still ship as a normal release (bgsiscript-version.json).
-- A module file starts with "-- @hot <name> <version>" and returns
-- function(ctx) -> {Stop = function(reason) end}; ctx.Alive() turns false once it is replaced
-- ("swap") or the hub unloads ("unload"). A failed swap restarts the version that was running.
-- Publish with: python tools/hot_release.py <name>
local Hot = {Modules = {}, Order = {}}
private.Hot = Hot
-- refs/heads/main: the plain /main/ raw URL can serve an old copy for many minutes.
local HOT_ROOT = "https://raw.githubusercontent.com/nf4z/larp/refs/heads/main/"
Hot.Env = {
    runtime = runtime, private = private, player = player, HttpService = HttpService,
    request = request, realTask = realTask,
    discordWebhookUrl = discordWebhookUrl, getOrCreateLocalSessionId = getOrCreateLocalSessionId,
    SESSION_WEBHOOK = SESSION_WEBHOOK, ACTIVE_USERS_MESSAGE_ID = ACTIVE_USERS_MESSAGE_ID,
}

local function hotLog(name, message) print("[BGSIScript live:" .. name .. "] " .. tostring(message)) end

local function hotStart(name, factory, version, origin)
    local instance = {alive = true, factory = factory, version = version, origin = origin}
    local ctx = setmetatable({
        Name = name, Version = version,
        Alive = function() return instance.alive and runtime.Active end,
        Log = function(message) hotLog(name, message) end,
    }, {__index = Hot.Env})
    local ok, handle = pcall(factory, ctx)
    if not ok or type(handle) ~= "table" then
        instance.alive = false
        return nil, ok and "module returned no handle" or tostring(handle)
    end
    instance.handle = handle
    return instance
end

local function hotStop(instance, reason)
    if not instance or not instance.alive then return end
    instance.alive = false
    if type(instance.handle.Stop) == "function" then
        local ok, err = pcall(instance.handle.Stop, reason)
        if not ok then warn("[BGSIScript] live module stop failed: " .. tostring(err)) end
    end
end

-- Registers the copy built into this release; Hot.Start runs it until a newer one arrives.
function Hot.Builtin(name, version, factory)
    Hot.Modules[name] = {name = name, factory = factory, version = version}
    table.insert(Hot.Order, name)
end

function Hot.Describe()
    local parts = {}
    for _, name in ipairs(Hot.Order) do
        local entry = Hot.Modules[name]
        local current = entry.current
        parts[#parts + 1] = name .. " v" .. tostring(current and current.version or entry.version)
            .. (current and current.origin == "live" and " (live)" or "")
    end
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function hotSwap(entry, info, version)
    local ok, factory = pcall(function()
        local source = game:HttpGet(HOT_ROOT .. info.path, true)
        assert(type(source) == "string", "empty download")
        assert(tonumber(source:match("^%-%- @hot " .. entry.name .. " (%d+)")) == version, "file header does not match the manifest")
        local chunk, reason = private.loadstring(source, "@live-" .. entry.name .. "-v" .. version)
        assert(type(chunk) == "function", tostring(reason or "did not compile"))
        local result = chunk()
        assert(type(result) == "function", "module did not return a function")
        return result
    end)
    if not ok then
        entry.failed = version
        warn("[BGSIScript] live " .. entry.name .. " v" .. version .. " not loaded: " .. tostring(factory))
        return false
    end
    local previous = entry.current
    hotStop(previous, "swap")
    local started, reason = hotStart(entry.name, factory, version, "live")
    if started then
        entry.current = started
        hotLog(entry.name, "updated to v" .. version .. " in the background")
        if private.LiveModulesChanged then pcall(private.LiveModulesChanged) end
        return true
    end
    entry.failed = version
    warn("[BGSIScript] live " .. entry.name .. " v" .. version .. " failed to start, keeping v"
        .. tostring(previous and previous.version) .. ": " .. tostring(reason))
    if previous then entry.current = hotStart(entry.name, previous.factory, previous.version, previous.origin) end
    return false
end

-- Returns the number of modules swapped, or nil and a reason.
function Hot.Check()
    if Hot.Checking or not runtime.Active then return nil, "busy" end
    Hot.Checking = true
    local ok, result = pcall(function()
        local manifest = HttpService:JSONDecode(game:HttpGet(HOT_ROOT .. "hot/manifest.json", true))
        assert(type(manifest) == "table" and manifest.schema == 1 and type(manifest.modules) == "table", "invalid manifest")
        local swapped = 0
        for _, name in ipairs(Hot.Order) do
            local entry, info = Hot.Modules[name], manifest.modules[name]
            local version = type(info) == "table" and tonumber(info.version)
            local running = entry.current and entry.current.version or 0
            if version and version > running and version ~= entry.failed
                and (tonumber(info.minRevision) or 0) <= runtime.Revision
                and type(info.path) == "string" and info.path == ("hot/" .. name .. "/v" .. version .. ".lua") then
                if hotSwap(entry, info, version) then swapped = swapped + 1 end
            end
        end
        return swapped
    end)
    Hot.Checking = false
    if ok then return result end
    return nil, result
end

function Hot.Start()
    if Hot.Started then return end
    Hot.Started = true
    for _, name in ipairs(Hot.Order) do
        local entry = Hot.Modules[name]
        local started, reason = hotStart(name, entry.factory, entry.version, "built in")
        entry.current = started
        if not started then warn("[BGSIScript] live " .. name .. " failed to start: " .. tostring(reason)) end
    end
    if private.LiveModulesChanged then pcall(private.LiveModulesChanged) end
    table.insert(runtime.Restore, function()
        for _, name in ipairs(Hot.Order) do hotStop(Hot.Modules[name].current, "unload") end
    end)
    realTask.spawn(function()
        realTask.wait(math.random(15, 30))
        while runtime.Active and actualGlobals._BGSI_TestHub == runtime do
            local swapped, reason = Hot.Check()
            if swapped == nil and reason ~= "busy" then hotLog("loader", "check failed: " .. tostring(reason)) end
            realTask.wait(120 + math.random(0, 30))
        end
    end)
end

-- @hot-begin activeUsers
Hot.Builtin("activeUsers", 1, (function()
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
end)())
-- @hot-end activeUsers

task.spawn(function()
    local launchContent = table.concat({
        "# BGSIScript Started",
        tostring(player.DisplayName) .. " (@" .. tostring(player.Name) .. ") is now active.",
        "-# " .. tostring(runtime.ScriptVersion) .. " · Revision " .. tostring(runtime.Revision) .. " · <t:" .. tostring(os.time()) .. ":t>",
    }, "\n")
    local launchSent = false
    for attempt = 1, 3 do
        if sendStartupDiscord(discordWebhookUrl(LAUNCH_LOG_WEBHOOK, true), "POST", {
            flags = 32768,
            components = {{type = 17, components = {{type = 10, content = launchContent}}}},
        }) then
            launchSent = true
            break
        end
        if attempt < 3 then task.wait(2) end
    end
    if not launchSent then
        warn("[BGSIScript] Launch log could not be delivered after 3 attempts.")
    end

    Hot.Start()
end)

-- Active-session reporting uses the dedicated Discord session webhook above; no external relay is required.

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
        return value ~= "" and value ~= "Unknown" and value:lower() ~= "coming soon" and value or nil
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

local LarpliteFormatter=(function()
-- Generated from nf4z/larp core 2f0755df109e1b92c679 (2026.11.04.41).
-- Layout, fields, icons, numbers, colors and V2 renderer are kept from Larplite.
return function(ctx)
local LocalPlayer, Players = ctx.Player, ctx.Players
local ReplicatedStorage, HttpService, game = ctx.ReplicatedStorage, ctx.HttpService, ctx.Game
local profileStore, remoteFunction = ctx.Profile, ctx.RemoteFunction
local statsUtil, worldUtil = ctx.StatsUtil, ctx.WorldUtil
local eggDataModule, sharedConstants = ctx.Eggs, ctx.Constants
local getWebhookSuperLegendaryEnchantText = ctx.EnchantText
local getEnchantedSuperWebhookIcon = ctx.EnchantIcon
local rollSimulatedSuperEnchants = ctx.RollEnchants
local activeStates = setmetatable({
    BGSI_Lite_GetHatchPetName=ctx.GetName,
    BGSI_Lite_GetHatchPetFlag=ctx.GetFlag,
    BGSI_Lite_GetHatchPetValue=ctx.GetValue,
}, {__index=ctx.ActiveStates or {}})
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
local runShrineDonation, formatWebhookNumber, getWebhookAvatarUrl, getWebhookRequestFunction, getDiscordTimestamp, buildWebhookUserInfoField, getWebhookHatchEggName, getWebhookPetSource, getWebhookHatchChances, getPetVariantName, buildPetWebhookEmbed, sendPetWebhook, normalizeDiscordWebhookV2Url, buildDiscordV2WebhookPayload, buildSimulatedHatchPayload
function runShrineDonation(scriptStateTR)
	scriptStateTR = tonumber(scriptStateTR) or 0
	local scriptStateCS = string.format("%.0f", math.floor(scriptStateTR))
	while true do
		local scriptStateBK
		scriptStateCS, scriptStateBK = scriptStateCS:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if scriptStateBK == 0 then
			break
		end
	end
	return scriptStateCS
end

function formatWebhookNumber(value, decimals)
	value = tonumber(value) or 0
	if value ~= value or value == math.huge or value == -math.huge then return "0" end
	local result = string.format("%." .. tostring(decimals or 0) .. "f", value)
	if decimals and decimals > 0 then
		result = result:gsub("0+$", ""):gsub("%.$", "")
	end
	local whole, fraction = result:match("^(-?%d+)(%.?%d*)$")
	if not whole then return result end
	while true do
		local grouped, count = whole:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		whole = grouped
		if count == 0 then break end
	end
	return whole .. fraction
end

activeStates.BGSI_Lite_GetWebhookPetStatValue=function(value) return "x"..formatWebhookNumber(value,4) end
function getWebhookAvatarUrl(scriptStateWL)
	if type(scriptStateWL) ~= "number" or scriptStateWL ~= scriptStateWL then
		return "—"
	end
	return "x" .. formatWebhookNumber(scriptStateWL, 3)
end

function getWebhookRequestFunction()
	local debugSecretLuck, debugInfinityLuck
	local scriptStateUY = {
		CurrentBubbles = 0,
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
		scriptStateUY.CurrentBubbles = type(scriptStateIL.Bubble) == "table"
			and (tonumber(scriptStateIL.Bubble.Amount) or 0) or 0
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
						scriptStateUY.LuckDisplay = "+" .. formatWebhookNumber((scriptStateVW - 1) * 100, 2) .. "%"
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

function getDiscordTimestamp()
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

function buildWebhookUserInfoField()
	local stats = getWebhookRequestFunction()
	local totals = getDiscordTimestamp()
	return {
		name = "User Info",
		value = table.concat({
			"<:purple_circle:1363755750828019774> Current Bubbles: **" .. formatWebhookNumber(stats.CurrentBubbles) .. "**",
			"\240\159\170\153 Coins: **" .. formatWebhookNumber(stats.Coins) .. "**",
			"<:gem:1363755998401269854> Gems: **" .. formatWebhookNumber(stats.Gems) .. "**",
			"<:egg:1377264232915013673> Total Eggs: **" .. formatWebhookNumber(totals.EggsHatched) .. "**",
			"<:luck:1462133363182796810> Luck: **" .. tostring(stats.LuckDisplay) .. "**",
			"<:Secret:1455654745082695962> Secret luck: **" .. tostring(stats.SecretLuckDisplay) .. "**",
			"<:infinity:1462133301916602441> Infinity luck: **" .. tostring(stats.InfinityLuckDisplay) .. "**",
		}, "\n"),
		inline = false,
	}
end

function getWebhookHatchEggName(petEntry, petInfo, eventName, hatchResult)
	local function eggName(value)
		if type(value) == "table" then value = value.Name or value.EggName end
		if type(value) ~= "string" then return nil end
		value = value:match("^%s*(.-)%s*$")
		if value ~= "" and value ~= "Unknown" and value:lower() ~= "coming soon" then return value end
	end
	local explicit = eggName(activeStates.BGSI_Lite_GetHatchPetValue(petEntry, {"Egg", "EggName", "SourceEgg"}))
	if explicit then return explicit end
	if (eventName == "HatchEgg" or eventName == "HatchPowerupEgg" or eventName == "ExclusiveHatch")
		and type(hatchResult) == "table" then
		local resultEgg = eggName(hatchResult.EggName) or eggName(hatchResult.Egg)
			or (type(hatchResult.Pets) == "table" and eggName(hatchResult.Name))
		if resultEgg then return resultEgg end
	end
	local metadataEgg = type(petInfo) == "table" and eggName(petInfo.Egg)
	if metadataEgg then return metadataEgg end
	local petName = activeStates.BGSI_Lite_GetHatchPetName(petEntry)
	local candidates = {}
	for name, egg in pairs(type(eggDataModule) == "table" and eggDataModule or {}) do
		if type(egg) == "table" and type(egg.Pool) == "table" then
			for _, entry in pairs(egg.Pool) do
				local item = type(entry) == "table" and entry.Item
				if type(item) == "table" and item.Type == "Pet" and item.Name == petName then
					candidates[name] = true
				end
			end
		end
	end
	local found
	for name in pairs(candidates) do
		if found then return "Unknown" end
		found = eggName(name)
	end
	return found or "Unknown"
end

function getWebhookPetSource(petEntry, petInfo, eventName, hatchResult)
	local function originValue(value)
		if type(value) ~= "string" then return nil end
		value = value:match("^%s*(.-)%s*$")
		if value == "" or value == "Unknown" then return nil end
		local lower = value:lower()
		if lower:find("season", 1, true) or lower:find("mega shop", 1, true) then
			return "Season Pass"
		end
		if lower:find("secret bounty", 1, true) then return "Bounty" end
		if lower:find("rebirth machine", 1, true) then return "Rebirth Machine" end
		if lower:find("leaderboard", 1, true) then return "Leaderboard" end
		if lower:find("competitive", 1, true) or lower:find("comp", 1, true) then
			return "Competitive"
		end
		if lower:find("global", 1, true) or lower:find("incentive", 1, true) then
			return "Global Incentive"
		end
		if lower:find("admin", 1, true) then return "Admin Abuse Egg" end
		return value
	end
	local origin = type(petInfo) == "table" and (originValue(petInfo.Origin)
		or originValue(petInfo.Origins) or originValue(petInfo.Tag)) or nil
	if not origin and type(petEntry) == "table" then
		origin = originValue(petEntry.Origin) or originValue(petEntry.Source)
	end
	if not origin and type(petInfo) == "table" and petInfo.AdminAbuse then
		origin = "Admin Abuse Egg"
	end
	local eggName = getWebhookHatchEggName(petEntry, petInfo, eventName, hatchResult)
	if eggName ~= "Unknown" then return eggName, true end
	if origin then return origin, false end
	return "Unknown", false
end

function getWebhookHatchChances(petName, petInfo, eggName, shiny, mythic, xl, super)
	local basePercent
	local egg = type(eggDataModule) == "table" and eggDataModule[eggName]
	if type(egg) == "table" and type(egg.Pool) == "table" then
		for _, entry in pairs(egg.Pool) do
			if type(entry) == "table" and type(entry.Item) == "table"
				and entry.Item.Type == "Pet" and entry.Item.Name == petName then
				basePercent = tonumber(entry.Chance)
				break
			end
		end
	end
	if basePercent == nil and type(petInfo) == "table" then
		basePercent = tonumber(petInfo.Chance)
	end
	if type(basePercent) ~= "number" or basePercent <= 0
		or basePercent ~= basePercent or basePercent == math.huge then
		return 0, 0
	end
	local constants = type(sharedConstants) == "table" and sharedConstants or {}
	local finalPercent = basePercent
	if shiny then finalPercent *= (tonumber(constants.ShinyChance) or 2.5) / 100 end
	if mythic then finalPercent *= (tonumber(constants.MythicChance) or 1) / 100 end
	if xl then
		local rarity = type(petInfo) == "table" and petInfo.Rarity or nil
		local xlDefaults = {
			Common = 0.0002, Unique = 0.00028571428571428574,
			Rare = 0.0013333333333333333, Epic = 0.004,
			Legendary = 0.05, Secret = 0.4,
		}
		local xlChances = type(constants.XLChances) == "table" and constants.XLChances or {}
		local xlPercent = tonumber(xlChances[rarity]) or xlDefaults[rarity]
		if not xlPercent then return basePercent, 0 end
		finalPercent *= xlPercent / 100
	end
	if super then finalPercent *= (tonumber(constants.SuperChance) or 0.1) / 100 end
	return basePercent, finalPercent
end

function getPetVariantName(scriptStateSU, webhookPetEntry, maxAttempts)
	if type(scriptStateSU) ~= "string" or scriptStateSU == "" then
		return nil
	end
	-- The game's pet tooltip passes PetUtil:GetName(pet) to GetExisting.
	local remotePetName = scriptStateSU
	if type(webhookPetEntry) == "table" then
		local petName = activeStates.BGSI_Lite_GetHatchPetName(webhookPetEntry)
		if petName ~= "Unknown" then
			local variantPet = {
				Name = petName,
				Super = activeStates.BGSI_Lite_GetHatchPetFlag(webhookPetEntry, "Super"),
				XL = activeStates.BGSI_Lite_GetHatchPetFlag(webhookPetEntry, "XL"),
				Shiny = activeStates.BGSI_Lite_GetHatchPetFlag(webhookPetEntry, "Shiny"),
				Mythic = activeStates.BGSI_Lite_GetHatchPetFlag(webhookPetEntry, "Mythic"),
			}
			local nameOk, gameName = pcall(function()
				local petUtil = require(ReplicatedStorage.Shared.Utils.PetUtil)
				return petUtil:GetName(variantPet)
			end)
			if nameOk and type(gameName) == "string" and gameName ~= "" then
				remotePetName = gameName
			end
		end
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
			local zeroCount
			for _, existingKey in ipairs({
				scriptStateSU,
				remotePetName,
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
				if existingCount and existingCount > 0 then
					return existingCount
				elseif existingCount == 0 then
					zeroCount = 0
				end
			end
			return zeroCount
		end
		return nil
	end

	local localExistingCount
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
			if existingCount and existingCount > 0 then
				localExistingCount = math.max(localExistingCount or 0, existingCount)
			end
		end
	end

	if not remoteFunction then
		return localExistingCount or 0
	end
	local latestExistingCount
	local attemptCount = math.min(8, math.max(1, math.floor(tonumber(maxAttempts) or 4)))
	for existingAttempt = 1, attemptCount do
		local requestSucceeded, existingResponse = pcall(function()
			return remoteFunction:InvokeServer("GetExisting", remotePetName)
		end)
		local existingCount = requestSucceeded and getExistingCount(existingResponse) or nil
		if existingCount ~= nil then
			latestExistingCount = math.max(latestExistingCount or 0, existingCount)
		end
		if latestExistingCount and latestExistingCount > 0 then
			break
		end
		if existingAttempt < attemptCount then
			task.wait(0.5)
		end
	end
	if latestExistingCount or localExistingCount then
		return math.max(latestExistingCount or 0, localExistingCount or 0)
	end
	return 0
end

function buildPetWebhookEmbed(scriptStateHC, scriptStateRV, scriptStateHH, scriptStateVT)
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

function sendPetWebhook(scriptStateUL, scriptStateADL, scriptStateXY)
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

function normalizeDiscordWebhookV2Url(scriptStateQZ)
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

function buildDiscordV2WebhookPayload(scriptStateACW)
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
			local unixTime = tonumber(timestamp)
			if not unixTime and type(timestamp) == "string" then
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

function buildSimulatedHatchPayload(pet, info, options)
    options=options or {}
    local Config={webhookHidePlayerName=options.hideUsername==true,webhookShowUserInfo=options.showUserInfo==true}
	local petName = pet.Name
	local shiny, mythic, xl = pet.Shiny == true, pet.Mythic == true, pet.XL == true
	local super = pet.Super == true
	if super and options.simulated then
		pet.Enchants = rollSimulatedSuperEnchants(pet)
		pet.Enchantments = nil
	end
	local sourceName, sourceIsEgg = getWebhookPetSource(pet, info, options.eventName, options.hatchResult)
	local finalPercent = 0
	if sourceIsEgg then
		local _, calculatedPercent = getWebhookHatchChances(petName, info, sourceName, shiny, mythic, xl, super)
		finalPercent = calculatedPercent
	end
	local finalOneIn = sourceIsEgg and finalPercent > 0 and 100 / finalPercent or 0
	local variantName = (super and "Super " or "") .. buildPetWebhookEmbed(petName, shiny, mythic, xl)
	local existCount = getPetVariantName(variantName, pet, options.simulated and 4 or 8)
	local statMultiplier = xl and (tonumber(sharedConstants and sharedConstants.XLMultiplier) or 2.5) or 1
	if shiny and mythic then
		statMultiplier *= 2.25
	elseif shiny then
		statMultiplier *= 1.5
	elseif mythic then
		statMultiplier *= 1.75
	end
	local petLines = {
		"<:egg:1377264232915013673> Egg: **" .. sourceName .. "**",
	}
	if sourceIsEgg then
		table.insert(petLines, "<:luck:1462133363182796810> Chance: **"
			.. (finalOneIn > 0 and ("1 in " .. runShrineDonation(math.floor(finalOneIn + 0.5))) or "N/A") .. "**")
	end
	local simulatedEnchantNames
	if super then
		local enchantText, enchantNames = getWebhookSuperLegendaryEnchantText(pet, petName, shiny, mythic, xl)
		simulatedEnchantNames = enchantNames
		if enchantText then table.insert(petLines, enchantText) end
	end
	local statEmojis = {
		bubbles = "<:purple_circle:1363755750828019774>",
		gems = "<:gem:1363755998401269854>",
		coins = "\240\159\170\153",
		pearls = "<:Pearl:1561761464866308219>",
		carnivalcoins = "<:circus_tent:1520159699230785707>",
		candycorn26 = "<:CandyCorn26:1561526287476985887>",
	}
	local stats = type(info.Stats) == "table" and info.Stats or {}
	local statNames = {}
	for statName, statValue in pairs(stats) do
		if type(statName) == "string" and type(statValue) == "number" then
			table.insert(statNames, statName)
		end
	end
	table.sort(statNames)
	for _, statName in ipairs(statNames) do
		local normalizedStatName = statName:lower():gsub("[^%w]", "")
		local emoji = statEmojis[normalizedStatName] or scriptStateDX[statName] or ""
		local displayStatName = normalizedStatName == "candycorn26" and "Candycorn" or statName
		table.insert(petLines, emoji .. " " .. displayStatName .. ": **"
			.. activeStates.BGSI_Lite_GetWebhookPetStatValue(stats[statName] * statMultiplier) .. "**")
	end
	table.insert(petLines, "")
	table.insert(petLines, "Exist: **" .. (existCount ~= nil and runShrineDonation(existCount) or "N/A") .. "**")
	local variants = {}
	if shiny then table.insert(variants, "Shiny") end
	if mythic then table.insert(variants, "Mythic") end
	if super then table.insert(variants, "Super") end
	if xl then table.insert(variants, "XL") end
	local playerName = Config.webhookHidePlayerName == true and "Player" or LocalPlayer.Name
	local title = playerName .. " hatched a " .. (#variants > 0 and table.concat(variants, " ") .. " " or "") .. petName
	local color = shiny and mythic and tonumber("00FF00", 16)
		or mythic and tonumber("5E03FC", 16)
		or shiny and tonumber("FFFF00", 16)
		or tonumber("FF0000", 16)
	local iconUrl = sendPetWebhook(info, shiny, mythic)
	if super then
		iconUrl = getEnchantedSuperWebhookIcon(iconUrl, simulatedEnchantNames)
	end
	local fields = {}
	if Config.webhookShowUserInfo == true then
		table.insert(fields, buildWebhookUserInfoField())
	end
	table.insert(fields, {name = "Pet Info", value = table.concat(petLines, "\n"), inline = false})
	return {
		embeds = {{
			description = "# **" .. title .. "**",
			color = color,
			fields = fields,
			thumbnail = not xl and iconUrl and {url = iconUrl} or nil,
			image = xl and iconUrl and {url = iconUrl} or nil,
			footer = {text = ""},
			timestamp = os.time(),
		}},
	}
end

return {Build=buildSimulatedHatchPayload,Render=buildDiscordV2WebhookPayload,NormalizeURL=normalizeDiscordWebhookV2Url,
    GetOdds=function(pet,name,info,shiny,mythic,xl)
        local origin,isEgg=getWebhookPetSource(pet,info)
        if not isEgg then return nil,false end
        local _,percent=getWebhookHatchChances(name,info,origin,shiny,mythic,xl,ctx.GetFlag(pet,"Super"))
        return percent>0 and 100/percent or nil,percent>0
    end}
end

end)()({Player=player,Players=Players,ReplicatedStorage=ReplicatedStorage,HttpService=HttpService,Game=game,
    Profile=profileStore,RemoteFunction=remoteFunction,StatsUtil=statsUtil,WorldUtil=worldUtil,
    Eggs=eggData,Constants=sharedConstants,ActiveStates=activeStates,
    GetName=getName,GetFlag=getFlag,GetValue=getValue,
    EnchantText=getWebhookSuperLegendaryEnchantText,EnchantIcon=getEnchantedSuperWebhookIcon,
    RollEnchants=rollSimulatedSuperEnchants})
local customizeHatch=(function()
-- Customize the isolated Larplite envelope before rendering Discord Components V2.
return function(envelope,options,config,rarity,profile)
    local embed=envelope.embeds[1]
    local function number(value)
        local text=tostring(math.floor(value))
        return text:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    end
    for _,field in ipairs(embed.fields or {}) do
        if field.name=="Pet Info" then
            local lines={}
            if config.showRarity~=false then table.insert(lines,"<a:club_doggy:768242425197363221> Rarity: **"..tostring(rarity or "Unknown").."**") end
            for line in (field.value.."\n"):gmatch("(.-)\n") do
                local stat=line:match(": %*%*") and not line:find(" Egg:",1,true) and not line:find(" Chance:",1,true)
                    and not line:find("Enchants:",1,true) and not line:find("Exist:",1,true)
                if line:find(" Egg:",1,true) and config.showEggTotal~=false then
                    local egg=line:match("Egg: %*%*(.-)%*%*")
                    local total=type(profile)=="table" and type(profile.EggsOpened)=="table" and tonumber(profile.EggsOpened[egg])
                    if total then line=line.." ( **"..number(total).."** )" end
                end
                if config.showPetStats==true or not stat then table.insert(lines,line) end
                if line:find("Exist:",1,true) and config.showPetHatchCount~=false then
                    local count=tonumber(options.hatchedCount)
                    table.insert(lines,count and ("You've hatched this pet "..number(count)..(count==1 and " time" or " times!"))
                        or (options.simulated and "Personal hatch count: Preview only (not counted)" or "Personal hatch count: Unavailable"))
                end
            end
            field.value=table.concat(lines,"\n")
        elseif field.name=="User Info" and config.showCurrencies~=true then
            local lines={}
            for line in (field.value.."\n"):gmatch("(.-)\n") do
                if not line:find("Current Bubbles:",1,true) and not line:find("Coins:",1,true) and not line:find("Gems:",1,true) then table.insert(lines,line) end
            end
            field.value=table.concat(lines,"\n")
        end
    end
    local color=tostring(config.embedColor or ""):gsub("^#","")
    if #color==6 and color:match("^%x+$") then embed.color=tonumber(color,16) end
    return envelope
end

end)()
local function build(pet,options)
    options=options or {}
    local name,info,rarity,super,shiny,mythic,xl=describe(pet,options.info)
    local canonical=table.clone(pet)
    canonical.Name=name;canonical.Super=super;canonical.Shiny=shiny;canonical.Mythic=mythic;canonical.XL=xl
    options.showUserInfo=settings.webhook.showUserInfo~=false
    local envelope=LarpliteFormatter.Build(canonical,info,options)
    local profile
    pcall(function() if profileStore and profileStore:IsReady() then profile=profileStore:Get() end end)
    customizeHatch(envelope,options,settings.webhook,rarity=="Infinity" and type(info)=="table" and info.Festive and "Festfinity" or rarity,profile)
    local userId=getRebirthMachineCost(options.userId)
    if userId then envelope.content="<@"..userId..">";envelope.allowed_mentions={users={userId},parse={}} end
    return LarpliteFormatter.Render(envelope),envelope.embeds[1]
end
return {Build=build,Render=LarpliteFormatter.Render,NormalizeURL=LarpliteFormatter.NormalizeURL,
    Describe=describe,GetId=getPetId,MakeSimulation=makeSimulation,GetOdds=LarpliteFormatter.GetOdds}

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
    runtime.EnableDebug(Remote, player)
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
                        footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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
                footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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
                                footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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
                            footer = { text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S") },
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
                            footer = { text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S") },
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
-- ACCEPTED HATCH EVENTS ONLY (never inventory differences)
-- ======================================
local hatchHistory=(function()
-- Each runtime writes its own shard: simultaneous alts never overwrite each other.
-- The root JSON is a readable snapshot; shards are the authoritative counters.
return function(ctx)
    local folder="qtrzip_hatch_history"
    local snapshot="qtrzip_hatch_totals.json"
    local own={schema=1,account=tostring(ctx.UserId),pets={}}
    local path=folder.."/"..tostring(ctx.UserId).."-"..ctx.Session..".json"
    local warned=false
    local function warning(reason)
        if not warned then warned=true;ctx.Warn("Hatch totals cannot be saved: "..tostring(reason)) end
    end
    local function key(name,super,shiny,mythic,xl)
        return tostring(#name)..":"..name..":"..(super and "S" or "-")..(shiny and "H" or "-")..(mythic and "M" or "-")..(xl and "X" or "-")
    end
    local function merge(totals,data)
        if type(data)~="table" or data.schema~=1 or type(data.pets)~="table" then return end
        for id,count in pairs(data.pets) do
            if type(id)=="string" and type(count)=="number" and count>=0 and count<math.huge then
                totals[id]=(totals[id] or 0)+math.floor(count)
            end
        end
    end
    local function aggregate()
        local totals={}
        if ctx.List and ctx.Read then
            local ok,files=pcall(ctx.List,folder)
            if ok and type(files)=="table" then
                for _,file in ipairs(files) do
                    local normalized=tostring(file):gsub("\\","/")
                    if normalized:match("/[%w%-]+%.json$") and normalized:sub(-#path)~=path then
                        local success,data=pcall(function() return ctx.Decode(ctx.Read(file)) end)
                        if success then merge(totals,data) else warning("an unreadable history shard was skipped") end
                    end
                end
            elseif not ok then warning(files) end
        end
        merge(totals,own)
        return totals
    end
    local ready=false
    local function prepare()
        if ready then return true end
        if not (ctx.MakeFolder and ctx.Write and ctx.Read and ctx.List) then warning("executor file functions unavailable");return false end
        local ok,reason=pcall(function()
            if not ctx.IsFolder or not ctx.IsFolder(folder) then ctx.MakeFolder(folder) end
        end)
        if not ok then warning(reason);return false end
        ready=true;return true
    end
    return {
        Record=function(name,super,shiny,mythic,xl)
            local id=key(name,super,shiny,mythic,xl)
            own.pets[id]=(own.pets[id] or 0)+1
            if prepare() then
                local ok,reason=pcall(ctx.Write,path,ctx.Encode(own))
                if not ok then warning(reason) end
            end
            local totals=aggregate()
            if ready then
                local ok,reason=pcall(ctx.Write,snapshot,ctx.Encode({schema=1,pets=totals,updatedAt=ctx.Time()}))
                if not ok then warning(reason) end
            end
            return totals[id] or own.pets[id]
        end,
        Key=key,
    }
end

end)()({UserId=player.UserId,Session=HttpService:GenerateGUID(false),
    Read=readfile,Write=writefile,List=listfiles,IsFolder=isfolder,MakeFolder=makefolder,
    Encode=function(value) return HttpService:JSONEncode(value) end,
    Decode=function(value) return HttpService:JSONDecode(value) end,
    Time=os.time,Warn=function(reason) warn("[@qtrzip] "..reason) end})
local function eligibleHatch(pet)
    local _,_,rarity,super=HatchWebhook.Describe(pet)
    return super or rarity=="Secret" or rarity=="Celestial" or rarity=="Infinity" or rarity=="Void"
end
local function processAcceptedHatch(pet,eventName,hatchResult)
    if not runtime.Active or not isCurrentWebhookGeneration() then return end
    local name,info,rarity,isSuper,isShiny,isMythic,isXL=HatchWebhook.Describe(pet)
    -- Site dashboard (only for its allowed accounts; see "Site dashboard").
    if private.DashboardHatch then pcall(function()
        local oneIn=HatchWebhook.GetOdds(pet,name,info,isShiny,isMythic,isXL)
        private.DashboardHatch({eventId=tostring(HatchWebhook.GetId(pet) or HttpService:GenerateGUID(false)),petName=name,rarity=rarity,
            chance=tonumber(oneIn) or 0,eggName=getWebhookHatchEggName(pet,info,eventName,hatchResult),
            shiny=isShiny==true,mythic=isMythic==true,xl=isXL==true,super=isSuper==true})
    end) end
    pcall(function()
        local oneIn,known=HatchWebhook.GetOdds(pet,name,info,isShiny,isMythic,isXL)
        if known then
            local variant=(isXL and "XL " or "")..(isShiny and "Shiny " or "")..(isMythic and "Mythic " or "")
            if isSuper and type(getWebhookSuperLegendaryEnchantText)=="function" then
                -- The enchant can take a moment to appear on the stored pet; don't hold up the hatch.
                task.spawn(function()
                    local good,_,names=pcall(getWebhookSuperLegendaryEnchantText,pet,name,isShiny,isMythic,isXL)
                    local enchants=good and type(names)=="table" and #names>0 and table.concat(names,", ") or nil
                    runtime.SessionHatches.Record(name,variant,oneIn,rarity,true,enchants)
                end)
            else
                runtime.SessionHatches.Record(name,variant,oneIn,rarity,isSuper)
            end
        end
    end)
    local hatchedCount=hatchHistory.Record(name,isSuper,isShiny,isMythic,isXL)
    local origin=getPetOrigin(info)
    if shouldSkipPet(origin,rarity) then return end
    local shouldSendPrivate=not SKIP_PRIVATE_PETS[name]
    local threshold=getThreshold()
    local isInfinityOrVoid=rarity=="Infinity" or rarity=="Void"
    if threshold and not isSuper and not isXL and not isInfinityOrVoid and not isOriginBypass(origin,rarity) then
        local oneIn,known=HatchWebhook.GetOdds(pet,name,info,isShiny,isMythic,isXL)
        if known and oneIn<=threshold then shouldSendPrivate=false end
    end
    if not (shouldSendPrivate and HATCH_WEBHOOK_URL~="") and PUBLIC_WEBHOOK_URL=="" then return end
    local payload,embed=HatchWebhook.Build(pet,{
        info=info,hideUsername=hideUsername,userId=shouldSendPrivate and DISCORD_USER_ID or "",
        petId=HatchWebhook.GetId(pet),eventName=eventName,hatchResult=hatchResult,hatchedCount=hatchedCount,
    })
    if not runtime.Active then return end
    if shouldSendPrivate and HATCH_WEBHOOK_URL~="" then table.insert(hatchQueue,payload);processHatch() end
    if PUBLIC_WEBHOOK_URL~="" then
        local publicEmbed=table.clone(embed);publicEmbed.fields=table.clone(embed.fields)
        local visibleName=hideUsername and "Player" or player.Name
        local prefix="# **"..visibleName
        if type(publicEmbed.description)=="string" and publicEmbed.description:sub(1,#prefix)==prefix then
            publicEmbed.description="# **Player"..publicEmbed.description:sub(#prefix+1)
        end
        table.insert(publicQueue,HatchWebhook.Render({embeds={publicEmbed}}));processPublic()
    end
end
local makeHatchEvents=(function()
-- Only accepted server hatch results can enter this notification pipeline.
return function(ctx)
    local allowed={HatchEgg=true,HatchPowerupEgg=true,ExclusiveHatch=true}
    local state=ctx.State
    state.ids=state.ids or {};state.order=state.order or {};state.head=state.head or 1;state.tail=state.tail or 0
    local objects=setmetatable({}, {__mode="k"})
    local queue,head,tail,working={},1,0,false
    local alive=true
    local controller={}
    local function active() return alive and ctx.Active() end
    local function claim(id)
        local now=ctx.Now()
        while state.head<=state.tail do
            local first=state.order[state.head]
            if now-first.time<120 and state.tail-state.head+1<4096 then break end
            if state.ids[first.id]==first.time then state.ids[first.id]=nil end
            state.order[state.head]=nil;state.head+=1
        end
        if state.head>4096 then
            local compact={};for i=state.head,state.tail do table.insert(compact,state.order[i]) end
            state.order=compact;state.head=1;state.tail=#compact
        end
        if id==nil or tostring(id)=="" then return true end
        id=tostring(id)
        if state.ids[id] and now-state.ids[id]<120 then return false end
        state.ids[id]=now;state.tail+=1;state.order[state.tail]={id=id,time=now}
        return true
    end
    local function copy(value,seen)
        if type(value)~="table" then return value end
        seen=seen or {};if seen[value] then return seen[value] end
        local result={};seen[value]=result
        for k,v in pairs(value) do result[k]=copy(v,seen) end
        return result
    end
    local function run()
        if working then return end
        working=true
        task.spawn(function()
            while active() and head<=tail do
                local entry=queue[head];queue[head]=nil;head+=1
                local ok,reason=pcall(ctx.OnPet,entry.pet,entry.event,entry.result)
                if not ok then ctx.Error(reason) end
            end
            queue={};head=1;tail=0;working=false
        end)
    end
    function controller.Accept(event,result)
        if not active() or not allowed[event] or type(result)~="table" then return 0 end
        local owner=result.UserId or result.PlayerId or result.Player or result.Owner
        if owner~=nil then
            local id=tonumber(owner)
            if not id then local ok,value=pcall(function() return owner.UserId end);if ok then id=tonumber(value) end end
            if id and id~=ctx.UserId then return 0 end
        end
        if objects[result] then return 0 end
        objects[result]=true
        local pets=result.Pets
        if type(pets)~="table" then
            if #result>0 then pets=result
            elseif ctx.Name(result)~="Unknown" then pets={result}
            else return 0 end
        end
        local accepted=0
        for _,pet in ipairs(pets) do
            if type(pet)=="table" and ctx.Eligible(pet) then
                if tail-head>=511 then ctx.Error("Hatch notification backlog is full; skipping excess results");break end
                if claim(ctx.Id(pet)) then
                    tail+=1;queue[tail]={pet=copy(pet),event=event,result={Name=result.Name,Egg=result.Egg,EggName=result.EggName,Pets=type(result.Pets)=="table" and {} or nil}}
                    accepted+=1
                end
            end
        end
        if accepted>0 then run() end
        return accepted
    end
    function controller:IsBusy() return working or head<=tail end
    function controller:Destroy() alive=false;queue={};head=1;tail=0 end
    return controller
end

end)()
runtime.HatchEvents=makeHatchEvents({
    State=onTestHubHatchDedupState(),UserId=player.UserId,Now=os.clock,
    Active=function() return runtime.Active and isCurrentWebhookGeneration() end,
    Id=function(pet) return HatchWebhook.GetId(type(pet.Pet)=="table" and pet.Pet or pet) end,Name=function(pet) return HatchWebhook.Describe(pet) end,
    Eligible=eligibleHatch,OnPet=processAcceptedHatch,
    Error=function(reason) warn("[@qtrzip] Hatch notification: "..tostring(reason)) end,
})
runtime.HasPendingWebhooks=function()
    return runtime.HatchEvents:IsBusy() or hatchProcessing or publicProcessing or #hatchQueue>0 or #publicQueue>0
end
runtime.Connect(ReplicatedStorage.Shared.Framework.Network.Remote.RemoteEvent.OnClientEvent,runtime.HatchEvents.Accept)

-- ======================================
-- 4X EGG SCANNER
-- ======================================
local lastLuckEggKey = nil

task.spawn(function()
    while true do
        task.wait(2)
        if not rareEggNotify then continue end
        local egg = runtime.FindLuckEgg and runtime.FindLuckEgg()
        local key = egg and (egg.Title .. "|" .. tostring(egg.Multiplier)) or nil
        if key and key ~= lastLuckEggKey then
            lastLuckEggKey = key
            local label = egg.Title:lower():match("^%d+x") and egg.Title or (tostring(egg.Multiplier) .. "x " .. egg.Title)
            if HATCH_WEBHOOK_URL ~= "" then
                pcall(function() request({Url = HATCH_WEBHOOK_URL, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode({content = (DISCORD_USER_ID ~= "" and "<@"..DISCORD_USER_ID.."> " or "") .. label .. " Has Spawned!", embeds = {{title = label .. " Spawned!", description = "Go hatch it now!", color = 0xFF4500, footer = {text = "Good Luck Hatching! | @qtrzip"}}}})}) end)
            end
        elseif not key then
            lastLuckEggKey = nil
        end
    end
end)

-- ======================================
-- ANIMATION TOGGLE
-- ======================================
local success, mod = pcall(function() return require(ReplicatedStorage.Client.Effects.HatchEgg) end)
if success and mod then
    local originalPlay = mod.Play
    runtime.Remember(mod, "Play")
                    mod.Play = newcclosure(function(self, data)
        if getgenv().animationHidden then return end
        return originalPlay(self, data)
    end)
end

-- ======================================
-- UI
-- ======================================
WebhookTab:Section({ Title = "Webhook Destinations & Mentions" })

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

WebhookTab:Section({ Title = "Hatch Embed Customization" })
WebhookTab:Paragraph({Title="Shared Hatch History",Desc="Confirmed rare/Super hatches only, counted per exact pet variant across alts sharing this workspace. Saved in qtrzip_hatch_totals.json with separate history shards. Previews never count."})
WebhookTab:Toggle({Title="Show Pet Rarity",Desc="Displays the rarity above the egg name.",Value=settings.webhook.showRarity~=false,
    Callback=function(value) settings.webhook.showRarity=value;saveHubSettings() end})
WebhookTab:Toggle({Title="Show Egg Hatch Total",Desc="Uses this account's lifetime count for the source egg.",Value=settings.webhook.showEggTotal~=false,
    Callback=function(value) settings.webhook.showEggTotal=value;saveHubSettings() end})
WebhookTab:Toggle({Title="Show Shared Pet Hatch Count",Desc="Your observed total for this variant across workspace alts, below Exist.",Value=settings.webhook.showPetHatchCount~=false,
    Callback=function(value) settings.webhook.showPetHatchCount=value;saveHubSettings() end})
WebhookTab:Toggle({Title="Show Pet Stats",Desc="Includes the pet's multiplier stats.",Value=settings.webhook.showPetStats==true,
    Callback=function(value) settings.webhook.showPetStats=value;saveHubSettings() end})
WebhookTab:Toggle({Title="Show User Info",Desc="Includes total eggs and current luck multipliers.",Value=settings.webhook.showUserInfo~=false,
    Callback=function(value) settings.webhook.showUserInfo=value;saveHubSettings() end})
WebhookTab:Toggle({Title="Show Account Currencies",Desc="Includes bubbles, coins and gems in User Info.",Value=settings.webhook.showCurrencies==true,
    Callback=function(value) settings.webhook.showCurrencies=value;saveHubSettings() end})
WebhookTab:Input({Title="Embed Accent Color",Desc="Six hex digits, e.g. 00AAFF. Leave blank for variant colors.",Value=settings.webhook.embedColor or "",Placeholder="Automatic",
    Callback=function(value)
        local hex=tostring(value):gsub("^#","")
        if hex=="" or (#hex==6 and hex:match("^%x+$")) then settings.webhook.embedColor=hex;saveHubSettings() end
    end})

WebhookTab:Section({ Title = "Preview Hatch Notification" })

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
                    simulated = true,
                })
                local response = request({
                    Url = payload.flags==32768 and HatchWebhook.NormalizeURL(url) or url,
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
    Desc = "Alerts when a 4x, 5x or Admin Abuse egg spawns",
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
    Desc = "Tracking: Secret, Celestial, Infinity, Void, Super Legendary, XL\nAlerts: 4x Egg, Rare Inventory Eggs (VOID EGG??, Shadow Realm Egg), Inventory Full\nOnline ping: Every 30 minutes\nStuck detection: Every 2 min, rejoin after 6 min\nFragments + Stats + Buff Times\nOdds Threshold: Private only, XL & Super exempt\nInfinity/Void: ALWAYS notify\nHatch layout: customizable native hatch cards; saved variant totals shared across workspace alts\nSuper icons: game pet image with enchant badges",
})

WebhookTab:Paragraph({
    Title = "Ping Status",
    Desc = DISCORD_USER_ID ~= "" and ("ON <@" .. DISCORD_USER_ID .. ">") or "OFF",
})

if runtime.BuildActivityWebhookControls then runtime.BuildActivityWebhookControls(WebhookTab) end
print("[Webhook] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Webhook.Lua")
        else print("[Hub] Failed: Webhook.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Webhook.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Auto.Lua \ --
    task.spawn(function()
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
            if getgenv().questActive or getgenv().guildQuestActive then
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
            if getgenv().guildQuestActive then task.wait(0.1);continue end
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
            if getgenv().guildQuestActive then task.wait(0.1);continue end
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
    runtime.FishingQuestWanted = true
    getgenv().ActivityStatus.current = "Fishing (Minigames tab)"
    getgenv().ActivityStatus.trigger = true
end

local function stopAutoFishing()
    fishRunning = false
    runtime.FishingQuestWanted = false
    getgenv().ActivityStatus.current = "Done Fishing"
    getgenv().ActivityStatus.trigger = true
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
AutoTab:Section({ Title = "Fishing" })

AutoTab:Paragraph({
    Title = "Instructions",
    Desc = "After you turn it on, go first person POV and look to your left side, then you can leave it.",
})

AutoTab:Toggle({
    Title = "Auto Fishing Quest",
    Desc = "Fishes with the built-in Auto Fish (settings in the Minigames tab)",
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
        else print("[Hub] Failed: Auto.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Auto.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Eggs.Lua \ --
    task.spawn(function()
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
    local catalog = require(ReplicatedStorage.Shared.Data.Powerups)
    local current = LocalData:Get()
    for name, info in pairs(catalog) do
        if type(info)=="table" and info.Type=="Egg" and (tonumber(current and current.Powerups and current.Powerups[name]) or 0)>0 then
            table.insert(eggs,name)
        end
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

local corruptShadowEnabled = false -- Corrupt Shadow Rift toggle was removed
local overlordEnabled = eggSettings.autoOverlord or false
local fourXEnabled = eggSettings.auto4x or false
local shadowEnabled = false -- Shadow Rift toggle was removed
local doodleEnabled = false -- Doodle Rift ended; the toggle was removed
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
local selectedInventoryEgg = table.find(inventoryEggList,eggSettings.inventoryEgg) and eggSettings.inventoryEgg or inventoryEggList[1] or ""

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

-- Press E at the egg like a player (the game's egg prompt hatches on E), as larp does.
-- Tabs without VirtualInputManager (headless) fall back to the paced HatchEgg remote.
local spamInput
pcall(function() spamInput = game:GetService("VirtualInputManager") end)
local function pressE()
    if not spamInput then return false end
    return (pcall(function()
        spamInput:SendKeyEvent(true, Enum.KeyCode.E, false, game)
        spamInput:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    end))
end
local function startSpamE()
    if spamEThread then return end
    spamEThread = task.spawn(function()
        while spamEEnabled do
            if private.SavingBells(bountyEnabled and currentBountyEgg or selectedEgg) then
                task.wait(0.5)
            elseif pressE() then
                task.wait(0.05)
            else
                local eggToHatch
                if getgenv().questActive and getgenv().questEgg then
                    eggToHatch = getgenv().questEgg
                elseif bountyEnabled then
                    eggToHatch = currentBountyEgg
                else
                    eggToHatch = selectedEgg
                end
                if type(eggToHatch) == "string" and eggToHatch ~= "" and eggToHatch ~= "Unknown" then
                    getgenv().PacedHatch(eggToHatch, HATCH_AMOUNT)
                end
                task.wait(0.1)
            end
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
    local egg = runtime.FindLuckEgg and runtime.FindLuckEgg()
    if not egg then return nil end
    return {Name = egg.HatchName, Title = egg.Title, Multiplier = egg.Multiplier, GetPivot = function() return egg.Part.CFrame end}
end
local function luckEggUp()
    return fourXEnabled and find4xEgg() ~= nil
end

-- ======================================
-- UI - SPECIAL EGGS
-- ======================================
EggsTab:Section({ Title = "------- Special Eggs -------" })

private.LuckEggToggle = EggsTab:Toggle({
    Title = "Auto 5x Egg",
    Desc = "Hatches the summoned 5x luck egg the moment it spawns",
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
                    if true then
                        local egg = find4xEgg()
                        if egg then
                            current4x = egg
                            getgenv().questActive = true
                            getgenv().questEgg = egg.Name
                            getgenv().ActivityStatus.current = "Doing " .. (egg.Title or egg.Name) .. " right now"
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

                            getgenv().PacedHatch(egg.Name, HATCH_AMOUNT)
                            task.wait(0.05)
                        else
                            if current4x then
                                getgenv().ActivityStatus.current = "Finished 5x Egg"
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

-- Hop servers until a summoned egg is up (shared_src/egg-hopper.lua).
do
    local HttpService = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local hopFile = "QtrzipHop_" .. tostring(player.UserId) .. ".json"
    EggsTab:Toggle({
        Title = "Server Hop For 5x / Admin Egg",
        Desc = "Keeps changing servers until an admin abuse, 4x or 5x egg is up, hatches it, then hops again when it's gone.",
        Value = eggSettings.hopLuckEgg == true,
        Callback = function(v)
            eggSettings.hopLuckEgg = v == true
            getgenv().HubSettings.eggs = eggSettings
            saveHubSettings()
            -- Finding the egg is no use without hatching it.
            if v and not fourXEnabled and private.LuckEggToggle then private.LuckEggToggle:Set(true) end
        end,
    })
    local hopStatus = EggsTab:Paragraph({Title = "Server Hop Status", Desc = "Server hop is off."})
    local lastText, busySince
    local hopper = (function()
-- Server hopping until a summoned luck egg (admin 4x / 5x...) is up. Servers without one are
-- skipped for 10 minutes, since an egg can still be summoned there later.
return function(ctx)
    local H={}
    local WAIT,FORGET=12,600
    local arrived,hopAt,failures=ctx.Clock(),0,0
    local seen=ctx.Load() or {}
    local pending
    local function prune()
        for id,at in pairs(seen) do if type(at)~="number" or ctx.Time()-at>FORGET or at>ctx.Time()+5 then seen[id]=nil end end
    end
    local function mark(id) prune();seen[id]=ctx.Time();ctx.Save(seen) end
    local function pick()
        local cursor
        for _=1,5 do
            local ok,page=pcall(ctx.Page,cursor)
            if not ok or type(page)~="table" or type(page.data)~="table" then return nil,"failed" end
            local open={}
            for _,server in ipairs(page.data) do
                if type(server.id)=="string" and server.id~=ctx.JobId and not seen[server.id]
                    and (tonumber(server.playing) or 0)<(tonumber(server.maxPlayers) or 0)-1 then table.insert(open,server.id) end
            end
            if #open>0 then return open[math.random(1,#open)] end
            cursor=page.nextPageCursor
            if type(cursor)~="string" or cursor=="" then break end
        end
        return nil,"none"
    end
    -- The teleport was refused (server full or gone): try another one soon.
    function H.Failed()
        if not pending then return end
        pending=nil;hopAt=ctx.Clock()+4
    end
    function H.Step()
        if not ctx.Enabled() then arrived=ctx.Clock();pending=nil;return "off" end
        local egg=ctx.Egg()
        if egg then
            arrived=ctx.Clock();pending=nil;failures=0
            ctx.Say("Found "..tostring(egg)..". Staying here until it's gone.")
            return "found"
        end
        if not ctx.Ready() then arrived=ctx.Clock();return "loading" end
        local left=WAIT-(ctx.Clock()-arrived)
        if left>0 then ctx.Say("No luck egg yet. Hopping in "..math.ceil(left).."s.");return "waiting" end
        if ctx.Clock()<hopAt then return "waiting" end
        if ctx.Busy() then ctx.Say("Finishing hatch webhooks before hopping.");return "busy" end
        mark(ctx.JobId)
        local id,reason=pick()
        if not id and reason=="none" then
            -- Every server was checked: start over.
            seen={};mark(ctx.JobId)
            hopAt=ctx.Clock()+15
            ctx.Say("Checked every server. Starting over in 15s.")
            return "restart"
        end
        if not id then
            failures+=1
            if failures<3 then
                hopAt=ctx.Clock()+10*failures+ctx.Random()*5
                ctx.Say("Roblox's server list is busy. Trying again soon.")
                return "retry"
            end
            failures=0
        else mark(id) end
        pending=id or "any";hopAt=ctx.Clock()+45
        ctx.Say(id and "Hopping to another server..." or "Rejoining a random server...")
        ctx.Join(id)
        return "hop"
    end
    return H
end
    end)()({
        JobId = game.JobId, Clock = os.clock, Time = os.time, Random = math.random,
        Enabled = function() return eggSettings.hopLuckEgg == true end,
        Egg = function()
            local egg = runtime.FindLuckEgg()
            return egg and egg.Title
        end,
        Ready = function()
            return game:IsLoaded() and workspace:FindFirstChild("Rendered") ~= nil and player.Character ~= nil and LocalData:Get() ~= nil
        end,
        Busy = function()
            if not (runtime.HasPendingWebhooks and runtime.HasPendingWebhooks()) then busySince = nil; return false end
            busySince = busySince or os.clock()
            return os.clock() - busySince < 45
        end,
        Load = function()
            local ok, value = pcall(function() return HttpService:JSONDecode(readfile(hopFile)) end)
            return ok and type(value) == "table" and value or nil
        end,
        Save = function(value) pcall(function() writefile(hopFile, HttpService:JSONEncode(value)) end) end,
        Say = function(text)
            if text == lastText then return end
            lastText = text
            pcall(function() hopStatus:SetDesc(text) end)
            if not text:find("Hopping in", 1, true) then print("[Server Hop] " .. text) end
        end,
        Page = function(cursor)
            local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100"
            if cursor then url ..= "&cursor=" .. HttpService:UrlEncode(cursor) end
            return HttpService:JSONDecode(game:HttpGet(url))
        end,
        Join = function(id)
            saveHubSettings()
            local queue = queue_on_teleport or queueonteleport or (type(syn) == "table" and syn.queue_on_teleport)
            if type(queue) == "function" and not private.HopQueued then
                private.HopQueued = true
                pcall(queue, 'if not game:IsLoaded() then game.Loaded:Wait() end loadstring(game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/bgsiscript"))()')
            end
            local ok, err = pcall(function()
                if id then TeleportService:TeleportToPlaceInstance(game.PlaceId, id, player)
                else TeleportService:Teleport(game.PlaceId, player) end
            end)
            if not ok then warn("[Server Hop] " .. tostring(err)); private.HopFailed() end
        end,
    })
    private.HopFailed = function() hopper.Failed() end
    runtime.Connect(TeleportService.TeleportInitFailed, function(who)
        if who ~= player or eggSettings.hopLuckEgg ~= true then return end
        pcall(function() game:GetService("GuiService"):ClearError() end)
        hopper.Failed()
    end)
    task.spawn(function()
        while runtime.Active ~= false do
            local ok, state = pcall(hopper.Step)
            if not ok then warn("[Server Hop] " .. tostring(state)) end
            if state == "off" and lastText then lastText = nil; pcall(function() hopStatus:SetDesc("Server hop is off.") end) end
            task.wait(1)
        end
    end)
end

-- ======================================
-- UI - HATCH SELECTED EGG (DYNAMIC DROPDOWN)
-- ======================================
EggsTab:Section({ Title = "------- Hatch Selected Egg -------" })

-- Initial scan
scanAndDiscoverEggs()
local initialEggNames = EggScanner.GetNames(true)
-- Keep a configured egg (saved setting or bgsiSettings EGG) even before it has rendered;
-- the load-time scan below keeps looking for it. Only fall back when nothing was chosen.
if selectedEgg == "" or (not table.find(initialEggNames, selectedEgg) and not EggScanner.IsHatchable(selectedEgg)) then
    selectedEgg = initialEggNames[1] or selectedEgg
end
if selectedEgg ~= "" and not table.find(initialEggNames, selectedEgg) then table.insert(initialEggNames, selectedEgg) end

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

-- Scan for eggs as soon as the script loads: force a fresh scan right away, then keep
-- rescanning every half second (eggs render as chunks stream in) until the selected egg
-- is found or 60 seconds pass. Refreshes the dropdown and egg list as eggs appear.
task.spawn(function()
    local deadline, lastCount = os.clock() + 60, -1
    while os.clock() < deadline do
        local names = EggScanner.GetNames(true)
        local found = selectedEgg ~= "" and table.find(names, selectedEgg) ~= nil
        if #names ~= lastCount or found then
            lastCount = #names
            local values = table.clone(names)
            if selectedEgg ~= "" and not found then table.insert(values, selectedEgg) end
            pcall(function() eggDropdown:Refresh(values); eggDropdown:Select(selectedEgg, true) end)
            pcall(function() eggListParagraph:SetDesc(#names .. " eggs found" .. (found and "" or " (looking for " .. selectedEgg .. ")")) end)
        end
        if found then
            print("[Eggs] Found " .. selectedEgg .. " (" .. #names .. " eggs scanned)")
            return
        end
        task.wait(0.5)
    end
    warn("[Eggs] " .. tostring(selectedEgg) .. " not found after 60 s; it may be outside render range")
end)

EggsTab:Toggle({
    Title = "Auto Switch Naughty / Nice",
    Desc = "Both eggs share one spot and swap every 2 hours. With either one picked, hatches whichever is live.",
    Value = eggSettings.rotateSwitch ~= false,
    Callback = function(v)
        eggSettings.rotateSwitch = v == true
        getgenv().HubSettings.eggs = eggSettings
        saveHubSettings()
    end,
})

EggsTab:Button({
    Title = "Re Scan The Egg Dropdown",
    Desc = "Scans game chunks and rendered eggs for current locations",
    Callback = function()
        local newCount = scanAndDiscoverEggs()
        local newEggs = getAllEggNames()
        eggDropdown:Refresh(newEggs)
        if not table.find(newEggs, selectedEgg) then selectedEgg = newEggs[1] or "" end
        eggDropdown:Select(selectedEgg,true)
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
                    while (getgenv().questActive or getgenv().guildQuestActive) and autoHatchEnabled do
                        wasActive = false
                        task.wait(0.5)
                    end
                    
                    local hatchEgg = private.LiveEgg(selectedEgg)
                    local now = tick()
                    if now - lastCheckTime >= 5 or hatchEgg ~= lastEgg then
                        lastCheckTime = now
                        if hatchEgg ~= lastEgg then wasActive = false end
                        lastEgg = hatchEgg
                        local riftKey = eggNameToKey(hatchEgg)
                        riftExists = isRiftExists(riftKey)
                        if riftExists then
                            currentLuck = teleportToBestRift(hatchEgg)
                        end
                    end
                    
                    if riftExists then
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching " .. hatchEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        getgenv().PacedHatch(hatchEgg, HATCH_AMOUNT)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching " .. hatchEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(hatchEgg) then
                            getgenv().PacedHatch(hatchEgg, HATCH_AMOUNT)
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
    Desc = "Presses E at the egg you are standing at (uses the hatch remote where key presses are unavailable)",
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

local inventoryEggDropdown = EggsTab:Dropdown({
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
        if not table.find(inventoryEggList,selectedInventoryEgg) then selectedInventoryEgg=inventoryEggList[1] or "" end
        inventoryEggDropdown:Refresh(inventoryEggList)
        inventoryEggDropdown:Select(selectedInventoryEgg,true)
        eggSettings.inventoryEgg=selectedInventoryEgg;saveHubSettings()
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
                    while (getgenv().questActive or getgenv().guildQuestActive) and bountyEnabled do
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
                        getgenv().PacedHatch(currentBountyEgg, HATCH_AMOUNT)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(currentBountyEgg) then
                            getgenv().PacedHatch(currentBountyEgg, HATCH_AMOUNT)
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
                    while (getgenv().questActive or getgenv().guildQuestActive) and xlBountyRunning do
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
                        getgenv().PacedHatch(selectedXLEgg, HATCH_AMOUNT)
                        task.wait(0.05)
                    else
                        if not wasActive then
                            getgenv().ActivityStatus.current = "Auto Hatching XL Bounty: " .. selectedXLEgg
                            getgenv().ActivityStatus.trigger = true
                            wasActive = true
                        end
                        if teleportToEgg(selectedXLEgg) then
                            getgenv().PacedHatch(selectedXLEgg, HATCH_AMOUNT)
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
    
    if fourXEnabled then
        fourXThread = task.spawn(function()
            local current4x = nil
            local last4xTeleport = 0
            while fourXEnabled do
                if true then
                    local egg = find4xEgg()
                    if egg then
                        current4x = egg
                        getgenv().questActive = true
                        getgenv().questEgg = egg.Name
                        getgenv().ActivityStatus.current = "Doing " .. (egg.Title or egg.Name) .. " right now"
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

                        getgenv().PacedHatch(egg.Name, HATCH_AMOUNT)
                        task.wait(0.05)
                    else
                        if current4x then
                            getgenv().ActivityStatus.current = "Finished 5x Egg"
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
    
    
    if autoHatchEnabled then
        autoHatchThread = task.spawn(function()
            local wasActive = false
            local currentLuck = 0
            local lastCheckTime = 0
            local riftExists = false
            local lastEgg = ""
            
            while autoHatchEnabled do
                while (getgenv().questActive or getgenv().guildQuestActive) and autoHatchEnabled do
                    wasActive = false
                    task.wait(0.5)
                end
                
                local hatchEgg = private.LiveEgg(selectedEgg)
                local now = tick()
                if now - lastCheckTime >= 5 or hatchEgg ~= lastEgg then
                    lastCheckTime = now
                    if hatchEgg ~= lastEgg then wasActive = false end
                    lastEgg = hatchEgg
                    local riftKey = eggNameToKey(hatchEgg)
                    riftExists = isRiftExists(riftKey)
                    if riftExists then
                        currentLuck = teleportToBestRift(hatchEgg)
                    end
                end
                
                if riftExists then
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching " .. hatchEgg .. (currentLuck > 0 and " (x" .. currentLuck .. " luck)" or "")
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    getgenv().PacedHatch(hatchEgg, HATCH_AMOUNT)
                    task.wait(0.05)
                else
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching " .. hatchEgg
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    if teleportToEgg(hatchEgg) then
                        getgenv().PacedHatch(hatchEgg, HATCH_AMOUNT)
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
                while (getgenv().questActive or getgenv().guildQuestActive) and bountyEnabled do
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
                    getgenv().PacedHatch(currentBountyEgg, HATCH_AMOUNT)
                    task.wait(0.05)
                else
                    if not wasActive then
                        getgenv().ActivityStatus.current = "Auto Hatching Bounty: " .. currentBountyPet .. " from " .. currentBountyEgg
                        getgenv().ActivityStatus.trigger = true
                        wasActive = true
                    end
                    if teleportToEgg(currentBountyEgg) then
                        getgenv().PacedHatch(currentBountyEgg, HATCH_AMOUNT)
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
        else print("[Hub] Failed: Eggs.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Eggs.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Rift.Lua \ --
    task.spawn(function()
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
        else print("[Hub] Failed: Rift.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Rift.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Event.Lua \ --
    task.spawn(function()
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

-- Use the native calendar eligibility fields and remote; never buy back missed days.
local function requireCalendarModule(module)
    local ok, result = pcall(require, module)
    return ok and result or nil
end
local AdventCalenderUtil = requireCalendarModule(ReplicatedStorage.Shared.Utils:FindFirstChild("AdventCalenderUtil"))
local AdventCalenderRewards = requireCalendarModule(ReplicatedStorage.Shared.Data:FindFirstChild("AdventCalenderRewards"))
local adventClaimRunning = false
local function startAutoAdventClaim()
    if adventClaimRunning then return end
    adventClaimRunning = true
    task.spawn(function()
        local retryAfter = 0
        while runtime.Active and eventSettings.autoAdventCalendar == true do
            if AdventCalenderUtil and AdventCalenderRewards then
                pcall(function()
                    local data = LocalData:Get()
                    local calendar = data and data.Christmas26Calender
                    local dayIndex, active = AdventCalenderUtil:GetDayIndex()
                    dayIndex = tonumber(dayIndex)
                    if active and dayIndex and calendar and calendar.Claimed == false
                        and tonumber(calendar.Index) == dayIndex and AdventCalenderRewards[dayIndex]
                        and tick() >= retryAfter then
                        RE:FireServer("ClaimAdventCalender")
                        retryAfter = tick() + 30
                    elseif calendar and calendar.Claimed == true then
                        retryAfter = 0
                    end
                end)
            end
            task.wait(3)
        end
        adventClaimRunning = false
    end)
end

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
                    footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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
        runtime.Set(skyAltar, "Visible", true)
        task.wait(0.5)
        
        local payload = {}
        for i = 1, 3 do
            table.insert(payload, tostring(pets[i].Id))
        end
        
        local ok = pcall(function()
            RemoteFunction:InvokeServer("UseRebirthMachine", "SkyAltar", payload)
        end)
        
        task.wait(2)
        
        runtime.Set(skyAltar, "Visible", false)
        
        return ok
    end
    return false
end

-- ======================================
-- UI - EVENT BOARD
-- ======================================
EventTab:Section({ Title = "Advent Calendar" })
EventTab:Toggle({
    Title = "Auto Claim Advent Reward",
    Desc = "Claims today's Advent reward when the calendar is active and ready.",
    Value = eventSettings.autoAdventCalendar or false,
    Callback = function(v)
        eventSettings.autoAdventCalendar = v == true
        getgenv().HubSettings.event = eventSettings
        saveHubSettings()
        if eventSettings.autoAdventCalendar then startAutoAdventClaim() end
    end,
})
if eventSettings.autoAdventCalendar then startAutoAdventClaim() end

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
    
end)

print("[Event] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Event.Lua")
        else print("[Hub] Failed: Event.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Event.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Enchant.Lua \ --
    task.spawn(function()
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

local enchantUtilOk, EnchantUtil = pcall(require, ReplicatedStorage.Shared.Utils.EnchantUtil)
local function maxEnchantSlots(pet)
    if enchantUtilOk and type(EnchantUtil) == "table" and EnchantUtil.GetMaxEnchantSlots then
        local ok, slots = pcall(EnchantUtil.GetMaxEnchantSlots, EnchantUtil, pet)
        if ok and tonumber(slots) then return tonumber(slots) end
    end
    return pet.Shiny == true and 2 or 1
end

local function enchantMatches(enchant, slot)
    local target = TARGET_ENCHANTS[slot]
    if not (enchant and target and enchant.Id == target.Id) then return false end
    return not target.Level or (tonumber(enchant.Level) or 1) >= target.Level
end

local function isSecretOnly(enchantId)
    local data = EnchantsData[enchantId]
    return data and data.IsSecretOnly
end

-- ======================================
-- CRYSTAL SAFETY
-- A Shadow Crystal is only spent when it can actually produce the target, and every
-- spend is checked. The server can consume a crystal and legitimately roll the same
-- visible enchants; that result retries after the normal cooldown instead of stopping.
-- ======================================
local enchantStopReason = nil
local REROLL_COOLDOWN = 0.26 -- Constants.EnchantRerollCooldown is 0.25 in the game file
pcall(function()
    local constants = require(ReplicatedStorage.Shared.Constants)
    if tonumber(constants.EnchantRerollCooldown) then REROLL_COOLDOWN = tonumber(constants.EnchantRerollCooldown) + 0.01 end
end)
local function shadowCrystalCount()
    local data = LocalData:Get()
    return data and data.Powerups and tonumber(data.Powerups["Shadow Crystal"]) or 0
end
local function enchantSignature(pet)
    local parts = {}
    for index, enchant in ipairs(pet and pet.Enchants or {}) do
        parts[index] = tostring(enchant.Id) .. ":" .. tostring(enchant.Level)
    end
    return table.concat(parts, "|")
end
-- The game's own list of enchants this pet can roll (it checks rarity, Super and the
-- Special mastery). Nil if it can't be read, in which case the slot rules still apply.
local function canPetRoll(pet, enchantId)
    if not (enchantUtilOk and type(EnchantUtil) == "table" and EnchantUtil.GetPossibleEnchants) then return nil end
    local ok, pool = pcall(EnchantUtil.GetPossibleEnchants, EnchantUtil, LocalData:Get(), pet.Name, pet.Super == true)
    if not ok or type(pool) ~= "table" then return nil end
    for _, id in ipairs(pool) do
        if id == enchantId then return true end
    end
    return false
end
local function stopEnchantingFor(reason)
    enchantStopReason = reason
    enchantRunning = false
    warn("[Enchant] Stopped: " .. reason)
    pcall(function()
        getgenv().ActivityStatus.current = "Enchanting stopped: " .. reason
        getgenv().ActivityStatus.trigger = true
    end)
end

local function enchantSingleSlot(petId, targetSlot, targetEnchantId)
    local targetIsSecret = isSecretOnly(targetEnchantId)
    local noChange = 0
    local rollChecked = false

    while enchantRunning do
        local pet = findPetById(petId)
        if not pet then return false end

        local slots = maxEnchantSlots(pet)
        -- A slot this pet doesn't have can never get the enchant.
        if targetSlot > slots then return false end

        local enchants = pet.Enchants or {}
        if enchantMatches(enchants[targetSlot], targetSlot) then
            return true
        end

        -- The same enchant can't sit in both slots, so this slot could never get it.
        local otherSlot = (targetSlot == 1) and 2 or 1
        local otherEnchant = slots >= 2 and enchants[otherSlot] or nil
        if otherEnchant and otherEnchant.Id == targetEnchantId then
            return false
        end

        -- The game says this pet can't roll it (rarity, Super or missing Special mastery).
        -- Asked once per pet: the answer doesn't change between rolls.
        if not rollChecked then
            rollChecked = true
            if canPetRoll(pet, targetEnchantId) == false then
                warn(("[Enchant] %s can't roll %s; skipped"):format(tostring(pet.Name), tostring(ENCHANT_DISPLAY[targetEnchantId] or targetEnchantId)))
                return false
            end
        end

        local before = enchantSignature(pet)
        local crystalsBefore = shadowCrystalCount()
        local firedAt = os.clock()
        if targetIsSecret then
            if crystalsBefore < 1 then
                stopEnchantingFor("out of Shadow Crystals")
                return false
            end
            -- The second argument is the slot kept while the rest reroll; a 1-slot pet has
            -- nothing to keep.
            RemoteEvent:FireServer("UseShadowCrystal", petId, slots >= 2 and otherSlot or nil)
        else
            RemoteEvent:FireServer("RerollEnchant", petId, targetSlot)
        end

        -- Wait for this roll to land before deciding anything, so a second crystal is
        -- never fired at a pet that already got its enchant.
        local deadline = firedAt + 4
        local changed = false
        local crystalConsumed = false
        repeat
            task.wait(0.05)
            changed = enchantSignature(findPetById(petId)) ~= before
            crystalConsumed = targetIsSecret and shadowCrystalCount() < crystalsBefore
        until changed or crystalConsumed or os.clock() >= deadline or not enchantRunning

        if changed then
            noChange = 0
        elseif crystalConsumed then
            -- Unchanged is still a completed random reroll. Continue this pet and let
            -- the next attempt use the newest data after the game's cooldown.
            noChange = 0
        else
            noChange += 1
            if noChange >= 3 then
                warn(("[Enchant] The game isn't rerolling %s; skipped"):format(tostring(pet.Name)))
                return false
            end
        end
        -- Next roll as soon as the game's reroll cooldown (0.25s) allows.
        local wait = REROLL_COOLDOWN - (os.clock() - firedAt)
        if wait > 0 then task.wait(wait) end
    end
    return false
end

local function checkEnchantStatus()
    local pets = getEquippedPets()
    local missing = {slot1 = 0, slot2 = 0}
    
    for _, pet in ipairs(pets) do
        local enchants = pet.Enchants or {}
        
        local slot1Enchant = enchants[1]
        if not enchantMatches(slot1Enchant, 1) then
            missing.slot1 = missing.slot1 + 1
        end
        
        local slot2Enchant = enchants[2]
        if maxEnchantSlots(pet) >= 2 and not enchantMatches(slot2Enchant, 2) then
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
            if not enchantMatches(slot1Enchant, 1) then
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
            if maxEnchantSlots(pet) >= 2 and not enchantMatches(slot2Enchant, 2) then
                enchantSingleSlot(pet.Id, 2, TARGET_ENCHANTS[2].Id)
                task.wait(0.5)
            end
        end
    end
end

local function startMonitor()
    while monitorRunning do
        task.wait(10)
        
        if enchantRunning and not enchantStopReason then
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
    enchantStopReason = nil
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
                if maxEnchantSlots(pet) >= 2 then
                    enchantSingleSlot(pet.Id, 2, TARGET_ENCHANTS[2].Id)
                    if i < #pets then task.wait(0.5) end
                end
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
    Desc = "Slot 2 is only enchanted on Shiny pets (normal pets have one slot). If Secret Hunter is in Slot 1 but a pet already has it in Slot 2, that pet is skipped.",
})

EnchantTab:Dropdown({
    Title = "Slot 1 Enchant",
    Values = ALL_ENCHANTS,
    Value = TARGET_ENCHANTS[1].Id,
    Callback = function(v)
        TARGET_ENCHANTS[1].Id = v
        TARGET_ENCHANTS[1].Level = nil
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
        TARGET_ENCHANTS[2].Level = nil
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
    Desc = "Sets Slot 1 and Slot 2 and starts the enchanter. Slot 2 only applies to Shiny pets.",
})

-- Preset names like "Bubbler V" become { Id = "bubbler", Level = 5 }. The first name is
-- Slot 1, the second is Slot 2 (only on Shiny pets, which are the only ones with two slots).
local ROMAN_LEVELS = { I = 1, II = 2, III = 3, IV = 4, V = 5 }
local function presetTarget(name)
    local base, roman = tostring(name):match("^(.-)%s+([IV]+)$")
    local level = roman and ROMAN_LEVELS[roman] or nil
    local wanted = ((level and base) or tostring(name)):lower()
    for _, id in ipairs(ALL_ENCHANTS) do
        if tostring(ENCHANT_DISPLAY[id]):lower() == wanted or id == wanted:gsub("%s+", "-") then
            return { Id = id, Level = level }
        end
    end
    return nil
end

local function RunEnchant(primary)
    local first, second = presetTarget(primary[1]), presetTarget(primary[2])
    if not (first and second) then
        warn("[Enchant] Preset enchant not found: " .. tostring(first and primary[2] or primary[1]))
        return
    end
    stopEnchant()
    TARGET_ENCHANTS[1].Id, TARGET_ENCHANTS[1].Level = first.Id, first.Level
    TARGET_ENCHANTS[2].Id, TARGET_ENCHANTS[2].Level = second.Id, second.Level
    enchantSettings.slot1, enchantSettings.slot2 = first.Id, second.Id
    getgenv().HubSettings.enchant = enchantSettings
    saveHubSettings()
    startEnchant()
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
        else print("[Hub] Failed: Enchant.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Enchant.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Potion.Lua \ --
    task.spawn(function()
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
-- Ultra and Super elixirs never expire, so they are special elixirs rather than event ones.
local function isPermanentElixir(name)
    return type(name) == "string" and (name:find("^Ultra ") ~= nil or name:find("^Super ") ~= nil) and name:find("Elixir", 1, true) ~= nil
end
for _, name in ipairs({"Super Legendary Elixir", "Super XL Elixir", "Super Secret Elixir", "Super Infinity Elixir"}) do
    if not table.find(SPECIAL_POTIONS, name) then table.insert(SPECIAL_POTIONS, name) end
end
pcall(function()
    local data = LocalData:Get()
    for _, potion in pairs(data and data.Potions or {}) do
        if isPermanentElixir(potion.Name) and not table.find(SPECIAL_POTIONS, potion.Name) then table.insert(SPECIAL_POTIONS, potion.Name) end
    end
end)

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
            if not normalSpecial[name] and not isPermanentElixir(name) and potion.Amount > 0 then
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
        else print("[Hub] Failed: Potion.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Potion.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Pets.Lua \ --
    task.spawn(function()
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
local autoDeleteQuantityEnabled = petSettings.autoDeleteQuantity or false
local autoDeleteQuantityThread = nil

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

PetTab:Toggle({
    Title = "Auto Delete Quantity > 100",
    Desc = "Deletes unlocked pet stacks with more than 100 copies. Super Legendaries and Secret rarity or higher are always protected.",
    Value = autoDeleteQuantityEnabled,
    Callback = function(v)
        autoDeleteQuantityEnabled = v
        petSettings.autoDeleteQuantity = v
        getgenv().HubSettings.pets = petSettings
        saveHubSettings()

        if v then
            if autoDeleteQuantityThread then task.cancel(autoDeleteQuantityThread) end
            autoDeleteQuantityThread = task.spawn(function()
                while autoDeleteQuantityEnabled do
                    local data = LocalData:Get()

                    if data and type(data.Pets) == "table" then
                        for _, pet in pairs(data.Pets) do
                            if not autoDeleteQuantityEnabled then break end

                            local info = Pets[pet.Name]
                            local amount = tonumber(pet.Amount or pet.Count) or 1
                            local rarity = tostring(info and info.Rarity or "")
                            local isSuper = pet.Super == true
                                or pet.SuperLegendary == true
                                or (info and (info.Super == true or info.SuperLegendary == true))
                                or rarity:find("Super") ~= nil
                            local isSecretOrHigher = rarity == "Secret"
                                or rarity == "Celestial"
                                or rarity == "Infinity"
                                or rarity == "Void"
                                or rarity:find("Secret") ~= nil
                                or rarity:find("Celestial") ~= nil
                                or rarity:find("Infinity") ~= nil
                                or rarity:find("Void") ~= nil

                            if amount > 100
                                and not pet.Locked
                                and not isSuper
                                and not isSecretOrHigher
                                and (rarity == "Common" or rarity == "Unique"
                                    or rarity == "Rare" or rarity == "Epic" or rarity == "Legendary")
                                and pet.Id ~= nil then
                                deletePet(pet.Id, amount)
                                task.wait(0.75)
                            end
                        end
                    end

                    task.wait(10)
                end
            end)
        elseif autoDeleteQuantityThread then
            task.cancel(autoDeleteQuantityThread)
            autoDeleteQuantityThread = nil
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
        else print("[Hub] Failed: Pets.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Pets.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Shrine.Lua \ --
    task.spawn(function()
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

local getPermShrineRemaining
getPermShrineRemaining = function()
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

-- Game rules (ReplicatedStorage.Shared.Shrines.PermanentShrine): 1,000,000 XP fills the
-- shrine, claiming it picks the egg and rolls a 12 hour buff, and each reroll costs one
-- Shrine Ticket. The old loop opened the shrine window over the game every pass, claimed
-- even when the donation fell short, and asked to donate more potions than you owned, which
-- the server refuses outright.
local PermShrineInfo
pcall(function() PermShrineInfo = require(ReplicatedStorage.Shared.Shrines.PermanentShrine) end)
local PERM_XP_REQUIRED = PermShrineInfo and tonumber(PermShrineInfo.XPRequired) or 1000000
local PERM_DURATION = PermShrineInfo and tonumber(PermShrineInfo.Duration) or 43200

local function permNow()
    local ok, now = pcall(Time.now)
    return ok and tonumber(now) or os.time()
end

getPermShrineRemaining = function()
    local shrine = getPermShrineData()
    if shrine and shrine.Buff and tonumber(shrine.StartTime) then
        return math.max(0, tonumber(shrine.StartTime) + PERM_DURATION - permNow())
    end
    return 0
end

local function permPotionXP(name, level)
    for _, entry in ipairs(PermShrineInfo and PermShrineInfo.Potions or {}) do
        local item = entry.Item
        if item and item.Name == name and tonumber(item.Level) == level then return tonumber(entry.XP) end
    end
    return level >= 7 and 25000 or 2500
end

local function hasShrineTicket()
    local data = LocalData:Get()
    local ok, canAfford = pcall(ItemUtil.CanAfford, ItemUtil, data, {Type = "Powerup", Name = "Shrine Ticket", Amount = 1})
    return ok and canAfford == true
end

-- Donates only what you own and only what the shrine still needs. Returns ok, reason.
local function donatePermShrine(potionName)
    local name, level = tostring(potionName):match("^(.-)%s+(%d+)$")
    level = tonumber(level) or 6
    name = name or tostring(potionName)
    local needed = PERM_XP_REQUIRED - getPermShrineXP()
    if needed <= 0 then return true end
    local data = LocalData:Get()
    local ok, owned = pcall(ItemUtil.GetOwnedAmount, ItemUtil, data, {Type = "Potion", Name = name, Level = level})
    owned = ok and math.max(0, math.floor(tonumber(owned) or 0)) or 0
    local amount = math.min(owned, math.ceil(needed / permPotionXP(name, level)))
    if amount <= 0 then return false, "no " .. potionName .. " potions left to donate" end
    local before = getPermShrineXP()
    local good, result = pcall(function()
        return RemoteFunction:InvokeServer("DonateToPermanentShrine", name, level, amount)
    end)
    task.wait(1)
    if good and result and getPermShrineXP() > before then return true end
    return false, "the shrine refused the donation"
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
    if tonumber(state.ShrineBlessingEndTime)==nil or remaining > 0 then return nil end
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
                    footer = {text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S")}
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
    Desc = "Donates up to 500 owned Lucky/Speed/Coins/Mythic/Tickets potions, levels 1-3, only after the blessing expires. Pings your online webhook when out of eligible potions.",
})

ShrineTab:Toggle({
    Title = "Auto Bubble Shrine",
    Desc = "Renews after the blessing expires; avoids spending items on active blessings.",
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
    Desc = "Donates up to 15 owned Dream Shards only after the blessing expires. Pings your online webhook when out of shards.",
})

ShrineTab:Toggle({
    Title = "Auto Dreamer Shrine",
    Desc = "Renews after the blessing expires; avoids spending items on active blessings.",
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
            local remaining = getPermShrineRemaining()
            local buff = remaining > 0 and shrine.Buff or "None"
            local egg = remaining > 0 and shrine.Egg or "None"
            local xp = math.min(tonumber(shrine.XPOffered) or 0, PERM_XP_REQUIRED)
            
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
    Title = "Donate Potion",
    Desc = "Level 6 gives 2,500 XP each, level 7 gives 25,000. Only what you own is donated.",
    Values = {"Lucky 6", "Speed 6", "Coins 6", "Mythic 6", "Tickets 6", "Lucky 7", "Speed 7", "Coins 7", "Mythic 7", "Tickets 7"},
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

local function permLoop()
    local lastSaid
    local function say(text)
        if text == lastSaid then return end
        lastSaid = text
        getgenv().ActivityStatus.current = text
        getgenv().ActivityStatus.trigger = true
    end
    while permEnabled and isCurrentShrineGeneration() do
        local ok, err = pcall(function()
            local shrine = getPermShrineData()
            if not shrine then task.wait(5); return end
            local remaining = getPermShrineRemaining()
            local buff = shrine.Buff
            if remaining > 0 and buff then
                if permRerollEnabled and buff ~= permTargetBuff then
                    if not hasShrineTicket() then
                        if not permRerollNotified then
                            permRerollNotified = true
                            say("Perm Shrine: out of Shrine Tickets, keeping " .. tostring(buff))
                        end
                        task.wait(60)
                        return
                    end
                    say("Perm Shrine: rerolling " .. tostring(buff) .. " for " .. permTargetBuff)
                    pcall(function() RemoteEvent:FireServer("RerollPermanentShrine") end)
                    local deadline = tick() + 6
                    repeat task.wait(0.25) until getPermShrineBuff() ~= buff or tick() >= deadline
                    task.wait(0.75)
                    return
                end
                permRerollNotified = false
                say("Perm Shrine: " .. tostring(buff) .. " on " .. tostring(shrine.Egg) .. (buff == permTargetBuff and " (target)" or ""))
                task.wait(math.clamp(remaining + 2, 5, 60))
                return
            end
            if getPermShrineXP() < PERM_XP_REQUIRED then
                say("Perm Shrine: donating " .. permSelectedPotion)
                local donated, reason = donatePermShrine(permSelectedPotion)
                if not donated then
                    say("Perm Shrine: " .. tostring(reason))
                    task.wait(60)
                end
                return
            end
            say("Perm Shrine: claiming for " .. permSelectedEgg)
            pcall(function() RemoteEvent:FireServer("ClaimPermanentShrineBuff", permSelectedEgg) end)
            local deadline = tick() + 6
            repeat task.wait(0.25) until getPermShrineRemaining() > 0 or tick() >= deadline
            if getPermShrineRemaining() <= 0 then
                say("Perm Shrine: claim didn't go through, retrying")
                task.wait(10)
            end
        end)
        if not ok then warn("[Shrine] Perm Shrine check failed: " .. tostring(err)); task.wait(10) end
        task.wait(1)
    end
end

local function startPermLoop()
    if permThread then task.cancel(permThread); permThread = nil end
    permRerollNotified = false
    permThread = task.spawn(permLoop)
end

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
            startPermLoop()
        else
            if permThread then task.cancel(permThread); permThread = nil end
        end
    end,
})

-- ======================================
-- ICE SHRINE (Christmas event)
-- ======================================
-- Same flow as the Perm Shrine: donate potions until XPRequired, claim the buff for an egg,
-- then reroll (one Shrine Ticket each) until the target buff. Remotes: DonateToIceShrine,
-- ClaimIceShrineBuff, RerollIceShrine.
local IceShrineInfo
pcall(function() IceShrineInfo = require(ReplicatedStorage.Shared.Shrines.IceShrine) end)
local ICE_XP_REQUIRED = IceShrineInfo and tonumber(IceShrineInfo.XPRequired) or 1000000
local ICE_DURATION = IceShrineInfo and tonumber(IceShrineInfo.Duration) or 43200
-- The game's own list, so new Christmas eggs show up here by themselves.
local ICE_EGGS = IceShrineInfo and type(IceShrineInfo.EggNames) == "table" and #IceShrineInfo.EggNames > 0
    and table.clone(IceShrineInfo.EggNames)
    or {"Santa Egg", "Starlight Egg", "Hollygala Egg", "Northern Egg", "Nice Egg", "Naughty Egg", "Glacial Egg",
        "4x Luck Glacial Egg", "4x Luck Northern Egg", "Super Xmas Egg"}
local iceEnabled = false
local iceThread = nil
local iceSelectedEgg = shrineSettings.iceEgg or "Northern Egg"
local iceTargetBuff = shrineSettings.iceTargetBuff or "Infinity"
local iceRerollEnabled = shrineSettings.iceReroll or false
local iceSelectedPotion = shrineSettings.icePotion or "Mythic 7"
local iceMaxAmount = tonumber(shrineSettings.iceAmount) or 400

local function getIceShrineData()
    local data = LocalData:Get()
    return data and type(data.IceShrine) == "table" and data.IceShrine or nil
end
local function getIceShrineRemaining()
    local shrine = getIceShrineData()
    if shrine and shrine.Buff and tonumber(shrine.StartTime) then
        return math.max(0, tonumber(shrine.StartTime) + ICE_DURATION - permNow())
    end
    return 0
end
local function icePotionXP(name, level)
    for _, entry in ipairs(IceShrineInfo and IceShrineInfo.Potions or {}) do
        local item = entry.Item
        if item and item.Name == name and tonumber(item.Level) == level then return tonumber(entry.XP) end
    end
    return permPotionXP(name, level)
end
-- Donates up to iceMaxAmount, never more than owned or than the shrine still needs.
local function donateIceShrine(potionName)
    local name, level = tostring(potionName):match("^(.-)%s+(%d+)$")
    level = tonumber(level) or 7
    name = name or tostring(potionName)
    local shrine = getIceShrineData()
    local before = shrine and tonumber(shrine.XPOffered) or 0
    local needed = ICE_XP_REQUIRED - before
    if needed <= 0 then return true end
    local owned = getOwnedAmount(LocalData:Get(), {Type = "Potion", Name = name, Level = level})
    local amount = math.min(owned, iceMaxAmount, math.ceil(needed / math.max(1, icePotionXP(name, level))))
    if amount <= 0 then return false, "no " .. potionName .. " potions left to donate" end
    local good, result = pcall(function()
        return RemoteFunction:InvokeServer("DonateToIceShrine", name, level, amount)
    end)
    task.wait(1)
    shrine = getIceShrineData()
    if good and result and shrine and (tonumber(shrine.XPOffered) or 0) > before then return true end
    return false, "the shrine refused the donation"
end

ShrineTab:Section({ Title = "Ice Shrine" })
local iceInfoParagraph = ShrineTab:Paragraph({ Title = "Current Buff: None", Desc = "Egg: None | XP: 0/1M" })
task.spawn(function()
    while isCurrentShrineGeneration() do
        task.wait(10)
        local shrine = getIceShrineData()
        if shrine then
            local remaining = getIceShrineRemaining()
            local timeText = remaining > 0 and (" | " .. math.floor(remaining / 3600) .. "h " .. math.floor(remaining % 3600 / 60) .. "m") or ""
            pcall(function()
                iceInfoParagraph:SetTitle("Current Buff: " .. tostring(remaining > 0 and shrine.Buff or "None"))
                iceInfoParagraph:SetDesc("Egg: " .. tostring(remaining > 0 and shrine.Egg or "None") .. " | XP: "
                    .. tostring(math.min(tonumber(shrine.XPOffered) or 0, ICE_XP_REQUIRED)) .. "/1M" .. timeText)
            end)
        end
    end
end)

local function saveIce(key, value)
    shrineSettings[key] = value
    getgenv().HubSettings.shrine = shrineSettings
    saveHubSettings()
end
ShrineTab:Dropdown({
    Title = "Donate Potion",
    Desc = "Potion donated to fill the Ice Shrine. Only what you own is donated.",
    Values = {"Lucky 6", "Speed 6", "Coins 6", "Mythic 6", "Tickets 6", "Lucky 7", "Speed 7", "Coins 7", "Mythic 7", "Tickets 7",
        "Infinity Elixir 1", "Secret Elixir 1", "Egg Elixir 1", "Ultra Infinity Elixir 1",
        "Coal 1", "Coal 2", "Coal 3", "Coal 4", "Giftbag 1", "Giftbag 2", "Giftbag 3", "Giftbag 4"},
    Value = iceSelectedPotion,
    Callback = function(v) iceSelectedPotion = v; saveIce("icePotion", v) end,
})
ShrineTab:Input({
    Title = "Max Donation",
    Desc = "Most potions donated at once.",
    Value = tostring(iceMaxAmount),
    Callback = function(v)
        local n = tonumber(v)
        if n and n > 0 then iceMaxAmount = math.floor(n); saveIce("iceAmount", iceMaxAmount) end
    end,
})
ShrineTab:Dropdown({
    Title = "Egg",
    Values = ICE_EGGS,
    Value = iceSelectedEgg,
    Callback = function(v) iceSelectedEgg = v; saveIce("iceEgg", v) end,
})
ShrineTab:Dropdown({
    Title = "Target Buff",
    Values = {"Luck", "Secret", "Infinity", "Mythic", "Shiny"},
    Value = iceTargetBuff,
    Callback = function(v) iceTargetBuff = v; saveIce("iceTargetBuff", v) end,
})
ShrineTab:Toggle({
    Title = "Reroll Until Target Buff",
    Desc = "Uses Shrine Tickets until the target buff is rolled",
    Value = iceRerollEnabled,
    Callback = function(v) iceRerollEnabled = v; saveIce("iceReroll", v) end,
})

local function iceLoop()
    local lastSaid, ticketNotified
    local function say(text)
        if text == lastSaid then return end
        lastSaid = text
        getgenv().ActivityStatus.current = text
        getgenv().ActivityStatus.trigger = true
    end
    while iceEnabled and isCurrentShrineGeneration() do
        local ok, err = pcall(function()
            local shrine = getIceShrineData()
            if not shrine then task.wait(5); return end
            local remaining = getIceShrineRemaining()
            local buff = shrine.Buff
            if remaining > 0 and buff then
                if iceRerollEnabled and buff ~= iceTargetBuff then
                    if not hasShrineTicket() then
                        if not ticketNotified then
                            ticketNotified = true
                            say("Ice Shrine: out of Shrine Tickets, keeping " .. tostring(buff))
                        end
                        task.wait(60)
                        return
                    end
                    say("Ice Shrine: rerolling " .. tostring(buff) .. " for " .. iceTargetBuff)
                    local startedAt = shrine.StartTime
                    pcall(function() RemoteEvent:FireServer("RerollIceShrine") end)
                    local deadline = tick() + 6
                    repeat
                        task.wait(0.25)
                        local now = getIceShrineData()
                    until not now or now.Buff ~= buff or now.StartTime ~= startedAt or tick() >= deadline
                    task.wait(0.5)
                    return
                end
                ticketNotified = false
                say("Ice Shrine: " .. tostring(buff) .. " on " .. tostring(shrine.Egg) .. (buff == iceTargetBuff and " (target)" or ""))
                task.wait(math.clamp(remaining + 2, 5, 60))
                return
            end
            if (tonumber(shrine.XPOffered) or 0) < ICE_XP_REQUIRED then
                say("Ice Shrine: donating " .. iceSelectedPotion)
                local donated, reason = donateIceShrine(iceSelectedPotion)
                if not donated then
                    say("Ice Shrine: " .. tostring(reason))
                    task.wait(60)
                end
                return
            end
            say("Ice Shrine: claiming for " .. iceSelectedEgg)
            pcall(function() RemoteEvent:FireServer("ClaimIceShrineBuff", iceSelectedEgg) end)
            local deadline = tick() + 6
            repeat task.wait(0.25) until getIceShrineRemaining() > 0 or tick() >= deadline
            if getIceShrineRemaining() <= 0 then
                say("Ice Shrine: claim didn't go through, retrying")
                task.wait(10)
            end
        end)
        if not ok then warn("[Shrine] Ice Shrine check failed: " .. tostring(err)); task.wait(10) end
        task.wait(1)
    end
end
local function startIceLoop()
    if iceThread then task.cancel(iceThread); iceThread = nil end
    iceThread = task.spawn(iceLoop)
end
ShrineTab:Toggle({
    Title = "Auto Ice Shrine",
    Desc = "Donates, claims and rerolls the Ice Shrine",
    Value = shrineSettings.autoIce or false,
    Callback = function(v)
        iceEnabled = v
        saveIce("autoIce", v)
        if v then startIceLoop()
        elseif iceThread then task.cancel(iceThread); iceThread = nil end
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
    
    if shrineSettings.autoPermShrine and not permThread then
        permEnabled = true
        startPermLoop()
    end

    if shrineSettings.autoIce and not iceThread then
        iceEnabled = true
        startIceLoop()
    end
end)

print("[Shrine] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Shrine.Lua")
        else print("[Hub] Failed: Shrine.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Shrine.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Quest.Lua \ --
    task.spawn(function()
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
    local function questEggName(value)
        if type(value) == "table" then value = value.EggName or value.Egg or value.Name end
        if type(value) ~= "string" then return nil end
        value = value:match("^%s*(.-)%s*$")
        if value == "" or value:lower() == "coming soon" then return nil end
        return value
    end
    -- Skipped quests are left out here, which also ends one that is being worked on.
    local function skipped(task)
        if questSettings.skipTicketPearl ~= true or task.Type ~= "Collect" then return false end
        local currency = tostring(task.Currency or (type(task.Item) == "table" and task.Item.Currency) or ""):lower()
        return currency:find("ticket", 1, true) ~= nil or currency:find("pearl", 1, true) ~= nil
    end
    local quests = {}
    if data and data.Quests then
        for _, quest in pairs(data.Quests) do
            if not quest.Claimed then
                local name = quest.Id or ""
                if name:find(filter) and (filter:find("bubble") or not name:find("bubble")) then
                    local task = quest.Tasks and quest.Tasks[1]
                    if task and not skipped(task) then
                        table.insert(quests, {
                            id = quest.Id,
                            type = task.Type,
                            amount = task.Amount or 0,
                            rarity = task.Rarity,
                            egg = questEggName(task.Egg),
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
    if EggScanner.IsHatchable(name) == false then
        warn("[Quest] Refusing non-hatchable egg target: " .. tostring(name))
        return false
    end
    for attempt = 1, 20 do
        if EggScanner.Teleport(name) then return true end
        task.wait(0.5)
    end
    warn("[Quest] No exact egg location found: " .. tostring(name))
    return false
end

-- Quests whose hatching made no progress (moved off the egg, no currency, egg gone): left alone
-- for 2 minutes so the rest of the farming runs, then tried again.
local questSkipUntil = {}
local function questProgress(id)
    local data = LocalData:Get()
    for _, q in pairs(data and data.Quests or {}) do
        if q.Id == id then
            local p = type(q.Progress) == "table" and q.Progress[1] or q.Progress
            return tonumber(p) or 0
        end
    end
    return nil
end
local function questOpen(quest)
    for _, q in ipairs(getActiveQuests(quest.id:match("^(.-)%d+$") or "")) do
        if q.id == quest.id then return true end
    end
    return false
end
-- Any-egg hatch quests ("Hatch 1,500 Eggs"): the egg picked in Auto Hatch, else the Common Egg.
local function anyQuestEgg()
    local hs = getgenv().HubSettings
    local picked = hs and hs.eggs and hs.eggs.selectedEgg
    if type(picked) == "string" and picked ~= "" and EggScanner.IsHatchable(picked) ~= false
        and not private.SavingBells(picked) then return picked end
    return "Common Egg"
end
-- Hatches eggName until the quest is done. Progress is watched: 20 s without any goes back to
-- the egg; after 3 of those the quest waits 2 minutes and the lock is released (no more stalls).
local function hatchForQuest(quest, eggName)
    getgenv().questEgg = eggName
    local prevPos = savePosition()
    if not teleportToQuestEgg(eggName) then
        restorePosition(prevPos)
        questSkipUntil[quest.id] = os.clock() + 60
        return
    end
    task.wait(0.5)
    local last, lastAt, retries = questProgress(quest.id), os.clock(), 0
    while questOpen(quest) and not private.BellsWaiting() do
        getgenv().PacedHatch(eggName, HATCH_AMOUNT)
        task.wait(0.1)
        local now = questProgress(quest.id)
        if now ~= last then
            last, lastAt, retries = now, os.clock(), 0
        elseif os.clock() - lastAt > 20 then
            retries += 1
            lastAt = os.clock()
            if retries > 3 then
                warn("[Quest] " .. quest.id .. ": no hatch progress for 80 s, trying again in 2 min")
                questSkipUntil[quest.id] = os.clock() + 120
                break
            end
            -- Standing at the egg with no progress: likely a fake copy (Coming Soon / under the
            -- map), so pick another one. Otherwise moved away or died: back to the egg.
            local root = getRoot()
            local spot = EggScanner.GetPosition(eggName)
            if root and spot and (root.Position - spot).Magnitude < 15 then EggScanner.Reject(eggName) end
            teleportToQuestEgg(eggName)
            task.wait(0.5)
        end
    end
    restorePosition(prevPos)
end

local function completeQuest(quest)
    -- Playtime progresses passively; never acquire the automation lock for it.
    -- Only dispatch task types that this runner actually knows how to complete.
    if quest.type == "Playtime" then return end
    if quest.type ~= "Bubbles" and quest.type ~= "Hatch" and quest.type ~= "Collect" then return end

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
        if quest.egg and EggScanner.IsHatchable(quest.egg) == false then
            skippedQuests[quest.id] = true
            getgenv().questActive = false
            getgenv().questEgg = nil
            warn("[Quest] Skipping unavailable/placeholder egg: " .. tostring(quest.egg))
            return
        elseif quest.egg then
            hatchForQuest(quest, quest.egg)
        elseif quest.rarity then
            hatchForQuest(quest, "Spikey Egg")
        else
            hatchForQuest(quest, anyQuestEgg()) -- any egg counts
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
                            getgenv().PacedHatch("Rainbow Egg", 12)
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
            while private.BellsWaiting() do task.wait(1) end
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
                -- Playtime is passive; allow the game clock to advance and look for other work.
                if q.type == "Playtime" then continue end
                -- Never dispatch a task type this runner does not implement.
                if q.type ~= "Bubbles" and q.type ~= "Hatch" and q.type ~= "Collect" then continue end
                if (questSkipUntil[q.id] or 0) > os.clock() then
                    continue -- stalled a moment ago: the rest of the farming gets a turn
                elseif q.type == "Hatch" and q.egg and EggScanner.IsHatchable(q.egg) == false then
                    -- A Coming Soon placeholder is not a real egg. Do not repeatedly
                    -- select it or silently substitute Common Egg for the quest.
                    skippedQuests[q.id] = true
                    continue
                elseif q.type == "Collect" and curr:lower():find("pearl") and skippedQuests[q.id] then
                    continue
                end
                questToDo = q
                break
            end
            
            if questToDo then
                local passName = filter:find("bubble") and "Christmas Pass" or "Season Pass"
                getgenv().ActivityStatus.current = "Doing " .. passName .. " now..."
                getgenv().ActivityStatus.trigger = true
                completeQuest(questToDo)
                getgenv().ActivityStatus.current = passName .. " done!"
                getgenv().ActivityStatus.trigger = true
            else
                -- Only passive or unsupported challenges remain; release the lock and poll slowly.
                getgenv().questActive = false
                getgenv().questEgg = nil
                task.wait(5)
            end
        end
    end
end

private.QuestLoop = questLoop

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

-- The game opens the Season window by itself after every season claim (its
-- "SeasonItemsClaimed" handler calls GuiFrame:Open("Season")), and it then sat on screen.
-- Close it through the game's own GuiFrame - but only when the game opened it, not when
-- you already had it open and claimed from it.
local seasonGuiFrame
pcall(function() seasonGuiFrame = require(ReplicatedStorage.Client.Gui.GuiFrame) end)
local function seasonWindowOpen()
    if seasonGuiFrame and seasonGuiFrame.IsOpen then
        local ok, open = pcall(seasonGuiFrame.IsOpen, seasonGuiFrame, "Season")
        if ok then return open == true end
    end
    local screenGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("ScreenGui")
    local seasonUI = screenGui and screenGui:FindFirstChild("Season")
    return seasonUI ~= nil and seasonUI.Visible
end
local function closeSeasonWindow()
    if not seasonWindowOpen() then return false end
    if seasonGuiFrame and seasonGuiFrame.Close and pcall(seasonGuiFrame.Close, seasonGuiFrame) and not seasonWindowOpen() then
        return true
    end
    local screenGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("ScreenGui")
    local seasonUI = screenGui and screenGui:FindFirstChild("Season")
    if seasonUI then runtime.Set(seasonUI, "Visible", false) end
    return true
end
local seasonCloseUntil, seasonCloseWatching = 0, false
runtime.Connect(RE.OnClientEvent, function(action)
    if action ~= "SeasonItemsClaimed" then return end
    local wasOpen = seasonWindowOpen()
    if wasOpen then return end
    -- The game plays the hatch animations of any season eggs first and opens the window
    -- only after they finish, so keep watching until then (up to 2 minutes). One watcher
    -- at a time; a new claim just extends it.
    seasonCloseUntil = os.clock() + 120
    if seasonCloseWatching then return end
    seasonCloseWatching = true
    task.spawn(function()
        while os.clock() < seasonCloseUntil do
            task.wait(0.2)
            if closeSeasonWindow() then seasonCloseUntil = os.clock() + 3 end
        end
        seasonCloseWatching = false
    end)
end)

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
    
    if webhookURL == "" then return end
    if not request then return end
    
    
    local rarityText = premiumPet.rarity
    if premiumPet.xl then rarityText = rarityText .. " XL" end
    
    
    local payload = {
        content = "Premium Season Pet Found!",
        allowed_mentions = { parse = {} },
        embeds = {
            {
                title = "PREMIUM SEASON PET FOUND!",
                description = "**Auto Claim is paused.**\n\n**Pet:** " .. premiumPet.name .. "\n**Rarity:** " .. rarityText .. "\n**Tier:** " .. premiumPet.tier .. "\n\nBuy the Premium Pass before claiming to get this pet!",
                color = 0xFF0000,
                footer = { text = "@qtrzip * " .. os.date("%Y-%m-%d %H:%M:%S") }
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
    Title = "Skip Ticket and Pearl Quests",
    Desc = "Season, Christmas Pass and Global quests that collect Tickets or Pearls are left alone",
    Value = questSettings.skipTicketPearl == true,
    Callback = function(v)
        questSettings.skipTicketPearl = v == true
        getgenv().HubSettings.quest = questSettings
        saveHubSettings()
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
    Desc = "Claims with the season remote. Pauses while a Celestial/Infinity/Void pet is the next Premium reward (only if you don't have Premium Pass), and the Season window that pops up after a claim is closed automatically.",
})

local seasonStatusParagraph = QuestTab:Paragraph({
    Title = "Season Auto Claim",
    Desc = "OFF",
})

-- Saved like the other toggles and started again on load (it used to reset to off on
-- every reload, including each auto-update).
local function setSeasonClaim(v)
    if v and claimRunning and claimThread then return end -- already running
    claimRunning = v
    if v then
        pcall(function()
            seasonStatusParagraph:SetDesc("ON")
        end)
        
        claimThread = task.spawn(function()
            while claimRunning do

                local premiumPet = checkSeasonPremiumPet()
                
                if premiumPet then
                    -- Pause claiming (the toggle stays on): nothing is claimed while this
                    -- pet is the next Premium reward. It pings once per tier - even across
                    -- reloads - and claiming resumes by itself once you're past that tier.
                    local alreadyNotified = questSettings.seasonStopTier == premiumPet.tier
                    questSettings.seasonStopTier = premiumPet.tier
                    getgenv().HubSettings.quest = questSettings
                    saveHubSettings()

                    local rarityText = premiumPet.rarity
                    if premiumPet.xl then rarityText = rarityText .. " XL" end
                    
                    getgenv().ActivityStatus.current = "Season Premium Pet: " .. premiumPet.name .. " [" .. rarityText .. "]!"
                    getgenv().ActivityStatus.trigger = true
                    
                    pcall(function()
                        seasonStatusParagraph:SetTitle("PAUSED")
                        seasonStatusParagraph:SetDesc(premiumPet.name .. " [" .. rarityText .. "] at Tier " .. premiumPet.tier .. " - buy Premium or claim it to continue")
                    end)

                    if not alreadyNotified then sendSeasonPremiumWebhook(premiumPet) end
                    task.wait(10)
                    continue
                end

                pcall(function()
                    seasonStatusParagraph:SetTitle("Season Auto Claim")
                    seasonStatusParagraph:SetDesc("ON")
                end)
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
end
private.SetSeasonClaim = setSeasonClaim

QuestTab:Toggle({
    Title = "Auto Claim Season Pass",
    Desc = "Claims season rewards automatically",
    Value = questSettings.autoClaimSeason == true,
    Callback = function(v)
        questSettings.autoClaimSeason = v == true
        getgenv().HubSettings.quest = questSettings
        saveHubSettings()
        setSeasonClaim(v == true)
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

    if questSettings.autoClaimSeason == true and not claimRunning then
        setSeasonClaim(true)
    end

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
        else print("[Hub] Failed: Quest.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Quest.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Diceboard.Lua \ --
    task.spawn(function()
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
        else print("[Hub] Failed: Diceboard.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Diceboard.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Trade.lua \ --
    task.spawn(function()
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
        else print("[Hub] Failed: Trade.lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Trade.lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Teleport.Lua \ --
    task.spawn(function()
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
        else print("[Hub] Failed: Teleport.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Teleport.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Boss.Lua \\ --
    task.spawn(function()
        local ok, err = pcall(function()
repeat task.wait() until getgenv().Window
local Window = getgenv().Window
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local player = game:GetService("Players").LocalPlayer
local LocalData = require(ReplicatedStorage.Client.Framework.Services.LocalData)
local hubSettings = getgenv().HubSettings or {}
if type(hubSettings.boss) ~= "table" then hubSettings.boss = {} end
local Config = hubSettings.boss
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
local tab = Window:Tab({ Title = "Boss", Icon = "swords" })
local ui = {}
local function store(key, v) Config[key] = v; private.saveHubSettings() end
local function initial(key, default) if Config[key] == nil then Config[key] = default end return Config[key] end
function ui.section(title) tab:Section({ Title = title }) end
function ui.status(title)
    local card = tab:Paragraph({ Title = title, Desc = "Loading..." })
    return function(text) pcall(card.SetDesc, card, text) end
end
function ui.toggle(key, title, desc, default)
    tab:Toggle({ Title = title, Desc = desc, Value = initial(key, default), Callback = function(v) store(key, v == true) end })
end
function ui.dropdown(key, title, desc, values, default)
    tab:Dropdown({ Title = title, Desc = desc, Values = values, Value = initial(key, default), Multi = false,
        Callback = function(v) store(key, type(v) == "string" and v or default) end })
end
function ui.input(key, title, desc, placeholder, parse)
    tab:Input({ Title = title, Desc = desc, Value = tostring(initial(key, parse(placeholder))), Placeholder = placeholder,
        Callback = function(v) store(key, parse(v)) end })
end
local holding = false
BossFeature({
    storage = ReplicatedStorage, config = Config, ui = ui,
    save = private.saveHubSettings, player = player.Name,
    request = (syn and syn.request) or http_request or request or (http and http.request),
    encode = function(t) return game:GetService("HttpService"):JSONEncode(t) end,
    decode = function(s) return game:GetService("HttpService"):JSONDecode(s) end,
    data = function()
        local good, d = pcall(function() return LocalData:Get() end)
        return good and d or nil
    end,
    root = function()
        local c = player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        local r = c and c:FindFirstChild("HumanoidRootPart")
        return h and h.Health > 0 and r or nil
    end,
    alive = function() return runtime.Active == true end,
    paused = function() return private.SafeMode == true end,
    -- questActive is what hatching and other farming already wait on; only release our own hold
    hold = function(on)
        if on then
            if not getgenv().questActive then holding = true; getgenv().questActive = true end
        elseif holding then
            holding = false
            getgenv().questActive = false
        end
    end,
    inArena = function()
        local arena = Workspace:FindFirstChild("Arena")
        return arena and arena:FindFirstChild("ZoneArea") and arena:FindFirstChild("Barrier") and arena or nil
    end,
})
        end)
        if ok then print("[Hub] Loaded: Boss.Lua")
        else print("[Hub] Failed: Boss.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Boss.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Other.Lua \ --
    task.spawn(function()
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

-- The account's rarest hatch ever, read from the game's index: profile.Discovered maps
-- "Super XL Shiny Mythic <Pet>" (PetUtil:GetName) to how many were hatched, and
-- PetUtil:GetChance gives that variant's odds. Pets with no egg chance are skipped.
runtime.BestEverHatch = runtime.BestEverHatch or (function()
    local storage = game:GetService("ReplicatedStorage")
    local okProfile, Profile = pcall(require, storage.Client.Framework.Services.LocalData)
    local okUtil, PetUtil = pcall(require, storage.Shared.Utils.Stats.PetUtil)
    local okPets, Pets = pcall(require, storage.Shared.Data.Pets)
    local cached, cachedAt = nil, -math.huge
    return function()
        if os.clock() - cachedAt < 10 then return cached end
        cachedAt = os.clock()
        if not (okProfile and okUtil and okPets) then return cached end
        local okData, data = pcall(function() return Profile:Get() end)
        local discovered = okData and type(data) == "table" and data.Discovered
        if type(discovered) ~= "table" then return cached end
        local best
        for key, count in pairs(discovered) do
            if (tonumber(count) or 0) > 0 and type(key) == "string" then
                local pet, rest = {}, key
                for _, flag in ipairs({"Super", "XL", "Shiny", "Mythic"}) do
                    if type(Pets[rest]) ~= "table" and rest:sub(1, #flag + 1) == flag .. " " then
                        pet[flag] = true
                        rest = rest:sub(#flag + 2)
                    end
                end
                pet.Name = rest
                local info = Pets[rest]
                if type(info) == "table" and tonumber(info.Chance) then
                    local okChance, chance = pcall(PetUtil.GetChance, PetUtil, pet)
                    chance = okChance and tonumber(chance)
                    if chance and chance > 0 and (not best or chance < best.Chance) then
                        best = {Name = key, Chance = chance, OneIn = 100 / chance, Count = tonumber(count),
                            Rarity = info.Rarity, Super = pet.Super == true}
                    end
                end
            end
        end
        cached = best or cached
        return cached
    end
end)()

local function checkForBestHatch()
    local best = runtime.BestEverHatch()
    local display = "Best Hatch: None\nOdds: N/A"
    if best then
        local oneIn = best.OneIn
        local odds = oneIn >= 1e12 and string.format("%.1fT", oneIn / 1e12) or oneIn >= 1e9 and string.format("%.1fB", oneIn / 1e9)
            or oneIn >= 1e6 and string.format("%.1fM", oneIn / 1e6) or oneIn >= 1e3 and string.format("%.1fK", oneIn / 1e3) or string.format("%.0f", oneIn)
        display = "Best Hatch: " .. best.Name .. "\nOdds: 1/" .. odds
    end
    if display ~= bestHatchDisplay then
        bestHatchDisplay = display
        if bestHatchLabel then pcall(function() bestHatchLabel.Text = bestHatchDisplay end) end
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
    
    runtime.Connect(title.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)
    
    runtime.Connect(title.InputEnded, function(input)
        dragging = false
    end)
    
    runtime.Connect(game:GetService("UserInputService").InputChanged, function(input)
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
    runtime.Set(obj, prop, value)
end

-- Each effect walks Workspace and Lighting in 25 ms slices on its own thread. The old passes
-- walked all of `game` without yielding, which froze the client, got the thread stopped on
-- ZeroFarm (it stops code that runs ~250 ms without yielding) and could error on CoreGui.
local sweepQueue, sweeping = {}, false
local function sweep(label, apply)
    table.insert(sweepQueue, {label = label, apply = apply})
    if sweeping then return end
    sweeping = true
    task.spawn(function()
        while runtime.Active and #sweepQueue > 0 do
            local job = table.remove(sweepQueue, 1)
            local count, last = 0, os.clock()
            for _, root in ipairs({workspace, Lighting}) do
                local ok, list = pcall(root.GetDescendants, root)
                if ok then
                    for _, v in ipairs(list) do
                        if not runtime.Active then break end
                        local good, changed = pcall(job.apply, v)
                        if good and changed then count = count + 1 end
                        if os.clock() - last > 0.025 then task.wait(); last = os.clock() end
                    end
                end
            end
            print("[FPS] " .. job.label .. ": " .. count .. " changes")
        end
        sweeping = false
    end)
end

-- Parts that stream in later are set directly: remembering each one's old value would keep every
-- pet and pickup that ever spawned in memory.
local streaming = false
local function off(v, prop, value)
    if v[prop] == value then return false end
    if streaming then v[prop] = value else runtime.Set(v, prop, value) end
    return true
end

local function isEffect(v)
    return v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") or v:IsA("Smoke")
        or v:IsA("Fire") or v:IsA("Sparkles") or v:IsA("Explosion")
end

-- One instance of the aggressive boost; also applied to parts that stream in later.
local function jmxApply(v)
    if v:IsA("MeshPart") then
        local a = off(v, "TextureID", "")
        local b = off(v, "CastShadow", false)
        return a or b
    elseif v:IsA("BasePart") then
        local a = off(v, "Material", Enum.Material.Plastic)
        local b = off(v, "Reflectance", 0)
        local c = off(v, "CastShadow", false)
        return a or b or c
    elseif v:IsA("SpecialMesh") then
        return off(v, "TextureId", "")
    elseif isEffect(v) then
        return v:IsA("Explosion") and off(v, "Visible", false) or off(v, "Enabled", false)
    elseif v:IsA("Decal") or v:IsA("Texture") then
        return off(v, "Transparency", 1)
    elseif v:IsA("PostEffect") then
        return off(v, "Enabled", false)
    end
    return false
end

local capped = false
local function fpsJMX()
    -- ZeroFarm sets the tab frame rate in script settings; a higher cap only costs CPU there.
    if getfpscap and setfpscap and not private.IsZeroFarm and not capped then
        capped = true
        local oldCap = getfpscap()
        table.insert(runtime.Restore, function() setfpscap(oldCap) end)
        setfpscap(120)
    end
    runtime.Set(Lighting, "GlobalShadows", false)
    runtime.Set(Lighting, "ShadowSoftness", 0)
    runtime.Set(Lighting, "FogEnd", 9e9)
    sweep("JMX FPS Boost", jmxApply)
end

local function particlesApply(v)
    if v:IsA("BasePart") then return off(v, "Material", Enum.Material.SmoothPlastic) end
    if isEffect(v) then return v:IsA("Explosion") and off(v, "Visible", false) or off(v, "Enabled", false) end
    if v:IsA("PostEffect") then return off(v, "Enabled", false) end
    if v:IsA("Decal") or v:IsA("Texture") then return off(v, "Transparency", 1) end
    if v:IsA("Sky") and not streaming then runtime.Set(v, "Parent", nil); return true end
    return false
end

local function petsApply(v)
    if v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") then return off(v, "Enabled", false) end
    if v:IsA("BasePart") and v.Transparency < 1 then
        local model = v:FindFirstAncestorWhichIsA("Model")
        while model do
            if model.Parent and model.Parent.Name == "Pets" then return off(v, "Transparency", 1) end
            model = model.Parent and model.Parent:FindFirstAncestorWhichIsA("Model")
        end
    end
    return false
end

local function texturesApply(v)
    if v:IsA("Decal") or v:IsA("Texture") then return off(v, "Texture", "") end
    if v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") or v:IsA("Sparkles") then return off(v, "Enabled", false) end
    if v:IsA("BasePart") then
        local a = off(v, "Material", Enum.Material.SmoothPlastic)
        local b = off(v, "CastShadow", false)
        return a or b
    end
    return false
end

-- Saved effect toggles. Each one runs once over what's there, then on whatever streams in while
-- it's on. They live in HubSettings.effects, so the Leader's sync hands them to every account.
local effectSettings = type(getgenv().HubSettings.effects) == "table" and getgenv().HubSettings.effects or {}
getgenv().HubSettings.effects = effectSettings
local EFFECTS = {
    lowGraphics = {label = "Low Graphics", apply = jmxApply, start = fpsJMX},
    fpsBoost = {label = "FPS Boost", apply = jmxApply, start = fpsJMX},
    noParticles = {label = "Disable Particles & Materials", apply = particlesApply},
    hidePets = {label = "Hide Pets & Effects", apply = petsApply},
    noTextures = {label = "Remove Shadows & Textures", apply = texturesApply, start = function()
        runtime.Set(Lighting, "GlobalShadows", false)
        runtime.Set(Lighting, "Outlines", false)
    end},
}
local activeEffects, streamConnection = {}, nil
local function setEffect(key, on)
    local effect = EFFECTS[key]
    if (activeEffects[key] ~= nil) == on then return end
    activeEffects[key] = on and effect.apply or nil
    if on then
        if effect.start then effect.start() end
        if effect.apply ~= jmxApply then sweep(effect.label, effect.apply) end
    end
    if next(activeEffects) and not streamConnection then
        streamConnection = runtime.Connect(workspace.DescendantAdded, function(v)
            streaming = true
            for _, apply in pairs(activeEffects) do pcall(apply, v) end
            streaming = false
        end)
    elseif not next(activeEffects) and streamConnection then
        streamConnection:Disconnect(); streamConnection = nil
    end
end

-- On unless it was turned off: Roblox's graphics quality at 1.
local function lowestQuality() return effectSettings.lowestQuality ~= false end
local function applyQuality()
    local on = lowestQuality()
    -- The Graphics Quality slider in Roblox's own menu.
    pcall(function()
        local slider = UserSettings():GetService("UserGameSettings")
        local lowest = Enum.SavedQualitySetting.QualityLevel1
        if on then slider.SavedQualityLevel = lowest
        elseif slider.SavedQualityLevel == lowest then slider.SavedQualityLevel = Enum.SavedQualitySetting.Automatic end
    end)
    pcall(function()
        local rendering = sharedEnvironment.settings().Rendering
        local lowest = Enum.QualityLevel.Level01
        if on then rendering.QualityLevel = lowest
        elseif rendering.QualityLevel == lowest then rendering.QualityLevel = Enum.QualityLevel.Automatic end
    end)
end
-- The game's own Settings menu, saved on the account. Hide Pets leaves its setting alone until
-- the toggle has been used once (nil).
local function applyGameSettings()
    local wanted = {["Low Detail Mode"] = lowestQuality() or effectSettings.lowGraphics == true, ["Ultra Low Detail Mode"] = lowestQuality(), ["Hide All Pets"] = effectSettings.hidePets}
    local data = LocalData:Get()
    local current = data and data.Settings
    if type(current) ~= "table" then return false end
    for name, on in pairs(wanted) do
        if (current[name] == true) ~= on then RE:FireServer("SetSetting", name, on) end
    end
    return true
end
local function refreshQuality()
    applyQuality()
    pcall(applyGameSettings)
end

local brightOn = false
local function fullBright(on)
    if on == brightOn then return end
    brightOn = on
    if not on then return end
    task.spawn(function()
        -- The game sets its own lighting when the area changes, so this is kept up.
        while brightOn and runtime.Active do
            safeSet(Lighting, "Brightness", 5)
            safeSet(Lighting, "Ambient", Color3.fromRGB(255, 255, 255))
            safeSet(Lighting, "OutdoorAmbient", Color3.fromRGB(255, 255, 255))
            safeSet(Lighting, "FogEnd", math.huge)
            task.wait(5)
        end
    end)
end

local function startEffects()
    for key in pairs(EFFECTS) do if effectSettings[key] == true then setEffect(key, true) end end
    if effectSettings.fullBright == true then fullBright(true) end
    applyQuality()
    for _ = 1, 30 do -- your game data can take a moment to load
        local ok, done = pcall(applyGameSettings)
        if ok and done then break end
        task.wait(2)
    end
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
-- UI - AUTO ACCEPT TRADES
-- ======================================
-- Accepts every incoming trade request. Once the other player has offered something and
-- their offer has stayed the same for 3 seconds, it accepts, then confirms once both
-- sides have accepted. Any change to their offer restarts the 3 second wait.
local tradeSettings = type(getgenv().HubSettings.trade) == "table" and getgenv().HubSettings.trade or {}
getgenv().HubSettings.trade = tradeSettings
local AUTO_TRADE_QUIET = 3
local autoTrade = {active = nil, offerKey = "", changedAt = 0, offerCount = 0, acceptAt = 0, confirmAt = 0}
local autoTradeStatus

local function autoTradeSay(text)
    if autoTradeStatus then pcall(function() autoTradeStatus:SetDesc(text) end) end
end

local function offerKey(offer)
    if type(offer) ~= "table" then return "", 0 end
    local parts, count = {}, 0
    for _, item in pairs(offer) do
        count = count + 1
        if type(item) == "table" then
            table.insert(parts, tostring(item.Type) .. ":" .. tostring(item.Id or item.Name) .. ":" .. tostring(item.Amount or 1))
        else
            table.insert(parts, tostring(item))
        end
    end
    table.sort(parts)
    return table.concat(parts, "|"), count
end

local function tradeParties(state)
    if type(state) ~= "table" or type(state.Party0) ~= "table" or type(state.Party1) ~= "table" then return nil end
    if state.Party0.Player == player then return state.Party0, state.Party1 end
    if state.Party1.Player == player then return state.Party1, state.Party0 end
    return nil
end

local function onTradeState(state)
    local me, them = tradeParties(state)
    if not me then return end
    local key, count = offerKey(them.Offer)
    if not autoTrade.active then autoTrade.startedAt = os.clock() end
    if not autoTrade.active or key ~= autoTrade.offerKey then
        autoTrade.offerKey = key
        autoTrade.offerCount = count
        autoTrade.changedAt = os.clock()
    end
    autoTrade.active = {Me = me, Them = them}
end

runtime.Connect(RE.OnClientEvent, function(action, ...)
    if action == "TradeRequest" then
        local from = ...
        if tradeSettings.autoAccept ~= true or typeof(from) ~= "Instance" then return end
        task.delay(0.3, function()
            if tradeSettings.autoAccept ~= true or not from.Parent then return end
            pcall(function() RE:FireServer("TradeAcceptRequest", from) end)
            autoTradeSay("Accepted a trade request from " .. from.Name .. ".")
        end)
    elseif action == "TradeStarted" or action == "TradeUpdated" then
        onTradeState(...)
    elseif action == "TradeEnded" then
        local result = ...
        local who = autoTrade.active and autoTrade.active.Them.Player
        autoTrade.active = nil
        autoTrade.offerKey, autoTrade.offerCount = "", 0
        if tradeSettings.autoAccept == true then
            autoTradeSay("Trade" .. (typeof(who) == "Instance" and (" with " .. who.Name) or "") .. " ended: " .. tostring(result) .. ". Waiting for the next one.")
        end
        -- Rejoin the same server after a completed trade: a fresh join has no trade cooldown.
        if result == "success" and tradeSettings.rejoinAfterTrade == true then
            autoTradeSay("Trade done. Rejoining this server to skip the trade cooldown...")
            task.delay(0.5, function()
                local queue = queue_on_teleport or queueonteleport or (type(syn) == "table" and syn.queue_on_teleport)
                if type(queue) == "function" then
                    pcall(queue, 'if not game:IsLoaded() then game.Loaded:Wait() end loadstring(game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/bgsiscript"))()')
                end
                -- AutoRejoin teleport data: the game's own rejoin path (Client.Gui.Animations.Intro)
                -- shows "Rejoining" instead of the intro and turns the HUD back on by itself.
                local ok, err = pcall(function()
                    game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, player, nil, {AutoRejoin = true})
                end)
                if not ok then autoTradeSay("Rejoin failed: " .. tostring(err)) end
            end)
        end
    end
end)

-- Trade requests switched off would make the game drop every incoming request: keep them on.
task.spawn(function()
    while runtime.Active do
        if tradeSettings.autoAccept == true and player:GetAttribute("TradeRequestsAllowed") ~= true then
            pcall(function() RE:FireServer("TradeSetRequestsAllowed", true) end)
        end
        task.wait(10)
    end
end)

task.spawn(function()
    while runtime.Active do
        local trade = autoTrade.active
        if trade and tradeSettings.autoAccept == true then
            local me, them = trade.Me, trade.Them
            local now = os.clock()
            local quiet = now - autoTrade.changedAt
            local name = typeof(them.Player) == "Instance" and them.Player.Name or "the other player"
            local open = now - (autoTrade.startedAt or now)
            -- A trade nobody fills (or that never finishes) would block every sender: decline it.
            if (autoTrade.offerCount == 0 and quiet >= 15) or open >= 90 then
                if now >= (autoTrade.declineAt or 0) then
                    autoTrade.declineAt = now + 2
                    pcall(function() RE:FireServer("TradeDecline") end)
                    autoTradeSay((autoTrade.offerCount == 0 and "Nothing added in 15s" or "Trade open for 90s") .. ". Declined the trade with " .. name .. ".")
                end
            elseif autoTrade.offerCount == 0 then
                autoTradeSay("Trading with " .. name .. ". Waiting for them to add pets (declines after 15s).")
            elseif not me.Accepted then
                if quiet >= AUTO_TRADE_QUIET then
                    if now >= autoTrade.acceptAt then
                        autoTrade.acceptAt = now + 1
                        pcall(function() RE:FireServer("TradeAccept") end)
                        autoTradeSay("Nothing added for 3s. Accepted " .. autoTrade.offerCount .. " item(s) from " .. name .. ".")
                    end
                else
                    autoTradeSay(name .. " is adding pets (" .. autoTrade.offerCount .. "). Accepting in " .. string.format("%.1f", AUTO_TRADE_QUIET - quiet) .. "s if nothing else is added.")
                end
            elseif them.Accepted and not me.Confirmed then
                if now >= autoTrade.confirmAt then
                    autoTrade.confirmAt = now + 1
                    pcall(function() RE:FireServer("TradeConfirm") end)
                    autoTradeSay("Both accepted. Confirming the trade with " .. name .. ".")
                end
            elseif not them.Accepted then
                autoTradeSay("Accepted. Waiting for " .. name .. " to accept.")
            else
                autoTradeSay("Confirmed. Waiting for " .. name .. " to confirm.")
            end
        end
        task.wait(0.2)
    end
end)

OtherTab:Section({ Title = "Trading" })

OtherTab:Toggle({
    Title = "Auto Accept Trades",
    Desc = "Accepts any trade request. After the other player stops adding pets for 3 seconds, it accepts and confirms",
    Value = tradeSettings.autoAccept == true,
    Callback = function(v)
        tradeSettings.autoAccept = v == true
        private.saveHubSettings()
        if v then
            pcall(function() RE:FireServer("TradeSetRequestsAllowed", true) end)
            autoTradeSay(autoTrade.active and "On. Handling the open trade." or "On. Waiting for a trade request.")
        else
            autoTradeSay("Off.")
        end
    end,
})

-- Trade hub: posts this server to the same Discord message the SDK senders read (give-gifts
-- "Join the receiver" mode), so they hop in and trade. Same format as the SDK receiver:
-- the message id lives in the webhook's name ("Trade hub <id>"); the line ||HUB:place;job;at;players;name||
-- says where to go and ||WAIT:...|| (senders that can't join) is kept as it is.
local hubHttp = game:GetService("HttpService")
local hubSend = http_request or request or (type(syn) == "table" and syn.request) or (type(http) == "table" and http.request)
local hubMessage, hubLastPost, hubLastJob = nil, -math.huge, nil
local function hubBase() return (tostring(tradeSettings.hubWebhook or ""):gsub("%?.*$", "")) end
local function hubReq(method, url, body)
    if not hubSend then return 0, "" end
    for _ = 1, 3 do
        local ok, res = pcall(hubSend, {Url = url, Method = method,
            Headers = body and {["Content-Type"] = "application/json"} or nil,
            Body = body and hubHttp:JSONEncode(body) or nil})
        if not ok or type(res) ~= "table" then return 0, "" end
        local code = tonumber(res.StatusCode) or 0
        if code ~= 429 then return code, res.Body or "" end
        local okd, d = pcall(function() return hubHttp:JSONDecode(res.Body or "") end)
        task.wait(math.clamp(tonumber(okd and type(d) == "table" and d.retry_after) or 2, 0.5, 30))
    end
    return 429, ""
end
local function hubRender(place, job, at, players, waits)
    local text = ("# Trade hub\nReceiver: **%s**\nPlayers in its server: **%d**\nServer: `%s`"):format(player.Name, players, job)
    return {flags = 32768, allowed_mentions = {parse = {}}, components = {{type = 17, accent_color = 0x57F287, components = {
        {type = 10, content = text},
        {type = 14, divider = true, spacing = 1},
        {type = 10, content = ("-# Updated <t:%d:R> · senders hop in, trade, then leave for a random server"):format(at)},
        {type = 10, content = ("-# ||HUB:%d;%s;%d;%d;%s|| ||WAIT:%s||"):format(place, job, at, players, player.Name, waits)},
    }}}}
end
local function hubPublish()
    local base = hubBase()
    if base == "" or not base:find("^https://") then return false, "no webhook" end
    local job, place = tostring(game.JobId), game.PlaceId
    if job == "" then return false, "no server id" end
    if job == hubLastJob and os.clock() - hubLastPost < 60 then return true end
    local at, players = os.time(), #Players:GetPlayers()
    if not hubMessage then
        local code, body = hubReq("GET", base)
        if code ~= 200 then return false, "Discord " .. code end
        local ok, d = pcall(function() return hubHttp:JSONDecode(body) end)
        hubMessage = ok and type(d) == "table" and tostring(d.name or ""):match("^Trade hub (%d+)$") or nil
    end
    local waits = ""
    if hubMessage then
        local code, body = hubReq("GET", base .. "/messages/" .. hubMessage)
        if code == 200 then waits = body:match("||WAIT:([%w%-,;]*)||") or "" end
        local patched = hubReq("PATCH", base .. "/messages/" .. hubMessage .. "?with_components=true", hubRender(place, job, at, players, waits))
        if patched == 404 then hubMessage = nil elseif patched < 200 or patched >= 300 then return false, "Discord " .. patched end
    end
    if not hubMessage then
        local code, body = hubReq("POST", base .. "?wait=true&with_components=true", hubRender(place, job, at, players, ""))
        if code < 200 or code >= 300 then return false, "Discord " .. code end
        local ok, d = pcall(function() return hubHttp:JSONDecode(body) end)
        hubMessage = ok and type(d) == "table" and d.id or nil
        if not hubMessage then return false, "no message id" end
        hubReq("PATCH", base, {name = "Trade hub " .. hubMessage})
    end
    hubLastJob, hubLastPost = job, os.clock()
    return true
end
task.spawn(function()
    task.wait(5)
    while runtime.Active do
        if tradeSettings.autoAccept == true and tostring(tradeSettings.hubWebhook or "") ~= "" then
            local ok, why = hubPublish()
            if not ok then warn("[Trade hub] " .. tostring(why)) end
        end
        task.wait(30)
    end
end)

OtherTab:Input({
    Title = "Trade Hub Webhook",
    Desc = "Optional. The same webhook as the give-gifts Trade hub: while Auto Accept is on, this server is posted there so your senders join it",
    Value = tostring(tradeSettings.hubWebhook or ""),
    Placeholder = "https://discord.com/api/webhooks/...",
    Callback = function(v)
        tradeSettings.hubWebhook = tostring(v or ""):gsub("^%s+", ""):gsub("%s+$", "")
        hubMessage, hubLastJob = nil, nil
        private.saveHubSettings()
        if tradeSettings.autoAccept == true and tradeSettings.hubWebhook ~= "" then
            task.spawn(function()
                local ok, why = hubPublish()
                autoTradeSay(ok and "Posted this server to the Trade hub." or ("Trade hub: " .. tostring(why)))
            end)
        end
    end,
})

OtherTab:Toggle({
    Title = "Rejoin After Each Trade",
    Desc = "After every completed trade, rejoins this same server so the 60s trade cooldown doesn't apply. Re-runs the hub after the rejoin",
    Value = tradeSettings.rejoinAfterTrade == true,
    Callback = function(v)
        tradeSettings.rejoinAfterTrade = v == true
        private.saveHubSettings()
    end,
})

autoTradeStatus = OtherTab:Paragraph({
    Title = "Auto Trade Status",
    Desc = tradeSettings.autoAccept == true and "On. Waiting for a trade request." or "Off.",
})

-- ======================================
-- UI - EFFECTS
-- ======================================
OtherTab:Section({ Title = "Effects" })

OtherTab:Toggle({
    Title = "Lowest Quality",
    Desc = "Sets Roblox graphics quality to 1 and turns on the game's Low and Ultra Low Detail modes",
    Value = lowestQuality(),
    Callback = function(v)
        effectSettings.lowestQuality = v == true
        private.saveHubSettings()
        refreshQuality()
    end,
})
local function effectToggle(key, title, desc)
    OtherTab:Toggle({
        Title = title,
        Desc = desc,
        Value = effectSettings[key] == true,
        Callback = function(v)
            effectSettings[key] = v == true
            private.saveHubSettings()
            setEffect(key, v == true)
            pcall(applyGameSettings)
        end,
    })
end
-- Turning one off stops new changes; what it already changed comes back after a rejoin or sync.
effectToggle("lowGraphics", "Low Graphics", "Low Detail Mode plus the FPS boost. Rejoin after turning off to undo")
effectToggle("fpsBoost", "FPS Boost", "Maximum FPS boost: no shadows, textures or particles")
effectToggle("noParticles", "No Particles", "Removes particles and effects, and makes materials plain")
effectToggle("hidePets", "Hide Pets", "Hides all pets and their effects")
effectToggle("noTextures", "No Textures", "Removes decals, textures and shadows")
OtherTab:Toggle({
    Title = "Fullbright",
    Desc = "Makes everything visible",
    Value = effectSettings.fullBright == true,
    Callback = function(v)
        effectSettings.fullBright = v == true
        private.saveHubSettings()
        fullBright(v == true)
    end,
})
task.defer(startEffects)

print("[Misc] Loaded!")
        end)
        if ok then print("[Hub] Loaded: Other.Lua")
        else print("[Hub] Failed: Other.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Other.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait()

    -- // Embedded module: Guild.Lua \ --
    task.spawn(function()
        local ok, err = pcall(function()

        end)
        if ok then print("[Hub] Loaded: Guild.Lua")
        else print("[Hub] Failed: Guild.Lua | " .. tostring(err)); private.FailedModules = (private.FailedModules or 0) + 1; private.LastModuleError = "[Hub] Failed: Guild.Lua | " .. tostring(err); WindUI:ModuleFailed(tostring(err)) end
        private.ModulesDone = (private.ModulesDone or 0) + 1
    end)
    task.wait(0.3)

    -- Modules load in their own threads; wait for all 17 (or 90 s if one was stopped).
    do
        local deadline = os.clock() + 90
        repeat task.wait(0.2) until (private.ModulesDone or 0) >= 17 or os.clock() > deadline
        if (private.ModulesDone or 0) < 17 then print("[Hub] " .. (17 - (private.ModulesDone or 0)) .. " module(s) did not finish loading") end
    end
    WindUI:ModulesReady()

    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local function optional(module) local good,value=pcall(require,module);return good and value or nil end
            local install=(function()
-- Selected Larplite features adapted to this hub's private settings and owned tasks.
return function(context)
    local Window, profile, powerups = context.Window, context.Profile, context.Powerups
    local settings, save = context.Settings, context.Save
    settings.auto = settings.auto or {}
    local config = settings.auto
    local function data() local ok, value = pcall(function() return profile:Get() end); return ok and value or {} end
    local function owned(name)
        local current = data()
        if context.ItemUtil then
            local ok, amount = pcall(function() return context.ItemUtil:GetOwnedAmount(current, {Type="Powerup", Name=name}) end)
            if ok and tonumber(amount) then return math.max(0, math.floor(tonumber(amount))) end
        end
        return math.max(0, math.floor(tonumber(current.Powerups and current.Powerups[name]) or 0))
    end
    local function giftNames()
        local result = {}
        for name, info in pairs(powerups) do
            if type(name)=="string" and type(info)=="table" and info.Type=="Gift" then table.insert(result,name) end
        end
        table.sort(result); return result
    end
    local function selectedNames(value)
        local result, seen = {}, {}
        if type(value)=="string" then value={value} end
        for key, item in pairs(type(value)=="table" and value or {}) do
            local name = type(key)=="string" and item==true and key or item
            if type(name)=="string" and powerups[name] and powerups[name].Type=="Gift" and not seen[name] then
                seen[name]=true;table.insert(result,name)
            end
        end
        table.sort(result);return result
    end
    config.selectedBoxes=selectedNames(config.selectedBoxes or config.selectedBox)
    config.boxBatch=math.clamp(math.floor(tonumber(config.boxBatch) or 25),1,context.MaxGifts)
    config.boxDelay=math.clamp(tonumber(config.boxDelay) or 0.5,0.2,60)
    config.condenserReserve=math.max(0,math.floor(tonumber(config.condenserReserve) or 0))
    local auto=Window:Tab({Title="Auto"})
    auto:Section({Title="Mystery Boxes"})
    local picker=auto:Dropdown({Title="Boxes To Open",Desc="All gift types, including Guild and Condensed boxes. Takes turns between owned selections.",
        Values=giftNames(),Value=config.selectedBoxes,Multi=true,Callback=function(value) config.selectedBoxes=selectedNames(value);save() end})
    local inventory=auto:Paragraph({Title="Box Inventory",Desc="Loading owned counts..."})
    local function refreshInventory()
        local parts={}
        for _, name in ipairs(config.selectedBoxes) do table.insert(parts,name..": "..owned(name)) end
        inventory:SetDesc(#parts>0 and table.concat(parts," | ") or "Select boxes above. Unowned types stay available in the list.")
    end
    auto:Button({Title="Refresh Box List",Callback=function() picker:Refresh(giftNames());refreshInventory() end})
    auto:Input({Title="Box Batch Size",Value=tostring(config.boxBatch),Callback=function(value)
        local n=tonumber(value);if n then config.boxBatch=math.clamp(math.floor(n),1,context.MaxGifts);save() end
    end})
    auto:Input({Title="Box Open Delay",Desc="Seconds between batches (0.2Ã¢â‚¬â€œ60).",Value=tostring(config.boxDelay),Callback=function(value)
        local n=tonumber(value);if n then config.boxDelay=math.clamp(n,0.2,60);save() end
    end})
    auto:Toggle({Title="Auto Open Boxes",Desc="Opens and collects selected gifts without clicking the screen.",Value=config.autoOpenBox==true,
        Callback=function(value) config.autoOpenBox=value;save() end})
    local condenser=context.Condenser or {Input="Mystery Box",Output="Condensed Mystery Box",Boxes=100,Gems=500}
    local inputName,outputName=condenser.Input or "Mystery Box",condenser.Output or "Condensed Mystery Box"
    local costBoxes=math.max(1,tonumber(condenser.Boxes) or 100)
    local costGems=math.max(1,tonumber(condenser.Gems) or 500)
    local function canCondense()
        return owned(inputName)>=costBoxes and (tonumber(data().Gems) or 0)-config.condenserReserve>=costGems
    end
    auto:Section({Title="Box Condenser"})
    local condenserStatus=auto:Paragraph({Title="Condenser",Desc=costBoxes.." "..inputName.." + "..costGems.." Gems per craft."})
    auto:Input({Title="Keep Gems",Desc="Condensing stops before spending this reserve.",Value=tostring(config.condenserReserve),Callback=function(value)
        local n=tonumber(value);if n then config.condenserReserve=math.max(0,math.floor(n));save() end
    end})
    local pendingCondenser
    local function condenseOne()
        if not context.Active() or not canCondense() then return false end
        if pendingCondenser and owned(outputName)<=pendingCondenser.output and owned(inputName)>=pendingCondenser.input and context.Now()-pendingCondenser.time<5 then return false end
        local beforeInput,beforeOutput=owned(inputName),owned(outputName)
        local ok,err=context.Condense()
        if ok then
            pendingCondenser={input=beforeInput,output=beforeOutput,time=context.Now()}
            condenserStatus:SetDesc("Craft requested. Waiting for the inventory update.")
        else condenserStatus:SetDesc(tostring(err or "Load Zen Island's condenser first.")) end
        return ok
    end
    auto:Button({Title="Condense One",Desc="Crafts once, keeping your gem reserve.",Callback=condenseOne})
    auto:Toggle({Title="Auto Condense Mystery Boxes",Desc="Reserves normal boxes for crafting while affordable; the opener uses other selections.",Value=config.autoCondenseBoxes==true,
        Callback=function(value) config.autoCondenseBoxes=value;save() end})
    local rotation,lastOpen,pending=0,-math.huge,{}
    local collecting=setmetatable({}, {__mode="k"})
    local function collectGifts()
        local physical=context.PhysicalItem
        if not physical or type(physical.GetActiveGifts)~="function" then return end
        local ok,gifts=pcall(function() return physical:GetActiveGifts() end)
        if not ok or type(gifts)~="table" then return end
        for _,gift in pairs(gifts) do
            if type(gift)=="table" and gift.Animating~=true and type(gift.Collect)=="function" and not collecting[gift] then
                collecting[gift]=true
                task.spawn(function()
                    if not context.Active() then return end
                    local success=pcall(function() gift:Collect() end)
                    if not success then collecting[gift]=nil end
                end)
            end
        end
    end
    local function stepBoxes()
        if not context.Active() or not config.autoOpenBox then return end
        collectGifts()
        if context.Now()-lastOpen<config.boxDelay then return end
        local active=0
        if context.PhysicalItem and context.PhysicalItem.GetActiveObjects then
            local ok,count=pcall(function() return context.PhysicalItem:GetActiveObjects("Gift") end)
            if ok then active=tonumber(count) or 0 end
        end
        local capacity=context.MaxGifts-active
        if capacity<=0 then return end
        local names=config.selectedBoxes
        for _=1,#names do
            rotation=rotation%#names+1
            local name=names[rotation]
            local amount=owned(name)
            local waiting=pending[name] and amount>=pending[name].before and context.Now()-pending[name].time<5
            local reserved=name==inputName and config.autoCondenseBoxes and canCondense()
            if amount>0 and not waiting and not reserved then
                local batch=math.min(amount,config.boxBatch,capacity)
                local ok=pcall(context.Fire,"UseGift",name,batch)
                if ok then pending[name]={before=amount,time=context.Now()};lastOpen=context.Now() end
                return
            end
        end
    end
    refreshInventory()
    task.spawn(function()
        local lastRefresh,lastCondense=-math.huge,-math.huge
        while context.Active() do
            local ok,err=pcall(function()
                stepBoxes()
                if config.autoCondenseBoxes and context.Now()-lastCondense>=1 then lastCondense=context.Now();condenseOne() end
                if context.Now()-lastRefresh>=3 then lastRefresh=context.Now();refreshInventory() end
            end)
            if not ok then warn("[@qtrzip] Boxes: "..tostring(err)) end
            task.wait(config.autoOpenBox and 0.25 or 1)
        end
    end)
    local server=Window:Tab({Title="Server"})
    server:Section({Title="Server Tools"})
    local message=server:Paragraph({Title="Current Server",Desc=tostring(context.JobId)})
    local function report(callback)
        local ok,err=pcall(callback)
        if not ok then message:SetDesc(tostring(err)) end
    end
    server:Button({Title="Copy Job ID",Callback=function() report(function() assert(context.Copy,"Clipboard unavailable");context.Copy(context.JobId);message:SetDesc("Job ID copied.") end) end})
    server:Button({Title="Copy Join Script",Callback=function() report(function()
        assert(context.Copy,"Clipboard unavailable")
        context.Copy(string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, %q, game:GetService("Players").LocalPlayer)',context.PlaceId,context.JobId))
        message:SetDesc("Join script copied.")
    end) end})
    server:Button({Title="Rejoin Server",Callback=function() report(function() context.Join(context.JobId) end) end})
    local jobId=""
    server:Input({Title="Server Job ID",Placeholder="Paste a Job ID",Value="",Callback=function(value) jobId=tostring(value):gsub("%s+","") end})
    server:Button({Title="Join Job ID",Callback=function() report(function() assert(jobId~="","Enter a Job ID first.");context.Join(jobId) end) end})
    server:Button({Title="Hop To Emptiest Server",Desc="Checks up to three pages of public servers.",Callback=function() report(function()
        local id=context.FindServer();assert(id,"No other joinable public server found.");context.Join(id)
    end) end})
    return {GiftNames=giftNames,StepBoxes=stepBoxes,CondenseOne=condenseOne,CanCondense=canCondense,RefreshInventory=refreshInventory}
end

            end)()
            install({Window=Window,Settings=getgenv().HubSettings,Save=saveHubSettings,
                Profile=require(storage.Client.Framework.Services.LocalData),
                Powerups=require(storage.Shared.Data.Powerups),
                ItemUtil=optional(storage.Shared.Utils.Stats.ItemUtil),
                PhysicalItem=optional(storage.Client.Effects.PhysicalItem),
                Condenser=optional(storage.Shared.Data:FindFirstChild("BoxCondenser")),
                MaxGifts=math.max(1,math.floor(tonumber(require(storage.Shared.Constants).MaxSpawnableLimit) or 25)),
                Active=function() return runtime.Active end,Now=os.clock,
                Fire=function(...) storage.Shared.Framework.Network.Remote.RemoteEvent:FireServer(...) end,
                Condense=function()
                    local player=Players.LocalPlayer
                    local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                    local ok,target=pcall(function()
                        local machine=workspace.Worlds["The Overworld"].Islands.Zen.Island.BoxCondenser
                        local activation=machine:FindFirstChild("Activation") or machine
                        return activation:IsA("BasePart") and activation.CFrame or activation:GetPivot()
                    end)
                    if not root or not ok then return false,"Visit Zen Island to load the condenser." end
                    local position=root.CFrame
                    root.CFrame=target
                    local fired,reason=pcall(function() storage.Shared.Framework.Network.Remote.RemoteEvent:FireServer("CondenseMysteryBox",false) end)
                    root.CFrame=position
                    return fired,reason
                end,
                PlaceId=game.PlaceId,JobId=game.JobId,Copy=setclipboard or toclipboard,
                Join=function(id) game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId,id,Players.LocalPlayer) end,
                FindServer=function()
                    local best,cursor=nil,nil
                    for _=1,3 do
                        if not runtime.Active then return nil end
                        local url="https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100"
                        if cursor then url..="&cursor="..HttpService:UrlEncode(cursor) end
                        local page=HttpService:JSONDecode(game:HttpGet(url))
                        for _,server in ipairs(page.data or {}) do
                            if server.id~=game.JobId and server.playing<server.maxPlayers and (not best or server.playing<best.playing) then best=server end
                        end
                        cursor=page.nextPageCursor;if not cursor or best then break end
                    end
                    return best and best.id
                end,
            })
        end)
        if not ok then WindUI:ModuleFailed("Larplite extras: "..tostring(err)) end
    end

    -- Stats tab (replaces the Comp menu): the rarest hatches this session plus all-time totals.
    do
        local ok,err=pcall(function()
            local tab=Window:Tab({Title="Stats"})
            local session=runtime.SessionHatches
            local player=Players.LocalPlayer
            local function short(value)
                value=tonumber(value)
                if not value then return "?" end
                local units={{1e18,"Qi"},{1e15,"Qa"},{1e12,"T"},{1e9,"B"},{1e6,"M"},{1e3,"K"}}
                for _,unit in ipairs(units) do
                    if math.abs(value)>=unit[1] then return string.format("%.2f",value/unit[1]):gsub("%.?0+$","")..unit[2] end
                end
                return tostring(math.floor(value))
            end
            local function stat(word)
                local leaderstats=player:FindFirstChild("leaderstats")
                for _,child in ipairs(leaderstats and leaderstats:GetChildren() or {}) do
                    if child.Name:find(word) then return child.Value end
                end
                return nil
            end
            local function commas(value)
                local text=tostring(math.floor(tonumber(value) or 0))
                local count
                repeat text,count=text:gsub("^(-?%d+)(%d%d%d)","%1,%2") until count==0
                return text
            end
            -- Rarity art (hosted with the script) cached in the workspace and shown through
            -- the executor's custom asset support; rows simply show no icon without it.
            local rarityIcons={}
            local rarityFiles={Super="super",Secret="secret",Celestial="celestial",Infinity="infinity",Void="void"}
            task.spawn(function()
                local getAsset=getcustomasset or getsynasset
                if type(getAsset)~="function" or type(writefile)~="function" then return end
                pcall(function() if makefolder and not (isfolder and isfolder("QtrzipIcons")) then makefolder("QtrzipIcons") end end)
                for rarity,file in pairs(rarityFiles) do
                    pcall(function()
                        local path="QtrzipIcons/rarity-"..file..".png"
                        if not (isfile and isfile(path)) then
                            local body=game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/assets/rarity/"..file..".png",true)
                            if type(body)=="string" and body:sub(2,4)=="PNG" then writefile(path,body) end
                        end
                        if isfile and isfile(path) then rarityIcons[rarity]=getAsset(path) end
                    end)
                end
            end)
            tab:Section({Title="All Time"})
            local eggsCard=tab:Paragraph({Title="Eggs Hatched",Desc="Loading...",Icon="rbxassetid://104145017008309"})
            local bubblesCard=tab:Paragraph({Title="Bubbles Blown",Desc="Loading...",Icon="rbxassetid://139415836850114"})
            tab:Section({Title="Best Hatch Ever"})
            local bestEverCard=tab:Paragraph({Title="Reading your index...",Desc="Your rarest hatch on this account."})
            tab:Section({Title="Top Hatches This Session"})
            local rows={}
            for index=1,5 do rows[index]=tab:Paragraph({Title="#"..index.."  -",Desc="Waiting for a Secret or rarer hatch."}) end
            tab:Section({Title="This Session"})
            local sessionCard=tab:Paragraph({Title="Session",Desc="Loading..."})
            local startHatches=tonumber(stat("Hatches"))
            local function render()
                for index=1,5 do
                    local entry=session.Top[index]
                    if entry then
                        rows[index]:SetTitle("#"..index.."  "..entry.Variant..entry.Name)
                        local parts={"1 in "..short(entry.OneIn)}
                        if entry.Super then table.insert(parts,entry.Enchants or "No enchant") end
                        table.insert(parts,os.date("%H:%M:%S",entry.At))
                        rows[index]:SetDesc(table.concat(parts,"  |  "))
                        local icon=rarityIcons[entry.Super and "Super" or tostring(entry.Rarity)]
                        if rows[index].ShownIcon~=icon then rows[index].ShownIcon=icon;rows[index]:SetIcon(icon) end
                    else
                        rows[index]:SetTitle("#"..index.."  -")
                        rows[index]:SetDesc("Waiting for a Secret or rarer hatch.")
                        if rows[index].ShownIcon then rows[index].ShownIcon=nil;rows[index]:SetIcon(nil) end
                    end
                end
                local best=runtime.BestEverHatch and runtime.BestEverHatch()
                if best then
                    bestEverCard:SetTitle(best.Name)
                    bestEverCard:SetDesc("1 in "..short(best.OneIn).."  |  "..tostring(best.Rarity or "?").."  |  hatched "..commas(best.Count or 1).."x")
                    local icon=rarityIcons[best.Super and "Super" or tostring(best.Rarity)]
                    if bestEverCard.ShownIcon~=icon then bestEverCard.ShownIcon=icon;bestEverCard:SetIcon(icon) end
                else
                    bestEverCard:SetTitle("None yet");bestEverCard:SetDesc("Your index has no hatched egg pets.")
                end
                local hatches=stat("Hatches")
                local bubbles=stat("Bubbles")
                eggsCard:SetDesc(hatches and short(hatches).."  ("..commas(hatches)..")" or "Not available")
                bubblesCard:SetDesc(bubbles and short(bubbles).."  ("..commas(bubbles)..")" or "Not available")
                local elapsed=os.clock()-session.StartedAt
                local now=tonumber(hatches)
                startHatches=startHatches or now
                local gained=now and startHatches and math.max(0,now-startHatches) or 0
                local perMinute=elapsed>0 and math.floor(gained/(elapsed/60)) or 0
                sessionCard:SetDesc(string.format("Time: %02d:%02d:%02d\nEggs hatched: %s (%s/min)\nSecret or rarer: %d",
                    math.floor(elapsed/3600),math.floor(elapsed%3600/60),math.floor(elapsed%60),short(gained),short(perMinute),session.Count))
            end
            table.insert(session.Listeners,render)
            task.spawn(function()
                while runtime.Active~=false do
                    pcall(render)
                    task.wait(2)
                end
            end)
        end)
        if not ok then WindUI:ModuleFailed("Stats: "..tostring(err)) end
    end


    -- Super Legendaries: keeps the picked ones on the equipped team. The picks are a priority list
    -- of passives or pets, stored by name so they work on every synced account.
    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local Profile=require(storage.Client.Framework.Services.LocalData)
            local Stats=require(storage.Shared.Utils.Stats.StatsUtil)
            local Enchants=require(storage.Shared.Data.Enchants)
            local PetData=require(storage.Shared.Data.Pets)
            local event=storage.Shared.Framework.Network.Remote.RemoteEvent
            local settings=getgenv().HubSettings
            settings.superTeam=type(settings.superTeam)=="table" and settings.superTeam or {}
            local config=settings.superTeam
            local NONE,ANY,PET,PICKS="None","Any Super Legendary","Pet: ",5
            local saved,picks=type(config.picks)=="table" and config.picks or {},{}
            for i=1,PICKS do
                local name=type(saved[i])=="string" and saved[i]:gsub("%+$","") or NONE
                picks[i]=name
            end
            config.picks=picks

            -- "super-luck" and "super-luck-plus" are one pick; the + version is preferred.
            local passives,passiveOf={},{}
            for id,info in pairs(Enchants) do
                if type(info)=="table" and info.IsSuperOnly then
                    local name=tostring(info.DisplayName):gsub("%+$","")
                    passiveOf[id]={Name=name,Plus=tostring(id):sub(-5)=="-plus"}
                    if not table.find(passives,name) then table.insert(passives,name) end
                end
            end
            table.sort(passives)
            local function passivesOn(pet)
                local found={}
                for _,entry in pairs(type(pet.Enchants)=="table" and pet.Enchants or {}) do
                    local info=passiveOf[type(entry)=="table" and entry.Id or entry]
                    if info then found[info.Name]=math.max(found[info.Name] or 0,info.Plus and 2 or 1) end
                end
                return found
            end
            local function choices()
                local names,seen={},{}
                local data=Profile:Get()
                for _,pet in pairs(type(data)=="table" and type(data.Pets)=="table" and data.Pets or {}) do
                    if pet.Super==true and not seen[pet.Name] then seen[pet.Name]=true;table.insert(names,PET..pet.Name) end
                end
                -- A synced pick this account doesn't own stays selectable.
                for _,pick in ipairs(picks) do
                    if pick:sub(1,#PET)==PET and not seen[pick:sub(#PET+1)] then seen[pick:sub(#PET+1)]=true;table.insert(names,pick) end
                end
                table.sort(names)
                local list={NONE,ANY}
                for _,name in ipairs(passives) do table.insert(list,name) end
                for _,name in ipairs(names) do table.insert(list,name) end
                return list
            end

            -- nil when the pet doesn't fit the pick, otherwise higher is better.
            local function score(pick,pet,on)
                local value=0
                if pick:sub(1,#PET)==PET then
                    if pet.Name~=pick:sub(#PET+1) then return nil end
                elseif pick~=ANY then
                    if not on[pick] then return nil end
                    value=on[pick]*1000
                end
                -- Two picks on one pet is best; "Any" leaves pets that fit another pick alone.
                for _,other in ipairs(picks) do if other~=pick and on[other] then value+=on[other]*(pick==ANY and -50 or 50) end end
                for _,level in pairs(on) do value+=level*10 end
                return value+(pet.XL and 4 or 0)+(pet.Mythic and 2 or 0)+(pet.Shiny and 1 or 0)
            end
            -- The pets to have on: one per pick, best first, up to the Super limit. Stacked copies count.
            local function choose(data,worn,limit)
                local pool,wanted,missing={},{},{}
                for _,pet in pairs(data.Pets) do
                    if pet.Super==true then
                        table.insert(pool,{Id=pet.Id,Pet=pet,On=passivesOn(pet),Left=tonumber(pet.Amount) or 1,Worn=worn[pet.Id] or 0})
                    end
                end
                for _,pick in ipairs(picks) do
                    if #wanted>=limit then break end
                    if pick~=NONE then
                        local best,bestScore
                        for _,entry in ipairs(pool) do
                            local value=entry.Left>0 and score(pick,entry.Pet,entry.On)
                            if value then
                                -- Equal pets: keep the one already on.
                                value+=entry.Worn>0 and 0.5 or 0
                                if not best or value>bestScore or (value==bestScore and entry.Id<best.Id) then best,bestScore=entry,value end
                            end
                        end
                        if best then best.Left-=1;best.Worn-=1;table.insert(wanted,best.Id)
                        else table.insert(missing,pick) end
                    end
                end
                return wanted,missing
            end

            local ORDER={Common=1,Unique=2,Rare=3,Epic=4,Legendary=5,Secret=6}
            local function worth(pet)
                local info=PetData[pet.Name]
                local rank=not info and 10 or info.Void and 9 or info.Infinity and 8 or info.Celestial and 7 or ORDER[info.Rarity] or 10
                return rank*100+(pet.XL and 40 or 0)+(pet.Mythic and 20 or 0)+(pet.Shiny and 10 or 0)
                    +#(type(pet.Enchants)=="table" and pet.Enchants or {})
            end
            local function read()
                local data=Profile:Get()
                local team=type(data)=="table" and type(data.Pets)=="table" and type(data.Teams)=="table" and data.Teams[data.TeamEquipped]
                if type(team)~="table" or type(team.Pets)~="table" then return nil end
                local byId,worn,supers={},{},0
                for _,pet in pairs(data.Pets) do byId[pet.Id]=pet end
                for _,id in ipairs(team.Pets) do
                    worn[id]=(worn[id] or 0)+1
                    if byId[id] and byId[id].Super==true then supers+=1 end
                end
                return {Data=data,Index=data.TeamEquipped,Name=tostring(team.Name),Pets=team.Pets,ById=byId,Worn=worn,Supers=supers}
            end
            -- One equip or unequip, confirmed. Stops if the team was switched meanwhile.
            local function change(now,action,id)
                local fresh=read()
                if not fresh or fresh.Index~=now.Index or runtime.Active==false then return false end
                local before=fresh.Worn[id] or 0
                event:FireServer(action,id)
                local started=os.clock()
                repeat
                    task.wait(0.1)
                    fresh=read()
                    if not fresh or fresh.Index~=now.Index then return false end
                    if (fresh.Worn[id] or 0)~=before then return true end
                until os.clock()-started>3
                return false
            end
            local function step(now,limit,room,wanted)
                local keep,add={},{}
                for _,id in ipairs(wanted) do keep[id]=(keep[id] or 0)+1 end
                local spare,normal={},{}
                local left=table.clone(keep)
                for _,id in ipairs(now.Pets) do
                    local pet=now.ById[id]
                    if (left[id] or 0)>0 then left[id]-=1
                    elseif pet then table.insert(pet.Super==true and spare or normal,{Id=id,Worth=worth(pet)}) end
                end
                for _,id in ipairs(wanted) do if (left[id] or 0)>0 then left[id]-=1;table.insert(add,id) end end
                if #add==0 then return nil end
                local function weakest(a,b) if a.Worth~=b.Worth then return a.Worth<b.Worth end;return a.Id<b.Id end
                table.sort(spare,weakest);table.sort(normal,weakest)
                -- Room first: other Supers over the Super limit, then the weakest pets on a full team.
                local supers,total=now.Supers,#now.Pets
                for _,id in ipairs(add) do
                    if supers>=limit then
                        local out=table.remove(spare,1)
                        if not out or not change(now,"UnequipPet",out.Id) then return false end
                        supers-=1;total-=1
                    end
                    if total>=room then
                        local out=table.remove(normal,1)
                        local super=not out
                        if super then out=table.remove(spare,1) end
                        if not out or not change(now,"UnequipPet",out.Id) then return false end
                        total-=1
                        if super then supers-=1 end
                    end
                    if not change(now,"EquipPet",id) then return false end
                    supers+=1;total+=1
                end
                return true
            end

            local tab=Window:Tab({Title="Pets"})
            tab:Section({Title="Super Legendaries"})
            tab:Paragraph({Title="How it works",Desc="Pick passives or pets in order. The best match for each pick is equipped until your Super limit is full (usually 3). Picks past the limit are backups for ones you don't own. Pick the same passive twice to equip two."})
            local wake=true
            local dropdowns={}
            for i=1,PICKS do
                dropdowns[i]=tab:Dropdown({Title="Super Pick "..i,Values=choices(),Value=picks[i],Callback=function(value)
                    if type(value)~="string" then return end
                    picks[i]=value;wake=true;saveHubSettings()
                end})
            end
            tab:Button({Title="Refresh Super Picks",Desc="Re-reads the Super Legendaries you own.",Callback=function()
                for _,dropdown in ipairs(dropdowns) do dropdown:Refresh(choices()) end
            end})
            tab:Toggle({Title="Auto Equip Super Legendaries",Desc="Keeps your picks on the equipped team and swaps in better ones as you hatch them. Paused while farming Holiday Bells.",
                Value=config.auto==true,Callback=function(value)config.auto=value==true;wake=true;saveHubSettings()end})
            local status=tab:Paragraph({Title="Super Legendary Status",Desc="Pick your Super Legendaries."})
            local function setStatus(text) pcall(function() status:SetDesc(text) end) end

            local lastTeam,retryAt=nil,0
            local function pass()
                local now=read()
                if not now then return end
                local limit=tonumber(Stats:GetMaxSupersEquipped(now.Data)) or 3
                local room=tonumber(Stats:GetMaxPetsEquipped(now.Data)) or #now.Pets
                local wanted,missing=choose(now.Data,now.Worn,limit)
                local on,left=0,table.clone(now.Worn)
                for _,id in ipairs(wanted) do if (left[id] or 0)>0 then left[id]-=1;on+=1 end end
                local text=on.." of "..#wanted.." picks equipped  |  "..now.Supers.."/"..limit.." Supers on"
                if #missing>0 then text..="\nNot owned: "..table.concat(missing,", ") end
                -- A team that was only just switched to gets one pass to settle.
                local settled=lastTeam==now.Index
                lastTeam=now.Index
                if config.auto~=true then setStatus(text);return end
                local hub=getgenv().HubSettings
                local refill=type(hub.christmas)=="table" and hub.christmas.bellRefill==true
                if now.Name=="Holiday Bells" or (refill and private.Wonderland and private.Wonderland.Refilling()) then setStatus("Paused while farming Holiday Bells.");return end
                setStatus(text)
                if not settled or (os.clock()<retryAt and not wake) then return end
                wake=false
                local result=step(now,limit,room,wanted)
                if result then
                    setStatus("Equipped your picks.")
                elseif result==false then
                    retryAt=os.clock()+30
                    setStatus("The game didn't accept a change; trying again in 30 seconds.")
                end
            end
            task.spawn(function()
                while runtime.Active~=false do
                    pcall(pass)
                    task.wait(3)
                end
            end)
        end)
        if not ok then WindUI:ModuleFailed("Super Legendaries: "..tostring(err)) end
    end

    -- Rebirth combos: every rebirth machine and altar the game defines (read live from
    -- RebirthMachineUtil.Machines, so new ones appear on their own), its special combos
    -- (Big King Doggy, The Duallord, Rainbow Champion...) or a custom mix of eligible pets.
    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local util=require(storage.Shared.Utils.RebirthMachineUtil)
            local Profile=require(storage.Client.Framework.Services.LocalData)
            local Time=require(storage.Shared.Framework.Utilities.Math.Time)
            local remote=storage.Shared.Framework.Network.Remote.RemoteFunction
            local CollectionService=game:GetService("CollectionService")
            local LocalPlayer=Players.LocalPlayer
            local settings=getgenv().HubSettings
            settings.rebirthCombo=type(settings.rebirthCombo)=="table" and settings.rebirthCombo or {}
            local config=settings.rebirthCombo
            local CUSTOM="Custom (pick pets below)"
            -- Machines left out of the list on request.
            local HIDDEN_MACHINES={CrystalAltar=true}
            local VARIANTS={"Normal","Shiny","Mythic","Shiny Mythic"}
            local function machines()
                local list={}
                for key,machine in pairs(type(util.Machines)=="table" and util.Machines or {}) do
                    if type(machine)=="table" and machine.Enabled~=false and not HIDDEN_MACHINES[key] then
                        table.insert(list,{Key=key,Name=tostring(machine.DisplayName or key),Machine=machine})
                    end
                end
                table.sort(list,function(a,b) return a.Name<b.Name end)
                return list
            end
            local function findMachine(name)
                for _,entry in ipairs(machines()) do if entry.Name==name or entry.Key==name then return entry end end
                return machines()[1]
            end
            local function comboLabel(combo)
                local item=combo.Item
                if type(item)=="table" then item=item.Name end
                return tostring(item or table.concat(combo.Pets or {},", "))
            end
            local function comboNames(entry)
                local names={CUSTOM}
                for _,combo in ipairs(entry and entry.Machine.SpecialCombinations or {}) do
                    if type(combo)=="table" and type(combo.Pets)=="table" then table.insert(names,comboLabel(combo)) end
                end
                return names
            end
            local function variantMatches(pet)
                local variant=config.variant or "Normal"
                local shiny=variant=="Shiny" or variant=="Shiny Mythic"
                local mythic=variant=="Mythic" or variant=="Shiny Mythic"
                return (pet.Shiny==true)==shiny and (pet.Mythic==true)==mythic
            end
            local function usable(key,pet)
                if type(pet)~="table" or pet.Id==nil or pet.Locked==true or pet.XL==true or not variantMatches(pet) then return false end
                local good,eligible=pcall(util.IsPetEligible,util,key,pet)
                return good and eligible==true
            end
            local function ownedEligibleNames(entry)
                local names,seen={},{}
                local data=Profile:Get()
                for _,pet in pairs(entry and type(data)=="table" and type(data.Pets)=="table" and data.Pets or {}) do
                    if usable(entry.Key,pet) and not seen[pet.Name] then seen[pet.Name]=true;table.insert(names,pet.Name) end
                end
                table.sort(names)
                if #names==0 then names={"(No eligible pets owned)"} end
                return names
            end
            local function selected(value)
                local result={}
                for k,v in pairs(type(value)=="table" and value or {}) do
                    local name=type(k)=="string" and v==true and k or v
                    if type(name)=="string" and name:sub(1,1)~="(" then table.insert(result,name) end
                end
                return result
            end

            local tab=Window:Tab({Title="Pets"})
            tab:Section({Title="Rebirth Combos"})
            local current=findMachine(config.machine)
            config.machine=current and current.Name or nil
            config.combo=config.combo or CUSTOM
            config.pets=selected(config.pets)
            local machineNames={}
            for _,entry in ipairs(machines()) do table.insert(machineNames,entry.Name) end
            local comboDropdown,petsDropdown,machineDropdown
            machineDropdown=tab:Dropdown({Title="Machine",Desc="Every rebirth machine and altar in the game, found automatically.",
                Values=#machineNames>0 and machineNames or {"(None in this game version)"},Value=config.machine,Callback=function(value)
                    current=findMachine(value);config.machine=current and current.Name or nil
                    config.combo=CUSTOM;config.pets={}
                    if comboDropdown then comboDropdown:Refresh(comboNames(current));comboDropdown:Select(CUSTOM,true) end
                    if petsDropdown then petsDropdown:Refresh(ownedEligibleNames(current)) end
                    saveHubSettings()
                end})
            comboDropdown=tab:Dropdown({Title="Combo",Desc="A guaranteed special combo, or Custom to fuse the pets you pick.",
                Values=comboNames(current),Value=config.combo,Callback=function(value)config.combo=value;saveHubSettings()end})
            petsDropdown=tab:Dropdown({Title="Custom Pets",Desc="Eligible pets you own for this machine. Used when Combo is Custom.",
                Values=ownedEligibleNames(current),Value=config.pets,Multi=true,Callback=function(value)config.pets=selected(value);saveHubSettings()end})
            tab:Dropdown({Title="Variant",Desc="Only pets of this variant are used.",Values=VARIANTS,Value=config.variant or "Normal",
                Callback=function(value)config.variant=value;if petsDropdown then petsDropdown:Refresh(ownedEligibleNames(current)) end;saveHubSettings()end})
            tab:Button({Title="Refresh Pets",Desc="Re-reads your inventory and the game's machines.",Callback=function()
                if petsDropdown then petsDropdown:Refresh(ownedEligibleNames(current)) end
                if comboDropdown then comboDropdown:Refresh(comboNames(current)) end
            end})
            tab:Toggle({Title="Auto Rebirth Combo",Desc="Fuses the selected combo whenever the machine's cooldown is ready. Locked and XL pets are never used.",
                Value=config.auto==true,Callback=function(value)config.auto=value==true;saveHubSettings()end})
            local status=tab:Paragraph({Title="Rebirth Combo Status",Desc="Pick a machine and combo."})
            local function setStatus(text) pcall(function() status:SetDesc(text) end) end

            -- Picks pets for one fuse: the combo's exact pets, or a custom mix of the picked names.
            local function choosePets(entry,data)
                local byName={}
                for _,pet in pairs(type(data.Pets)=="table" and data.Pets or {}) do
                    if usable(entry.Key,pet) then byName[pet.Name]=byName[pet.Name] or {};table.insert(byName[pet.Name],pet) end
                end
                local chosen={}
                if config.combo~=CUSTOM then
                    local combo
                    for _,candidate in ipairs(entry.Machine.SpecialCombinations or {}) do
                        if comboLabel(candidate)==config.combo then combo=candidate end
                    end
                    if not combo then return nil,"That combo isn't in this machine any more." end
                    local missing={}
                    for _,name in ipairs(combo.Pets) do
                        local list=byName[name]
                        local pet=list and table.remove(list)
                        if pet then table.insert(chosen,pet) else missing[name]=(missing[name] or 0)+1 end
                    end
                    if next(missing) then
                        local parts={}
                        for name,count in pairs(missing) do table.insert(parts,count.."x "..name) end
                        table.sort(parts)
                        return nil,"Missing "..table.concat(parts,", ").." ("..(config.variant or "Normal")..")"
                    end
                else
                    local need=tonumber(entry.Machine.NumPetsRequired) or 5
                    for _,name in ipairs(config.pets or {}) do
                        for _,pet in ipairs(byName[name] or {}) do
                            if #chosen<need then table.insert(chosen,pet) end
                        end
                    end
                    if #config.pets==0 then return nil,"Pick pets in Custom Pets." end
                    if #chosen<need then return nil,"Need "..need.." picked pets, have "..#chosen.." ("..(config.variant or "Normal")..")" end
                end
                local good,can=pcall(util.CanFuse,util,entry.Key,chosen)
                if not (good and can) then return nil,"The machine won't accept that mix." end
                return chosen
            end
            local function machineActivation(key)
                for _,activation in ipairs(CollectionService:GetTagged("Activation")) do
                    if activation.Parent and activation.Parent.Name==key then return activation end
                end
                local model=workspace:FindFirstChild(key,true)
                return model and (model:FindFirstChild("Activation") or model)
            end
            local function fuse(key,ids)
                local good,result=pcall(remote.InvokeServer,remote,"UseRebirthMachine",key,ids)
                if good and result~=nil and result~=false then return true end
                -- Some machines only work up close: stand at it, try again, then go back.
                local target=machineActivation(key)
                local root=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if not (target and root) then return false end
                local okPivot,pivot=pcall(function() return target:GetPivot() end)
                if not okPivot then return false end
                local back=root.CFrame
                root.CFrame=pivot+Vector3.new(0,4,0)
                task.wait(1.5)
                good,result=pcall(remote.InvokeServer,remote,"UseRebirthMachine",key,ids)
                root.CFrame=back
                return good and result~=nil and result~=false
            end
            local lastAttempt=0
            task.spawn(function()
                while runtime.Active~=false do
                    task.wait(2)
                    pcall(function()
                        local entry=current
                        local data=Profile:Get()
                        if not entry or type(data)~="table" then return end
                        local left=math.max(0,(tonumber(data[entry.Machine.CooldownKey]) or 0)-Time.now())
                        local pets,reason=choosePets(entry,data)
                        if left>0 then
                            setStatus(string.format("%s cooldown %d:%02d  |  %s",entry.Name,left//60,math.floor(left%60),pets and "pets ready" or reason))
                            return
                        end
                        if not pets then setStatus(reason);return end
                        if config.auto~=true then setStatus("Ready: "..config.combo.." at "..entry.Name..". Turn on Auto Rebirth Combo.");return end
                        if os.clock()-lastAttempt<6 then return end
                        lastAttempt=os.clock()
                        local ids={}
                        for _,pet in ipairs(pets) do table.insert(ids,pet.Id) end
                        if fuse(entry.Key,ids) then
                            setStatus("Fused "..config.combo.." at "..entry.Name..".")
                            getgenv().ActivityStatus.current="Rebirth combo: "..config.combo
                            getgenv().ActivityStatus.trigger=true
                        else
                            setStatus("The machine didn't accept the fuse; retrying.")
                        end
                    end)
                end
            end)
            -- Pick up machines or altars added mid-session (event updates).
            task.spawn(function()
                local known=#machineNames
                while runtime.Active~=false do
                    task.wait(60)
                    local list=machines()
                    if #list~=known then
                        known=#list
                        local names={}
                        for _,entry in ipairs(list) do table.insert(names,entry.Name) end
                        pcall(function() machineDropdown:Refresh(names) end)
                        pcall(function() comboDropdown:Refresh(comboNames(current)) end)
                    end
                end
            end)
        end)
        if not ok then WindUI:ModuleFailed("Rebirth combos: "..tostring(err)) end
    end

    -- Christmas tab (Nov 28 game file): house gifts, present rain, the Peppermint Chest and the
    -- Gifts upgrades. The two Christmas shops are added to this tab by the shop module below.
    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local event=storage.Shared.Framework.Network.Remote.RemoteEvent
            local Profile=require(storage.Client.Framework.Services.LocalData)
            local Time=require(storage.Shared.Framework.Utilities.Math.Time)
            local LocalPlayer=Players.LocalPlayer
            local RunService=game:GetService("RunService")
            local tab=Window:Tab({Title="Christmas",Icon="rbxassetid://135230153857529"})
            -- Near the top of the tab list, right after Info.
            pcall(function()
                local entry=tab.NavigationButton.Parent
                for _,other in ipairs(Window.Tabs) do
                    local otherEntry=other.NavigationButton and other.NavigationButton.Parent
                    if otherEntry and otherEntry~=entry and otherEntry.LayoutOrder>=2 then otherEntry.LayoutOrder+=1 end
                end
                entry.LayoutOrder=2
            end)
            local settings=getgenv().HubSettings
            settings.christmas=type(settings.christmas)=="table" and settings.christmas or {}
            local config=settings.christmas
            local function now() local good,t=pcall(Time.now);return good and tonumber(t) or os.time() end
            tab:Section({Title="Christmas Event"})
            local function toggle(title,desc,key,icon)
                tab:Toggle({Title=title,Desc=desc,Icon=icon,Value=config[key]==true,Callback=function(value)config[key]=value==true;saveHubSettings()end})
            end
            -- Icons are the game's own: Christmas milestone, Gifts currency, Christmas Luck upgrade.
            toggle("Auto House Gifts","Visits every cabin and gives gifts the moment each one is ready.","gifts","rbxassetid://135230153857529")
            toggle("Auto Collect Present Rain","Grabs every falling giftbox during present rain.","rain","rbxassetid://127782367173766")
            toggle("Auto Christmas Chests","Opens the Peppermint, Icy and Holiday Chests whenever they're ready.","chest","rbxassetid://135230153857529")
            toggle("Auto Christmas Upgrades","Buys Luck, Secret Luck and Infinity Luck upgrades with Gifts.","upgrades","rbxassetid://91505452244019")
            tab:Section({Title="Christmas Wonderland"})
            toggle("Auto Coal / Giftbag","Keeps Coal running on the Naughty Egg and Giftbag on the Nice Egg while you hatch them.","eggPotions","rbxassetid://115084184606522")
            toggle("Auto Farm Bells When Out","Under 1M Holiday Bells: switches to a spare team, unequips all, equips best for Holiday Bells and collects pickups until the amount below, then goes back to what it was doing.","bellRefill","rbxassetid://92985602821379")
            local function bellText(value)
                for _,unit in ipairs({{1e12,"T"},{1e9,"B"},{1e6,"M"},{1e3,"K"}}) do if value>=unit[1] then return string.format("%g",value/unit[1])..unit[2] end end
                return tostring(value)
            end
            tab:Input({Title="Farm Bells Until",Placeholder="10B",Value=bellText(tonumber(config.bellTarget) or 10e9),Callback=function(value)
                local number,unit=tostring(value):gsub("[,%s]",""):lower():match("^([%d%.]+)([kmbt]?)$")
                number=tonumber(number)
                if not number or number<=0 then return end
                config.bellTarget=number*(({k=1e3,m=1e6,b=1e9,t=1e12})[unit] or 1)
                saveHubSettings()
            end})
            toggle("Farm Holiday Bells Nonstop","Stays in the Wonderland collecting Bells. Hatching pauses while this is on.","bellFarm","rbxassetid://92985602821379")
            toggle("Auto Wreath Wheel","Claims the free spin every 30 minutes and uses your Wreath Spin Tokens (never Robux).","wreath","rbxassetid://135230153857529")
            toggle("Auto Holiday Track","Claims Holiday Track levels with Bells, keeping 5M for hatching.","holidayTrack","rbxassetid://80992812812162")
            tab:Button({Title="Teleport to Christmas Wonderland",Callback=function() task.spawn(private.Wonderland.Enter) end})
            tab:Button({Title="Redeem Code: christmasday",Desc="10 of each Fragment and 25 Infinity Elixirs, once per account.",Callback=function()
                task.spawn(pcall,private.WonderlandContext.Invoke,"RedeemCode","christmasday")
            end})
            -- Advent Calendar automation is omitted until its claim action is verified.
            -- Keep the Christmas Pass controls below active and visible.
            -- Christmas Pass = the game's Challenge Pass (id "xmas"): quests "bubble-challenge-1..3"
            -- unlock tiers. The quest runner sets questActive, so hatching and other farming
            -- pause while it works on one.
            tab:Section({Title="Christmas Pass"})
            local passThread
            local function setPass(on)
                if on and not passThread and private.QuestLoop then
                    passThread=task.spawn(private.QuestLoop("^bubble%-challenge"))
                elseif not on and passThread then
                    pcall(task.cancel,passThread);passThread=nil
                    getgenv().questActive=false;getgenv().questEgg=nil
                end
            end
            tab:Toggle({Title="Auto Christmas Pass Quests",Desc="Does the Christmas Pass quests. Hatching and other farming pause while it works on one.",Icon="rbxassetid://107472863957634",
                Value=config.pass==true,Callback=function(value)config.pass=value==true;saveHubSettings();setPass(config.pass)end})
            toggle("Auto Claim Christmas Pass","Claims every unlocked Christmas Pass tier whenever one is ready.","passClaim","rbxassetid://107472863957634")
            toggle("Auto Restart Christmas Pass (Gems)","When all 15 tiers are claimed, restarts the pass with Gems only (never Robux), if you can afford it.","passReset","rbxassetid://122003296498191")
            local kingCookieStatus=tab:Paragraph({Title="King Cookie Detection",Desc="Waiting for Christmas Pass reward data..."})
            if config.pass==true then task.delay(2,function() setPass(true) end) end
            local passData,passItemUtil
            pcall(function() passData=require(storage.Shared.Data.ChallengePass) end)
            pcall(function() passItemUtil=require(storage.Shared.Utils.Stats.ItemUtil) end)
            local function claimed(state,tier) return table.find(type(state.Claimed)=="table" and state.Claimed or {},tier)~=nil end
            task.spawn(function()
                while runtime.Active~=false do
                    pcall(function()
                        local data=Profile:Get()
                        local state=data and data.ChallengePass
                        if type(state)~="table" or not passData then
                            kingCookieStatus:SetDesc("Waiting for Christmas Pass reward data...")
                            return
                        end
                        local rewards=state.Rewards
                        if type(rewards)=="table" then
                            local kingCookieTier
                            for rewardTier,reward in pairs(rewards) do
                                if type(reward)=="table" and reward.Type=="Pet" and reward.Name=="King Cookie" then
                                    kingCookieTier=tonumber(rewardTier)
                                    break
                                end
                            end
                            if kingCookieTier then
                                kingCookieStatus:SetDesc("King Cookie detected in the reward track — Tier "..kingCookieTier..(claimed(state,kingCookieTier) and " (claimed)" or " (not claimed)"))
                            else
                                kingCookieStatus:SetDesc("King Cookie not found in the current Christmas Pass reward track.")
                            end
                        else
                            kingCookieStatus:SetDesc("Christmas Pass reward track has not loaded yet.")
                        end
                        local final=tonumber(passData.FinalTier) or 15
                        local tier=tonumber(passData:GetTier(tonumber(state.Points) or 0)) or 0
                        -- Claim All only when a reached tier is still unclaimed.
                        if config.passClaim==true then
                            for t=1,math.min(tier,final) do
                                if not claimed(state,t) then pcall(event.FireServer,event,"ChallengePassClaimAll");break end
                            end
                        end
                        -- Restart with Gems: the remote is the pass window's Gem reset (Robux resets
                        -- go through a purchase prompt, which this never opens).
                        if config.passReset==true and #(type(state.Claimed)=="table" and state.Claimed or {})>=final then
                            local cost=passData:GetResetCost(tonumber(state.GemResets) or 0)
                            local okAfford,canAfford=pcall(passItemUtil.CanAfford,passItemUtil,data,cost)
                            if type(cost)=="table" and cost.Currency=="Gems" and okAfford and canAfford then
                                pcall(event.FireServer,event,"ChallengePassReset")
                                say("Restarted the Christmas Pass with Gems.")
                            end
                        end
                    end)
                    task.wait(10)
                end
            end)
            local status=tab:Paragraph({Title="Christmas Status",Desc="Turn on a feature above."})
            local function say(text) pcall(function() status:SetDesc(text) end) end

            local readyAt,skipUntil={},{}
            local connection=event.OnClientEvent:Connect(function(action,name,ready)
                if action=="GiveGiftsResult" and name~=nil then readyAt[tostring(name)]=tonumber(ready) or (now()+60) end
            end)
            local function holdAt(position)
                local character=LocalPlayer.Character
                local root=character and character:FindFirstChild("HumanoidRootPart")
                if not root then return false end
                character:PivotTo(CFrame.new(position))
                root.AssemblyLinearVelocity=Vector3.zero
                return true
            end
            -- Holds the other automation (questActive) while away, then returns.
            local function away(work)
                local character=LocalPlayer.Character
                local root=character and character:FindFirstChild("HumanoidRootPart")
                if not root or getgenv().questActive then return false end
                local home=root.CFrame
                getgenv().questActive=true
                local good,reason=pcall(work)
                getgenv().questActive=false
                pcall(function() character:PivotTo(home) end)
                if not good then warn("[@qtrzip] Christmas: "..tostring(reason)) end
                return true
            end
            private.WonderlandContext.Say=say
            private.WonderlandContext.Away=away
            local function wonderland()
                local W=private.Wonderland
                local hub=getgenv().HubSettings
                local eggs=type(hub.eggs)=="table" and hub.eggs or {}
                local hatching=eggs.autoHatch==true or eggs.autoSpamE==true
                local egg=private.LastHatchAt and os.clock()-private.LastHatchAt<15 and private.LastHatchEgg
                    or W.LiveEgg(eggs.selectedEgg)
                if config.eggPotions and hatching and not W.Refilling() then W.Potion(egg) end
                if config.wreath then W.Wheel() end
                if config.holidayTrack and not W.Refilling() then W.Track() end
                if config.bellFarm then W.Farm(function() return config.bellFarm~=true end,120)
                elseif config.bellRefill then W.Refill(function() return config.bellRefill==true end)
                else W.Stop() end
            end
            local function pads()
                local christmas=workspace:FindFirstChild("Christmas26")
                local folder=christmas and christmas:FindFirstChild("GiveGifts")
                local list={}
                for _,pad in ipairs(folder and folder:GetChildren() or {}) do
                    local activation=pad:FindFirstChild("Activation")
                    local root=activation and activation:FindFirstChild("Root")
                    if root then table.insert(list,{name=pad.Name,root=root}) end
                end
                table.sort(list,function(a,b) return (tonumber(a.name) or 0)<(tonumber(b.name) or 0) end)
                return list
            end
            local function ready(pad)
                if (readyAt[pad.name] or 0)>now() or (skipUntil[pad.name] or 0)>os.clock() then return false end
                local billboard=pad.root:FindFirstChild("BillboardGui")
                local title=billboard and billboard:FindFirstChild("Title")
                return not (title and title:IsA("GuiObject") and not title.Visible)
            end
            local function give(pad,since)
                local target=pad.root.Position+Vector3.new(0,3,0)
                local deadline,last=os.clock()+2,0
                while runtime.Active~=false and os.clock()<deadline do
                    if (readyAt[pad.name] or 0)>since then return true end
                    if not holdAt(target) then return false end
                    if os.clock()-last>=0.05 then last=os.clock();pcall(event.FireServer,event,"GiveGifts",pad.name) end
                    RunService.Heartbeat:Wait()
                end
                return (readyAt[pad.name] or 0)>since
            end
            local function houseGifts()
                local due={}
                for _,pad in ipairs(pads()) do if ready(pad) then table.insert(due,pad) end end
                if #due==0 then return end
                local since=now()
                away(function()
                    local todo=due
                    for _=0,3 do
                        local missed={}
                        for _,pad in ipairs(todo) do
                            if (readyAt[pad.name] or 0)<=since and not give(pad,since) then table.insert(missed,pad) end
                        end
                        task.wait(0.3)
                        todo={}
                        for _,pad in ipairs(missed) do if (readyAt[pad.name] or 0)<=since then table.insert(todo,pad) end end
                        if #todo==0 then break end
                    end
                end)
                local given=0
                for _,pad in ipairs(due) do
                    if (readyAt[pad.name] or 0)>since then given+=1 else skipUntil[pad.name]=os.clock()+60 end
                end
                say("Gave gifts at "..given.." of "..#due.." cabins.")
            end
            local function presentRain()
                local markers=workspace:FindFirstChild("Markers")
                markers=markers and markers:FindFirstChild("PresentRain")
                local list=markers and markers:GetChildren() or {}
                if #list==0 then return end
                away(function()
                    for _,marker in ipairs(list) do
                        if marker.Parent then
                            local target=marker:GetAttribute("Target")
                            if typeof(target)=="CFrame" then holdAt(target.Position+Vector3.new(0,3,0)) end
                            for _=1,3 do
                                pcall(event.FireServer,event,"CollectPresentRain",marker.Name)
                                task.wait(0.05)
                                if not marker.Parent then break end
                            end
                        end
                    end
                end)
                say("Collected present rain ("..#list.." giftboxes).")
            end
            local chestRetryAt={}
            local function chest(data,name)
                if (tonumber(type(data.Cooldowns)=="table" and data.Cooldowns[name]) or 0)>now() then return end
                -- Same remote the game's World Map "QuickCollect" uses: claims from anywhere.
                if os.clock()<(chestRetryAt[name] or 0) then return end
                for _=1,4 do
                    pcall(event.FireServer,event,"ClaimChest",name,true)
                    task.wait(0.4)
                    local fresh=Profile:Get()
                    if fresh and type(fresh.Cooldowns)=="table" and (tonumber(fresh.Cooldowns[name]) or 0)>now() then
                        say("Opened the "..name..".")
                        return
                    end
                end
                chestRetryAt[name]=os.clock()+60
            end
            local upgradeData
            pcall(function() upgradeData=require(storage.Shared.Data.Christmas26Upgrades) end)
            local lastTry={}
            local function upgrades(data)
                if type(upgradeData)~="table" or type(data.Christmas26Upgrades)~="table" then return end
                local gifts=tonumber(data.Gifts) or 0
                for _,key in ipairs({"Luck","SecretLuck","InfinityLuck"}) do
                    local info=upgradeData[key]
                    local level=tonumber(data.Christmas26Upgrades[key]) or 0
                    local nextUpgrade=type(info)=="table" and type(info.Upgrades)=="table" and info.Upgrades[level+1] or nil
                    if nextUpgrade and gifts>=(tonumber(nextUpgrade.Cost) or math.huge) and os.clock()-(lastTry[key] or 0)>=5 then
                        lastTry[key]=os.clock()
                        pcall(event.FireServer,event,"BuyChristmas26Upgrade",key)
                        say("Bought "..tostring(info.Name or key).." level "..(level+1)..".")
                        return
                    end
                end
            end
            task.spawn(function()
                while runtime.Active~=false do
                    task.wait(2)
                    local good,reason=pcall(function()
                        local data=Profile:Get()
                        if type(data)~="table" then return end
                        if config.rain then presentRain() end
                        if config.gifts then houseGifts() end
                        if config.chest then for _,name in ipairs({"Peppermint Chest","Icy Chest","Holiday Chest"}) do chest(data,name) end end
                        if config.upgrades then upgrades(data) end
                        wonderland()
                    end)
                    if not good then warn("[@qtrzip] Christmas: "..tostring(reason)) end
                end
                connection:Disconnect()
            end)
        end)
        if not ok then WindUI:ModuleFailed("Christmas: "..tostring(err)) end
    end

    -- Auto-buy for any game shop: The Dark Market (Potions tab) and the Christmas shops (Christmas tab).
    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local Shops=require(storage.Shared.Data.Shops)
            local ShopUtil=require(storage.Shared.Utils.ShopUtil)
            local ItemUtil=require(storage.Shared.Utils.Stats.ItemUtil)
            local Profile=require(storage.Client.Framework.Services.LocalData)
            local event=storage.Shared.Framework.Network.Remote.RemoteEvent
            local function findShop(choices)
                for _,words in ipairs(choices) do
                    for key,definition in pairs(Shops) do
                        local haystack=(tostring(key).." "..tostring(type(definition)=="table" and definition.DisplayName or "")):lower()
                        local all=true
                        for _,word in ipairs(words) do if not haystack:find(word,1,true) then all=false;break end end
                        if all then return key,definition end
                    end
                end
                return nil,nil
            end
            local function productId(product)
                local level=product.Type=="Potion" and (tonumber(product.Level) or 1) or 0
                return table.concat({tostring(product.Type),tostring(product.Name),tostring(level),tostring(product.Tier or 0)},":")
            end
            local function nameOf(product)
                local good,name=pcall(ItemUtil.GetName,ItemUtil,product)
                return tostring(good and name or product.Name)
            end
            local function install(options)
                local key,definition=options.Key,options.Definition
                local tab=Window:Tab({Title=options.Tab})
                tab:Section({Title=options.Section})
                local settings=getgenv().HubSettings
                settings[options.SettingsKey]=type(settings[options.SettingsKey])=="table" and settings[options.SettingsKey] or {}
                local config=settings[options.SettingsKey]
                local values,known,byName={},{},{}
                local function add(entry)
                    local item=type(entry)=="table" and (entry.Product and entry or entry.Item) or nil
                    local product=type(item)=="table" and item.Product or nil
                    if type(product)~="table" then return end
                    local id=productId(product)
                    if known[id] then return end
                    known[id]=true
                    local title=nameOf(product)
                    values[#values+1]={Title=title,Value=id}
                    local nameKey=tostring(title):lower()
                    byName[nameKey]=byName[nameKey] or {}
                    table.insert(byName[nameKey],id)
                end
                for _,entry in ipairs(definition and definition.PermanentItems or {}) do add(entry) end
                for _,entry in ipairs(definition and definition.RandomItems or {}) do add(entry) end
                -- Accepts saved item IDs or display names (from getgenv().bgsiSettings).
                local function selected(value)
                    local result,seen={},{}
                    for k,item in pairs(type(value)=="table" and value or {}) do
                        local id=type(k)=="string" and item==true and k or item
                        local ids=known[id] and {id} or (type(id)=="string" and byName[id:lower()]) or {}
                        for _,match in ipairs(ids) do
                            if not seen[match] then seen[match]=true;table.insert(result,match) end
                        end
                    end
                    return result
                end
                config.items=selected(config.items)
                tab:Dropdown({Title=options.Label.." Items",Desc="Pick what to buy. Leave empty to buy everything it sells.",
                    Values=values,Value=config.items,Multi=true,Callback=function(value)config.items=selected(value);saveHubSettings()end})
                tab:Toggle({Title="Auto Buy "..options.Label,Icon=options.Icon,Desc="Buys all affordable stock and retries any purchase the game drops.",
                    Value=config.autoBuy==true,Callback=function(value)config.autoBuy=value==true;saveHubSettings()end})
                -- All supported shop purchases are remote-only; never expose a visit/teleport fallback.
                config.visit=false
                local status=tab:Paragraph({Title=options.Label.." Status",Desc=definition and "Select items and enable auto buy." or "This shop isn't in the game right now."})
                local lastTry={}
                -- Remote-only purchasing: no shop UI, character movement, or teleport fallback.
                local remoteRefusedUntil,nextVisitAt,visitBackoffUntil=0,0,0
                local function boughtCounts()
                    local fresh=Profile:Get()
                    local live=fresh and fresh.Shops and fresh.Shops[key]
                    local counts={}
                    for slot,amount in pairs(type(live)=="table" and type(live.Bought)=="table" and live.Bought or {}) do counts[tonumber(slot) or slot]=tonumber(amount) or 0 end
                    return counts
                end
                local function buySlots(slots)
                    local before=boughtCounts()
                    for _,slot in ipairs(slots) do event:FireServer("BuyShopItem",key,slot,true);task.wait(0.15) end
                    local deadline=os.clock()+2
                    repeat
                        task.wait(0.2)
                        local after=boughtCounts()
                        for _,slot in ipairs(slots) do
                            if (after[slot] or 0)>(before[slot] or 0) then return true end
                        end
                    until os.clock()>=deadline
                    return false
                end
                local function step()
                    if not definition or config.autoBuy~=true then return end
                    -- Don't spend Bells while they're being saved up.
                    if key=="holiday-shop" and private.Wonderland and private.Wonderland.Refilling() then
                        status:SetDesc("Paused until the Holiday Bell refill is done.")
                        return
                    end
                    local data=Profile:Get()
                    -- Use shared shop definitions and profile data; opening the shop UI is unnecessary.
                    local state=data and data.Shops and data.Shops[key]
                    local boughtState=type(state)=="table" and type(state.Bought)=="table" and state.Bought or {}
                    local items,stocks=ShopUtil:GetItemsData(key,Players.LocalPlayer,data)
                    if type(items)~="table" or type(stocks)~="table" then return end
                    local unlocked=tonumber(ShopUtil:GetUnlockedSlots(data,#items)) or #items
                    local wanted={}
                    for _,id in ipairs(config.items) do wanted[id]=true end
                    local everything=#config.items==0
                    local bought=nil
                    local buys={}
                    for slot,item in ipairs(items) do
                        local product=type(item)=="table" and item.Product or nil
                        if slot<=unlocked and type(product)=="table" and (everything or wanted[productId(product)]) then
                            local done=tonumber(boughtState[slot] or boughtState[tostring(slot)]) or 0
                            local remaining=math.max(0,(tonumber(stocks[slot]) or 0)-done)
                            if remaining>0 and os.clock()-(lastTry[slot] or 0)>=1.25 then
                                local affordOk,canAfford=pcall(ItemUtil.CanAfford,ItemUtil,data,item.Cost)
                                if affordOk and canAfford then
                                    lastTry[slot]=os.clock()
                                    table.insert(buys,slot)
                                    bought=nameOf(product)
                                end
                            end
                        end
                    end
                    if #buys>0 then
                        if buySlots(buys) then
                            status:SetDesc("Bought "..tostring(bought).." (remote)")
                        else
                            status:SetDesc("Remote purchase not confirmed; retrying without opening the shop or moving.")
                        end
                        return
                    end
                    if #buys>0 then
                        if options.RemoteOnly==true then
                            status:SetDesc("Remote-only: purchase not confirmed yet. Retrying without opening the shop.")
                        else
                            status:SetDesc(config.visit==false and "The game only sells at the shop; turn on Visit Shop If Needed to buy." or "Waiting to retry (at most one shop visit every 5 minutes).")
                        end
                        return
                    end
                    status:SetDesc("Waiting for stock or currency.")
                end
                task.spawn(function()
                    while runtime.Active~=false do
                        local good,reason=pcall(step)
                        if not good then status:SetDesc("Shop data updating; retrying.");warn("[@qtrzip] "..options.Label..": "..tostring(reason)) end
                        task.wait(0.75)
                    end
                end)
            end
            local darkKey,darkDefinition=findShop({{"darkmarket"},{"dark market"}})
            install({Key=darkKey,Definition=darkDefinition,Tab="Potions",Section="Dark Market (Super Elixirs)",Label="Dark Market",SettingsKey="darkMarketShop",RemoteOnly=true})
            install({Key="xmas26-shop",Definition=Shops["xmas26-shop"],Tab="Christmas",Section="Candycane Shop",Label="Candycane Shop",SettingsKey="xmasCandyShop",Icon="rbxassetid://139741913658969",RemoteOnly=true})
            install({Key="xmasgift-shop",Definition=Shops["xmasgift-shop"],Tab="Christmas",Section="Christmas Giftshop",Label="Christmas Giftshop",SettingsKey="xmasGiftShop",Icon="rbxassetid://127782367173766",RemoteOnly=true})
            install({Key="holiday-shop",Definition=Shops["holiday-shop"],Tab="Christmas",Section="Holiday Bell Shop",Label="Holiday Bell Shop",SettingsKey="holidayShop",Icon="rbxassetid://92985602821379",RemoteOnly=true})
        end)
        if not ok then WindUI:ModuleFailed("Shops: "..tostring(err)) end
    end

    -- Minigames tab: native auto fishing (ported from LarpLite) and Cart Escape.
    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local remoteEvent=storage.Shared.Framework.Network.Remote.RemoteEvent
            local profileStore=require(storage.Client.Framework.Services.LocalData)
            local LocalPlayer=Players.LocalPlayer
            local tab=Window:Tab({Title="Minigames"})
            local settings=getgenv().HubSettings
            settings.fishing=type(settings.fishing)=="table" and settings.fishing or {}
            local Config=settings.fishing
            for keyName,default in pairs({auto=false,autoProgress=true,instantReel=false,autoClaimIndex=true,indexSweep=false,autoEquipBestRod=true,autoSellWhenFull=false}) do
                if type(Config[keyName])~="boolean" then Config[keyName]=default end
            end
            local function active() return runtime.Active~=false end
            local function wantsFishing() return Config.auto==true or runtime.FishingQuestWanted==true end

            tab:Section({Title="Fishing"})
            local fishingStatus=tab:Paragraph({Title="Fishing Status",Desc="Auto Fish travels to your best unlocked island and tracks its index."})
            local function setFishingStatus(message) pcall(function() fishingStatus:SetDesc(tostring(message)) end) end
            local function addToggle(title,description,keyName)
                return tab:Toggle({Title=title,Desc=description,Value=Config[keyName]==true,Callback=function(value)Config[keyName]=value==true;saveHubSettings()end})
            end
            addToggle("Auto Fish","Uses the game's own fishing loop for casting and the reel minigame.","auto")
            addToggle("Auto Progress Islands","Moves to the highest island as soon as your fishing level allows.","autoProgress")
            local instantReelToggle=addToggle("Try Instant Reel","Attempts an immediate catch at the bite; turns itself off after repeated failures.","instantReel")
            addToggle("Auto Claim Fish Index","Claims completed island rewards and the all-fish reward.","autoClaimIndex")
            addToggle("Sweep Earlier Islands","After the final island's index is done, revisits incomplete islands.","indexSweep")
            addToggle("Auto Equip Best Rod","Equips your strongest owned rod.","autoEquipBestRod")
            addToggle("Sell Fish When Full","Uses the game's Sell All Fish only when the fish inventory is full.","autoSellWhenFull")
            local fishingState={forceTravel=false,forceClaim=false,areaId=nil,castPosition=nil,lastTravel=0,lastClaim=0,lastRod=0,lastSell=0,lastInstant=0,instantFailures=0,instantPending=false}
            tab:Button({Title="Travel to Best Island",Desc="Goes to your best unlocked fishing island now.",Callback=function() fishingState.forceTravel=true end})
            tab:Button({Title="Claim Fish Index Rewards",Desc="Claims every completed island reward now.",Callback=function() fishingState.forceClaim=true end})

            local function teleportToCFrame(cframe)
                local root=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if not root then return false end
                root.CFrame=cframe
                root.AssemblyLinearVelocity=Vector3.zero
                return true
            end

            task.spawn(function()
                local fishingAreas,fishingAreasUtil,fishingUtil,experienceUtil,fishingRods,autoFishModule,fishingWorldUtil
                local function setAutoFishEnabled(enabled)
                    if autoFishModule then pcall(autoFishModule.SetEnabled,autoFishModule,enabled) end
                end
                local function loadFishingModules()
                    if fishingAreas and fishingAreasUtil and fishingUtil and experienceUtil and fishingRods and autoFishModule and fishingWorldUtil then return true end
                    local good=pcall(function()
                        fishingAreas=require(storage.Shared.Data.FishingAreas)
                        fishingAreasUtil=require(storage.Shared.Utils.FishingAreasUtil)
                        fishingUtil=require(storage.Shared.Utils.FishingUtil)
                        experienceUtil=require(storage.Shared.Utils.ExperienceUtil)
                        fishingRods=require(storage.Shared.Data.FishingRods)
                        autoFishModule=require(storage.Client.Gui.Frames.Fishing.FishingWorldAutoFish)
                        fishingWorldUtil=require(storage.Shared.Utils.WorldUtil)
                    end)
                    return good and fishingAreas and fishingAreasUtil and fishingUtil and experienceUtil and fishingRods and autoFishModule and fishingWorldUtil
                end
                local function getFishingLevel(profile)
                    local good,level=pcall(experienceUtil.GetLevel,experienceUtil,tonumber(profile.FishingExperience) or 0,fishingUtil.XP_CONFIG)
                    return good and tonumber(level) or 1
                end
                local function isIndexComplete(profile,area)
                    if type(area.Pool)~="table" or type(profile.CollectedFish)~="table" then return false,0,0 end
                    local found,total=0,0
                    for _,entry in ipairs(area.Pool) do
                        total+=1
                        if profile.CollectedFish[entry.Item] then found+=1 end
                    end
                    return total>0 and found>=total,found,total
                end
                local function chooseFishingArea(profile)
                    local level=getFishingLevel(profile)
                    local bestId,bestData,bestOrder
                    local highestRequirement=0
                    for id,area in pairs(fishingAreas) do
                        local required=tonumber(area.RequiredLevel) or 0
                        local order=tonumber(area.DisplayOrder) or 0
                        highestRequirement=math.max(highestRequirement,required)
                        if level>=required and (not bestOrder or order>bestOrder) then bestId,bestData,bestOrder=id,area,order end
                    end
                    if Config.autoProgress~=true and fishingState.areaId and fishingAreas[fishingState.areaId]
                        and level>=(tonumber(fishingAreas[fishingState.areaId].RequiredLevel) or 0) then
                        bestId,bestData=fishingState.areaId,fishingAreas[fishingState.areaId]
                    end
                    if Config.indexSweep==true and level>=highestRequirement and bestData and isIndexComplete(profile,bestData) then
                        local pendingOrder
                        for id,area in pairs(fishingAreas) do
                            local complete=isIndexComplete(profile,area)
                            local order=tonumber(area.DisplayOrder) or 0
                            if not complete and (not pendingOrder or order<pendingOrder) then bestId,bestData,pendingOrder=id,area,order end
                        end
                    end
                    return bestId,bestData,level
                end
                local function claimFishingIndex(profile)
                    if os.clock()-fishingState.lastClaim<10 and not fishingState.forceClaim then return end
                    fishingState.lastClaim=os.clock()
                    fishingState.forceClaim=false
                    local claimed=type(profile.ClaimedFishIslandRewards)=="table" and profile.ClaimedFishIslandRewards or {}
                    local allComplete=true
                    for id,area in pairs(fishingAreas) do
                        local complete=isIndexComplete(profile,area)
                        if not complete then allComplete=false end
                        if complete and not table.find(claimed,id) then pcall(remoteEvent.FireServer,remoteEvent,"ClaimFishingIndexRewards",id) end
                    end
                    if allComplete and profile.FishIndexClaimedRewardV1~=true then pcall(remoteEvent.FireServer,remoteEvent,"ClaimAllFishingIndexRewards") end
                end
                local function equipBestRod(profile)
                    if os.clock()-fishingState.lastRod<10 or type(profile.RodInventory)~="table" then return end
                    fishingState.lastRod=os.clock()
                    local bestName,bestScore
                    for name in pairs(profile.RodInventory) do
                        local data=fishingRods.Data and fishingRods.Data[name]
                        local attributes=data and data.Attributes
                        if attributes then
                            local score=(tonumber(attributes.RodPower) or 1)*(tonumber(attributes.CatchSpeed) or 1)*(tonumber(attributes.ReelSpeed) or 1)*(tonumber(attributes.RodLuck) or 1)
                            if not bestScore or score>bestScore then bestName,bestScore=name,score end
                        end
                    end
                    if bestName and bestName~=profile.EquippedRod then pcall(remoteEvent.FireServer,remoteEvent,"SetEquippedRod",bestName,false) end
                end
                local function getIslandAndSpawn(area)
                    local worlds=workspace:FindFirstChild("Worlds")
                    local seas=worlds and worlds:FindFirstChild("Seven Seas")
                    local islands=seas and seas:FindFirstChild("Areas")
                    local island=islands and islands:FindFirstChild(area.DisplayName)
                    local teleport=island and island:FindFirstChild("IslandTeleport")
                    return island,teleport and teleport:FindFirstChild("Spawn")
                end
                local function moveToCastSpot(areaId,island,spawn)
                    local candidates={}
                    for _,entry in pairs(fishingAreasUtil:GetActiveAreas()) do
                        local instance=entry.Instance
                        local root=instance and instance:FindFirstChild("Root")
                        if entry.Id==areaId and root and root:IsA("BasePart") and instance:IsDescendantOf(island) then table.insert(candidates,root) end
                    end
                    table.sort(candidates,function(a,b) return (a.Position-spawn.Position).Magnitude<(b.Position-spawn.Position).Magnitude end)
                    local character=LocalPlayer.Character
                    if not (character and character:FindFirstChild("HumanoidRootPart")) then return nil end
                    for _,water in ipairs(candidates) do
                        local localSpawn=water.CFrame:PointToObjectSpace(spawn.Position)
                        local halfX=math.max(0,water.Size.X/2-1)
                        local halfZ=math.max(0,water.Size.Z/2-1)
                        local edge=water.CFrame:PointToWorldSpace(Vector3.new(math.clamp(localSpawn.X,-halfX,halfX),water.Size.Y/2,math.clamp(localSpawn.Z,-halfZ,halfZ)))
                        local toward=Vector3.new(water.Position.X-spawn.Position.X,0,water.Position.Z-spawn.Position.Z)
                        if toward.Magnitude<1 then toward=Vector3.new(edge.X-spawn.Position.X,0,edge.Z-spawn.Position.Z) end
                        if toward.Magnitude>=1 then
                            toward=toward.Unit
                            local stand=edge-toward*11
                            local groundParams=RaycastParams.new()
                            groundParams.FilterType=Enum.RaycastFilterType.Exclude
                            groundParams.FilterDescendantsInstances={water,character}
                            local ground=workspace:Raycast(stand+Vector3.new(0,30,0),Vector3.new(0,-80,0),groundParams)
                            stand=ground and Vector3.new(stand.X,ground.Position.Y+3,stand.Z) or spawn.Position+Vector3.new(0,3,0)
                            local castParams=RaycastParams.new()
                            castParams.FilterType=Enum.RaycastFilterType.Include
                            castParams.FilterDescendantsInstances={water}
                            local valid=false
                            for distance=fishingUtil.MIN_CAST_DISTANCE,fishingUtil.MAX_CAST_DISTANCE,2 do
                                if workspace:Raycast(stand+toward*distance+Vector3.new(0,2,0),Vector3.new(0,-50,0),castParams) then valid=true;break end
                            end
                            if valid and teleportToCFrame(CFrame.lookAt(stand,stand+toward)) then return stand end
                        end
                    end
                    return nil
                end
                local function travelToArea(id,area)
                    local island,spawn=getIslandAndSpawn(area)
                    if not island or not spawn then return false,"Island is not loaded" end
                    if os.clock()-fishingState.lastTravel<4 then return false,"Traveling" end
                    fishingState.lastTravel=os.clock()
                    if autoFishModule:IsEnabled() then setAutoFishEnabled(false) end
                    pcall(remoteEvent.FireServer,remoteEvent,"UnequipRod")
                    pcall(remoteEvent.FireServer,remoteEvent,"Teleport",spawn:GetFullName())
                    task.wait(0.9)
                    local worldOk,currentWorld=pcall(fishingWorldUtil.GetPlayerWorld,fishingWorldUtil,LocalPlayer)
                    if not worldOk or currentWorld~=fishingUtil.WORLD_NAME then return false,"Waiting for Seven Seas travel" end
                    local castPosition=moveToCastSpot(id,island,spawn)
                    if castPosition then fishingState.areaId=id;fishingState.castPosition=castPosition end
                    return castPosition~=nil,castPosition and "Ready" or "No valid cast spot found"
                end
                runtime.Connect(remoteEvent.OnClientEvent,function(action,result)
                    if action=="ReelReady" and wantsFishing() and Config.instantReel==true and os.clock()-fishingState.lastInstant>2 then
                        fishingState.lastInstant=os.clock()
                        fishingState.instantPending=true
                        task.delay(0.15,function()
                            if active() and wantsFishing() and Config.instantReel==true then pcall(remoteEvent.FireServer,remoteEvent,"Reel",true) end
                        end)
                    elseif action=="ReelFinished" and fishingState.instantPending then
                        fishingState.instantPending=false
                        if type(result)=="table" and result.Success==true then
                            fishingState.instantFailures=0
                        else
                            fishingState.instantFailures+=1
                            if fishingState.instantFailures>=3 then
                                Config.instantReel=false
                                pcall(function() instantReelToggle:Set(false,true) end)
                                saveHubSettings()
                                warn("[@qtrzip] Instant Reel was turned off after three failed catches.")
                            end
                        end
                    end
                end)
                while active() do
                    task.wait(1)
                    if not loadFishingModules() then setFishingStatus("Fishing modules are loading") continue end
                    if not profileStore:IsReady() then setFishingStatus("Waiting for account data") continue end
                    local profile=profileStore:Get()
                    if type(profile)~="table" then continue end
                    local areaId,area,level=chooseFishingArea(profile)
                    local found,total=0,0
                    if area then
                        local _,areaFound,areaTotal=isIndexComplete(profile,area)
                        found,total=areaFound,areaTotal
                    end
                    local status=("Level %d | %s | Index %d/%d | Rod: %s"):format(level,area and area.DisplayName or "None",found or 0,total or 0,tostring(profile.EquippedRod or "None"))
                    if Config.autoClaimIndex==true or fishingState.forceClaim then claimFishingIndex(profile) end
                    if Config.autoEquipBestRod==true and wantsFishing() then equipBestRod(profile) end
                    local inventoryOk,inventoryFull=pcall(fishingUtil.IsInventoryFull,fishingUtil,profile)
                    if Config.autoSellWhenFull==true and wantsFishing() and os.clock()-fishingState.lastSell>=10 and inventoryOk and inventoryFull then
                        fishingState.lastSell=os.clock()
                        pcall(remoteEvent.FireServer,remoteEvent,"SellAllFish")
                    end
                    if wantsFishing() and inventoryOk and inventoryFull then
                        if autoFishModule:IsEnabled() then setAutoFishEnabled(false) end
                        setFishingStatus(status.." | Inventory full")
                        continue
                    end
                    if not wantsFishing() and not fishingState.forceTravel then
                        if autoFishModule:IsEnabled() then setAutoFishEnabled(false) end
                        fishingState.areaId=nil
                        fishingState.castPosition=nil
                        setFishingStatus(status.." | Auto Fish off")
                        continue
                    end
                    if not areaId then setFishingStatus("No unlocked fishing area") continue end
                    local worldOk,currentWorld=pcall(fishingWorldUtil.GetPlayerWorld,fishingWorldUtil,LocalPlayer)
                    if not worldOk or currentWorld~=fishingUtil.WORLD_NAME then fishingState.areaId=nil end
                    local playerRoot=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                    if fishingState.castPosition and playerRoot and (playerRoot.Position-fishingState.castPosition).Magnitude>25 then fishingState.areaId=nil end
                    if fishingState.forceTravel or fishingState.areaId~=areaId then
                        fishingState.forceTravel=false
                        local ready,reason=travelToArea(areaId,area)
                        setFishingStatus(status.." | "..reason)
                        if not ready then continue end
                    end
                    if wantsFishing() then
                        if LocalPlayer:GetAttribute("RodEquipped")~=true then
                            pcall(remoteEvent.FireServer,remoteEvent,"EquipRod")
                            setFishingStatus(status.." | Equipping rod")
                            continue
                        end
                        if not autoFishModule:IsEnabled() then setAutoFishEnabled(true) end
                        setFishingStatus(status.." | Fishing")
                    end
                end
                if autoFishModule and autoFishModule:IsEnabled() then setAutoFishEnabled(false) end
            end)

            -- Cart Escape: the game starts it, the client survives for its duration, then reports the finish.
            tab:Section({Title="Cart Escape"})
            settings.minigames=type(settings.minigames)=="table" and settings.minigames or {}
            local mini=settings.minigames
            local DIFFICULTIES={"Best Unlocked","Easy","Medium","Hard","Insane"}
            if not table.find(DIFFICULTIES,mini.cartDifficulty) then mini.cartDifficulty="Best Unlocked" end
            local cartStatus=tab:Paragraph({Title="Cart Escape Status",Desc="Off."})
            tab:Dropdown({Title="Difficulty",Desc="Harder modes give more drops. Best Unlocked picks the hardest you can play.",Values=DIFFICULTIES,Value=mini.cartDifficulty,
                Callback=function(value)mini.cartDifficulty=type(value)=="table" and value[1] or value;saveHubSettings()end})
            tab:Toggle({Title="Auto Cart Escape",Desc="Plays Cart Escape whenever it is off cooldown and you have the tickets.",Value=mini.autoCartEscape==true,
                Callback=function(value)mini.autoCartEscape=value==true;saveHubSettings()end})
            tab:Toggle({Title="Skip Cooldown With Super Tickets",Desc="Spends a Super Ticket to skip the 15 minute cooldown.",Value=mini.cartSkipCooldown==true,
                Callback=function(value)mini.cartSkipCooldown=value==true;saveHubSettings()end})
            local started,finished=0,0
            runtime.Connect(remoteEvent.OnClientEvent,function(action,payload)
                if action=="StartMinigame" and (type(payload)~="table" or payload.Name==nil or payload.Name=="Cart Escape") then started=os.clock()
                elseif action=="FinishMinigame" then finished=os.clock() end
            end)
            local duration=20
            pcall(function()
                local data=storage.Shared.Data:FindFirstChild("Minigames")
                local definition=data and require(data)["Cart Escape"]
                duration=tonumber(definition and definition.Duration) or 20
            end)
            local function difficulty()
                if mini.cartDifficulty~="Best Unlocked" then return mini.cartDifficulty end
                local data=profileStore:Get()
                local level=tonumber(data and data.MinigameLevels and data.MinigameLevels["Cart Escape"]) or 1
                return ({"Easy","Medium","Hard","Insane"})[math.clamp(level,1,4)]
            end
            task.spawn(function()
                while active() do
                    task.wait(1)
                    if mini.autoCartEscape~=true then cartStatus:SetDesc("Off.") continue end
                    local mode=difficulty()
                    local requestedAt=os.clock()
                    pcall(remoteEvent.FireServer,remoteEvent,"StartMinigame","Cart Escape",mode)
                    local deadline=os.clock()+6
                    while started<requestedAt and os.clock()<deadline do task.wait(0.1) end
                    if started<requestedAt then
                        if mini.cartSkipCooldown==true then
                            pcall(remoteEvent.FireServer,remoteEvent,"SkipMinigameCooldown","Cart Escape")
                            cartStatus:SetDesc("On cooldown or out of tickets. Tried a Super Ticket skip.")
                            task.wait(5)
                        else
                            cartStatus:SetDesc("On cooldown or out of tickets. Checking again shortly.")
                            task.wait(30)
                        end
                        continue
                    end
                    cartStatus:SetDesc("Playing Cart Escape ("..mode..")...")
                    task.wait(duration+0.5)
                    pcall(remoteEvent.FireServer,remoteEvent,"FinishMinigame")
                    local finishDeadline=os.clock()+8
                    while finished<started and os.clock()<finishDeadline do task.wait(0.1) end
                    cartStatus:SetDesc(finished>=started and ("Finished Cart Escape ("..mode..") at "..os.date("%H:%M")..".") or "The finish wasn't confirmed; trying again.")
                    task.wait(2)
                end
            end)
        end)
        if not ok then WindUI:ModuleFailed("Minigames: "..tostring(err)) end
    end

    do
        local ok,err=pcall(function()
            local storage=game:GetService("ReplicatedStorage")
            local profile=require(storage.Client.Framework.Services.LocalData)
            local function optional(module)local good,value=pcall(require,module);return good and value or nil end
            local event=storage.Shared.Framework.Network.Remote.RemoteEvent
            local remoteFunction=storage.Shared.Framework.Network.Remote.RemoteFunction
            local makeBridge=(function()
-- Position and hatch ownership for low-priority guild quest work.
return function(context)
    local state=context.State
    local origin,originRoot,lastMove,lastAction,lastBoundary,lastHatch=nil,nil,-math.huge,-math.huge,nil,-math.huge
    local targetId,positionReady=nil,false
    local fallbackEgg
    local function root()return context.Player.Character and context.Player.Character:FindFirstChild("HumanoidRootPart")end
    local function busy()return state.questActive==true end
    local function working(enabled,preempted)
        if enabled then
            if not state.guildQuestActive then originRoot=root();origin=originRoot and originRoot.CFrame end
            state.guildQuestActive=true
        else
            if state.guildQuestActive and not preempted and not busy() and root()==originRoot and origin then pcall(function()originRoot.CFrame=origin end)end
            state.guildQuestActive=false;origin=nil;originRoot=nil;lastMove=-math.huge;lastBoundary=nil;targetId=nil;positionReady=false
        end
    end
    local function step(work)
        if not context.Active() or busy()then return false,"Waiting for other quest automation."end
        local currentRoot=root();if not currentRoot then return false,"Waiting for your character."end
        local data=context.Profile:Get()
        if not data then return false,"Waiting for player data."end
        local now=context.Now()
        if work.kind=="Hatch"then
            local egg=(context.Settings.eggs or {}).selectedEgg or ""
            if egg==""then
                fallbackEgg=fallbackEgg or (context.EggScanner.GetNames and context.EggScanner.GetNames()[1])
                egg=fallbackEgg or ""
            end
            if egg==""then return false,"Select an egg in the Eggs tab."end
            if targetId~=egg then targetId=egg;lastMove=-math.huge;positionReady=false;lastBoundary=nil end
            if now-lastMove>=1 then
                lastMove=now
                positionReady=context.EggScanner.Teleport(egg)
            end
            if not positionReady then return false,"Loading selected egg location..."end
            if not context.Active() or busy()then return false end
            local boundary=tonumber(context.Player:GetAttribute("NextEggOpenAt")) or 0
            if context.Time()<boundary or (lastBoundary==boundary and now-lastHatch<2)then return false,"Waiting for the egg cooldown."end
            if context.CheckSpace and not context.CheckSpace(data)then return false,"Pet inventory is full."end
            local amount=math.clamp(math.floor(tonumber((context.Settings.eggs or {}).hatchAmount) or 12),1,12)
            if context.Stats and context.Stats.GetMaxEggHatches then amount=math.min(amount,math.max(1,context.Stats:GetMaxEggHatches(data)))end
            lastBoundary=boundary;lastHatch=now
            context.Fire("HatchEgg",egg,amount)
            return true,"Hatching "..egg.." for your guild."
        end
        if targetId~="Sell"then targetId="Sell";positionReady=false;lastMove=-math.huge end
        if now-lastMove>=1 then
            lastMove=now
            local worlds=context.Workspace:FindFirstChild("Worlds")
            local world=worlds and worlds:FindFirstChild("The Overworld")
            local sell=world and world:FindFirstChild("Sell")
            local ring=sell and sell:FindFirstChild("Ring")
            positionReady=ring~=nil
            if not positionReady then return false,"Load The Overworld's sell area first."end
            currentRoot.CFrame=ring.CFrame+CFrame.new(0,3,0).Position
        end
        if not positionReady then return false,"Load The Overworld's sell area first."end
        if now-lastAction<0.5 then return false end
        lastAction=now
        local amount=tonumber(data.Bubble and data.Bubble.Amount) or 0
        local shouldSell=work.kind=="Sell" and amount>0
        if work.kind=="Bubbles" and context.Stats and context.Stats.GetBubbleStorage then
            local maximum=context.Stats:GetBubbleStorage(data)
            shouldSell=amount>0 and amount>=maximum and not(data.Passes and data.Passes["Infinity Gum"])
        end
        context.Fire(shouldSell and "SellBubble"or"BlowBubble")
        return true,work.kind=="Sell" and "Alternating blows and sells for your guild."or"Blowing bubbles for your guild."
    end
    return {PriorityBusy=busy,SetWorking=working,QuestStep=step}
end

            end)()
            local bridge=makeBridge({Player=Players.LocalPlayer,State=getgenv(),Settings=getgenv().HubSettings,
                Profile=profile,Workspace=workspace,EggScanner=EggScanner,Stats=optional(storage.Shared.Utils.Stats.StatsUtil),
                CheckSpace=optional(storage.Client.Gui.Utils.CheckInventorySpace),
                Active=function()return runtime.Active end,Now=os.clock,
                Time=function()return require(storage.Shared.Framework.Utilities.Math.Time).now()end,
                Fire=function(...)event:FireServer(...)end,
            })
            local install=(function()
-- Larplite guild features adapted to this hub's private settings and owned runtime.
return function(context)
    local tab=context.Window:Tab({Title="Guilds",Icon="rbxassetid://74907707973523"})
    context.Settings.guild=type(context.Settings.guild)=="table" and context.Settings.guild or {}
    local config=context.Settings.guild
    local util=context.GuildUtil
    tab:Section({Title="Your Guild"})
    local status=tab:Paragraph({Title="Guild Status",Desc="Loading guild data..."})
    local points=tab:Paragraph({Title="Season & Points",Desc="Loading..."})
    local rewardsText=tab:Paragraph({Title="Rewards",Desc="Loading..."})
    tab:Section({Title="Weekly Quests"})
    local questCards={}
    for i=1,3 do questCards[i]=tab:Paragraph({Title="Quest "..i,Desc="Loading..."})end
    tab:Section({Title="Automation"})
    local function stop(preempted)context.SetWorking(false,preempted)end
    local function toggle(title,key,description)
        tab:Toggle({Title=title,Desc=description,Value=config[key]==true,Callback=function(value)
            config[key]=value==true
            if key=="autoQuests" and not value then stop(context.PriorityBusy())end
            context.Save()
        end})
    end
    toggle("Auto Guild Quests","autoQuests","Works bubble, hatch and sell quests tier by tier.")
    tab:Paragraph({Title="Automatic Guild Rewards",Desc="Earned Guild and Global rewards are claimed automatically."})
    toggle("Auto Accept Guild Invites","autoAcceptInvites","Joins the first valid invite while not in a guild.")
    local workText=tab:Paragraph({Title="Guild Activity",Desc="Automatic quest work is off."})
    local workDescription="Automatic quest work is off."
    local function showWork(message)
        if message~=workDescription then workDescription=message;workText:SetDesc(message)end
    end
    local snapshot,refreshing,requestAt,serial=nil,false,-math.huge,0
    local pending,invitePending,deferred,watch={}, {}, {}, nil
    local lastAction=-math.huge
    local labels={Bubbles="Blow Bubbles",Hatch="Hatch Eggs",Sell="Sell Bubbles",Playtime="Playtime",OpenChest="Open Chests",UsePotion="Use Potions",CatchFish="Catch Fish",CompleteMinigame="Minigame"}
    local function short(value)
        local number,index=tonumber(value) or 0,1
        local suffix={"","K","M","B","T","Qd","Qn"}
        while math.abs(number)>=1000 and index<#suffix do number/=1000;index+=1 end
        if index==1 then return tostring(math.floor(number))end
        return (string.format("%.1f%s",number,suffix[index]):gsub("%.0(%a)","%1"))
    end
    local function inGuild(data)return type(data)=="table" and type(data.Guild)=="table" and data.Guild.Id~=nil end
    local function season(data)
        if data and type(data.Season)=="table" then return data.Season end
        if util then return util:GetSeason()end
    end
    local function quests(data)
        local s=season(data)
        if not util or not s then return {}end
        local weeks=util:GetWeeks(s.Number)
        return weeks and weeks[s.Week] or {}
    end
    local function progress(data,quest)return tonumber(data and data.QuestProgress and data.QuestProgress[quest.Id]) or 0 end
    local function tier(quest,amount)
        local completed=0
        for i,goal in ipairs(quest.Tiers or {})do
            if amount<goal then return completed,goal end
            completed=i
        end
        return completed,nil
    end
    local function claimable(data)
        local result={};local s=season(data)
        if not util or not s or not inGuild(data) then return result end
        local totals={Guild=tonumber(data.Guild.Season and data.Guild.Season.Points) or 0,Global=tonumber(data.GlobalPoints) or 0}
        for _,track in ipairs({"Guild","Global"})do
            for index,reward in pairs(util:GetRewards(track,s.Number) or {})do
                local requirement=tonumber(reward.Requirement)
                if requirement and requirement<=totals[track] and not (data.Claims and data.Claims[track..":"..index]) then
                    result[#result+1]={track=track,index=index,key=tostring(s.Number)..":"..tostring(data.Guild.Id)..":"..track..":"..index}
                end
            end
        end
        table.sort(result,function(a,b)if a.track~=b.track then return a.track=="Guild"end;return a.index<b.index end)
        return result
    end
    local function display()
        local data=snapshot
        if not data then return end
        if data.Unlocked~=true and not context.Unlocked() then
            status:SetTitle("Guilds Locked");status:SetDesc("Blow 1M bubbles to unlock guilds.")
        elseif not inGuild(data) then
            local invites=0
            for _,invite in ipairs(data.Invitations or {})do if (tonumber(invite.ExpiresAt) or 0)>context.Time()then invites+=1 end end
            status:SetTitle("Not in a Guild");status:SetDesc(invites.." active invitation(s)")
        else
            local guild,count=data.Guild,0
            for _ in pairs(guild.Members or {})do count+=1 end
            status:SetTitle(tostring(guild.Name or "Your Guild"))
            status:SetDesc("Level "..tostring(guild.Level or 1).." | "..count.."/10 members")
        end
        local s=season(data)
        points:SetTitle(s and ("Season "..tostring(s.Number).." / Week "..tostring(s.Week)) or "Season & Points")
        points:SetDesc("Guild "..short(inGuild(data) and data.Guild.Season and data.Guild.Season.Points or 0).." | Global "..short(data.GlobalPoints))
        rewardsText:SetDesc(#claimable(data).." earned reward(s) ready")
        local weekly=inGuild(data) and quests(data) or {}
        for i,card in ipairs(questCards)do
            local quest=weekly[i]
            if quest then
                local taskType=quest.Task and quest.Task.Type
                local amount=progress(data,quest);local done,target=tier(quest,amount)
                local manual=taskType~="Bubbles" and taskType~="Hatch" and taskType~="Sell" and taskType~="Playtime"
                card:SetTitle(labels[taskType] or tostring(taskType or "Quest"))
                card:SetDesc(short(amount).." / "..short(target or (quest.Tiers or {})[#(quest.Tiers or {})]).." | Tier "..done.."/"..#(quest.Tiers or {})..(manual and " | Manual" or taskType=="Playtime" and " | Passive" or ""))
                if quest.Icon then card:SetIcon(quest.Icon)else card:SetIcon(nil)end
            else card:SetTitle("Quest "..i);card:SetDesc(inGuild(data) and "No quest this week." or "Join a guild to view weekly quests.");card:SetIcon(nil)end
        end
    end
    local function accept(data)
        if not context.Active() or type(data)~="table"then return end
        local before=season(snapshot);local after=season(data)
        local oldGuild=snapshot and snapshot.Guild and snapshot.Guild.Id
        local newGuild=data.Guild and data.Guild.Id
        if oldGuild~=newGuild or (before and after and (before.Number~=after.Number or before.Week~=after.Week))then
            pending={};invitePending={};deferred={};watch=nil;stop(context.PriorityBusy())
        end
        serial+=1;snapshot=data;display()
    end
    local function refresh(force)
        if not context.Active() or refreshing then return snapshot end
        local age=(inGuild(snapshot) or config.autoQuests or config.autoAcceptInvites) and 4 or 15
        if not force and context.Now()-requestAt<age then return snapshot end
        requestAt=context.Now();refreshing=true
        local before=serial
        local ok,data=pcall(context.Invoke,"GetGuildSnapshot")
        refreshing=false
        if ok and serial==before then accept(data)end
        return snapshot
    end
    context.Connect(context.Signal,function(action,data)if action=="GuildSnapshot"then accept(data)end end)
    tab:Button({Title="Refresh Guild",Desc="Requests the latest guild snapshot.",Callback=function()refresh(true)end})
    tab:Section({Title="Guild Items"})
    tab:Paragraph({Title="Guild Boxes & Eggs",Desc="Use Auto's box opener and Eggs' inventory hatcher."})
    local function step()
        if not context.Active()then stop(true);return end
        local data=refresh(false)
        if not data then return end
        local unlocked=data.Unlocked==true or context.Unlocked()
        if unlocked and context.Now()-lastAction>=0.8 then
            if inGuild(data) then
                for _,reward in ipairs(claimable(data))do
                    if not pending[reward.key] or context.Now()-pending[reward.key]>=15 then
                        pending[reward.key]=context.Now();lastAction=context.Now()
                        context.Fire("GuildClaimReward",reward.track,reward.index);break
                    end
                end
            elseif config.autoAcceptInvites and not inGuild(data) then
                for _,invite in ipairs(data.Invitations or {})do
                    local key=tostring(invite.GuildId)
                    if invite.GuildId and (tonumber(invite.ExpiresAt) or 0)>context.Time() and (not invitePending[key] or context.Now()-invitePending[key]>=15)then
                        invitePending[key]=context.Now();lastAction=context.Now()
                        context.Fire("GuildAcceptInvite",invite.GuildId);break
                    end
                end
            end
        end
        if not config.autoQuests or not inGuild(data) or not unlocked or context.PriorityBusy()then
            stop(context.PriorityBusy());watch=nil
            showWork(not config.autoQuests and "Automatic quest work is off." or context.PriorityBusy() and "Waiting for other quest automation." or "Waiting for guild quests.")
            return
        end
        local currentSeason=season(data)
        if currentSeason and currentSeason.Active==false then stop(false);showWork("This guild season has ended.");return end
        local work
        for _,quest in ipairs(quests(data))do
            local kind=quest.Task and quest.Task.Type
            local amount=progress(data,quest);local _,target=tier(quest,amount)
            if target and (kind=="Bubbles"or kind=="Hatch"or kind=="Sell") and context.Now()>=(deferred[quest.Id] or 0)then
                work={id=quest.Id,kind=kind,task=quest.Task,progress=amount,target=target};break
            end
        end
        if not work then stop(false);watch=nil;showWork("Supported quests complete; other tasks are manual/passive.");return end
        if not watch or watch.id~=work.id or watch.target~=work.target or watch.progress~=work.progress then
            watch={id=work.id,target=work.target,progress=work.progress,at=context.Now()}
        elseif context.Now()-watch.at>=60 then
            deferred[work.id]=context.Now()+30;watch=nil;stop(false);showWork("No progress; trying another quest shortly.");return
        end
        context.SetWorking(true)
        local _,message=context.QuestStep(work)
        showWork(message or (labels[work.kind].." | "..short(work.progress).." / "..short(work.target)))
    end
    context.Restore(function()stop(context.PriorityBusy())end)
    task.spawn(function()
        local nextDisplay=0
        while context.Active()do
            local ok,err=pcall(step)
            if not ok then stop(context.PriorityBusy());showWork("Guild data updating; retrying shortly.");warn("[@qtrzip] Guild: "..tostring(err))end
            if context.Now()>=nextDisplay then nextDisplay=context.Now()+2;pcall(display)end
            task.wait(config.autoQuests and 0.1 or 0.5)
        end
    end)
    return {Step=step,Refresh=refresh,Accept=accept,Claimable=claimable}
end

            end)()
            install({Window=Window,Settings=getgenv().HubSettings,Save=saveHubSettings,
                GuildUtil=optional(storage.Shared.Utils.Stats.GuildUtil),
                Active=function()return runtime.Active end,Now=os.clock,Time=os.time,
                Unlocked=function()return Players.LocalPlayer:GetAttribute("GuildUnlocked")==true end,
                Signal=event.OnClientEvent,Connect=runtime.Connect,
                Invoke=function(...)return remoteFunction:InvokeServer(...)end,
                Fire=function(...)event:FireServer(...)end,
                Restore=function(callback)table.insert(runtime.Restore,callback)end,
                PriorityBusy=bridge.PriorityBusy,SetWorking=bridge.SetWorking,QuestStep=bridge.QuestStep,
            })
        end)
        if not ok then WindUI:ModuleFailed("Guilds: "..tostring(err)) end
    end

    -- Site dashboard (dash.robloxarchive.com). Only these accounts report. No key is kept
    -- here (this file is public): the site files them under the dashboard of their larp
    -- connection key. The site shows them under its "bgsi" switch.
    do
        local ok, reason = pcall(function()
            local DASHBOARD_ACCOUNTS = {
                bgbroke1 = true, greenguyindisguise = true, godboyian3 = true, godboyian2 = true,
                saddxnisalt = true, saddxnisalt1 = true, ultrajacks0nplayzrbx = true, skybloxn4tion = true,
                ulttraowenstudiokitt = true, turboezrastreamsdev = true, showercurtainguy = true, zan3createsdragon = true,
            }
            local Players = game:GetService("Players")
            local storage = game:GetService("ReplicatedStorage")
            local player = Players.LocalPlayer
            if not DASHBOARD_ACCOUNTS[player.Name:lower()] then return end
            local send = http_request or request or (type(syn) == "table" and syn.request) or (type(http) == "table" and http.request)
            if type(send) ~= "function" then return end
            local HOSTS = {"https://dash.robloxarchive.com", "https://phantom.lathanscommunity.workers.dev"}
            local function dashboardKey()
                local function valid(value)
                    local key = tostring(value or ""):lower():match("^%s*(.-)%s*$")
                    return #key == 64 and key:match("^%x+$") and key or nil
                end
                local preset = valid(rawget(actualGlobals, "LarpliteKey"))
                if preset then return preset end
                local good, content = pcall(function()
                    return isfile("LarpLiteFleet_dashboard_key.txt") and readfile("LarpLiteFleet_dashboard_key.txt") or ""
                end)
                return good and valid(content) or nil
            end
            local function need(path)
                local good, value = pcall(function()
                    local node = storage
                    for part in path:gmatch("[^.]+") do node = node:WaitForChild(part, 5) end
                    return require(node)
                end)
                return good and value or nil
            end
            local LocalData = need("Client.Framework.Services.LocalData")
            local StatsUtil = need("Shared.Utils.Stats.StatsUtil")
            local ItemUtil = need("Shared.Utils.Stats.ItemUtil")
            local WorldUtil = need("Shared.Utils.WorldUtil")
            local Currency = need("Shared.Data.Currency")
            local function data()
                local good, value = pcall(function() return LocalData:Get() end)
                return good and type(value) == "table" and value or nil
            end

            -- Hatch rate from the profile's hatch counter; current egg from the hatch result.
            local samples, currentEgg, lastHatchAt = {}, "", 0
            local startedAt = os.clock()
            runtime.Connect(storage.Shared.Framework.Network.Remote.RemoteEvent.OnClientEvent, function(action, result)
                if (action == "HatchEgg" or action == "ExclusiveHatch") and type(result) == "table" then
                    local name = result.Name or result.EggName or result.Egg
                    if type(name) == "string" and name ~= "" then currentEgg = name end
                    lastHatchAt = os.clock()
                end
            end)
            local pendingHatches = {}
            private.DashboardHatch = function(entry)
                if #pendingHatches < 100 then table.insert(pendingHatches, entry) end
            end
            local function hatchCount(profile)
                return profile and type(profile.Stats) == "table" and tonumber(profile.Stats.Hatches) or nil
            end
            local function hatchRate(profile)
                local now, count = os.clock(), hatchCount(profile)
                if count then table.insert(samples, {now, count}) end
                while #samples > 2 and now - samples[1][1] > 60 do table.remove(samples, 1) end
                local first, last = samples[1], samples[#samples]
                if not first or last[1] - first[1] < 5 then return 0 end
                return math.max(0, math.floor((last[2] - first[2]) / (last[1] - first[1]) * 60 + 0.5))
            end
            local function luckPercent(profile)
                local good, multiplier = pcall(function()
                    local world = WorldUtil and WorldUtil:GetPlayerWorld(player) or "The Overworld"
                    return StatsUtil:GetLuckMultiplier(player, profile, world, true)
                end)
                return good and tonumber(multiplier) and math.max(0, (multiplier - 1) * 100) or 0
            end
            local function details(profile)
                local result = {leaderstats = {}, currencies = {}, debugStats = {}}
                local stats = player:FindFirstChild("leaderstats")
                for _, value in ipairs(stats and stats:GetChildren() or {}) do
                    if value:IsA("ValueBase") then result.leaderstats[value.Name] = tostring(value.Value) end
                end
                for name, info in pairs(type(Currency) == "table" and Currency or {}) do
                    local good, amount = pcall(ItemUtil.GetOwnedAmount, ItemUtil, profile, {Type = "Currency", Currency = name})
                    amount = good and tonumber(amount) or tonumber(profile[name])
                    if amount and amount ~= 0 then
                        table.insert(result.currencies, {key = tostring(name),
                            name = tostring(type(info) == "table" and info.Display or name), amount = tostring(amount)})
                    end
                end
                local gui = player:FindFirstChild("PlayerGui")
                local tags = gui and gui:FindFirstChild("ScreenGui")
                tags = tags and tags:FindFirstChild("_debug")
                tags = tags and tags:FindFirstChild("Tags")
                for _, tag in ipairs(tags and tags:GetChildren() or {}) do
                    local label = tag:FindFirstChild("Label")
                    if label and label:IsA("GuiObject") and label.Text then
                        local text = tostring(label.Text):gsub("<.->", ""):gsub("&nbsp;", " ")
                        if text ~= "" then table.insert(result.debugStats, {name = tag.Name, value = text, category = "Debug panel"}) end
                    end
                end
                for name, value in pairs(type(profile.Stats) == "table" and profile.Stats or {}) do
                    if type(value) == "number" then
                        table.insert(result.debugStats, {name = tostring(name), value = tostring(value), category = "Profile stats"})
                    end
                end
                return result
            end
            local function serverPlayers()
                local list = {}
                for _, other in ipairs(Players:GetPlayers()) do
                    local leaderstats = {}
                    local folder = other:FindFirstChild("leaderstats")
                    for _, value in ipairs(folder and folder:GetChildren() or {}) do
                        if value:IsA("ValueBase") then leaderstats[value.Name] = tostring(value.Value) end
                    end
                    table.insert(list, {userId = tostring(other.UserId), username = other.Name, displayName = other.DisplayName,
                        headshotUrl = ("https://www.roblox.com/headshot-thumbnail/image?userId=%s&width=150&height=150&format=png"):format(tostring(other.UserId)),
                        leaderstats = leaderstats})
                end
                return list
            end

            -- Leaderboards: the game streams every board's top 100 ("LeaderboardUpdate").
            -- Each heartbeat carries this account's ranks; every 5 minutes it also carries
            -- the board catalog (periods, reward tiers, rank cutoffs, #1, reset times).
            local addLeaderboards
            pcall(function()
                local remote = storage.Shared.Framework.Network.Remote.RemoteEvent
                local serde = need("Shared.Utils.LeaderboardSerde")
                local boardData = need("Shared.Data.Leaderboards")
                local constants = need("Shared.Constants")
                if not (serde and boardData and constants and ItemUtil) then return end
                local latest, catalogSentAt, requestedAt = nil, -math.huge, -math.huge
                runtime.Connect(remote.OnClientEvent, function(action, buffer)
                    if action ~= "LeaderboardUpdate" then return end
                    local good, decoded = pcall(serde.deserialize, buffer)
                    if good and type(decoded) == "table" then latest = decoded end
                end)
                local function request()
                    requestedAt = os.clock()
                    pcall(function() remote:FireServer("RequestLeaderboardData") end)
                end
                local function resetsAt(period, now)
                    local info = type(constants.LeaderboardPeriodIntervals) == "table" and constants.LeaderboardPeriodIntervals[period]
                    if type(info) ~= "table" or not tonumber(info.Interval) then return 0 end
                    local interval, offset = info.Interval, tonumber(info.Offset) or 0
                    return ((now + offset) // interval + 1) * interval - offset
                end
                local iconCache = {}
                local function iconFor(item)
                    local key = tostring(item.Type) .. "|" .. tostring(item.Name or item.Currency or "")
                    if iconCache[key] ~= nil then return iconCache[key] or nil end
                    local frame = Instance.new("Frame")
                    local label = Instance.new("ImageLabel")
                    label.Name = "Label"
                    label.Parent = frame
                    pcall(ItemUtil.UpdateIcon, ItemUtil, frame, item)
                    local found = false
                    for _, child in ipairs(frame:GetDescendants()) do
                        if child:IsA("ImageLabel") and child.Visible then
                            local id = tostring(child.Image or ""):match("(%d+)")
                            if id and id ~= "0" then found = id end
                        end
                    end
                    frame:Destroy()
                    iconCache[key] = found
                    return found or nil
                end
                local function reward(item)
                    local good, name = pcall(ItemUtil.GetName, ItemUtil, item)
                    local okAmount, amount = pcall(ItemUtil.GetAmount, ItemUtil, item)
                    return {
                        name = good and type(name) == "string" and name or tostring(item.Name or item.Type or "Reward"),
                        kind = tostring(item.Type or ""),
                        amount = okAmount and tonumber(amount) or tonumber(item.Amount) or 1,
                        icon = iconFor(item), shiny = item.Shiny == true, mythic = item.Mythic == true,
                    }
                end
                task.delay(8, request)
                addLeaderboards = function(payload)
                    if os.clock() - requestedAt > 240 then request() end
                    if type(latest) ~= "table" then return end
                    local ranks, catalog = {}, {}
                    local wantCatalog = os.clock() - catalogSentAt > 300
                    local now = workspace:GetServerTimeNow()
                    for id, periods in pairs(latest) do
                        local info = type(boardData.Data) == "table" and boardData.Data[id] or {}
                        local board = {id = tostring(id), name = tostring(info.DisplayName or info.Name or id), order = tonumber(info.Order) or 99, types = {}}
                        for period, entries in pairs(type(periods) == "table" and periods or {}) do
                            for rank, entry in ipairs(entries) do
                                if tonumber(entry.UserId) == player.UserId then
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
                                for _, tier in ipairs(type(info.Rewards) == "table" and info.Rewards[period] or {}) do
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

            local hostIndex, nextDetailsAt, interval = 1, 0, 10
            task.spawn(function()
                task.wait(5)
                while runtime.Active and actualGlobals._BGSI_TestHub == runtime do
                    local key = dashboardKey()
                    local profile = data() or {} -- Keep presence heartbeats alive while profile data loads.
                    if profile then
                        local rate = hatchRate(profile)
                        local hatching = os.clock() - lastHatchAt < 15 or rate > 0
                        local sentHatches = #pendingHatches
                        local payload = {
                            protocolVersion = 2, script = "bgsiscript", scriptVersion = runtime.ScriptVersion,
                            version = runtime.ScriptVersion, userId = tostring(player.UserId), accountId = tostring(player.UserId),
                            username = player.Name, displayName = player.DisplayName,
                            headshotUrl = ("https://www.roblox.com/headshot-thumbnail/image?userId=%s&width=150&height=150&format=png"):format(tostring(player.UserId)),
                            status = tostring(getgenv().ActivityStatus and getgenv().ActivityStatus.current or "Running"),
                            gameName = "Bubble Gum Simulator INFINITY", placeId = tostring(game.PlaceId), jobId = tostring(game.JobId),
                            isHatching = hatching, hatchRate = rate, luckPercent = luckPercent(profile),
                            currentEgg = hatching and currentEgg or "",
                            uptimeSeconds = math.floor(os.clock() - startedAt),
                            serverCapacity = Players.MaxPlayers, serverPlayers = serverPlayers(),
                            config = {
                                dashboardPetStorageUsed = (function()
                                    local good, used = pcall(StatsUtil.GetUsedPetStorage, StatsUtil, profile)
                                    return good and tonumber(used) or 0
                                end)(),
                                dashboardPetStorageCapacity = (function()
                                    local good, capacity = pcall(StatsUtil.GetMaxPetStorage, StatsUtil, profile)
                                    return good and tonumber(capacity) or 0
                                end)(),
                            },
                            hatches = sentHatches > 0 and {table.unpack(pendingHatches, 1, sentHatches)} or nil,
                        }
                        if os.clock() >= nextDetailsAt then
                            local good, built = pcall(details, profile)
                            if good then payload.playerDetails = built end
                        end
                        if addLeaderboards then pcall(addLeaderboards, payload) end
                        local encoded = HttpService:JSONEncode(payload)
                        for attempt = 1, #HOSTS do
                            local host = HOSTS[hostIndex]
                            local good, response = pcall(send, {
                                Url = host .. "/api/v1/heartbeat", Method = "POST",
                                Headers = key and {["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. key, ["X-Larplite-Protocol"] = "2"}
                                    or {["Content-Type"] = "application/json", ["X-Bgsiscript"] = "1", ["X-Larplite-Protocol"] = "2"},
                                Body = encoded,
                            })
                            local status = good and type(response) == "table" and tonumber(response.StatusCode or response.Status or response.status_code) or 0
                            if status >= 200 and status < 300 then
                                for _ = 1, sentHatches do table.remove(pendingHatches, 1) end
                                if payload.playerDetails then nextDetailsAt = os.clock() + 60 end
                                pcall(function()
                                    local body = HttpService:JSONDecode(tostring(response.Body or response.body or ""))
                                    interval = math.clamp(tonumber(body.heartbeatSeconds) or 10, 5, 60)
                                end)
                                break
                            elseif status == 401 or status == 403 then
                                interval = 120 -- wrong key or account not allowed; check rarely
                                break
                            end
                            hostIndex = hostIndex % #HOSTS + 1
                            interval = 30
                        end
                    end
                    task.wait(interval)
                end
            end)
        end)
        if not ok then warn("[Qtrzip] Dashboard: " .. tostring(reason)) end
    end

    -- Qtrzip Leader fleet. Accounts on this PC share state through workspace files: one small
    -- record per account, the Leader's settings with a tiny revision file beside them, and one
    -- teleport command file. The Leader is a pinned account or the one that started first; it
    -- keeps the role through hub reloads and server hops. Election and sync live in
    -- shared_src/fleet.lua; this part is the UI and the Roblox side.
    do
        local ok, reason = pcall(function()
            if type(readfile) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
                warn("[Qtrzip Fleet] Shared executor file access is required.")
                return
            end
            local player = game:GetService("Players").LocalPlayer
            local teleportService = game:GetService("TeleportService")
            local myId = tostring(player.UserId)
            local optionsFile, teleportFile = "QtrzipFleet_options_" .. myId .. ".json", "QtrzipFleet_teleport.json"
            local SOURCE_FILE = "QtrzipFleet_source.lua"
            local SKIP_KEYS = {fleet = true, updates = true}
            local function notify(message)
                pcall(function() WindUI:Notify({Title = "Leader", Content = message}) end)
                print("[Qtrzip Fleet] " .. message)
            end

            local function readJson(path)
                local good, value = pcall(function() return isfile(path) and HttpService:JSONDecode(readfile(path)) or nil end)
                return good and type(value) == "table" and value or nil
            end
            -- Survives hub reloads (getgenv), and server hops or rejoins (record file).
            local session = actualGlobals.QtrzipFleetSession
            if type(session) ~= "table" or session.jobId ~= game.JobId then
                local previous = readJson("QtrzipFleet_acct_" .. myId .. ".json")
                local startedAt = os.time()
                if previous and os.time() - (tonumber(previous.lastSeen) or 0) < 120 then
                    startedAt = tonumber(previous.startedAt) or startedAt
                end
                session = {jobId = game.JobId, startedAt = startedAt, appliedRev = tonumber(previous and previous.appliedRev) or 0}
                actualGlobals.QtrzipFleetSession = session
            end
            local options = readJson(optionsFile) or {}
            options.follow = options.follow ~= false
            options.autoPush = options.autoPush ~= false
            local stopped, applying, busySince = false, false, nil
            local lastTeleport, selected
            local statusRow, handoverDropdown, leaderTab

            -- The hub source for a reload: one account downloads it, the rest read the copy.
            local function hubSource() return private.HubSource(SOURCE_FILE) end

            local fleet = (function()
-- Fleet election and settings sync over shared workspace files. No Roblox calls: everything
-- comes in through ctx, so several accounts can be simulated in one test.
return function(ctx)
    local PREFIX="QtrzipFleet_"
    local ONLINE=25       -- seconds without an update before an account shows as offline
    local GRACE=120       -- a hopping or rejoining account keeps its place this long
    local STOP_GRACE=30   -- a hub reload marks the account stopped for a moment
    local me=tostring(ctx.MyId)
    local session=ctx.Session
    local F={Role="solo",LeaderId=nil,Roster={}}
    local known,records={[me]=true},{}
    local files={registry=PREFIX.."registry.json",pin=PREFIX.."pin.json",settings=PREFIX.."settings.json",
        rev=PREFIX.."rev.json",account=PREFIX.."acct_"..me..".json"}
    F.Files=files

    function F.Read(path)
        local ok,value=pcall(function() local text=ctx.Read(path);return text and ctx.Decode(text) end)
        return ok and type(value)=="table" and value or nil
    end
    function F.Write(path,value) return (pcall(function() ctx.Write(path,ctx.Encode(value)) end)) end

    -- Same settings give the same signature on every account: keys sorted, empty tables ignored
    -- (tabs create those as they load).
    local function canonical(value)
        if type(value)~="table" then return ctx.Encode(value) end
        local keys,parts={},{}
        for key in pairs(value) do table.insert(keys,key) end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        for _,key in ipairs(keys) do
            local text=canonical(value[key])
            if text~="{}" then table.insert(parts,tostring(key).."="..text) end
        end
        return "{"..table.concat(parts,",").."}"
    end
    F.Canonical=canonical

    function F.WriteRecord(stopped)
        local record={id=me,name=ctx.Name,jobId=ctx.JobId,placeId=ctx.PlaceId,startedAt=session.startedAt,
            lastSeen=ctx.Time(),role=F.Role,follow=ctx.Follow(),appliedRev=session.appliedRev,version=ctx.Version,stopped=stopped or nil}
        records[me]=record
        F.Write(files.account,record)
    end
    function F.RefreshIds()
        local registry=F.Read(files.registry)
        local listed={}
        for _,id in ipairs(registry and registry.ids or {}) do listed[tostring(id)]=true;known[tostring(id)]=true end
        for _,path in ipairs(ctx.List() or {}) do
            local id=tostring(path):match("QtrzipFleet_acct_(%d+)%.json$")
            if id then known[id]=true end
        end
        local missing=false
        for id in pairs(known) do if not listed[id] then missing=true end end
        -- Only written when it lacks someone; everyone rewriting it was a constant collision.
        if missing then
            local ids={}
            for id in pairs(known) do table.insert(ids,id) end
            table.sort(ids)
            F.Write(files.registry,{ids=ids})
        end
    end
    local function refresh(id)
        if id==me then return end
        -- A read that lands in the middle of a write fails: keep the last good record, which
        -- goes stale by itself if the account is really gone.
        local fresh=F.Read(PREFIX.."acct_"..id..".json")
        if fresh then records[id]=fresh end
    end
    local function age(record) return ctx.Time()-(tonumber(record.lastSeen) or 0) end
    local function eligible(record) return record~=nil and age(record)<=(record.stopped and STOP_GRACE or GRACE) end

    local pin,rosterKey,roleAt=nil,"",ctx.Clock()
    -- full: read every record. Otherwise only the Leader's, which is all an alt needs.
    function F.Refresh(full)
        local good=F.Read(files.pin)
        if good then pin=good end
        if not full and F.LeaderId then
            refresh(F.LeaderId)
            if pin and known[tostring(pin.id)] then refresh(tostring(pin.id)) end
            full=not eligible(records[F.LeaderId])
        end
        if full then for id in pairs(known) do refresh(id) end end
        local able,roster={},{}
        for id in pairs(known) do
            local record=records[id]
            if eligible(record) then
                local entry={id=id,name=tostring(record.name or id),startedAt=tonumber(record.startedAt) or 0,follow=record.follow~=false}
                table.insert(able,entry)
                if not record.stopped and (id==me or age(record)<=ONLINE+(full and 0 or 60)) then table.insert(roster,entry) end
            end
        end
        local function order(a,b)
            if a.startedAt~=b.startedAt then return a.startedAt<b.startedAt end
            return tonumber(a.id)<tonumber(b.id)
        end
        table.sort(able,order);table.sort(roster,order)
        local leader
        if #able>=2 then
            for _,entry in ipairs(able) do if pin and tostring(pin.id)==entry.id then leader=entry.id end end
            leader=leader or able[1].id
        end
        F.LeaderId,F.Roster=leader,roster
        local role=not leader and "solo" or leader==me and "master" or "alt"
        if role~=F.Role then
            F.Role=role;roleAt=ctx.Clock()
            F.WriteRecord()
            ctx.RoleChanged(role)
        end
        local parts={leader or "-"}
        for _,entry in ipairs(roster) do table.insert(parts,entry.id..(entry.follow and "+" or "-")) end
        local key=table.concat(parts,",")
        local changed=key~=rosterKey
        rosterKey=key
        return changed
    end

    -- Leader: publish once the settings have been still for 4 s, so a burst of changes is one reload.
    local pushed,pending,pendingAt=nil,nil,0
    function F.Push(force)
        if F.Role~="master" then return false end
        if not force and ctx.Clock()-roleAt<10 then return false end
        local config=ctx.Settings()
        if not config then return false end
        local signature=canonical(config)
        if not force then
            if signature==pushed then return false end
            if signature~=pending then pending,pendingAt=signature,ctx.Clock();return false end
            if ctx.Clock()-pendingAt<4 then return false end
        end
        local previous=F.Read(files.settings)
        if not force and previous and previous.signature==signature and tostring(previous.from)==me then pushed=signature;return false end
        local rev=math.max(ctx.Time()*1000,(tonumber(previous and previous.rev) or 0)+1,(tonumber(session.appliedRev) or 0)+1)
        if not F.Write(files.settings,{rev=rev,from=me,at=ctx.Time(),signature=signature,config=config}) then return false end
        F.Write(files.rev,{rev=rev,from=me})
        pushed=signature
        session.appliedRev=rev
        F.WriteRecord()
        return true
    end

    -- Alt: one small file says whether there is anything new. Reloads are spread out and at
    -- least 30 s apart, and jump straight to the newest settings.
    local dueRev,dueAt
    local function done(rev) session.appliedRev=rev;dueRev=nil;F.WriteRecord() end
    function F.Pull()
        if F.Role~="alt" or not ctx.Follow() then dueRev=nil;return false end
        local head=F.Read(files.rev)
        local rev=head and tonumber(head.rev) or 0
        if tostring(head and head.from)~=F.LeaderId or rev<=session.appliedRev then return false end
        if not dueRev then
            local count=0
            for _ in pairs(known) do count+=1 end
            dueAt=math.max(ctx.Clock()+ctx.Random()*math.min(30,count*0.5),(session.reloadedAt or -math.huge)+30)
        end
        dueRev=rev
        if ctx.Clock()<dueAt or ctx.Busy() then return false end
        local payload=F.Read(files.settings)
        if not payload or type(payload.config)~="table" or tostring(payload.from)~=F.LeaderId or (tonumber(payload.rev) or 0)<rev then return false end
        rev=tonumber(payload.rev)
        if canonical(ctx.Settings() or {})==canonical(payload.config) then done(rev);return false end
        local start=ctx.Prepare(payload.config)
        if not start then dueAt=ctx.Clock()+30;return false end
        session.reloadedAt=ctx.Clock()
        done(rev)
        start()
        return true
    end

    -- One pass; the caller runs it about once a second.
    local at={record=-math.huge,ids=-math.huge,leader=-math.huge,full=-math.huge,sync=-math.huge}
    local function due(name,seconds)
        if ctx.Clock()-at[name]<seconds then return false end
        at[name]=ctx.Clock();return true
    end
    function F.Step()
        local alt=F.Role=="alt"
        if due("record",5) then F.WriteRecord() end
        if due("ids",alt and 60 or 15) then F.RefreshIds() end
        local changed=false
        if due("full",alt and 45 or 5) then at.leader=ctx.Clock();changed=F.Refresh(true)
        elseif alt and due("leader",4) then changed=F.Refresh(false) end
        if due("sync",2) then
            if F.Role=="master" and ctx.AutoPush() then F.Push(false) else F.Pull() end
        end
        return changed
    end
    return F
end
            end)()({
                MyId = myId, Name = player.Name, JobId = game.JobId, PlaceId = game.PlaceId, Version = runtime.ScriptVersion,
                Session = session, Time = os.time, Clock = os.clock, Random = math.random,
                Encode = function(value) return HttpService:JSONEncode(value) end,
                Decode = function(text) return HttpService:JSONDecode(text) end,
                Read = function(path) return isfile(path) and readfile(path) or nil end,
                Write = function(path, text) writefile(path, text) end,
                List = function()
                    if type(listfiles) ~= "function" then return nil end
                    local good, list = pcall(listfiles, "")
                    if not good or type(list) ~= "table" or #list == 0 then good, list = pcall(listfiles, ".") end
                    return good and type(list) == "table" and list or nil
                end,
                Follow = function() return options.follow and not private.SafeMode end,
                AutoPush = function() return options.autoPush end,
                Settings = function()
                    -- In Safe Mode nothing is sent: it only pauses this account.
                    if type(private.HubSettings) ~= "table" or private.SafeMode then return nil end
                    local copy = {}
                    for key, value in pairs(private.HubSettings) do
                        if not SKIP_KEYS[key] then copy[key] = value end
                    end
                    return copy
                end,
                Busy = function()
                    if runtime.UpdateQueued then return true end
                    if not (runtime.HasPendingWebhooks and runtime.HasPendingWebhooks()) then busySince = nil; return false end
                    busySince = busySince or os.clock()
                    return os.clock() - busySince < 30
                end,
                RoleChanged = function(role)
                    notify(role == "master" and "This account is now the Leader." or
                        role == "solo" and "Waiting for another account." or "Following the Leader.")
                end,
                -- Toggle callbacks hold their own settings tables, so a reload is how every
                -- setting takes effect. The settings are handed over directly: all accounts share
                -- qtrzip_settings.json, and another one may have just saved over it.
                Prepare = function(config)
                    local chunk = hubSource()
                    if not chunk then
                        warn("[Qtrzip Fleet] Couldn't load the hub to apply the Leader's settings; trying again soon.")
                        return nil
                    end
                    local nextSettings = {}
                    for key, value in pairs(config) do nextSettings[key] = value end
                    for key in pairs(SKIP_KEYS) do nextSettings[key] = private.HubSettings and private.HubSettings[key] end
                    return function()
                        applying = true
                        notify("Applying the Leader's settings.")
                        -- The original scheduler: unloading cancels the hub's own threads.
                        realTask.defer(function()
                            if not runtime.Active then return end
                            runtime.Unload()
                            pcall(function() writefile("qtrzip_settings.json", HttpService:JSONEncode(nextSettings)) end)
                            actualGlobals._BGSI_UpdateSettings = {revision = runtime.Revision, settings = nextSettings}
                            local okReload, errReload = pcall(chunk)
                            actualGlobals._BGSI_UpdateSettings = nil
                            if not okReload then warn("[Qtrzip Fleet] Reload failed: " .. tostring(errReload)) end
                        end)
                    end
                end,
            })

            local function updateStatus()
                if statusRow and statusRow.SetDesc then
                    local lines, leaderName = {}, "None"
                    for _, entry in ipairs(fleet.Roster) do
                        if entry.id == fleet.LeaderId then leaderName = entry.name end
                        if #lines < 40 then
                            table.insert(lines, entry.name .. (entry.id == fleet.LeaderId and " [Leader]" or " [Alt]")
                                .. (entry.id == myId and " (you)" or "")
                                .. (entry.id ~= fleet.LeaderId and (entry.follow and " | following" or " | independent") or ""))
                        end
                    end
                    if #fleet.Roster > #lines then table.insert(lines, "+" .. (#fleet.Roster - #lines) .. " more") end
                    statusRow:SetDesc("Role: " .. (fleet.Role == "master" and "Leader" or fleet.Role == "alt" and "Alt" or "Solo")
                        .. " | Leader: " .. leaderName .. " | Online: " .. #fleet.Roster .. "\n" .. table.concat(lines, "\n"))
                end
                if handoverDropdown then
                    local names = {"Select account"}
                    for _, entry in ipairs(fleet.Roster) do
                        if entry.id ~= myId then table.insert(names, entry.name) end
                    end
                    pcall(function() handoverDropdown:Refresh(names) end)
                end
            end

            local function teleportToLeader()
                if fleet.Role ~= "master" then return end
                local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                if not root then notify("Character is not ready.") return end
                local targets = {}
                for _, entry in ipairs(fleet.Roster) do
                    if entry.id ~= myId then table.insert(targets, entry.id) end
                end
                if #targets == 0 then notify("No other online accounts.") return end
                local command = {
                    id = myId .. "-" .. os.time() .. "-" .. math.random(1000, 9999),
                    from = myId, issuedAt = os.time(), placeId = game.PlaceId, jobId = game.JobId,
                    cframe = {root.CFrame:GetComponents()}, targets = targets,
                }
                if fleet.Write(teleportFile, command) then notify("Teleport sent to " .. #targets .. " account(s).") end
            end
            local function pullTeleport()
                if fleet.Role ~= "alt" then return end
                local command = fleet.Read(teleportFile)
                if not command or tostring(command.from or "") ~= fleet.LeaderId
                    or math.abs(os.time() - (tonumber(command.issuedAt) or 0)) > 180 then return end
                local id = tostring(command.id or "")
                if id == "" or id == lastTeleport or id == actualGlobals.QtrzipFleetLastTeleport then return end
                if not table.find(command.targets or {}, myId) then return end
                local values = command.cframe
                if type(values) ~= "table" or #values ~= 12 then return end
                for i = 1, 12 do
                    local n = tonumber(values[i])
                    if not n or n ~= n or math.abs(n) > 1e8 then return end
                    values[i] = n
                end
                local placeId, jobId = tonumber(command.placeId), tostring(command.jobId or "")
                if not placeId or jobId == "" then return end
                lastTeleport = id
                actualGlobals.QtrzipFleetLastTeleport = id
                if game.PlaceId == placeId and game.JobId == jobId then
                    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                    if root then root.CFrame = CFrame.new(table.unpack(values)) end
                    return
                end
                local queue = queue_on_teleport or queueonteleport or (type(syn) == "table" and syn.queue_on_teleport)
                if type(queue) == "function" then
                    local numbers = {}
                    for _, n in ipairs(values) do table.insert(numbers, string.format("%.17g", n)) end
                    pcall(queue, string.format([[
task.spawn(function()
    if not game:IsLoaded() then game.Loaded:Wait() end
    local p = game:GetService("Players").LocalPlayer
    local root = (p.Character or p.CharacterAdded:Wait()):WaitForChild("HumanoidRootPart", 30)
    if root then root.CFrame = CFrame.new(%s) end
    loadstring(game:HttpGet("https://raw.githubusercontent.com/nf4z/larp/main/bgsiscript"))()
end)
]], table.concat(numbers, ",")))
                end
                local okTeleport, err = pcall(function() teleportService:TeleportToPlaceInstance(placeId, jobId, player) end)
                if not okTeleport then
                    lastTeleport, actualGlobals.QtrzipFleetLastTeleport = nil, nil
                    warn("[Qtrzip Fleet] Teleport failed: " .. tostring(err))
                end
            end

            local function buildLeaderTab()
                if leaderTab or fleet.Role ~= "master" then return end
                leaderTab = Window:Tab({Title = "Leader", Icon = "crown"})
                leaderTab:Section({Title = "Accounts"})
                statusRow = leaderTab:Paragraph({Title = "Accounts online", Desc = ""})
                leaderTab:Section({Title = "Settings"})
                leaderTab:Toggle({
                    Title = "Live sync", Desc = "Send settings to online alts whenever they change.",
                    Value = options.autoPush,
                    Callback = function(value)
                        options.autoPush = value == true
                        fleet.Write(optionsFile, options)
                        if options.autoPush then fleet.Push(true) end
                    end,
                })
                leaderTab:Button({Title = "Sync now", Desc = "Send all current settings to the alts.",
                    Callback = function() if fleet.Push(true) then notify("Settings sent.") end end})
                leaderTab:Section({Title = "Movement"})
                leaderTab:Button({Title = "Teleport Accounts to Me", Desc = "Move online alts to your server and position.",
                    Callback = teleportToLeader})
                leaderTab:Section({Title = "Handover"})
                handoverDropdown = leaderTab:Dropdown({Title = "Account", Values = {"Select account"}, Value = "Select account",
                    Callback = function(value) selected = value end})
                leaderTab:Button({Title = "Hand over", Callback = function()
                    if fleet.Role ~= "master" then return end
                    for _, entry in ipairs(fleet.Roster) do
                        if entry.name == selected and entry.id ~= myId then
                            if fleet.Write(fleet.Files.pin, {id = entry.id}) then notify("Leadership handed to " .. entry.name) end
                            return
                        end
                    end
                    notify("Select an online account.")
                end})
                updateStatus()
            end

            local followerTab = Window:Tab({Title = "Fleet", Icon = "users"})
            followerTab:Section({Title = "Account synchronization"})
            followerTab:Toggle({
                Title = "Follow Leader", Desc = "Use the Leader's settings (the hub reloads once per change).",
                Value = options.follow,
                Callback = function(value)
                    options.follow = value == true
                    fleet.Write(optionsFile, options)
                    fleet.WriteRecord()
                end,
            })
            followerTab:Paragraph({Title = "Leadership",
                Desc = "With two or more accounts online, the account that started first is the Leader (or the one handed over to). The Leader tab appears there."})

            local function cleanup()
                if stopped then return end
                stopped = true
                -- Marked stopped, but the role is held for 30 s in case the hub is only reloading.
                if not applying then fleet.WriteRecord(true) end
            end
            table.insert(runtime.Restore, cleanup)

            fleet.WriteRecord()
            task.spawn(function()
                local lastTeleportCheck, reported = 0, nil
                while runtime.Active and not stopped and actualGlobals._BGSI_TestHub == runtime do
                    local good, changed = pcall(fleet.Step)
                    if not good and changed ~= reported then reported = changed; warn("[Qtrzip Fleet] " .. tostring(changed)) end
                    local hadTab = leaderTab
                    pcall(buildLeaderTab)
                    if good and changed and hadTab then pcall(updateStatus) end
                    if fleet.Role == "alt" and os.clock() - lastTeleportCheck >= 2 then
                        lastTeleportCheck = os.clock()
                        pcall(pullTeleport)
                    end
                    task.wait(1)
                end
                cleanup()
            end)
        end)
        if not ok then WindUI:ModuleFailed("Leader: " .. tostring(reason)) end
    end

    print("[Hub] All repository modules initialized.")
end)

end
local ok, err = pcall(start)
runtime.Starting = false
runtime.UI = rawget(private, "WindUI")
if not ok then
    if runtime.UI then
        if type(runtime.UI.Destroy) == "function" then runtime.UI:Destroy()
        elseif runtime.UI.ScreenGui then
            runtime.UI.ScreenGui:Destroy()
            if runtime.UI.PickerGui then runtime.UI.PickerGui:Destroy() end
        end
    end
    runtime.Unload()
    error("[TestHub] Startup failed: " .. tostring(err), 0)
end
return runtime.UI and runtime.UI.Window
