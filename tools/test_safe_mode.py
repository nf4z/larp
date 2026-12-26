"""Safe Mode (reload with automation off, per account) and the ticket / pearl quest filter."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'bgsiscript').read_text(encoding='utf-8')
core=s[s.index('local settingsFile = "qtrzip_settings.json"'):s.index('-- // getgenv().bgsiSettings config')]
a=s.index('local function getActiveQuests(filter)');quests=s[a:s.index('local function getAvailableCrate()',a)]
lua=r'''
local files,globals,boots={},{},0
local function boot(user)
 boots+=1
 local actualGlobals,originalGlobals=globals,nil
 local runtime={Revision=9,ScriptVersion="v9",Active=true};function runtime.Unload()runtime.Active=false end
 local private={};local env={};local function getgenv()return env end
 local Players={LocalPlayer={UserId=user}}
 local HttpService={JSONEncode=function(_,v)return v end,JSONDecode=function(_,v)assert(type(v)=="table");return v end}
 local function readfile(p)assert(files[p]~=nil);return type(files[p])=="table"and"json"or files[p]end
 HttpService.JSONDecode=function()return table.clone(files["qtrzip_settings.json"])end
 local function isfile(p)return files[p]~=nil end
 local function writefile(p,v)files[p]=v end
 local game={HttpGet=function()return 'Revision = 9, ScriptVersion = "v9"'..string.rep(" ",10000)end}
 local next
 local originalLoadstring=function()return function()next=boot(user)end end
 local queued={};local realTask={defer=function(f)table.insert(queued,f)end}
 local print,warn=function()end,error
'''+core+r'''
 return {private=private,env=env,save=saveHubSettings,runtime=runtime,flush=function()for _,f in queued do f()end queued={};return next end}
end
local full={eggs={autoHatch=true},christmas={bellRefill=true},webhook={url="x"},fleet={follow=true},effects={fpsBoost=true}}
files["qtrzip_settings.json"]=full
local h=boot(1);assert(not h.private.SafeMode and h.env.HubSettings.eggs.autoHatch)
assert(h.private.SetSafeMode(false)==false,"Already off")
assert(h.private.SetSafeMode(true)and h.private.SetSafeMode(true)==false,"One restart at a time")
local on=h.flush();assert(on.private.SafeMode and not h.runtime.Active)
local S=on.env.HubSettings
assert(not S.eggs and not S.christmas and S.webhook.url=="x"and S.fleet.follow and S.effects.lowestQuality==false and not S.effects.fpsBoost)
S.webhook={url="changed"};on.save();assert(files["qtrzip_settings.json"]==full,"Nothing saved over the real settings")
-- a rejoin keeps it, for this account only
globals={};on=boot(1);assert(on.private.SafeMode and not on.env.HubSettings.eggs);globals={}
assert(not boot(2).private.SafeMode,"Other accounts carry on")
globals={};on=boot(1);assert(on.private.SetSafeMode(false));local off=on.flush()
assert(not off.private.SafeMode and off.env.HubSettings.eggs.autoHatch and off.env.HubSettings.effects.fpsBoost)
globals={};assert(not boot(1).private.SafeMode)
-- quest filter
local questSettings={}
local LocalData={Get=function()return{Quests={{Id="bubble-challenge1",Tasks={{Type="Collect",Currency="Tickets"}}},{Id="bubble-challenge2",Tasks={{Type="Collect",Item={Currency="Pearls"}}}},
 {Id="bubble-challenge3",Tasks={{Type="Collect",Currency="Coins"}}},{Id="bubble-challenge4",Tasks={{Type="Hatch",Egg="Ticket Egg"}}}}}end}
'''+quests+r'''
assert(#getActiveQuests("^bubble%-challenge")==4);questSettings.skipTicketPearl=true
local left=getActiveQuests("^bubble%-challenge");assert(#left==2 and left[1].currency=="Coins"and left[2].egg=="Ticket Egg")
print("Safe Mode and quest skipping: PASS")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/'t.lua';p.write_text(lua,encoding='utf-8')
    r=subprocess.run([str(ROOT/'.tools/luau/luau.exe'),str(p)],capture_output=True,text=True)
    assert r.returncode==0,r.stdout+r.stderr
    print(r.stdout.strip())
