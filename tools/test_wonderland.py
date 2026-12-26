"""Test the shared Christmas Wonderland logic, its embedding in both hubs and the loader's thread level."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
core=(ROOT/'shared_src/wonderland.lua').read_text(encoding='utf-8')
lua=r'''
local clock=1000
local os={clock=function()return clock end}
local task={wait=function(t)clock+=t or 0.016 end}
local V={};V.__index=V
V.__add=function(a,b)return setmetatable({X=a.X+b.X,Y=a.Y+b.Y,Z=a.Z+b.Z},V)end
V.__sub=function(a,b)return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},V)end
local Vector3={new=function(x,y,z)return setmetatable({X=x,Y=y,Z=z},V)end}
local function node(name,children,extra)
 local n=extra or {};n.Name=name;n.kids=children or {}
 function n:FindFirstChild(want,deep)
  for _,c in ipairs(self.kids)do if c.Name==want then return c end end
  if deep then for _,c in ipairs(self.kids)do local r=c:FindFirstChild(want,true);if r then return r end end end
 end
 function n:GetChildren()return table.clone(self.kids)end
 return n
end
local make=(function()
'''+core+r'''
end)()
local function fixture()
 local f={switch=true,found={},sent={},data={HolidayBells=0,Powerups={},Potions={},ActivePotions={},EventRewards={},WreathNextWheelSpin=0,TeamEquipped=1,Teams={{Name="Main",Pets={1}},{Name="Team 2",Pets={}}}},pos=Vector3.new(0,0,0),away=0,stock=0}
 f.label=node("Current",{},{Text="Nice Egg"})
 f.sign=node("EggRotationSign",{node("SurfaceGui",{f.label})})
 f.pickups=node("Pickups")
 f.workspace=node("Workspace",{node("Rendered",{f.sign,f.pickups})})
 local function owned(_,item)return (item.Type=="Potion"and f.data.Potions[item.Name..item.Level]or f.data.Powerups[item.Name])or 0 end
 f.ctx={Workspace=f.workspace,Data=function()return f.data end,Owned=owned,Now=function()return clock end,
  Fire=function(action,a,b)
   table.insert(f.sent,action)
   if action=="ClaimWreathFreeWheelSpin"then f.data.WreathNextWheelSpin=clock+1800;f.data.Powerups["Wreath Spin Token"]=(f.data.Powerups["Wreath Spin Token"]or 0)+1
   elseif action=="EquipTeam"then f.data.TeamEquipped=a
   elseif action=="UnequipAllPets"then f.data.Teams[f.data.TeamEquipped].Pets={}
   elseif action=="EquipBestPets"then assert(a=="HolidayBells"and f.radius,"Auto collect goes on before the pets change");f.data.Teams[f.data.TeamEquipped].Pets={7,8}
   elseif action=="RenameTeam"then f.data.Teams[f.data.TeamEquipped].Name=a
   elseif action=="Teleport"then assert(a=="Workspace.ChristmasWonderland.Return.Spawn");f.pos=Vector3.new(-1844,19,-5066)
   elseif action=="UsePotion"then f.used=a..b;f.data.ActivePotions[a]={Active={Level=b,Expiry={Type="Time",Duration=clock+480}}}
   elseif action=="ClaimEventReward"then assert(a=="holiday-26");if not f.stuck then f.data.EventRewards[a]={Progress=b};f.data.HolidayBells-=100e6 end end
  end,
  Invoke=function(a)assert(a=="WreathWheelSpin");f.data.Powerups["Wreath Spin Token"]-=1;return true end,
  Collect=function()f.data.HolidayBells+=2500 end,
  EventRewards=function()return {Tracks={["holiday-26"]={Rewards={Levels={{Cost={Amount=100e6}},{Cost={Amount=100e6}},{Cost={Amount=100e6}}}}}}}end,
  AutoCollect=function(on)f.radius=on end,LoadState=function()return f.saved end,SaveState=function(v)f.saved=table.clone(v)end,Target=function()return f.target end,
  Active=function()return true end,Position=function()return f.pos end,Hold=function(p)f.pos=p;if f.spawn then f.spawn()end end,
  Found=function(n)return f.found[n]==true end,Switch=function()return f.switch end,Switched=function(n)f.switched=n end,
  HatchCost=function(e)return e~="Common Egg"and 120000 or nil end,Say=function()end,
  Away=function(work)f.away+=1;work();return true end}
 f.w=make(f.ctx);return f
end
-- rotation
local f=fixture()
assert(f.w.LiveEgg("Naughty Egg")=="Nice Egg"and f.w.LiveEgg("Nice Egg")=="Nice Egg"and f.w.LiveEgg("Super Xmas Egg")=="Super Xmas Egg")
f.label.Text="Naughty Egg";clock+=2
assert(f.w.LiveEgg("Nice Egg")=="Naughty Egg"and f.switched=="Naughty Egg","Follows the sign")
f.switch=false;assert(f.w.LiveEgg("Nice Egg")=="Nice Egg","Toggle off keeps the pick");f.switch=true
f.label.Text="Nightmare Egg";f.found={["Nice Egg"]=true};clock+=2
assert(f.w.LiveEgg("Naughty Egg")=="Nice Egg","Placeholder sign: use the egg that is really there")
f=fixture();f.workspace.kids={};assert(f.w.LiveEgg("Naughty Egg")=="Naughty Egg","Nothing loaded: keep the pick")
assert(#f.w.WithPair({"Nice Egg"})==2 and #f.w.WithPair({"Santa Egg"})==1 and #f.w.WithPair({"Nice Egg","Naughty Egg"})==2)
-- potions
f=fixture();f.data.Potions={Coal2=5,Giftbag4=1};f.w.Potion("Super Xmas Egg");assert(not f.used)
f.w.Potion("Naughty Egg");assert(f.used=="Coal2");f.used=nil;clock+=60;f.w.Potion("Naughty Egg");assert(not f.used,"Still active")
clock+=410;f.w.Potion("Naughty Egg");assert(f.used=="Coal2","Renews before it runs out");clock+=20;f.w.Potion("Nice Egg");assert(f.used=="Giftbag4")
-- wheel
f=fixture();f.w.Wheel();assert(f.sent[1]=="ClaimWreathFreeWheelSpin"and f.data.Powerups["Wreath Spin Token"]==0)
clock+=60;f.w.Wheel();assert(#f.sent==1,"Waits for the next free spin");f.data.WreathNextWheelSpin=nil;clock+=9999;f.w.Wheel();assert(#f.sent==1)
-- track
f=fixture();f.data.HolidayBells=210e6;f.w.Track();assert(f.data.EventRewards["holiday-26"].Progress==2 and f.data.HolidayBells==10e6)
f=fixture();f.stuck=true;f.data.HolidayBells=210e6;f.w.Track();clock+=10;f.w.Track();assert(#f.sent==1,"Backs off when a claim does not go through")
-- farming
f=fixture();local id=0
f.spawn=function()while #f.pickups.kids<8 do id+=1;local p;p=node("p"..id,{},{GetPivot=function()return{Position=Vector3.new(-1843,19,-4946)}end,Destroy=function()table.remove(f.pickups.kids,table.find(f.pickups.kids,p))end});table.insert(f.pickups.kids,p)end end
local on=function()return true end
f.data.HolidayBells=1300000;f.w.Refill("Nice Egg",on);assert(f.away==0,"Enough Bells: keep hatching")
f.data.HolidayBells=5000;f.w.Refill("Common Egg",on);assert(f.away==0,"Egg that costs something else")
f.target=3000000;f.w.Refill("Nice Egg",on)
assert(f.w.Refilling()or f.data.HolidayBells>=3000000)
for _=1,200 do if not f.w.Refilling()then break end f.w.Refill("Nice Egg",on)end
assert(f.data.HolidayBells>=3000000 and f.data.HolidayBells<3100000);local trips=f.away;f.w.Refill("Nice Egg",on);assert(f.away==trips,"Stops at the target")
assert(f.data.TeamEquipped==1 and f.data.Teams[2].Name=="Holiday Bells"and #f.data.Teams[1].Pets==1 and not f.radius,"Old team back and untouched")
f.data.HolidayBells=1300000;f.w.Refill("Nice Egg",on);assert(f.away==trips,"Below the target but not out: keeps hatching")
-- out again: the old Bell team is cleared before equipping best
f.sent={};f.data.HolidayBells=0;f.w.Refill("Nice Egg",on)
local order={}for i,a in ipairs(f.sent)do order[a]=order[a]or i end
assert(order.EquipTeam<order.UnequipAllPets and order.UnequipAllPets<order.EquipBestPets)
-- default 10B, and a rejoin part way through carries on and still knows the old team
f=fixture();f.spawn=function()end;f.ctx.Collect=function()end
f.ctx.Hold=function(p)f.pos=p;f.data.HolidayBells+=5e6 end
f.w.Refill("Nice Egg",on);assert(f.w.Refilling()and f.data.TeamEquipped==2 and f.saved.team==1)
f.w=make(f.ctx);for _=1,500 do if not f.w.Refilling()then break end f.w.Refill("Nice Egg",on)end
assert(f.data.HolidayBells>=10e9 and f.data.TeamEquipped==1 and f.saved.team==nil)
-- turned off part way
f=fixture();f.ctx.Hold=function(p)f.pos=p;f.data.HolidayBells+=5e6 end
f.w.Refill("Nice Egg",on);assert(f.data.TeamEquipped==2);f.w.Stop();assert(f.data.TeamEquipped==1 and not f.w.Refilling()and not f.radius)
-- no spare team: never strips the team in use
f=fixture();f.data.Teams={{Name="Main",Pets={1}}};f.w.Refill("Nice Egg",on);assert(not table.find(f.sent,"UnequipAllPets")and not table.find(f.sent,"EquipBestPets")and #f.data.Teams[1].Pets==1)
f=fixture();f.w.Refill("Nice Egg",on);assert(f.away==1 and f.data.TeamEquipped==1);clock+=10;f.w.Refill("Nice Egg",on);assert(f.away==1,"No pickups: backs off");clock+=60;f.w.Refill("Nice Egg",on);assert(f.away==2)
-- 630K is only a few hatches: start; while a quest holds the account, the refill stays queued
f=fixture();f.data.HolidayBells=630498;local busy=true;local away=f.ctx.Away
f.ctx.Away=function(work)if busy then return false end return away(work)end
f.ctx.Hold=function(p)f.pos=p;f.data.HolidayBells+=5e6 end
f.w.Refill("Nice Egg",on);assert(f.w.Waiting()and f.away==0);busy=false;f.w.Refill("Nice Egg",on);assert(f.away==1 and f.w.Refilling())
-- the game's price lookup failing must not switch farming off
f=fixture();f.ctx.HatchCost=function()error("no module")end;f.data.HolidayBells=630498
assert(f.w.Price("Super Xmas Egg")==300000 and not f.w.Price("Common Egg"));f.w.Refill("Super Xmas Egg",on);assert(f.away==1)
print("Christmas Wonderland: egg rotation, potions, wheel, track, Bell farming and teams: PASS")
'''
def run(code):
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/'t.lua';p.write_text(code,encoding='utf-8')
        r=subprocess.run([str(ROOT/'.tools/luau/luau.exe'),str(p)],capture_output=True,text=True)
        assert r.returncode==0,r.stdout+r.stderr
        print(r.stdout.strip())
run(lua)
assert core.strip() in (ROOT/'bgsiscript').read_text(encoding='utf-8')
print('bgsiscript embeds the same Wonderland logic: PASS')
if core.strip() not in (ROOT/'src/larplite.lua').read_text(encoding='utf-8'): print('note: larp still has an older copy of shared_src/wonderland.lua')
# Loader: a require that drops the thread's level must not break the next block's UI.
template=(ROOT/'tools/loader.template.lua').read_text(encoding='utf-8')
a=template.index('local setIdentity, getIdentity');b=template.index('-- Startup progress in LarpLiteBoot_')
assert 'if setIdentity then pcall(setIdentity, 8) end\n\tlocal ok, err = xpcall(block' in template
run(r'''
local level=2
local setthreadidentity=function(v)level=v end
local getthreadidentity=function()return level end
local set_thread_identity,setidentity,get_thread_identity,getidentity
local originalEnv={require=function(m)level=2;if m=="bad"then error("no module")end;return m,"two"end}
local environment={}
'''+template[a:b]+r'''
assert(level==8)
local x,y=environment.require("module");assert(x=="module"and y=="two"and level==8,"Level restored after a game module")
assert(not pcall(environment.require,"bad")and level==8,"Also after one that fails")
print("Loader keeps UI access after loading game modules: PASS")
''')
