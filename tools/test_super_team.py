"""Run bgsiscript's Super Legendary auto equip against a mock pet team."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'bgsiscript').read_text(encoding='utf-8')
a=s.index('    -- Super Legendaries: keeps the picked ones');code=s[a:s.index('    -- Rebirth combos: every rebirth machine',a)]
lua=r'''
local function boot(o)
 local job,clock,sent,out=nil,0,{},{controls={}}
 local os={clock=function()return clock end}
 local task={spawn=function(f)job=coroutine.create(f)end,wait=function(t)clock+=t or 0.03;coroutine.yield()end}
 local data={Pets=o.pets,Teams=o.teams,TeamEquipped=1}
 local function find(id)for _,p in data.Pets do if p.Id==id then return p end end end
 local function team()return data.Teams[data.TeamEquipped].Pets end
 local function supers()local n=0;for _,id in team()do if find(id).Super then n+=1 end end return n end
 local limit=o.limit or 3
 local mods={
  LocalData={Get=function()return data end},
  StatsUtil={GetMaxSupersEquipped=function()return limit end,GetMaxPetsEquipped=function()return o.room or 5 end},
  Enchants={["super-luck"]={IsSuperOnly=true,DisplayName="Luck Boost"},["super-luck-plus"]={IsSuperOnly=true,DisplayName="Luck Boost+"},
   ["super-speed"]={IsSuperOnly=true,DisplayName="Hatch Blessing"},["super-xl"]={IsSuperOnly=true,DisplayName="XL Luck"},looter={DisplayName="Looter"}},
  Pets={Cat={Rarity="Legendary"},Dog={Rarity="Legendary"},Weak={Rarity="Common"},Good={Rarity="Secret"},Top={Rarity="Secret",Infinity=true}}}
 local function node(name)return setmetatable({},{__index=function(_,k)return mods[k]or node(k)end})end
 local require=function(m)return m end
 local remote={FireServer=function(_,action,id)table.insert(sent,action.." "..id);if o.deaf then return end
  local t=team()
  if action=="EquipPet"then assert(#t<(o.room or 5),"team full");assert(not find(id).Super or supers()<limit,"super limit")
   local n=0;for _,v in t do if v==id then n+=1 end end;assert(n<(find(id).Amount or 1),"no copy left");table.insert(t,id)
  else table.remove(t,assert(table.find(t,id)))end;if o.after then o.after(data,action,id)end end}
 mods.RemoteEvent=remote
 local game={GetService=function()return node("RS")end}
 local runtime={Active=true};local hub=o.hub or{};local getgenv=function()return{HubSettings=hub}end
 local saveHubSettings=function()out.saves=(out.saves or 0)+1 end
 local private={Wonderland={Refilling=function()return o.refilling==true end}}
 local tab={Section=function()end,Button=function()end,Dropdown=function(_,t)out.controls[t.Title]=t;return{Refresh=function()end}end,Toggle=function(_,t)out.controls[t.Title]=t end,
  Paragraph=function(_,t)return{SetDesc=function(_,d)out.status=d end}end}
 local Window={Tab=function()return tab end};local WindUI={ModuleFailed=function(_,e)error(e)end}
'''+code+r'''
 out.run=function(n)for _=1,n or 60 do assert(coroutine.resume(job))end end
 out.sent,out.data,out.hub,out.opt=sent,data,hub,o
 out.team=function()local t=table.clone(team());table.sort(t);return table.concat(t,",")end
 return out
end
local function S(id,name,ench,more)local e={};for _,x in ench do table.insert(e,{Id=x,Level=1})end;local p={Id=id,Name=name,Super=true,Enchants=e};for k,v in more or{}do p[k]=v end;return p end
local function N(id,name)return{Id=id,Name=name}end
local function pets()return{S("a","Cat",{"super-luck"}),S("b","Cat",{"super-luck-plus"}),S("c","Dog",{"super-speed"}),S("d","Dog",{"super-xl"}),N("w","Weak"),N("g","Good"),N("g2","Good")}end
local function on(...)return{superTeam={auto=true,picks={...}}}end
-- a full team: other Supers leave first, then the weakest normal pet; + version preferred
local h=boot{pets=pets(),teams={{Name="A",Pets={"d","a","w","g","g2"}}},hub=on("Luck Boost","Hatch Blessing","None")}
h.run();assert(h.team()=="a,b,c,g,g2"or h.team()=="b,c,d,g,g2"or h.team()=="a,b,c,d,g",h.team())
assert(string.find(h.team(),"b")and string.find(h.team(),"c")and not string.find(h.team(),"w"),h.team())
local n=#h.sent;h.run(200);assert(#h.sent==n,"kept changing")
-- at the Super limit only a Super is swapped; the normal pets stay
h=boot{pets=pets(),teams={{Name="A",Pets={"d","a","w"}}},limit=2,hub=on("Luck Boost+","Hatch Blessing","XL Luck")}
h.run();assert(h.team()=="b,c,w",h.team())
-- the third pick is a backup when the first isn't owned
h=boot{pets={S("d","Dog",{"super-xl"}),S("c","Dog",{"super-speed"})},teams={{Name="A",Pets={}}},limit=1,hub=on("Luck Boost","XL Luck","Hatch Blessing")}
h.run();assert(h.team()=="d"and h.status:find("Not owned: Luck Boost"),h.team())
-- stacks, the same pick twice, picking by pet, and Any leaving other picks' pets alone
h=boot{pets={S("a","Cat",{"super-luck"},{Amount=2}),S("c","Dog",{"super-speed"})},teams={{Name="A",Pets={"a"}}},hub=on("Luck Boost","Luck Boost","Pet: Dog")}
h.run();assert(h.team()=="a,a,c",h.team())
h=boot{pets=pets(),teams={{Name="A",Pets={}}},limit=2,hub=on("Any Super Legendary","XL Luck")};h.run();assert(#h.data.Teams[1].Pets==2 and h.team():find("d"),h.team())
-- a full team loses the Secret, not the Infinity
h=boot{pets={S("a","Cat",{"super-luck"}),N("t","Top"),N("z","Good")},teams={{Name="A",Pets={"t","z"}}},room=2,hub=on("Luck Boost")};h.run();assert(h.team()=="a,t",h.team())
-- off, no picks, Bell farming: nothing is touched; turning it on works at once
h=boot{pets=pets(),teams={{Name="A",Pets={"w"}}},hub={}};h.run();assert(#h.sent==0)
h.controls["Auto Equip Super Legendaries"].Callback(true);h.run();assert(#h.sent==0)
h.controls["Super Pick 1"].Callback("Hatch Blessing");h.run();assert(h.team()=="c,w"and h.saves==2 and h.hub.superTeam.picks[1]=="Hatch Blessing")
h=boot{pets=pets(),teams={{Name="Holiday Bells",Pets={"w"}}},hub=on("Luck Boost")};h.run();assert(#h.sent==0)
h=boot{pets=pets(),teams={{Name="A",Pets={"w"}}},hub=on("Luck Boost"),refilling=true};h.hub.christmas={bellRefill=true};h.run();assert(#h.sent==0)
h.hub.christmas.bellRefill=false;h.run();assert(h.team()=="b,w")
-- team switched halfway: stops there, never edits the other team
h=boot{pets=pets(),teams={{Name="A",Pets={"d","a"}},{Name="Holiday Bells",Pets={"g"}}},limit=2,hub=on("Luck Boost","Hatch Blessing"),after=function(d)d.TeamEquipped=2 end}
h.run();assert(#h.sent==1 and h.team()=="g")
-- a server that ignores us isn't spammed
h=boot{pets=pets(),teams={{Name="A",Pets={}}},hub=on("Luck Boost"),deaf=true};h.run(300);assert(#h.sent>=1 and #h.sent<=20,#h.sent)
print("super team ok")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/'t.lua';p.write_text(lua,encoding='utf-8')
    r=subprocess.run([str(ROOT/'.tools/luau/luau.exe'),str(p)],capture_output=True,text=True,encoding='utf-8')
    print(r.stdout+r.stderr);raise SystemExit(r.returncode or ('ok' not in r.stdout))
