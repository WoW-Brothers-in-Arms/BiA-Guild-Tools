# Changelog

New entries go under `## Unreleased`. Before tagging a release, rename that heading to the version
(e.g. `## 1.1.0 (2026-11-12)`) – the release workflow uses that section as release notes on GitHub
and CurseForge and stops if it is missing.

## Unreleased

- Reputation Tracker: the window also counts the items to turn in for reputation in your bags (e.g. *Deadwood Headdress Feather 13/5 · turn in 2× (+100)*), green once they are enough, and a chat line says when another turn-in is full (can be switched off). The faction's bar shows the reputation they would add as a hatched part, its tooltip the percentage now and with the items; a green check mark means they are enough for the next standing. Covers Timbermaw Hold, Argent Dawn (Scourgestones), Cenarion Circle (Encrypted Twilight Texts), Thorium Brotherhood and Zandalar Tribe (coins). Looting such an item brings its faction into the window.
- Reputation Tracker: opens also from Titan Panel (entry "BiA Reputation"); its tooltip lists what you can turn in, its right-click menu resets the session.
- Reputation Tracker: can turn in the reputation items by itself when you talk to the NPC (e.g. *Feathers for Nafien*), as often as they are enough. Off by default, on the settings page; hold Shift to skip it. Crafting materials such as Lava Cores are never turned in automatically.
- New tool **Item Tooltips** (off by default, `/bia tooltip on` or on the settings page): hides the line "<Made by …>" in the tooltips of crafted items.
- Settings page: the tools are grouped in three tabs (Guild, Items & Gear, Combat & Reputation) in place of one long list. Fixed: options with long texts overlapped.

## 1.7.0 (2026-12-23)

- New tool **Reputation Tracker** (`/bia rep`): for reputation farming, a tidy chat line per gain (amount, progress in the standing, how many more to the next standing, rate per hour) in place of the game's message, and a small window with bars for the factions you gained with last, rate per hour and time to the next standing.
- Fixed: Target Macro – the red X brought up the game's "ForceTaint_Strong was blocked" dialog: `SetRaidTarget` is protected in WoW: Forever and may not run from a `/run` line. The macro now uses `/cleartarget`, `/tar Name`, `/cleartarget [dead]` (a dead unit is no target and gets no X) and `/tm [exists] !7`; the old `/run` line is replaced the next time you apply a name.

## 1.6.0 (2026-12-20)

