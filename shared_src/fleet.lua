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
