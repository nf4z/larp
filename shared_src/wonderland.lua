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
    -- When the egg costs Holiday Bells and there are fewer than START full hatches left, farms
    -- until ctx.Target() (10B by default) is reached.
    local START=10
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
    function W.Refill(egg,enabled)
        local price=W.Price(egg)
        if not price then W.Stop();ctx.Say("Bell farming is idle: "..tostring(egg).." doesn't cost Holiday Bells.");return end
        local target=math.max(price,ctx.Target and tonumber(ctx.Target()) or 10e9)
        local start=math.min(price*START,target)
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