- New tool **Riding Gear** (off by default, `/bia mount on`): when you get on a mount it puts on your Carrot on a Stick, when you get off it puts the trinket from before back on. If you get off in combat, it switches back once combat ends (the game doesn't allow changing trinkets in combat). Instead of only the carrot it can put on an equipment set from the equipment manager (`/bia mount set <name>`); getting off then puts back exactly the items the set replaced.
- New tool **Target Macro** (`/bia tar`): a small dialog to change the name in your target macro without the macro window – type a name or take your current target, press Enter, and the macro on your action bar targets the new name and marks it with the red X. Other lines of the macro stay as they are; in combat the name is written once combat ends. Opens also from Titan Panel and from an optional minimap button.
- Settings page: the list of tools scrolls when it is longer than the settings window.
- Guild Recipes: recipe tables for client build 1.60.1.71542 (7 new recipes, some recipes in other categories).

## 1.5.0 (2026-11-20)

- Guild Recipes: a small speech bubble next to every crafter who is online opens a whisper to them, with "Hi! Could you please craft [item] for me?" already typed in (German: "Hallo! Kannst du mir bitte [Item] herstellen?"). Nothing is sent until you press Enter. If the crafter is an alt and the player is online on another character, the whisper goes there.
- Fixed: the Reagent Bag tool could bring up the game's "AddOn tried to call a forbidden function" dialog – e.g. on right-clicking a potion in your bags or buying bank slots. It opened the reagent bag from addon code, which tainted the game's bag windows. Now it puts the keys of "Toggle Backpack" (e.g. B) on the game's own "Open All Bags", which includes the reagent bag. A click on the backpack button no longer opens the reagent bag.
- Markers: the panel has a tab on its left side to drag it by – easier than finding the narrow edge between the buttons. Right-click on the tab opens the menu (move / lock).

## 1.4.0 (2026-11-13)

- Guild Recipes: recipes of professions you don't have yourself are now grouped under their real categories (e.g. "Cloaks", "Everyday Meals") instead of all landing in "Other". The game names categories only of your own professions; the addon now brings the names of all categories along (English and German).
- Guild Recipes: categories are listed in the same order as in the game's profession window, "Other" always last.
- Guild Recipes: you no longer need to open a profession window. The addon brings the list of all recipes with their categories along and reads your recipes for every crafting profession right after login, also on alts. The reminder to open a profession window is gone.
- Guild Recipes: sharing recipes takes far fewer addon messages – a character with all recipes of Leatherworking, Tailoring, Cooking and First Aid now needs 2 messages instead of 18. Since every addon brings the full recipe list, only one bit per recipe is sent.
- This changes how Guild Recipes talks to other players: players on 1.3.0 and on this version don't see each other's recipes until both have updated.
- Guild Recipes and Addon Versions: a refresh button in the window's header syncs right away – it sends your data and asks the guild members online for theirs (like `/bia recipes sync`). After a click it rests for 15 seconds.
- Fixed: Markers – moving the mouse over the panel's symbols in combat brought up the game's "AddOn blocked" dialog.

## 1.3.0 (2026-11-12)

- New tool **Fishing Pole**: cast Fishing without a fishing pole and the tool puts one on from your bags – cast Fishing again to fish. A movable **Switch back** button puts your weapons from before back on, also in combat (`/bia fishing back`).
- New tool **Markers**: `/bia marker` shows a small one-row panel for target markers, ground markers (a switch picks which), ready check and pull timer, with the addon's own symbols. Right-click on its frame to move or lock it; right-click on the pull button for its duration. By default it shows only in a group.
- New tool **Guild Recipes**: `/bia recipes` (or the second tab on the right edge of the guild window) shows per profession which recipes guild members with the addon know, with the reagents and who can craft them – also on which character an alt's owner is online right now.
- Your recipes are read when you open a profession window. After that, alts with the same profession and newly learned recipes are picked up without opening it again.
- All windows have a new look that follows the game's own panels: a header with icon, title, key figures, search and "Only online". Lists are striped.
- Alts window: one row per player on the left, their characters on the right. The row shows whether the player is online, also on another character.
- Alts window: the guild note (where guilds write the player's name) shows behind each player, and the search finds players by it.
- Addon Versions window: members are grouped by version with "current" or "outdated", and offline members show when they were last seen.
- Far fewer addon messages: after login everyone sends one short status (version, a checksum of the professions, the time the alts group last changed, for officers a checksum of their assignments) instead of all their data. Only what is missing or outdated is asked for and sent. Officers no longer send all their assignments at every login.
- This changes how the tools talk to each other: players on 1.2.x and on this version don't see each other's professions and alts reliably until everyone has updated. Players on 1.2.x still get the update notice.
- Less work in the background, mostly noticeable in large guilds: Alts handles bursts of guild roster updates together and no longer redraws when a guild mate sends a group it already has; Professions no longer searches all stored members for every roster row without data.
- Fixed: Alts could send your group twice right after login.
- Professions: unchanged professions are no longer sent again every few minutes.
- Professions: data is only accepted for the character that sent it (checked against the guild roster), so nobody can overwrite someone else's professions.
- Alts: assignments by officers that could not be sent (e.g. in a raid) are sent later instead of being lost.
- An error in one tool no longer keeps the other tools from reacting to the same game event.
- Internal: the tools share one guild roster cache and one set of window parts; `/bia <tool> debug` is handled in one place.

## 1.2.0 (2026-11-11)

- New tool **Alts**: pick your main once and the addon links your other characters for the guild. Shown in the guild roster as its own column, in the roster tooltip and in the window `/bia alts`.
- Alts: a tab on the right edge of the guild window opens the alts window.
- Alts: click your lit crown again (or `/bia alts main clear`) to take back your main choice.
- Alts: the guild master and officers can link characters for others (e.g. members without the addon) with a right-click in the guild roster or the `/bia alts` window; *Alt of …* opens a name search. A player's own choice always wins.
- Alts: after login a short hint asks for your main if none is chosen and asks you to put your name in an empty guild note (*Don't ask again* turns it off; `/bia alts hint` turns it back on).
- The guild roster has a new dropdown at the top right to switch the extra column between Professions, Alts and Off.
- Fixed: the reminder to delete the old `BiaGuild` folder appeared at every login even though the folder was no longer installed.

## 1.1.0 (2026-11-11)

- The addon is now called **BiA Guild Tools** and is available on CurseForge.
- The addon now runs in **World of Warcraft: Forever** only; Retail is no longer supported.
- The addon folder is now `BiAGuildTools` (was `BiaGuild`). If the old folder is still installed, your settings and saved guild data are taken over on the next login, the old addon is turned off and you are reminded to delete it.
- Texts follow the game client's language: English, or German in a German client.
- All commands now start with `/bia` followed by the tool, e.g. `/bia prof column` or `/bia version`.
- Commands are now English only: `/bia-berufe` is now `/bia prof`, and the German words (`an`, `aus`, `hilfe`, `spalte`, `sek`, `/bia optionen`) are gone. Use `on`, `off`, `help`, `column` and `/bia options`.
- New tool **Addon Versions**: `/bia version` opens a window showing which members run which version, you get a hint in chat when someone has a newer one, and the guild roster tooltip shows the version of members who use the addon.
- New tool **Deposit Reagents** (WoW: Forever): adds a "Deposit Reagents" button to your bank, like the one in Retail. Also available as `/bia bank deposit` for bag addons that replace the bank window.
- New tool **Reagent Bag** (WoW: Forever): the reagent bag now opens and closes together with your backpack. In Forever, B is bound to "Toggle Backpack", which leaves the reagent bag closed; your key bindings stay as they are. Turn it off with `/bia bags off`.
- `/bia prof <profession>` (who in the guild has a profession) is gone. Use the Professions column in the guild roster instead.
- The settings page has a switch for professions in the tooltip (same as `/bia prof tooltip`).
- The Professions column now always shows main professions only; Cooking, Fishing and First Aid show in the tooltip. The switch for them in the column (`/bia-berufe sek`) is gone.
- Fixed: members who asked for the guild's professions sometimes got no answer when a broadcast was already scheduled (e.g. right after a skill-up).

## 1.0.1 (2026-11-10)

- Fixed: in WoW: Forever no profession data from other members arrived, because the game reports sender names as "Name Realm" instead of "Name-Realm".
- Addon messages the game refuses are now sent again.
- Members are also matched by name when the roster gives no matching GUID.
- New commands `/bia-berufe status` and `/bia-berufe debug`.

## 1.0.0 (2026-11-10)

First guild release for WoW: Forever and Retail.

- Guild professions: every member running the addon shares their professions with the guild. They show up as a column in the guild roster and in the member tooltip.
- Skill levels only show for members who use the addon; for others only the profession is shown.
- The roster tooltip always shows the full member info (name, rank, level, race, class, zone, note).
- Settings page under Esc → Options → AddOns with a switch for each tool.
