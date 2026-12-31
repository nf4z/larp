-- Generated from larplite.lua; rebuild with tools/build_modules.py.
return {
function(...)
do
-- Changelog style: newest release first. A note is a short title and ONE short
-- sentence saying what changed for the player - keep the description under about
-- 120 characters, and leave the reasoning and implementation detail to the commit.
activeStates.BGSI_Lite_ReleaseHistory = {
	{
		version = "2026.12.30.3",
		releasedAt = "December 30, 2026",
		notes = {
			{ title = "Dropped boss fights", description = "Fights that end before any attack are no longer counted as losses, and the webhook card says why.", icon = "bug" },
		},
	},
	{
		version = "2026.12.30.2",
		releasedAt = "December 30, 2026",
		notes = {
			{ title = "Boss fights keep going", description = "Fixed Auto Start stopping after the first fight.", icon = "bug" },
			{ title = "Boss webhook", description = "Paste a webhook URL in the Boss tab for a card after every fight, plus one for each boss pet.", icon = "webhook" },
		},
	},
	{
		version = "2026.12.30.1",
		releasedAt = "December 30, 2026",
		notes = {
			{ title = "Better boss dodging", description = "Handles two Demon attacks at once, allows for lag, and teleports to safe zones. Walk is still an option.", icon = "swords" },
			{ title = "Boss waits for upgrades", description = "Harder difficulties wait until you have the upgrades to win them. Can be turned off.", icon = "trophy" },
		},
	},
	{
		version = "2026.12.25.1",
		releasedAt = "December 25, 2026",
		notes = {
			{ title = "Naughty and Nice eggs", description = "Pick either one and auto hatch follows whichever is live, with Coal or Giftbag through Auto Event Potions.", icon = "egg" },
			{ title = "Ice Shrine", description = "Donates, claims and rerolls the Ice Shrine for any Christmas egg, including the Super Xmas Egg.", icon = "sparkles" },
			{ title = "Christmas Wonderland", description = "Holiday Bell farming, Wreath Wheel, Holiday Track, Holiday Chest and Holiday Bell Shop, all in the Christmas tab.", icon = "gift" },
			{ title = "Startup fix", description = "Fixed larp stopping at the Fishing tab with a \"lacking capability Plugin\" error.", icon = "zap" },
		},
	},
	{
		version = "2026.12.20.1",
		releasedAt = "December 20, 2026",
		notes = {
			{ title = "New Boss tab", description = "Glacier Guardian auto fight with attack dodging, auto start at your difficulty, Super Boss Elixir and Super Tickets.", icon = "swords" },
			{ title = "Boss Upgrades and Boss Track", description = "Spends Boss Helmets on the Boss Upgrades in your chosen order, then claims every Boss Track level up to the Twilight Shard.", icon = "trophy" },
		},
	},
	{
		version = "2026.12.14.1",
		releasedAt = "December 14, 2026",
		notes = {
			{ title = "Instant item use from the app", description = "Items used from the Rust dashboard reach the account at once and report back the moment they're used.", icon = "zap" },
			{ title = "Live item counts", description = "The Rust dashboard sees potion, powerup and rune counts within a second of them changing.", icon = "sparkles" },
			{ title = "Heartbeats keep going during item use", description = "Using many items no longer pauses the account's dashboard updates until it finishes.", icon = "server" },
		},
	},
	{
		version = "2026.12.12.2",
		releasedAt = "December 12, 2026",
		notes = {
			{ title = "Egg detection and icons fixed", description = "Hatch results now resolve their actual egg name, and stale egg icons are cleared before updates.", icon = "egg" },
		},
	},
	{
		version = "2026.12.12.1",
		releasedAt = "December 12, 2026",
		notes = {
			{ title = "Rust app connects automatically", description = "Larp finds the Rust app's local relay and sends live account updates without manual port setup.", icon = "server" },
		},
	},
	{
		version = "2026.12.5.2",
		releasedAt = "December 5, 2026",
		notes = {
			{ title = "Playtime challenges no longer stall", description = "Playtime progresses alongside other quests, then normal hatching resumes when actionable challenges are done.", icon = "timer" },
		},
	},
	{
		version = "2026.12.4.7",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Leaderboard members", description = "The Leaderboards tab now lists everyone on each board, not just your accounts.", icon = "sparkles" },
		},
	},
	{
		version = "2026.12.4.6",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Leaderboards on the site", description = "Your accounts now report their leaderboard ranks to the new Leaderboards tab.", icon = "sparkles" },
		},
	},
	{
		version = "2026.12.4.5",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Never idle when broke", description = "Accounts that can't afford their egg hatch the Infinity Egg until they can.", icon = "egg" },
		},
	},
	{
		version = "2026.12.4.4",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Pet auto delete", description = "Auto deletes Common to Epic and Tier 1-2 Legendaries; Tier 3 only above 50 and Supers never.", icon = "shield-check" },
		},
	},
	{
		version = "2026.12.4.3",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Christmas Pass stays on", description = "Slow Christmas Pass quests keep rotating instead of falling back to the normal egg.", icon = "gift" },
		},
	},
	{
		version = "2026.12.4.2",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Rarity hatch quests", description = "Quests like Hatch 50 Common Pets now hatch an egg that can drop that rarity.", icon = "egg" },
		},
	},
	{
		version = "2026.12.4.1",
		releasedAt = "December 4, 2026",
		notes = {
			{ title = "Christmas Pass", description = "Auto quests, claim and Gem-only restart are in the Christmas tab; restarts wait until every tier is claimed.", icon = "gift" },
		},
	},
	{
		version = "2026.12.3.3",
		releasedAt = "December 3, 2026",
		notes = {
			{ title = "Secret Bounty icons", description = "The Secret Bounty banner now gets the pet and egg images.", icon = "image" },
		},
	},
	{
		version = "2026.12.3.2",
		releasedAt = "December 3, 2026",
		notes = {
			{ title = "Secret Bounty on the dashboard", description = "Today's Secret Bounty pet and its egg now show on the site's Servers tab.", icon = "target" },
		},
	},
	{
		version = "2026.12.3.1",
		releasedAt = "December 3, 2026",
		notes = {
			{ title = "Skip unaffordable quest eggs", description = "Quest hatch tasks for eggs the account can't pay for are skipped until it can.", icon = "skip-forward" },
		},
	},
	{
		version = "2026.12.2.1",
		releasedAt = "December 2, 2026",
		notes = {
			{ title = "Full storage cleanup", description = "Shiny/Mythic/XL Legendaries above 20 copies are deleted too, and cleanup runs every 5s while storage is full.", icon = "trash-2" },
		},
	},
	{
		version = "2026.11.30.5",
		releasedAt = "November 30, 2026",
		notes = {
			{ title = "Reliable Giant Sack detection", description = "Counts stacked copies too, checks every 2 seconds and keeps a found total.", icon = "gift" },
		},
	},
	{
		version = "2026.11.30.4",
		releasedAt = "November 30, 2026",
		notes = {
			{ title = "Settings survive reloads", description = "Christmas and currency refill settings from the dashboard no longer reset on reload.", icon = "check" },
		},
	},
	{
		version = "2026.11.30.3",
		releasedAt = "November 30, 2026",
		notes = {
			{ title = "Christmas on the dashboard", description = "Houses visited, house rate and Giant Sacks now show on the site.", icon = "gift" },
		},
	},
	{
		version = "2026.11.30.2",
		releasedAt = "November 30, 2026",
		notes = {
			{ title = "Christmas cabins", description = "Giant Sack o' Angel webhooks; house farming pauses hatching until it's off.", icon = "gift" },
		},
	},
	{
		version = "2026.11.30.1",
		releasedAt = "November 30, 2026",
		notes = {
			{ title = "Pet stats on the dashboard", description = "Hatches now send the pet's real stats so the site can show them.", icon = "star" },
		},
	},
	{
		version = "2026.11.29.7",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Lighter dashboard updates", description = "Pet inventories sync every 5 minutes (sooner after a dashboard action) to keep the site fast.", icon = "server" },
		},
	},
	{
		version = "2026.11.29.6",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Christmas settings from the dashboard", description = "Christmas toggles, shop item picks and Auto Refill Currency now apply when changed on the dashboard.", icon = "gift" },
		},
	},
	{
		version = "2026.11.29.5",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Pick Christmas shop items", description = "Choose which Candycane Shop and Christmas Giftshop items to buy; empty buys everything.", icon = "gift" },
		},
	},
	{
		version = "2026.11.29.4",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Auto Refill Currency", description = "Out of an egg's currency, it switches to a team for it, Equip Best, farms it, then returns to hatching.", icon = "coins" },
			{ title = "Detailed dashboard activity", description = "The dashboard shows exactly what each account is doing and updates every 25 seconds.", icon = "activity" },
		},
	},
	{
		version = "2026.11.29.3",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Items work with the game's Auto Hatch", description = "While using items or equipping pets, the account steps away from the egg so the game's Auto Hatch pauses.", icon = "zap" },
		},
	},
	{
		version = "2026.11.29.2",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Eggs Hatched in hatch webhooks", description = "Hatch webhooks show how many of that egg the account has opened, right under the egg.", icon = "egg" },
		},
	},
	{
		version = "2026.11.29.1",
		releasedAt = "November 29, 2026",
		notes = {
			{ title = "Remote-only buying and items", description = "Shops, rerolls, potions, items and pet equips use the game's remotes directly; no windows open.", icon = "zap" },
			{ title = "Every account on the dashboard", description = "Accounts that share the fleet key now turn dashboard sync on by themselves.", icon = "server" },
		},
	},
	{
		version = "2026.11.28.2",
		releasedAt = "November 28, 2026",
		notes = {
			{ title = "Christmas replaces Halloween", description = "The Christmas features now live in the old Halloween tab and say why they're waiting.", icon = "gift" },
		},
	},
	{
		version = "2026.11.28.1",
		releasedAt = "November 28, 2026",
		notes = {
			{ title = "Christmas tab", description = "Auto house gifts, present rain, Peppermint Chest, Christmas upgrades and both new Christmas shops.", icon = "gift" },
			{ title = "Thanksgiving and Doodle Rift removed", description = "The Thanksgiving wheel and Auto Doodle Rift are gone now that those events ended.", icon = "trash-2" },
		},
	},
	{
		version = "2026.11.25.14",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Dashboard pet equip lands", description = "Automation pauses for a moment while pets are equipped, so the game accepts the change.", icon = "paw-print" },
		},
	},
	{
		version = "2026.11.25.13",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Probe tools", description = "Developer probe can list and rename interface rows.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.12",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Equip respects the Super limit", description = "Dashboard equips make room under the separate Super Legendary limit and unequip from the team list.", icon = "paw-print" },
		},
	},
	{
		version = "2026.11.25.11",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Equip diagnostics", description = "Failed dashboard equips now say how full the team was.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.10",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Dashboard pet equip works", description = "Equipping pets from the dashboard now uses the inventory's own buttons so the game accepts it.", icon = "paw-print" },
		},
	},
	{
		version = "2026.11.25.9",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Enchants for every rare pet", description = "Secret, Celestial, Infinity and Void pets now send their enchants to the dashboard too.", icon = "paw-print" },
		},
	},
	{
		version = "2026.11.25.8",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Equip pets from the dashboard", description = "The dashboard's Pets page can equip Super Legendaries by enchant on every account at once.", icon = "paw-print" },
		},
	},
	{
		version = "2026.11.25.7",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Hub opens on every account", description = "The menu now opens even when the executor blocks CoreGui at startup.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.6",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Startup error details", description = "Startup failures now record exactly where they happened.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.5",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Starts without CoreGui access", description = "The menu button falls back to the player's screen when the executor blocks CoreGui.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.4",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Hub loads after the intro", description = "Fixes the menu not appearing on some accounts after the intro is skipped.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.3",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Starts on every account", description = "Fixes larp failing to start on some accounts with a CoreGui permission error.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.2",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "Startup diagnostics", description = "Records each startup step so accounts that don't finish loading can be traced.", icon = "bug" },
		},
	},
	{
		version = "2026.11.25.1",
		releasedAt = "November 25, 2026",
		notes = {
			{ title = "New dashboard address", description = "The dashboard moved to dash.robloxarchive.com; accounts connect there automatically.", icon = "server" },
		},
	},
	{
		version = "2026.11.24.113",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buying checks each purchase", description = "Auto buy confirms every purchase, buys one at a time when Buy All is refused, and backs off slots it can't buy.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.112",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "One shop trip at a time", description = "Shop buying, restocking and fragment buying no longer pull the player away from each other's shop.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.111",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop diagnostics", description = "Records the player's distance from the shop while auto buy waits there.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.110",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buying lands", description = "Auto buy waits a little longer at each shop so the game accepts the purchase.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.109",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buying keeps hatching on", description = "Auto buy no longer pauses hatching while it shops.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.108",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop visits aren't cut short", description = "Egg teleports wait while auto buy is standing at a shop.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.107",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop diagnostics", description = "Records where each shop purchase was attempted, for troubleshooting.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.106",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buttons press reliably", description = "Shop purchases use the same button press that was verified to buy.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.105",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buying works in every world", description = "Auto buy now waits at the shop long enough for the game to accept the purchase.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.104",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop probe costs", description = "The shop probe now reports each slot's cost and whether it is affordable.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.103",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Probe movement", description = "The local developer probe can open a shop and move the character for tests.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.102",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop probe", description = "The local developer probe can test a single shop purchase.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.101",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop diagnostics", description = "Adds shop location details to the local developer probe.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.100",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shop buying steps to the shop", description = "The game only sells at the shop, so auto buy walks over for the purchase and returns.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.99",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Shops and items use game buttons", description = "Shop buys, rerolls, mystery boxes, runes and other items now go through the game's own windows.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.98",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Lighter potion code", description = "Removed a game request watcher that is no longer needed.", icon = "zap" },
		},
	},
	{
		version = "2026.11.24.97",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Bulk potion use works", description = "Auto close popups no longer shuts the Use Multiple window while the dashboard uses potions.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.96",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe calls", description = "Local diagnostics for the Use Multiple window.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.95",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Bulk potion use fix", description = "The Use Multiple window opens reliably for dashboard potion use.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.94",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Potions use the game's own buttons", description = "Dashboard potion use now presses the inventory's Use buttons, which the game accepts.", icon = "sparkles" },
		},
	},
	{
		version = "2026.11.24.93",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe UI", description = "Local diagnostics for using items through the game's own buttons.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.92",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe identity", description = "More local diagnostics for game requests.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.91",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe paths", description = "More local diagnostics for game requests.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.90",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe state", description = "More local diagnostics for dashboard potion use.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.89",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe data", description = "More local diagnostics for dashboard potion use.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.88",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Developer probe", description = "Adds local diagnostics used to fix dashboard potion use.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.87",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Potions learn the game's format", description = "Use one potion by hand and dashboard potion use copies exactly how the game does it.", icon = "sparkles" },
		},
	},
	{
		version = "2026.11.24.86",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Potion diagnostics", description = "Failed potion uses now report exactly what was sent, to track down the remaining issue.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.85",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Potions work while hatching", description = "Hatching pauses for a moment while a potion is used, so the game stops ignoring it.", icon = "bug" },
		},
	},
	{
		version = "2026.11.24.84",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Potion failure reasons", description = "When the game refuses a potion, the dashboard now shows the game's own reason.", icon = "info" },
		},
	},
	{
		version = "2026.11.24.83",
		releasedAt = "November 24, 2026",
		notes = {
			{ title = "Bulk potion use", description = "Potions are used up to 250 at a time with the game's own multi-use, so dashboard item use works.", icon = "bug" },
		},
	},
	{
		version = "2026.11.23.82",
		releasedAt = "November 23, 2026",
		notes = {
			{ title = "Thanksgiving wheel and minigames", description = "Auto spins the Thanksgiving wheel and can auto play Cart Escape or Pet Match.", icon = "gift" },
		},
	},
	{
		version = "2026.11.23.81",
		releasedAt = "November 23, 2026",
		notes = {
			{ title = "Dashboard changes stick", description = "The fleet Leader no longer undoes dashboard changes, including turning a hatch schedule off.", icon = "bug" },
		},
	},
	{
		version = "2026.11.23.80",
		releasedAt = "November 23, 2026",
		notes = {
			{ title = "Reliable shop buying", description = "Auto Buy Shops now buys all affordable stock, retries dropped buys while hatching, and can use free rerolls.", icon = "bug" },
		},
	},
	{
		version = "2026.11.22.79",
		releasedAt = "November 22, 2026",
		notes = {
			{ title = "Steady fleet Leader", description = "The Leader no longer flips on and off, and its notice can't spam.", icon = "bug" },
		},
	},
	{
		version = "2026.11.21.78",
		releasedAt = "November 21, 2026",
		notes = {
			{ title = "Every account syncs", description = "Accounts with large game lists no longer get stuck sending updates the dashboard turns away.", icon = "bug" },
		},
	},
	{
		version = "2026.11.21.77",
		releasedAt = "November 21, 2026",
		notes = {
			{ title = "Smaller inventory updates", description = "The dashboard inventory is about a third of the size, and deleting a stack still removes every copy.", icon = "gauge" },
		},
	},
	{
		version = "2026.11.21.76",
		releasedAt = "November 21, 2026",
		notes = {
			{ title = "Smaller dashboard updates", description = "Live stats still update every minute, with the full player details every 5 minutes.", icon = "gauge" },
		},
	},
	{
		version = "2026.11.21.75",
		releasedAt = "November 21, 2026",
		notes = {
			{ title = "Lighter dashboard updates", description = "Accounts send their inventory and game lists only when they change, so the site stays fast.", icon = "gauge" },
		},
	},
	{
		version = "2026.11.16.74",
		releasedAt = "November 16, 2026",
		notes = {
			{ title = "Live schedule progress", description = "The Schedule page shows each account's current step and time left.", icon = "egg" },
		},
	},
	{
		version = "2026.11.16.73",
		releasedAt = "November 16, 2026",
		notes = {
			{ title = "Hatch schedule", description = "Hatch other eggs for set times, then go back to your main egg.", icon = "egg" },
		},
	},
	{
		version = "2026.11.16.72",
		releasedAt = "November 16, 2026",
		notes = {
			{ title = "Season Pass pets in Hatches", description = "Pets you get from the Season Pass now show in the dashboard's Hatches tab.", icon = "gift" },
		},
	},
	{
		version = "2026.11.16.71",
		releasedAt = "November 16, 2026",
		notes = {
			{ title = "Rift on account cards", description = "The dashboard shows when an account is at a rift, with its luck boost and time left.", icon = "map-pin" },
		},
	},
	{
		version = "2026.11.15.70",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Real admin egg name", description = "The site names the admin egg after the egg your pets hatch from, like Admin DIY Egg.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.69",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Admin egg on the site", description = "Accounts hatching an admin egg show its real name instead of the 4x Luck egg.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.68",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "No leftover menus", description = "Reloading closes every menu from earlier loads, so a stuck duplicate window can't stay on screen.", icon = "bug" },
		},
	},
	{
		version = "2026.11.15.67",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Admin egg name", description = "The site's luck banner uses the egg's in-game title.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.66",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Admin egg banner", description = "The site shows the luck boost even when the egg's name can't be read.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.65",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Several webhooks", description = "List more than one webhook and alerts take turns between them, so a busy fleet never waits on one.", icon = "zap" },
		},
	},
	{
		version = "2026.11.15.64",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Webhook sends every hatch", description = "Repeat hatches are no longer dropped as duplicates, and alerts queue and retry through Discord's rate limit.", icon = "bug" },
		},
	},
	{
		version = "2026.11.15.63",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Update notes can't get stuck", description = "The update popup closes on its own after 12 seconds, or with Escape or Enter.", icon = "bug" },
		},
	},
	{
		version = "2026.11.15.62",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Admin egg banner", description = "Reads the luck multiplier from the summoned egg's own sign and the egg name from its label.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.61",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Admin egg detection", description = "Admin eggs show their real name, and the luck banner reads the multiplier and timer from the in-game sign.", icon = "egg" },
		},
	},
	{
		version = "2026.11.15.60",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Reliable updates", description = "Updating from the dashboard loads the exact new version, so it no longer fails while GitHub catches up.", icon = "refresh-cw" },
		},
	},
	{
		version = "2026.11.15.59",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "View other players", description = "The dashboard can load any player's pets in your server, the same way the game's trade menu does.", icon = "users" },
		},
	},
	{
		version = "2026.11.15.58",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Backup dashboard address", description = "If your network blocks larplite.xyz, accounts switch to the backup address and stay connected.", icon = "shield-check" },
		},
	},
	{
		version = "2026.11.15.57",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Connection key for single accounts", description = "The Game tab shows and copies your dashboard key, so you no longer need a fleet to get it.", icon = "key" },
		},
	},
	{
		version = "2026.11.15.56",
		releasedAt = "November 15, 2026",
		notes = {
			{ title = "Luck egg alerts", description = "The dashboard shows summoned 4x and admin eggs with their multiplier and a live countdown.", icon = "sparkles" },
		},
	},
	{
		version = "2026.11.14.55",
		releasedAt = "November 14, 2026",
		notes = {
			{ title = "Correct egg collection", description = "Hatches are filed under the egg they really came from, and the dashboard gets each egg's real icon and pet list.", icon = "egg" },
		},
	},
	{
		version = "2026.11.14.54",
		releasedAt = "November 14, 2026",
		notes = {
			{ title = "Coloured potion icons", description = "Potions on the dashboard now show their real liquid colours.", icon = "image" },
		},
	},
	{
		version = "2026.11.14.53",
		releasedAt = "November 14, 2026",
		notes = {
			{ title = "Automatic dashboard key", description = "Your fleet connects with one shared key; copy it from the Leader tab to sign in on larplite.xyz.", icon = "key" },
		},
	},
	{
		version = "2026.11.14.52",
		releasedAt = "November 14, 2026",
		notes = {
			{ title = "Account Dashboard is back", description = "Paste your larplite.xyz connection key in Game > Account Dashboard to reconnect.", icon = "server" },
		},
	},
	{
		version = "2026.11.13.51",
		releasedAt = "November 13, 2026",
		notes = {
			{ title = "Winter Altar", description = "Convert three Winter Altar pets automatically, choosing from the supported pets you own.", icon = "snowflake" },
		},
	},
	{
		version = "2026.11.08.50",
		releasedAt = "November 8, 2026",
		notes = {
			{ title = "Rayfield startup repair", description = "UI services resolve from native references; failed or missing clone support uses the original instance.", icon = "panels-top-left" },
		},
	},
	{
		version = "2026.11.08.49",
		releasedAt = "November 8, 2026",
		notes = {
			{ title = "Reload leak fixed", description = "The pickup-hook loop stops with its run and reuses one owned hook instead of allocating it repeatedly.", icon = "repeat" },
			{ title = "Measure memory growth", description = "Bounded minute samples track engine and VM memory; mesh sweeps are now optional and off by default.", icon = "gauge" },
		},
	},
	{
		version = "2026.11.08.48",
		releasedAt = "November 8, 2026",
		notes = {
			{ title = "Automatic memory optimization", description = "Native low detail, lower mesh fidelity, and safe chunk cleanup reduce unnecessary rendering and retention.", icon = "gauge" },
			{ title = "Lean module loading", description = "Bounded concurrent source loading and canceled-launch cleanup reduce loader memory peaks.", icon = "boxes" },
		},
	},
	{
		version = "2026.11.08.47",
		releasedAt = "November 8, 2026",
		notes = {
			{ title = "Webhook pet icons", description = "Pet images retry pending thumbnails and use executor HTTP fallback with cached variant icons.", icon = "image" },
		},
	},
	{
		version = "2026.11.07.46",
		releasedAt = "November 7, 2026",
		notes = {
			{ title = "Multiple Halloween buffs", description = "Select several acceptable shrine buffs; rerolls stop as soon as any selected buff lands.", icon = "ghost" },
		},
	},
	{
		version = "2026.11.07.45",
		releasedAt = "November 7, 2026",
		notes = {
			{ title = "Halloween Shrine", description = "Donate selected potions, claim a 12-hour blessing, and optionally reroll with Shrine Tickets.", icon = "ghost" },
		},
	},
	{
		version = "2026.11.07.44",
		releasedAt = "November 7, 2026",
		notes = {
			{ title = "Shrine item savings", description = "Bubble and Dreamer shrines renew only after the blessing expires, without hourly top-ups.", icon = "hourglass" },
			{ title = "Live competition boards", description = "A live popout shows both teams' top 100, with hatch and bubble views.", icon = "trophy" },
		},
	},
	{
		version = "2026.11.07.43",
		releasedAt = "November 7, 2026",
		notes = {
			{ title = "Comp layout", description = "Contributions and team placements have separate rows with shorter labels to prevent overlap.", icon = "trophy" },
		},
	},
	{
		version = "2026.11.07.42",
		releasedAt = "November 7, 2026",
		notes = {
			{ title = "Comp tab", description = "Track team places and contributions, and claim hatch and bubble milestone rewards.", icon = "trophy" },
			{ title = "Live enchant targets", description = "Changing targets keeps a matching enchant locked and rerolls the unwanted slot immediately.", icon = "sparkles" },
			{ title = "Inventory hatching", description = "Waits for confirmed inventory progress, available pet space, and the game's hatch cooldown.", icon = "egg" },
		},
	},
	{
		version = "2026.11.04.41",
		releasedAt = "November 4, 2026",
		notes = {
			{ title = "Modular loading", description = "Tabs now load from cached GitHub modules, with inline defaults that preserve saved settings.", icon = "blocks" },
		},
	},
	{
		version = "2026.10.23.40",
		releasedAt = "October 23, 2026",
		notes = {
			{ title = "Bounty Rift handoff", description = "Summons the 25x, one-hour rift in the bounty egg's world before hatching it.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.23.39",
		releasedAt = "October 23, 2026",
		notes = {
			{ title = "Base hatch chances", description = "Hatch embeds use each egg's base pet chance and fixed variant rates, without player luck bonuses.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.22.38",
		releasedAt = "October 22, 2026",
		notes = {
			{ title = "More Super enchant icons", description = "Missing two-enchant badges now combine the original icons so both appear on Super Legendary hatches.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.21.37",
		releasedAt = "October 21, 2026",
		notes = {
			{ title = "Super simulation by default", description = "Legendary hatch tests now default to Super so their rolled enchants appear on the pet icon.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.21.36",
		releasedAt = "October 21, 2026",
		notes = {
			{ title = "Super hatch simulation", description = "A Super Legendary toggle lets hatch tests roll enchants and show their badge on the pet icon.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.21.35",
		releasedAt = "October 21, 2026",
		notes = {
			{ title = "Enchanted Super icons", description = "Super Legendary hatch icons show their enchant badges in the lower-left corner.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.20.34",
		releasedAt = "October 20, 2026",
		notes = {
			{ title = "AA hatch team", description = "Optionally equips Hatch Blessing supers for 4x eggs, falling back to Luck Boost supers.", icon = "sparkles" },
			{ title = "Full Fleet sync", description = "Sync now copies all configurable settings, including sliders, and refreshes the other accounts' controls.", icon = "users" },
		},
	},
	{
		version = "2026.10.20.33",
		releasedAt = "October 20, 2026",
		notes = {
			{ title = "Trick or Treat no longer stalls", description = "Visits one ready house at a time and lets other automation resume between visits.", icon = "ghost" },
			{ title = "Automation settings preserved", description = "Quest pauses no longer save Auto Hatch or Auto Bounty as disabled.", icon = "settings" },
		},
	},
	{
		version = "2026.10.19.32",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Fleet teleport", description = "The Leader can move every online account to the same server and exact position.", icon = "map-pin" },
		},
	},
	{
		version = "2026.10.19.31",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Variant hatch chance", description = "Hatch embeds show the final chance for the hatched variant, including luck and variant bonuses.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.19.30",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Hatch team updates", description = "New priority Super Legendaries refresh the Hatch team automatically, up to three equipped.", icon = "users" },
			{ title = "Dashboard backend removed", description = "Removed the unused account reporting worker and its connection control.", icon = "server" },
		},
	},
	{
		version = "2026.10.19.29",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Potion controls", description = "Select multiple owned potions and use a quantity limited by your inventory.", icon = "sparkles" },
			{ title = "Live shops", description = "Shop automation reads current stock, costs, unlocked slots, and confirmed free rerolls.", icon = "shop" },
			{ title = "Event Board quantities", description = "Choose how many Boost Crystal event purchases to make in one request.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.19.28",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Doodle Rift only", description = "Auto Special Rift now targets only doodle-rift; the priority selectors were removed.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.19.27",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Bubbling team toggle", description = "Bubbling quests can keep your current pet team instead of switching teams.", icon = "users" },
		},
	},
	{
		version = "2026.10.19.26",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Fishing thread fix", description = "Fishing no longer stops when its background status update lacks UI access.", icon = "fish" },
			{ title = "Bubbling quests", description = "Bubbling tasks use the Bubbles team and a sell station, then return to Hatch.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.19.25",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Fishing automation", description = "Added island progression, auto fishing, fish index rewards, rod upgrades, and inventory controls.", icon = "fish" },
			{ title = "Rebirth Machine flow", description = "Machine automation now avoids activation popups when possible and closes them when opened.", icon = "refresh" },
		},
	},
	{
		version = "2026.10.19.24",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Visible User Info toggle", description = "Moved Show User Info to the top of the Webhook tab.", icon = "eye" },
			{ title = "Auto Update version check", description = "Auto Update no longer replaces a newer local script with an older GitHub version.", icon = "refresh" },
		},
	},
	{
		version = "2026.10.19.23",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Rebirth reward filter", description = "Send Easy Secrets now applies only to Rebirth Machine rewards.", icon = "filter" },
		},
	},
	{
		version = "2026.10.19.22",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Hatch embed controls", description = "User Info can be shown from Webhook settings and is hidden by default.", icon = "eye" },
			{ title = "Easy Secret filter", description = "Rebirth settings can limit pet webhooks to Celestial, Infinity, and Void.", icon = "filter" },
			{ title = "Pearl icon", description = "Pet stat lines now use the Pearl emoji.", icon = "gem" },
		},
	},
	{
		version = "2026.10.19.21",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Halloween tab", description = "Replaced Fall Event with Halloween rebirths, chest claims, and house-by-house trick or treat.", icon = "ghost" },
			{ title = "Rebirth machines", description = "Normal and Admin fusions use their verified pet rules, cooldowns, and remotes.", icon = "repeat" },
			{ title = "Hatch enchants", description = "Enchant names now appear in bold in hatch messages.", icon = "sparkles" },
		},
	},
	{
		version = "2026.10.19.20",
		releasedAt = "October 19, 2026",
		notes = {
			{ title = "Rewards and eggs", description = "Fixed playtime claims, egg auto-delete, and Infinite Track checks.", icon = "egg" },
			{ title = "Quests and shrines", description = "Ticket and Pearl quests are enabled; shrines donate when the blessing timer has room.", icon = "sparkles" },
			{ title = "Rebirth and events", description = "Restored Rebirth controls, Halloween rebirth and chest claims, and Present Rain pickup.", icon = "repeat" },
		},
	},
	{
		version = "2026.10.19.19",
		releasedAt = "October 19, 2026",
		notes = {
			{
				title = "Compact hatch enchants",
				description = "Super Legendary enchants now appear on one clean line in hatch messages.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.18",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Special hatch reveals",
				description = "Void, Celestial, and Infinity previews now use their game hatch reveals.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.17",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Hatch animation preview",
				description = "Preview the game's hatch animation for any pet from the Webhooks tab.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.16",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Simulated Super enchants",
				description = "Simulated Super Legendary pets roll game-weighted enchants, with two slots when shiny.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.15",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Super Legendary enchants",
				description = "Super Legendary hatch messages show their enchantments again.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.14",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Egg source fallback",
				description = "Hatch messages keep the Egg label and show a pet's tag when its egg cannot be found.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.13",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Pet reward origins",
				description = "Season Pass and other pet rewards now show their source, with a clean Discord footer time.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.12",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Hatch exist counts",
				description = "Fixed exist-count lookups for live and simulated hatch messages.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.11",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Cleaner hatch simulation",
				description = "Removed the simulation status field; send results now appear as brief notifications.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.10",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Candycorn hatch icon",
				description = "Fixed the Candycorn emoji in hatch messages, including simulated hatches.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.09",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Simulate pet hatch",
				description = "Enter a pet name in Webhook to send a test hatch message with its game data and variants.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.08",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "hatch messages",
				description = "updated hatch embed",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.10.18.07",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Simpler Leader page",
				description = "A compact account roster keeps live sync and handover controls easy to find.",
				icon = "crown",
			},
		},
	},
	{
		version = "2026.10.18.06",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Clearer account role names",
				description = "Fleet controls and status now use the clearer Leader title for the coordinating account.",
				icon = "crown",
			},
		},
	},
	{
		version = "2026.10.18.05",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Account fleet with a Leader account",
				description = "The longest-running account becomes Leader, gets a blue theme and Leader tab, and shares settings live.",
				icon = "crown",
			},
		},
	},
	{
		version = "2026.10.18.04",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Hatch exist counts restored",
				description = "Hatch messages now use the pet name expected by the game's existing-count lookup.",
				icon = "hash",
			},
		},
	},
	{
		version = "2026.10.18.03",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Accurate hatch odds and clean numbers",
				description = "Hatch messages use your active egg luck and variant bonuses, with comma-separated numbers.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.10.18.02",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Shorter webhook label",
				description = "The minimum hatch chance setting is now labeled Minimum Chance.",
				icon = "filter",
			},
		},
	},
	{
		version = "2026.10.18.01",
		releasedAt = "October 18, 2026",
		notes = {
			{
				title = "Egg names in hatch messages",
				description = "Hatch webhooks now show the egg below Origins, using hatch results and the game's egg data.",
				icon = "egg",
			},
			{
				title = "Minimum hatch chance",
				description = "Filter hatch webhooks by final odds using values such as 50m, 50b, or 5t.",
				icon = "filter",
			},
		},
	},
	{
		version = "2026.09.27.12",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Auto-Farm Leaves no longer teleports anywhere",
				description = "It now just equips the Leaves team and pauses Auto Hatch, instead of moving the player to a hardcoded spot.",
				icon = "leaf",
			},
		},
	},
	{
		version = "2026.09.27.11",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Auto Setup Team only ever touches the team named \"Hatch\"",
				description = "It used to maintain whatever team was equipped, including Leaves - now it leaves every other team alone.",
				icon = "team",
			},
		},
	},
	{
		version = "2026.09.27.10",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Quest hatching no longer interrupts Auto-Farm Leaves",
				description = "Season Pass, Guild Quests, and similar hatch quests were teleporting away from the Leaves spot to hatch an egg.",
				icon = "leaf",
			},
			{
				title = "Autumn Rebirth fires the moment it's affordable",
				description = "It shared a once-a-second pass with other Fall Event tasks, so it could sit ready for most of a second before firing.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.09.27.09",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Auto Currency Teams no longer equips a hatch team on its own",
				description = "Its \"hatch\" category reused Auto Setup Team's own logic, so it kept equipping one even with Auto Setup Team off.",
				icon = "team",
			},
		},
	},
	{
		version = "2026.09.27.08",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Safe Mode no longer re-enables Auto Setup Team",
				description = "Turning Safe Mode off could restore an old, stale copy of the setting and re-equip your team.",
				icon = "team",
			},
		},
	},
	{
		version = "2026.09.27.07",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Potion and item icons show up on the dashboard",
				description = "Only two layers of each icon were sent, so anything drawn differently arrived blank.",
				icon = "image",
			},
		},
	},
	{
		version = "2026.09.27.06",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Using an Elixir from the dashboard works",
				description = "Elixirs with no level were looked up as level 1, so the game saw none of them to use.",
				icon = "flask-conical",
			},
			{
				title = "Using many potions at once no longer stops early",
				description = "Each request uses exactly one potion, but the script assumed ten and gave up a tenth of the way.",
				icon = "layers",
			},
		},
	},
	{
		version = "2026.09.27.05",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Shorter changelog entries",
				description = "Every past entry is now one short sentence, and new ones will be too.",
				icon = "list",
			},
		},
	},
	{
		version = "2026.09.27.04",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Inventory Cleanup actually deletes pets now",
				description = "The delete request was missing the amount, so the server never removed anything.",
				icon = "trash-2",
			},
			{
				title = "Cleanup can trim a stack instead of needing to drop it whole",
				description = "It now removes just the copies above your minimum instead of only ever dropping a whole stack.",
				icon = "layers",
			},
			{
				title = "Deleting a pet from the dashboard works",
				description = "The dashboard's delete button fired the same incomplete request, so it never removed anything either.",
				icon = "trash-2",
			},
		},
	},
	{
		version = "2026.09.27.03",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "The same egg no longer shows a different icon on each account",
				description = "Egg icons now come from the egg's own image instead of whatever a search found first.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.09.27.02",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Egg icons on the dashboard are the real ones again",
				description = "Eggs now send their real icon to the dashboard instead of a generic placeholder.",
				icon = "egg",
			},
			{
				title = "Fixed dropdown choices now come from the script",
				description = "The dashboard shows the choices this build supports instead of its own stale copy.",
				icon = "list",
			},
		},
	},
	{
		version = "2026.09.27.01",
		releasedAt = "September 27, 2026",
		notes = {
			{
				title = "Dashboard sync failures now say what is actually wrong",
				description = "A blocked URL, a rejected key and a wrong endpoint no longer all print the same thing.",
				icon = "plug",
			},
		},
	},
	{
		version = "2026.09.26.03",
		releasedAt = "September 26, 2026",
		notes = {
			{
				title = "Dashboard dropdowns that were always empty now fill in",
				description = "Target Rifts, Special Rift Priority, World Chests and Inventory Egg are pickable again.",
				icon = "list",
			},
			{
				title = "Live webhook URL is no longer reported to the dashboard",
				description = "You can still set it from the dashboard, but the saved value is never sent back.",
				icon = "shield-check",
			},
			{
				title = "A custom dashboard host is left alone",
				description = "Startup only fills in an unset endpoint now instead of rewriting it every run.",
				icon = "link",
			},
		},
	},
	{
		version = "2026.09.20.02",
		releasedAt = "September 20, 2026",
		notes = {
			{
				title = "a",
				description = "a",
				icon = "webhook",
			},
		},
	},
	{
		version = "2026.09.20.01",
		releasedAt = "September 20, 2026",
		notes = {
			{
				title = "Added Fall Event automation",
				description = "Autumn rebirths, Leaves farming, prioritised upgrades, Elixir use and Chest opening.",
				icon = "leaf",
			},
		},
	},
	{
		version = "2026.09.19.09",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Fixed the script's startup syntax error",
				description = "The script would not load at all.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.19.08",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Removed remaining Auto Inventory Egg nil-call path",
				description = "The inventory hatch runner is guarded so a missing client API cannot break it.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.09.19.07",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Hardened Auto Inventory Egg remote and hatch checks",
				description = "Guards the hatch-state call so a missing method cannot stop the runner.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.09.19.06",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Fixed Auto Inventory Egg runtime errors",
				description = "Reworked to follow the game's real Auto Exclusive Egg flow.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.19.05",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Inventory Egg hatching is much faster",
				description = "Uses the game's 12-egg batch instead of waiting for the inventory to catch up each time.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.09.19.04",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Bounty Rift uses the current player world",
				description = "Summons now use the world the game reports for you, which the server was rejecting.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.09.19.03",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Force Update for Auto Setup Team",
				description = "Rebuilds your team and equips the current Super Legendary combination on demand.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.19.02",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Auto Setup Team settings now apply immediately",
				description = "Changing any Auto Setup Team option rebuilds and equips straight away.",
				icon = "users",
			},
		},
	},
	{
		version = "2026.09.19.01",
		releasedAt = "September 19, 2026",
		notes = {
			{
				title = "Bounty Rift now summons the actual current bounty",
				description = "It only locks onto a rift that actually matches the bounty egg.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.12.07",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Auto Enchant now actually fills both slots",
				description = "With two targets set it now requires both enchant slots filled before a pet counts as done.",
				icon = "wand-sparkles",
			},
		},
	},
	{
		version = "2026.09.12.06",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Quest hatching is more reliable",
				description = "Quest hatching now confirms the teleport landed before firing, and retries until it has.",
				icon = "egg",
			},
			{
				title = "Auto Hatch returns to your egg immediately after a quest",
				description = "Finishing a quest task returns to your egg at once instead of waiting up to 2 seconds.",
				icon = "corner-up-left",
			},
		},
	},
	{
		version = "2026.09.12.05",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Special Rift Priority is now built from real game data",
				description = "The list reads the game's rift data directly, so new rifts appear without an update.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.09.12.04",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Server tab (new)",
				description = "Live players, uptime, ping and FPS, active events, global boosts, rifts and who is here.",
				icon = "server",
			},
			{
				title = "Server tools",
				description = "Anti-AFK, auto rejoin, server hop, hop to emptiest, join alerts, and copy or join a Job Id.",
				icon = "wrench",
			},
		},
	},
	{
		version = "2026.09.12.03",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Box Condenser (new)",
				description = "Turns every 100 Mystery Boxes into a Condensed one, with a Keep Gems reserve.",
				icon = "package",
			},
			{
				title = "Auto Open Box takes multiple boxes",
				description = "Pick any mix of boxes and it takes turns opening the ones you own.",
				icon = "gift",
			},
		},
	},
	{
		version = "2026.09.12.01",
		releasedAt = "September 12, 2026",
		notes = {
			{
				title = "Guilds tab (new)",
				description = "Shows your guild and weekly quests, works them for you, and claims the rewards.",
				icon = "shield",
			},
			{
				title = "Bubbling actually blows now",
				description = "It only stops when storage is really full now, the same as the game.",
				icon = "circle",
			},
		},
	},
	{
		version = "2026.09.06.34",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Skip Ticket and Pearl Quests: closed the teleport gap",
				description = "Skip is rechecked before any teleport, so a queued run cannot start one anyway.",
				icon = "square-x",
			},
		},
	},
	{
		version = "2026.09.06.33",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Skip Ticket and Pearl Quests now interrupts a run in progress",
				description = "Turning Skip on now stops a ticket or pearl run immediately instead of after it finishes.",
				icon = "square-x",
			},
		},
	},
	{
		version = "2026.09.06.32",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Inventory Cleanup no longer waits for a full inventory",
				description = "It trims any disposable stack over your minimum right away, leaving rare pets untouched.",
				icon = "trash-2",
			},
		},
	},
	{
		version = "2026.09.06.31",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed a crash that broke other tabs on load",
				description = "A helper was called before it existed, which cut off every tab that had not loaded yet.",
				icon = "bug",
			},
			{
				title = "Season Pass Quests now actually get claimed",
				description = "Finished quests are claimed instead of being dropped from the list before anything claims them.",
				icon = "check-check",
			},
		},
	},
	{
		version = "2026.09.06.30",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Guaranteed sell kiosk position for The Overworld",
				description = "Added the real Sell kiosk coordinates as a fallback for when the live scan finds nothing.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.09.06.29",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Reload Script button (new)",
				description = "Downloads the script fresh and reloads immediately, even on the same version.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.06.28",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Rifts tab is actually gone now",
				description = "The tab is no longer created at all, so nothing can bring it back.",
				icon = "trash-2",
			},
			{
				title = "Shadow Leviathan pet always selectable as a reroll target",
				description = "The Leviathan pet is always available to pick now, along with the good Fragments.",
				icon = "target",
			},
		},
	},
	{
		version = "2026.09.06.27",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Removed Claim 4th Rewards",
				description = "Removed the leftover July 4th event toggle and its background claim loop.",
				icon = "trash-2",
			},
			{
				title = "Shadow Leviathan Quest can target a specific reward",
				description = "Added a Target Item picker and an Optimised hatch-only mode, the same as Gem Genie.",
				icon = "target",
			},
			{
				title = "Auto Claim Chest supports multiple chests",
				description = "Select Chest is now multi-select - pick as many chests as you want claimed automatically instead of just one.",
				icon = "package",
			},
			{
				title = "Swapped Overlord Rift for Cloudy Egg Rift",
				description = "Overlord Rift was removed from the game, so it's gone from the Special Rift Priority list, replaced with Cloudy Egg Rift.",
				icon = "refresh-cw",
			},
			{
				title = "Rebirth Machine pets are now a dropdown",
				description = "Pick from a list of every Secret pet the machine accepts instead of typing names.",
				icon = "list-filter",
			},
		},
	},
	{
		version = "2026.09.06.26",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Rifts tab kept reappearing - fixed for real this time",
				description = "The Rifts row stays hidden for the whole session instead of only once.",
				icon = "eye-off",
			},
		},
	},
	{
		version = "2026.09.06.25",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed Auto Rebirth Machine doing nothing",
				description = "The rebirth call was missing an argument the game requires, so every attempt failed silently.",
				icon = "wrench",
			},
		},
	},
	{
		version = "2026.09.06.24",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed bubble quests getting stuck",
				description = "It re-finds the nearest sell kiosk each time instead of trusting a stale one.",
				icon = "bug",
			},
			{
				title = "Stuck Gem Genie quests now force a reroll",
				description = "A quest with no progress for 4 minutes rerolls automatically instead of staying parked.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.06.23",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "All 8 Super Legendary enchants in Auto Setup Team",
				description = "Added Bubble Machine, Burst, Shiny, Mythic, Infinity and Duplication, with their + versions.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.09.06.22",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Actually hid the Rifts tab this time",
				description = "It finds the real sidebar row and hides it instead of guessing at internal names.",
				icon = "eye-off",
			},
		},
	},
	{
		version = "2026.09.06.21",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Setup Team is now one switch",
				description = "The button and toggle are one switch that applies immediately and keeps it applied.",
				icon = "toggle-left",
			},
			{
				title = "Fixed Auto Setup Team ignoring Safe Mode",
				description = "The team logic refuses to run while Safe Mode is on, whatever triggers it.",
				icon = "shield",
			},
		},
	},
	{
		version = "2026.09.06.20",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Hid the Rifts tab",
				description = "Automation keeps running on its last settings, still changeable from the dashboard.",
				icon = "eye-off",
			},
		},
	},
	{
		version = "2026.09.06.19",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Currency Teams (new)",
				description = "Switches to the right saved currency team, or builds one from your best pets.",
				icon = "users",
			},
		},
	},
	{
		version = "2026.09.06.18",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Shadow Leviathan Quest (new)",
				description = "Picks a quest as soon as one is available and completes it, with optional rerolling.",
				icon = "moon",
			},
		},
	},
	{
		version = "2026.09.06.17",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Sell Bubble no longer needs to be near the kiosk",
				description = "It finds the nearest kiosk and snaps there and back to sell.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.09.06.16",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Bubble blowing no longer pauses for hatching",
				description = "Blowing and selling now run freely alongside hatching.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.09.06.15",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "More reliable ticket/pearl pickup collection",
				description = "Ticket farming scans the game's real pickup folder, so it collects more consistently.",
				icon = "coins",
			},
		},
	},
	{
		version = "2026.09.06.14",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed Inventory Cleanup never deleting anything",
				description = "Cleanup was treating every pet as enchanted, so it never found anything to delete.",
				icon = "trash-2",
			},
		},
	},
	{
		version = "2026.09.06.13",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Cleaner changelog",
				description = "Update History shows recent changes at a glance instead of a giant list of buttons.",
				icon = "scroll-text",
			},
		},
	},
	{
		version = "2026.09.06.12",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Mystery boxes and inventory eggs open concurrently",
				description = "Mystery boxes and inventory eggs now open several at once instead of one at a time, so it's much faster.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.09.06.11",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Removed Bubble Competition",
				description = "Regular bubble farming is unaffected.",
				icon = "trash-2",
			},
		},
	},
	{
		version = "2026.09.06.10",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed Auto Update stacking duplicate menus",
				description = "Fixed Auto Update sometimes reloading repeatedly and stacking duplicate menu windows on top of each other.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.06.09",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed Auto Open Box stopping at 10",
				description = "Fixed Auto Open Box stopping early instead of actually opening the full 50 boxes per batch.",
				icon = "gift",
			},
		},
	},
	{
		version = "2026.09.06.08",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed hatching blocking mystery box collection",
				description = "Fixed hatching spamming duplicate requests fast enough to crowd out mystery box opening on the shared channel.",
				icon = "zap",
			},
			{
				title = "Hatching is now event-driven",
				description = "Hatching now fires the instant the cooldown ends instead of waiting for the next poll, with no wasted requests.",
				icon = "gauge",
			},
		},
	},
	{
		version = "2026.09.06.07",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Icons next to every dropdown option",
				description = "Every dropdown in the menu now shows an icon next to each option, matching the game's own icons.",
				icon = "image",
			},
		},
	},
	{
		version = "2026.09.06.06",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Hatch Inventory Egg (new)",
				description = "Added Auto Hatch Inventory Egg, a new section for hatching eggs held as items rather than spawned in the world.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.09.06.05",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed rifts box crash: 'lacking capability Plugin'",
				description = "Fixed a crash in the Current Rifts box caused by how it rebuilt its text labels in the background.",
				icon = "bug",
			},
			{
				title = "Webhook: fixed Secret Luck reading half the real value",
				description = "Fixed the webhook showing roughly half the real Secret Luck value when the game combines it with Infinity Luck.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.06.04",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Fixed rifts box stuck on 'Scanning...'",
				description = "Fixed the rift scan box getting stuck on 'Scanning...' forever after a single error.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.06.03",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Re-enchant threshold",
				description = "Added a 'Re-enchant Below Level' option to re-roll pets that finished enchanting at a low level.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.06.02",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Mystery Box: parallel collection, real 50-box batches",
				description = "Mystery Box collection now happens in parallel and properly opens full batches of 50 instead of stalling.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.09.06.01",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Mystery Box: true instant collection, no teleporting",
				description = "Mystery Box opening now collects each drop instantly with no hitting and no teleporting to it.",
				icon = "zap",
			},
			{
				title = "Auto Setup Team: fixed stalling after one equip",
				description = "Fixed Auto Setup Team stalling after equipping just one pet when the team looked full.",
				icon = "users",
			},
		},
	},
	{
		version = "2026.09.05.09",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Mystery Box batches raised to 50",
				description = "Auto Open Box now opens up to 50 gifts per batch instead of 10.",
				icon = "gift",
			},
		},
	},
	{
		version = "2026.09.05.08",
		releasedAt = "September 6, 2026",
		notes = {
			{
				title = "Auto Setup Team (new, off by default)",
				description = "Added Auto Setup Team, an opt-in tool under Enchant that equips your best shiny pets for you.",
				icon = "users",
			},
			{
				title = "Webhook heading restored",
				description = "Fixed the webhook's pet name heading losing its '# Name' style and reverting to plain bold text.",
				icon = "image",
			},
		},
	},
	{
		version = "2026.09.05.07",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Enchant: instant lock, zero-race",
				description = "Enchanting now locks onto target enchants instantly with no more race conditions, and target matching was tightened up.",
				icon = "lock",
			},
			{
				title = "Mystery Box opening actually works now",
				description = "Fixed Auto Open Box not actually granting rewards - it now waits for and collects each drop properly.",
				icon = "gift",
			},
		},
	},
	{
		version = "2026.09.05.06",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Removed all automatic pet equip/unequip",
				description = "Removed all automatic pet team swapping - the script no longer equips or unequips pets on its own.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.09.05.05",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Rayfield Gen2 1.2.0: Sidebar layout",
				description = "Menu tabs now run down a sidebar instead of across the top, grouped under section headings.",
				icon = "panel-left",
			},
			{
				title = "New elements: Text, Divider, Progress, Console",
				description = "Added new Text, Divider, Progress, and Console elements to the menu.",
				icon = "layout-list",
			},
			{
				title = "Element locking",
				description = "Toggles, sliders, dropdowns, inputs, and buttons can now be locked to block interaction with them.",
				icon = "lock",
			},
		},
	},
	{
		version = "2026.09.05.04",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Auto Update fix: stuck 'latest version' flag",
				description = "Fixed Auto Update getting permanently stuck reporting you're on the latest version even when you're not.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.09.05.03",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "No more auto-equip on load",
				description = "Auto Build Bubble Team now defaults off, so the script no longer swaps your pet team the moment it loads.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.09.05.02",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Auto Update",
				description = "Added Auto Update, which checks for a newer release and reloads automatically, with a manual check button too.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.09.05.01",
		releasedAt = "September 5, 2026",
		notes = {
			{
				title = "Hatch webhook heading fix",
				description = "Fixed the hatch webhook's pet name heading leaving a large gap above User Info.",
				icon = "image",
			},
		},
	},
	{
		version = "2026.09.01.01",
		releasedAt = "September 1, 2026",
		notes = {
			{
				title = "Sky Altar support",
				description = "Added Auto Sky Altar, with cooldown handling and eligible pet selection built in.",
				icon = "cloud",
			},
			{
				title = "Sky Altar special recipe handling",
				description = "Added support for the Rainshine x3 special recipe, correctly picking three distinct pets for it.",
				icon = "sparkles",
			},
			{
				title = "Rebirth configuration compatibility",
				description = "Added a saved Sky Altar setting without touching your existing rebirth settings.",
				icon = "settings",
			},
		},
	},
	{
		version = "2026.08.19.07",
		releasedAt = "August 19, 2026",
		notes = {
			{
				title = "Hatch Webhook Variant Header + Icon Fix",
				description = "Fixed the hatch webhook showing the pet's variant name and icon together properly.",
				icon = "image",
			},
			{
				title = "Hatch Webhook Variant Heading Fix",
				description = "Cleaned up the hatch webhook's title into a compact variant and pet name heading.",
				icon = "heading",
			},
			{
				title = "Per-account config and live webhook isolation",
				description = "Each Roblox account now gets its own settings and webhook message instead of sharing and overwriting one.",
				icon = "users",
			},
			{
				title = "Live Webhook Emoji Layout",
				description = "Updated the live webhook's emojis and layout for hatch speed, luck, uptime, and best hatch.",
				icon = "sparkles",
			},
			{
				title = "Persistent Live Webhook + Hatch Webhook Formatting",
				description = "The live webhook now edits the same Discord message across reloads instead of posting a new one.",
				icon = "radio",
			},
			{
				title = "Hatch request safeguard",
				description = "Hatch requests now fall back to one egg instead of breaking if the max-hatch calculation fails.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.08.15.02",
		releasedAt = "August 15, 2026",
		notes = {
			{
				title = "Targeted rift server hopping",
				description = "Added server hopping for egg rifts, with checked-server history and priority for 4x Egg.",
				icon = "shuffle",
			},
		},
	},
	{
		version = "2026.08.14.05",
		releasedAt = "August 14, 2026",
		notes = {
			{
				title = "Gated special rift priority",
				description = "Special rift priority now only applies while Auto Special Rift is turned on.",
				icon = "circle-dot",
			},
		},
	},
	{
		version = "2026.08.14.01",
		releasedAt = "August 14, 2026",
		notes = {
			{
				title = "Special rift priorities",
				description = "Added priority ordering for Corrupt Shadow, Shadow, Overlord, and Doodle rifts, with 4x Luck still first.",
				icon = "list-ordered",
			},
			{
				title = "Carnival tab removed",
				description = "Removed the Carnival tab and its controls from the interface.",
				icon = "panel-top-close",
			},
		},
	},
	{
		version = "2026.08.02.04",
		releasedAt = "August 2, 2026",
		notes = {
			{
				title = "Version marker update",
				description = "Bumps the active script version and refreshes the release history entry for the latest build.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.08.02.01",
		releasedAt = "August 2, 2026",
		notes = {
			{
				title = "Crystal enchant rerolls",
				description = "Shadow Crystal rerolls now protect your target enchant slots the same way manual rolling does.",
				icon = "wand-sparkles",
			},
			{
				title = "Full shiny enchant teams",
				description = "Equips every shiny Celestial and Secret pet before enchanting and blocks rerolls until the team is full.",
				icon = "team",
			},
		},
	},
	{
		version = "2026.07.31.06",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Visible automation controls",
				description = "Added menu settings for popup closing, Event Board purchases, and the Season Infinite Track.",
				icon = "settings-2",
			},
		},
	},
	{
		version = "2026.07.31.05",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Automatic Crystal Altar",
				description = "Crystal Altar now uses your owned pets and prioritizes the guaranteed Omega Crystal Dragon recipe.",
				icon = "gem",
			},
		},
	},
	{
		version = "2026.07.31.04",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Complete enchant teams",
				description = "Enchanting now counts stacked pet copies properly and fixes partial team equips before starting.",
				icon = "wand-sparkles",
			},
		},
	},
	{
		version = "2026.07.31.03",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Uninterrupted 4x Luck hatching",
				description = "4x Luck egg hatching now takes priority over special rifts and auto-closes in-game prompts.",
				icon = "badge-x",
			},
		},
	},
	{
		version = "2026.07.31.02",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Reliable dashboard updates",
				description = "Update checks now use immutable GitHub commit versions and retry briefly stale downloads.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.07.31.01",
		releasedAt = "July 31, 2026",
		notes = {
			{
				title = "Automatic Event Board and Infinite Track",
				description = "Added automatic Boost Crystal event purchases and auto-starts the Season Infinite Track after completion.",
				icon = "infinity",
			},
		},
	},
	{
		version = "2026.07.28.10",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Cooldown-aware obby selection",
				description = "Obby automation now skips courses on cooldown and starts the hardest one available.",
				icon = "timer-reset",
			},
		},
	},
	{
		version = "2026.07.28.09",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Fast three-key chest draining",
				description = "Obby chests with three keys now open faster, with hatching paused briefly while they drain.",
				icon = "fast-forward",
			},
		},
	},
	{
		version = "2026.07.28.08",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Fully automatic obby cycle",
				description = "Obby automation now runs Hard, Medium, and Easy in order and drains each course's keys.",
				icon = "repeat-2",
			},
		},
	},
	{
		version = "2026.07.28.07",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Server-registered obby runs",
				description = "Obby automation now waits for the game's actual run state before completing or opening chests.",
				icon = "flag",
			},
		},
	},
	{
		version = "2026.07.28.06",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Reliable obby chest opening",
				description = "Obby chests now use the game's real loot interaction and confirm keys were actually consumed.",
				icon = "key-round",
			},
		},
	},
	{
		version = "2026.07.28.05",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Classic Island obby automation",
				description = "Added Classic Island obby automation - pick a difficulty and it completes the course and opens the chest.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.07.28.04",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Roblox register-limit fix",
				description = "Fixed the script sometimes failing to load because a recent update pushed it over Roblox's variable limit.",
				icon = "activity",
			},
		},
	},
	{
		version = "2026.07.28.03",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Instant competition bubble selling",
				description = "Competition mode now sells each bubble right away instead of waiting, while still blowing as fast as possible.",
				icon = "activity",
			},
		},
	},
	{
		version = "2026.07.28.02",
		releasedAt = "July 28, 2026",
		notes = {
			{
				title = "Verified competition planner",
				description = "Competition rewards, team equips, and enchant rerolls now retry until the game actually confirms they worked.",
				icon = "sparkles",
			},
			{
				title = "Strict shiny enchant teams",
				description = "Enchant teams now use Bubble Machine pets first, then shiny Celestials and Secrets - never normal pets.",
				icon = "team",
			},
		},
	},
	{
		version = "2026.07.26.11",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Complete rift luck reporting",
				description = "The dashboard now shows the real luck multiplier for every active rift, even the default 1x ones.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.26.10",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Perfect egg plate positioning",
				description = "Auto Hatch now stands you directly on the egg's plate, falling back to the old safe spot if needed.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.07.26.09",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Accurate 4x luck egg reporting",
				description = "The dashboard banner now shows the real active 4x Luck egg, with its icon, world, and time left.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.26.08",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Safe egg and rift positioning",
				description = "Auto Hatch and rift actions now use each egg or rift's real position instead of a required part.",
				icon = "map-pin",
			},
		},
	},
	{
		version = "2026.07.26.07",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Live rift controls",
				description = "The dashboard now shows real rift icons, 4x egg timers, active events, and confirms its own actions.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.26.06",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Interface loading recovery",
				description = "Fixed the Rifts panel sometimes stopping other tabs from finishing loading.",
				icon = "panel-top",
			},
		},
	},
	{
		version = "2026.07.26.05",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Account startup recovery",
				description = "The script now loads settings, skips the intro, and connects to the dashboard faster on startup.",
				icon = "play",
			},
		},
	},
	{
		version = "2026.07.26.04",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Season quest recovery",
				description = "Season Pass automation now recovers instead of stopping when one quest's data looks broken.",
				icon = "bug",
			},
			{
				title = "Accurate rift scanning",
				description = "Rift scans now hide expired entries and show readable egg and chest names instead of raw IDs.",
				icon = "circle-dot",
			},
		},
	},
	{
		version = "2026.07.26.03",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Rift tracking tab",
				description = "Added a Rifts tab showing active rifts with time left, type, and world, plus teleport and hatch buttons.",
				icon = "circle-dot",
			},
		},
	},
	{
		version = "2026.07.26.02",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Quest bug fix",
				description = "Fixed quests breaking after the skip bubbling quests option was added.",
				icon = "bug",
			},
		},
	},
	{
		version = "2026.07.26.01",
		releasedAt = "July 26, 2026",
		notes = {
			{
				title = "Skip Bubbling Quests option",
				description = "Added a toggle to skip bubbling quests, same as the existing ticket and pearl skip options.",
				icon = "circle-dot",
			},
		},
	},
	{
		version = "2026.07.25.01",
		releasedAt = "July 25, 2026",
		notes = {
			{
				title = "Shiny Celestial enchant priority",
				description = "Shiny Celestials are now equipped and enchanted before shiny Secrets.",
				icon = "sparkles",
			},
			{
				title = "Current team enchant repair",
				description = "Enchanting now always scans your equipped team, even while auto team building is still settling.",
				icon = "wand-sparkles",
			},
		},
	},
	{
		version = "2026.07.24.19",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Reliable inventory cleanup",
				description = "Pet deletion now keeps your configured minimum copies, skips teamed pets, and confirms each deletion.",
				icon = "trash-2",
			},
		},
	},
	{
		version = "2026.07.24.18",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Competition team recovery",
				description = "Competition team creation now retries quickly with different names if one gets rejected.",
				icon = "users",
			},
		},
	},
	{
		version = "2026.07.24.17",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Complete special hatch detection",
				description = "Hatch detection now correctly catches Celestial, Infinity, Void, Secret, and Super Legendary pets.",
				icon = "sparkles",
			},
			{
				title = "No dropped duplicate hatches",
				description = "Fixed the webhook hiding real repeated hatches as if they were duplicates.",
				icon = "bell-ring",
			},
		},
	},
	{
		version = "2026.07.24.16",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Accepted-state bubble scheduler",
				description = "Bubble blowing now fits into hatch cooldowns instead of competing with hatch requests for the same frame.",
				icon = "circle-dot",
			},
			{
				title = "Competition bubble safeguards",
				description = "Bubble Lock now clears automatically, and Infinity Gum is only sold if Auto Sell is on.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.07.24.15",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Competition quest progression",
				description = "Competition quests now wait for a confirmed team before tracking bubble progress.",
				icon = "chart-no-axes-column-increasing",
			},
		},
	},
	{
		version = "2026.07.24.14",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Filter-safe competition team names",
				description = "Competition team names no longer use usernames or long numbers that Roblox tends to filter out.",
				icon = "users",
			},
		},
	},
	{
		version = "2026.07.24.13",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Reliable bubbling while hatching",
				description = "Bubble blowing no longer gets starved out by hatch requests firing too aggressively.",
				icon = "circle-dot",
			},
		},
	},
	{
		version = "2026.07.24.12",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Reliable intro skip",
				description = "The intro skip now waits properly for slow-loading clients instead of firing too early.",
				icon = "fast-forward",
			},
		},
	},
	{
		version = "2026.07.24.11",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Interleaved hatch and bubble scheduler",
				description = "Hatch bursts are now smaller and always leave room for a bubble request in between.",
				icon = "bolt",
			},
			{
				title = "Persistent competition bubbling",
				description = "Bubble and sell checks now keep running during quest automation instead of getting paused.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.24.10",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Automatic bubble teams",
				description = "Auto-builds a bubble team that prioritizes Bubble Machine Super Legendaries and stays enchant-compatible.",
				icon = "sparkles",
			},
			{
				title = "Competition inventory automation",
				description = "Now deletes low-rarity eggs automatically and buys competition fragments before anything else in the shop.",
				icon = "shopping-bag",
			},
		},
	},
	{
		version = "2026.07.24.09",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Bubble Competition automation",
				description = "Added full Bubble Competition automation - team creation, bubbling while hatching, quest rerolls, and reward claims.",
				icon = "sparkles",
			},
			{
				title = "Live team stats",
				description = "The dashboard now shows competition score, rank, reward progress, and each member's contribution.",
				icon = "chart",
			},
		},
	},
	{
		version = "2026.07.24.08",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Smart shrine supplies",
				description = "Dreamer Shrine now rations shards, restocks when possible, and uses free rerolls when out.",
				icon = "brain",
			},
			{
				title = "Capability-safe quests",
				description = "Fixed hatch quests relying on a restricted virtual keyboard call that could break on some executors.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.07.24.07",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Automatic event potions",
				description = "The script now detects the egg you're hatching and keeps the matching event potion active at your best level.",
				icon = "flask-conical",
			},
		},
	},
	{
		version = "2026.07.24.06",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Loader compile fix",
				description = "Fixed low-FPS hatch bursts pushing the loader over its variable limit.",
				icon = "wrench",
			},
		},
	},
	{
		version = "2026.07.24.05",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Low-FPS hatch bursts",
				description = "Hatch requests now burst together in the same frame, scaled to your configured FPS.",
				icon = "gauge",
			},
		},
	},
	{
		version = "2026.07.24.04",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Game-timed hatching",
				description = "Hatching now fires right on the game's cooldown at full capacity, with popups and intros auto-skipped.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.07.24.03",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Full hatch capacity",
				description = "Hatch requests now always use your account's actual maximum egg count.",
				icon = "egg",
			},
		},
	},
	{
		version = "2026.07.24.02",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Maximum hatch speed",
				description = "Hatch requests and the R+E key spam now run on every available cycle for max speed.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.07.24.01",
		releasedAt = "July 24, 2026",
		notes = {
			{
				title = "Higher hatch rate",
				description = "Hatch requests now retry sooner, and key spam presses both R and E.",
				icon = "gauge",
			},
		},
	},
	{
		version = "2026.07.23.12",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Faster hatching",
				description = "Hatch requests now wait for the game's actual response instead of flooding the same cooldown.",
				icon = "gauge",
			},
			{
				title = "Background box opening",
				description = "Mystery boxes now open in small batches in the background without slowing down hatching.",
				icon = "gift",
			},
			{
				title = "Quicker live controls",
				description = "Relay commands and potion use now wait less time between actions.",
				icon = "radio-tower",
			},
		},
	},
	{
		version = "2026.07.23.11",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Config stays in sync",
				description = "New script settings now show up on the dashboard site automatically.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.07.23.10",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Safe Mode",
				description = "Added Safe Mode, which pauses all automation and restores normal rendering without losing your saved setup.",
				icon = "shield-check",
			},
		},
	},
	{
		version = "2026.07.23.09",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Relay connects without reloading",
				description = "Opening connect.bat now picks up already-running accounts and shows a live connection count.",
				icon = "radio-tower",
			},
		},
	},
	{
		version = "2026.07.23.08",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Less idle time",
				description = "Hatching now continues between enchant checks, and stalled quests get skipped sooner.",
				icon = "gauge",
			},
		},
	},
	{
		version = "2026.07.23.04",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Super Legendary priorities",
				description = "You can now choose which Super Legendary enchants count when the script builds your team.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.23.03",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Optional connection relay",
				description = "Added connect.bat as an optional relay for faster dashboard controls and grouped account polling.",
				icon = "radio-tower",
			},
			{
				title = "Faster action updates",
				description = "Potion use and other live actions now show up through the relay without the usual delay.",
				icon = "zap",
			},
		},
	},
	{
		version = "2026.07.23.02",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Automation timing",
				description = "Hatching, potion refreshes, recovery, and inventory cleanup now follow the account's actual game state.",
				icon = "activity",
			},
			{
				title = "More reward claims",
				description = "Added automatic claiming for daily rewards, wheel spins, index rewards, chests, and mastery.",
				icon = "gift",
			},
			{
				title = "Live dashboard settings",
				description = "Account roles and automation settings can now be changed without rejoining the game.",
				icon = "settings",
			},
		},
	},
	{
		version = "2026.07.23.01",
		releasedAt = "July 23, 2026",
		notes = {
			{
				title = "Reward checks cleaned up",
				description = "Mastery, chest, and index claims now only fire when a reward is actually available.",
				icon = "gauge",
			},
			{
				title = "Hatch recovery",
				description = "Repositioning now only kicks in after hatching has actually stopped.",
				icon = "refresh-cw",
			},
		},
	},
	{
		version = "2026.07.22.13",
		releasedAt = "July 22, 2026",
		notes = {
			{
				title = "Enchant team priorities",
				description = "Enchanting now follows your saved Super Legendary order and leaves a matching team alone.",
				icon = "sparkles",
			},
			{
				title = "Fewer enchant requests",
				description = "Pet lookups, equips, and rerolls now respect the game's cooldown instead of spamming requests.",
				icon = "activity",
			},
		},
	},
	{
		version = "2026.07.22.12",
		releasedAt = "July 22, 2026",
		notes = {
			{
				title = "Safer inventory cleanup",
				description = "Cleanup now only deletes low-rarity duplicates and never touches locked, equipped, or top-rarity pets.",
				icon = "shield-check",
			},
			{
				title = "Clearer account activity",
				description = "The dashboard now prioritizes active hatching and reports cleanup status more accurately.",
				icon = "activity",
			},
		},
	},
	{
		version = "2026.07.22.11",
		releasedAt = "July 22, 2026 at 8:42 PM CT",
		notes = {
			{
				title = "Pet totals fixed",
				description = "Fixed Secret, Infinity, Void, and Celestial pet totals sometimes counting wrong.",
				icon = "sparkles",
			},
		},
	},
	{
		version = "2026.07.22.10",
		releasedAt = "July 22, 2026 at 3:03 PM CT",
		notes = {
			{
				title = "Update history",
				description = "The Main tab now lists every past version along with its release time.",
				icon = "history",
			},
			{
				title = "Release details",
				description = "You can now click any past version to read its full release notes.",
				icon = "file-clock",
			},
		},
	},
	{
		version = "2026.07.22.09",
		releasedAt = "July 22, 2026",
		notes = {
			{
				title = "Release notes on Main",
				description = "You can now see the latest changes right from the Main tab.",
				icon = "list",
			},
		},
	},
	{
		version = "2026.07.22.08",
		releasedAt = "July 22, 2026",
		notes = {
			{
				title = "Update popup",
				description = "A popup now shows the release notes once whenever a new version loads.",
				icon = "message-square-more",
			},
			{
				title = "Rayfield Gen2",
				description = "Rebuilt the whole menu on Rayfield Gen2, with native tabs, controls, stats, and popups.",
				icon = "layout-dashboard",
			},
			{
				title = "Live stats",
				description = "Added live tracking for hatch rate, luck, speed, FPS, uptime, and server player count.",
				icon = "chart-no-axes-combined",
			},
			{
				title = "Hatch animation setting",
				description = "Your hatch animation setting now applies on join and sticks around after reloads.",
				icon = "egg",
			},
			{
				title = "Dynamic dropdowns",
				description = "Egg, shop, fragment, box, enchant, and team dropdowns now refresh from live game data.",
				icon = "list-filter",
			},
			{
				title = "Performance controls",
				description = "Added minimum graphics, an FPS cap, and cleaner render-distance handling for better performance.",
				icon = "gauge",
			},
		},
	},
}
end
end
}
