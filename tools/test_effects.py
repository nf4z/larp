"""Run bgsiscript's saved effect toggles against a mock Workspace."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'bgsiscript').read_text(encoding='utf-8')
a=s.index('local sweepQueue, sweeping');code=s[a:s.index('-- ======================================\n',a)]
ui=s[s.index('    Title = "Lowest Quality",')-len('OtherTab:Toggle({\n'):s.index('task.defer(startEffects)')]
lua=r'''
local function boot(effects,game)
 local jobs,sent,restore,out={},{},{},{toggles={},added=nil}
 local os={clock=function()return 0 end}
 local task={spawn=function(f)table.insert(jobs,coroutine.create(f))end,wait=function()coroutine.yield()end}
 local function run(n)for _=1,n or 50 do local now=jobs;jobs={};for _,c in now do assert(coroutine.resume(c));if coroutine.status(c)~="dead"then table.insert(jobs,c)end end end end
 local Enum={Material={Plastic="P",SmoothPlastic="S"},SavedQualitySetting={QualityLevel1=1,Automatic=0},QualityLevel={Level01=1,Automatic=0}}
 local Color3={fromRGB=function()return "white"end}
 local kids={}
 local function inst(class,props,parent)local v=props or {};v.class=class;v.Parent=parent
  function v:IsA(c)return c==class or c=="BasePart"and(class=="Part"or class=="MeshPart")end
  function v:FindFirstAncestorWhichIsA(c)local p=v.Parent;while p do if p.class==c then return p end p=p.Parent end end;return v end
 local conn
 local workspace={GetDescendants=function()return table.clone(kids)end,DescendantAdded={}}
 local Lighting={GetDescendants=function()return {}end}
 local sets=0
 local runtime={Active=true,Restore=restore,Set=function(o,k,v)sets+=1;o[k]=v end,Connect=function(_,f)conn=f;return{Disconnect=function()conn=nil end}end}
 local function safeSet(o,k,v)runtime.Set(o,k,v)end
 local private={IsZeroFarm=true,saveHubSettings=function()out.saved=true end}
 local hub={effects=effects};local function getgenv()return{HubSettings=hub}end
 local slider={SavedQualityLevel=7};local render={QualityLevel=7}
 local UserSettings=function()return{GetService=function()return slider end}end
 local sharedEnvironment={settings=function()return{Rendering=render}end}
 local data;local LocalData={Get=function()return data end}
 local RE={FireServer=function(_,a,n,v)assert(a=="SetSetting");table.insert(sent,n);data.Settings[n]=v end}
 local getfpscap,setfpscap
 local OtherTab={Toggle=function(_,t)out.toggles[t.Title]=t end}
 local print=function()end
'''+code+ui+r'''
 out.add=function(c,p,par)local v=inst(c,p,par);table.insert(kids,v);if conn then conn(v)end;return v end
 out.make=inst;out.start=function()task.spawn(startEffects)end;out.run=run;out.load=function()data=game end
 out.sent,out.slider,out.render,out.light=sent,slider,render,Lighting;out.sets=function()return sets end;out.conn=function()return conn end;out.hub=hub
 return out
end
-- never touched: lowest quality on by itself, waits for the game data, leaves pets alone
local g={Settings={["Low Detail Mode"]=false,["Hide All Pets"]=true}}
local h=boot({},g);local part=h.add("Part",{Material="Wood",Reflectance=1,CastShadow=true,Transparency=0})
h.start();h.run(5);assert(h.slider.SavedQualityLevel==1 and h.render.QualityLevel==1 and #h.sent==0)
h.load();h.run(5);assert(g.Settings["Low Detail Mode"]and g.Settings["Ultra Low Detail Mode"]and g.Settings["Hide All Pets"]and #h.sent==2)
assert(part.Material=="Wood"and not h.conn())
h.toggles["Lowest Quality"].Callback(false);assert(h.slider.SavedQualityLevel==0 and h.render.QualityLevel==0 and not g.Settings["Low Detail Mode"]and not g.Settings["Ultra Low Detail Mode"]and h.hub.effects.lowestQuality==false)
-- synced settings: everything starts, one after another
g={Settings={}};h=boot({fpsBoost=true,noParticles=true,hidePets=true,noTextures=true,fullBright=true},g);h.load()
part=h.add("Part",{Material="Wood",Reflectance=1,CastShadow=true,Transparency=0});local decal=h.add("Decal",{Texture="x",Transparency=0})
local folder=h.make("Folder",{Name="Pets"});local pet=h.make("Model",{Name="Dog"},folder);local skin=h.add("Part",{Material="Wood",Reflectance=0,CastShadow=true,Transparency=0},pet)
h.start();h.run()
assert(part.Reflectance==0 and not part.CastShadow and part.Material~="Wood"and decal.Transparency==1 and decal.Texture==""and skin.Transparency==1 and part.Transparency==0)
assert(g.Settings["Hide All Pets"]and h.light.Brightness==5)
-- streamed in later: changed, but not remembered one by one
local n=h.sets();local late=h.add("ParticleEmitter",{Enabled=true});assert(not late.Enabled and h.sets()==n)
for _,t in{"FPS Boost","No Particles","Hide Pets","No Textures"}do assert(h.toggles[t].Value==true);h.toggles[t].Callback(false)end
assert(not h.conn()and not g.Settings["Hide All Pets"]and h.hub.effects.hidePets==false)
assert(h.add("ParticleEmitter",{Enabled=true}).Enabled)
-- turned off on the Leader: the account's game setting follows on the next sync
g={Settings={["Hide All Pets"]=true}};h=boot({hidePets=false},g);h.load();h.start();h.run();assert(not g.Settings["Hide All Pets"])
print("Effect toggles: lowest quality, sync start, streaming, off: PASS")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/'t.lua';p.write_text(lua,encoding='utf-8')
    r=subprocess.run([str(ROOT/'.tools/luau/luau.exe'),str(p)],capture_output=True,text=True)
    assert r.returncode==0,r.stdout+r.stderr
    print(r.stdout.strip())
