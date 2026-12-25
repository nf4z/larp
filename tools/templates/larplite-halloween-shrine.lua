-- HALLOWEEN_SHRINE_BEGIN
do
	local makeEngine=(function()
__HALLOWEEN_ENGINE__
	end)()
	local ok,definition=pcall(function()return require(ReplicatedStorage.Shared.Shrines.HalloweenShrine)end)
	if not ok then definition=nil end
	local engine=makeEngine({Definition=definition,Profile=profileStore,ItemUtil=itemUtil,
		Config=function()return {enabled=Config.autoHalloweenShrine==true and Config.safeMode~=true,potion=Config.halloweenShrinePotion,
			reroll=Config.halloweenShrineReroll==true,targets=Config.halloweenShrineTargets,target=Config.halloweenShrineTarget}end,
		Active=isCurrentRun,Now=tick,Time=getCurrentTimestamp,
		Invoke=function(...)return remoteFunction:InvokeServer(...)end,
		Fire=function(...)return activeStates.BGSI_Lite_FireGameRemote(...)end,
		RerollCost=sharedConstants and sharedConstants.ShrineRerollCost,
	})
	if type(Config.halloweenShrineTargets)~="table"then Config.halloweenShrineTargets=engine.NormalizeTargets(Config.halloweenShrineTargets or Config.halloweenShrineTarget)end
	scriptStateOB:AddSection("Halloween Shrine")
	scriptStateOB:AddText({Title="Shrine Info",Content="12-hour buffs for Halloween eggs only."})
	local buff=scriptStateOB:AddText({Title="Halloween Blessing",Content="Loading..."})
	local progress=scriptStateOB:AddText({Title="Shrine XP",Content="Loading..."})
	local stock=scriptStateOB:AddText({Title="Donation Stock",Content="Loading..."})
	local values,idByTitle,titleById={},{},{}
	for _,entry in ipairs(engine.Catalog)do
		table.insert(values,entry.title);idByTitle[entry.title]=entry.id;titleById[entry.id]=entry.title
	end
	local potionDropdown=scriptStateOB:AddDropdown("HalloweenShrinePotion",{Title="Halloween Donation Potion",Values=#values>0 and values or {"(Unavailable)"},Default=titleById[Config.halloweenShrinePotion],Search=true,
		Callback=function(value)if idByTitle[value]then Config.halloweenShrinePotion=idByTitle[value];saveConfig()end end})
	potionDropdown.FleetValueTransform=function(id)return titleById[id]end
	scriptStateOB:AddToggle("AutoHalloweenShrine",{Title="Auto Halloween Shrine",Default=Config.autoHalloweenShrine,
		Description="Donates selected potions, claims, then waits for the 12-hour blessing to expire.",
		Callback=function(value)Config.autoHalloweenShrine=value==true;saveConfig()end})
	scriptStateOB:AddDropdown("HalloweenShrineTargets",{Title="Halloween Target Buffs",Values=definition and definition.BuffNames or {},
		Default=engine.NormalizeTargets(Config.halloweenShrineTargets),Multi=true,
		Description="Stops on any selected buff. An empty selection pauses rerolls.",
		Callback=function(value)Config.halloweenShrineTargets=engine.NormalizeTargets(value);saveConfig()end})
	scriptStateOB:AddToggle("HalloweenShrineReroll",{Title="Reroll Halloween Buff",Default=Config.halloweenShrineReroll,
		Description="Uses Shrine Tickets until any selected target buff lands.",
		Callback=function(value)Config.halloweenShrineReroll=value==true;saveConfig()end})
	local activity=scriptStateOB:AddText({Title="Halloween Shrine Activity",Content="Automatic Halloween shrine is off."})
	local last={}
	local function describe(card,text)if last[card]~=text then last[card]=text;card:Set(text)end end
	task.spawn(function()
		while isCurrentRun()do
			local good,view=pcall(engine.Step)
			if good and view.available then
				local remaining=math.floor(view.remaining or 0)
				local timer=string.format("%02d:%02d:%02d",remaining//3600,(remaining%3600)//60,remaining%60)
				local name=view.active and view.buffName or"No active blessing"
				describe(buff,name..(view.active and (" | "..timer)or""))
				describe(progress,tostring(math.floor(view.xp)).." / "..view.required.." XP")
				describe(stock,view.selected and (view.owned.." owned | "..view.needed.." needed")or"Select a potion.")
				describe(activity,view.activity)
			elseif good then describe(activity,view.activity)
			else describe(activity,"Shrine data updating; retrying shortly.")end
			task.wait(0.5)
		end
	end)

	-- Ice Shrine (Christmas): the same protocol, plus the egg the blessing is for.
	do
		local iceOk,ice=pcall(function()return require(ReplicatedStorage.Shared.Shrines.IceShrine)end)
		if not iceOk then ice=nil end
		local saved=activeStates.BGSI_Lite_SavedConfigValue or function()end
		if type(Config.autoIceShrine)~="boolean"then Config.autoIceShrine=saved("autoIceShrine")==true end
		if type(Config.iceShrineReroll)~="boolean"then Config.iceShrineReroll=saved("iceShrineReroll")==true end
		if type(Config.iceShrinePotion)~="string"then Config.iceShrinePotion=saved("iceShrinePotion")or"Mythic/7"end
		if type(Config.iceShrineEgg)~="string"then Config.iceShrineEgg=saved("iceShrineEgg")or"Super Xmas Egg"end
		if type(Config.iceShrineTargets)~="table"then Config.iceShrineTargets=saved("iceShrineTargets")or{"Infinity"}end
		local iceEngine=makeEngine({Key="IceShrine",Label="Ice",Definition=ice,Profile=profileStore,ItemUtil=itemUtil,
			Config=function()return {enabled=Config.autoIceShrine==true and Config.safeMode~=true,potion=Config.iceShrinePotion,
				egg=Config.iceShrineEgg,reroll=Config.iceShrineReroll==true,targets=Config.iceShrineTargets}end,
			Active=isCurrentRun,Now=tick,Time=getCurrentTimestamp,
			Invoke=function(...)return remoteFunction:InvokeServer(...)end,
			Fire=function(...)return activeStates.BGSI_Lite_FireGameRemote(...)end,
			RerollCost=sharedConstants and sharedConstants.ShrineRerollCost,
		})
		scriptStateOB:AddSection("Ice Shrine")
		local iceBuff=scriptStateOB:AddText({Title="Ice Blessing",Content="Loading..."})
		local iceProgress=scriptStateOB:AddText({Title="Ice Shrine XP",Content="Loading..."})
		local iceValues,iceIds,iceTitles={},{},{}
		for _,entry in ipairs(iceEngine.Catalog)do
			table.insert(iceValues,entry.title);iceIds[entry.title]=entry.id;iceTitles[entry.id]=entry.title
		end
		scriptStateOB:AddDropdown("IceShrineEgg",{Title="Ice Shrine Egg",Values=ice and ice.EggNames or {Config.iceShrineEgg},Default=Config.iceShrineEgg,Search=true,
			Callback=function(value)if type(value)=="string"then Config.iceShrineEgg=value;saveConfig()end end})
		local icePotion=scriptStateOB:AddDropdown("IceShrinePotion",{Title="Ice Donation Potion",Values=#iceValues>0 and iceValues or {"(Unavailable)"},Default=iceTitles[Config.iceShrinePotion],Search=true,
			Callback=function(value)if iceIds[value]then Config.iceShrinePotion=iceIds[value];saveConfig()end end})
		icePotion.FleetValueTransform=function(id)return iceTitles[id]end
		scriptStateOB:AddToggle("AutoIceShrine",{Title="Auto Ice Shrine",Default=Config.autoIceShrine,
			Description="Donates the potion, claims the blessing for the egg, then waits out its 12 hours.",
			Callback=function(value)Config.autoIceShrine=value==true;saveConfig()end})
		scriptStateOB:AddDropdown("IceShrineTargets",{Title="Ice Target Buffs",Values=ice and ice.BuffNames or {},
			Default=iceEngine.NormalizeTargets(Config.iceShrineTargets),Multi=true,
			Description="Stops on any selected buff. An empty selection pauses rerolls.",
			Callback=function(value)Config.iceShrineTargets=iceEngine.NormalizeTargets(value);saveConfig()end})
		scriptStateOB:AddToggle("IceShrineReroll",{Title="Reroll Ice Buff",Default=Config.iceShrineReroll,
			Description="Uses Shrine Tickets until any selected target buff lands.",
			Callback=function(value)Config.iceShrineReroll=value==true;saveConfig()end})
		local iceActivity=scriptStateOB:AddText({Title="Ice Shrine Activity",Content="Automatic Ice shrine is off."})
		task.spawn(function()
			while isCurrentRun()do
				local good,view=pcall(iceEngine.Step)
				if good and view.available then
					local left=math.floor(view.remaining or 0)
					describe(iceBuff,view.active and (view.buffName.." on "..tostring(view.state.Egg)..string.format(" | %02d:%02d:%02d",left//3600,(left%3600)//60,left%60))or"No active blessing")
					describe(iceProgress,tostring(math.floor(view.xp)).." / "..view.required.." XP")
				end
				describe(iceActivity,good and view.activity or"Shrine data updating; retrying shortly.")
				task.wait(0.5)
			end
		end)
	end
end
-- HALLOWEEN_SHRINE_END
