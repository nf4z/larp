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
