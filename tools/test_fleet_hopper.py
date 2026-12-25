"""Simulate a fleet on one shared folder (with torn reads) and the luck-egg server hopper."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
fleet=(ROOT/'shared_src/fleet.lua').read_text(encoding='utf-8')
hopper=(ROOT/'shared_src/egg-hopper.lua').read_text(encoding='utf-8')
lua='local makeFleet=(function()\n'+fleet+'\nend)()\nlocal makeHopper=(function()\n'+hopper+'\nend)()\n'+r'''
local function copy(v)if type(v)~="table"then return v end local r={}for k,x in v do r[k]=copy(x)end return r end
math.randomseed(7)
local now,fs,reads,torn=1000000,{},0,0.05
local accounts={}
local function boot(a,keep)
 local prev=fs["QtrzipFleet_acct_"..a.id..".json"]
 if not keep then a.session={startedAt=(prev and now-prev.lastSeen<120)and prev.startedAt or now,appliedRev=prev and prev.appliedRev or 0}end
 a.up=true
 a.f=makeFleet({MyId=a.id,Name="acc"..a.id,JobId="j",PlaceId=1,Version="v",Session=a.session,Time=function()return math.floor(now)end,Clock=function()return now end,
  Random=math.random,Encode=function(v)return type(v)=="table"and v or tostring(v)end,Decode=function(v)return v end,
  Read=function(p)reads+=1;if fs[p]and math.random()<torn then error("torn")end return copy(fs[p])end,
  Write=function(p,v)fs[p]=copy(v)end,List=function()local r={}for p in fs do table.insert(r,p)end return r end,
  Follow=function()return true end,AutoPush=function()return true end,Settings=function()return copy(a.settings)end,Busy=function()return false end,
  RoleChanged=function(r)a.roles+=1 end,
  Prepare=function(c)return function()a.reloads+=1;a.settings=copy(c);a.f.WriteRecord(true);a.down=now+4;a.up=false;a.keep=true end end})
end
local function run(seconds)
 for _=1,seconds do now+=1
  for _,a in accounts do
   if not a.up and a.down and now>=a.down then a.down=nil;boot(a,a.keep);a.keep=false end
   if a.up then a.f.Step()end
  end
 end
end
for i=1,40 do accounts[i]={id=tostring(100+i),settings={eggs={egg="Own"..i}},reloads=0,roles=0};boot(accounts[i]);run(1)end
run(180)
local function leaders()local n,who=0,nil for _,a in accounts do if a.up and a.f.Role=="master"then n+=1;who=a end end return n,who end
local n,leader=leaders();assert(n==1 and leader==accounts[1],"First account leads")
for i,a in accounts do assert(a.settings.eggs.egg=="Own1",i);assert(a.reloads<=1,"One reload each, got "..a.reloads)end
-- quiet for an hour with torn reads: nobody changes role or reloads
local before={}for i,a in accounts do before[i]={a.reloads,a.roles}end
reads=0;run(3600)
for i,a in accounts do assert(a.reloads==before[i][1]and a.roles==before[i][2],"Idle fleet must stay quiet")end
local perSecond=reads/3600
assert(perSecond<100,perSecond)
-- a burst of changes is one reload, and everyone ends on the last value
for v=1,10 do leader.settings.eggs.egg="Burst"..v;run(1)end
leader.settings.tab={};run(120)
for i,a in accounts do assert(a.settings.eggs.egg=="Burst10");assert(a.reloads<=before[i][1]+1)end
-- the Leader hops servers for 60 s: still Leader, no reloads
local r=0 for _,a in accounts do r+=a.reloads end
leader.up=false;run(60);boot(leader);run(120)
local r2=0 for _,a in accounts do r2+=a.reloads end
n,leader=leaders();assert(n==1 and leader==accounts[1]and r2==r,"A hop keeps the role")
-- the Leader is really gone: the next account takes over
leader.up=false;run(240);n,leader=leaders();assert(n==1 and leader==accounts[2])
fs["QtrzipFleet_pin.json"]={id="110"};run(100);n,leader=leaders();assert(n==1 and leader.id=="110","Handover")
print(string.format("Fleet: 40 accounts, torn reads, idle hour, bursts, hop, takeover, handover (%.0f reads/s total, was ~860): PASS",perSecond))

-- hopper
local function hop()
 local h={clock=0,joined={},egg=nil,on=true,pages={{data={{id="me",playing=1,maxPlayers=12},{id="a",playing=5,maxPlayers=12},{id="full",playing=12,maxPlayers=12}},nextPageCursor="2"},{data={{id="b",playing=3,maxPlayers=12}}}}}
 h.api=makeHopper({JobId="me",Clock=function()return h.clock end,Time=function()return 5000+h.clock end,Random=function()return 0 end,Enabled=function()return h.on end,
  Egg=function()return h.egg end,Ready=function()return true end,Busy=function()return h.busy end,Load=function()return h.saved end,Save=function(v)h.saved=v end,Say=function(t)h.text=t end,
  Page=function(c)if h.fail then error("429")end return h.pages[c and 2 or 1]end,Join=function(id)table.insert(h.joined,id or"any")end})
 function h.go(n)for _=1,n do h.clock+=1;h.api.Step()end end
 return h
end
local h=hop();h.go(11);assert(#h.joined==0,"Waits for the egg to load first");h.go(2);assert(h.joined[1]=="a");h.go(20);assert(#h.joined==1)
h.api.Failed();h.go(6);assert(h.joined[2]=="b","Full server: try another");h.api.Failed();h.go(40);assert(#h.joined>=3 and h.joined[3]=="a","All checked: start over")
h=hop();h.saved=nil;h.egg="Admin Egg";h.go(300);assert(#h.joined==0);h.egg=nil;h.go(5);assert(#h.joined==0);h.go(10);assert(#h.joined==1,"Hops on once the egg is gone")
h=hop();h.on=false;h.go(100);assert(#h.joined==0)
h=hop();h.busy=true;h.go(50);assert(#h.joined==0);h.busy=false;h.go(1);assert(#h.joined==1)
h=hop();h.fail=true;h.go(100);assert(h.joined[1]=="any","No server list: plain rejoin")
print("Luck egg hopper: wait, visited servers, refused teleports, stay on egg, resume, list outage: PASS")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/'t.lua';p.write_text(lua,encoding='utf-8')
    r=subprocess.run([str(ROOT/'.tools/luau/luau.exe'),str(p)],capture_output=True,text=True)
    assert r.returncode==0,r.stdout+r.stderr
    print(r.stdout.strip())
text=(ROOT/'bgsiscript').read_text(encoding='utf-8')
assert fleet.strip() in text and hopper.strip() in text
print('bgsiscript embeds the same fleet and hopper: PASS')
