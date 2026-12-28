# BiA Guild Tools

A collection of small World of Warcraft tools for the guild **Brothers in Arms (BiA)**.
Runs in **World of Warcraft: Forever** (interface 16001) only.

## Installation

**CurseForge:** [BiA Guild Tools](https://www.curseforge.com/wow/addons/bia-guild-tools) – install it with the CurseForge app or any addon manager that supports CurseForge.

**WowUp:** "Install from URL" → `https://github.com/WoW-Brothers-in-Arms/BiA-Guild-Tools`. Updates arrive automatically.

**Manually:** download `BiAGuildTools-x.y.z.zip` from the [releases](https://github.com/WoW-Brothers-in-Arms/BiA-Guild-Tools/releases/latest), unzip it and copy the `BiAGuildTools` folder into the game's AddOns folder:

`World of Warcraft/_forever_/Interface/AddOns/BiAGuildTools`

For development, a symlink to the folder in this repo is more convenient:

```bash
ln -s "$PWD/BiAGuildTools" "/Applications/World of Warcraft/_forever_/Interface/AddOns/BiAGuildTools"
```

**Upgrading from 1.0.x:** the addon folder used to be called `BiaGuild`. Delete `Interface/AddOns/BiaGuild` after installing. If it is still there on your next login, BiA Guild Tools takes over your settings from it, turns it off and reminds you to delete it.

## Commands

| Command | What it does |
|---|---|
| `/bia` | Overview of all tools, whether they are on or off, and their commands |
| `/bia <tool> on` / `off` | Turn a tool on or off right away |
| `/bia <tool> help` | Show the tool's commands |
| `/bia options` | Open the settings page |

The game's settings (Esc → Options → AddOns → BiA Guild Tools) show the version and description, and each tool can be turned on or off there. The tools are grouped in three tabs: Guild, Items & Gear, Combat & Reputation.

## Tools

### Guild Professions (`/bia prof`)

Shows guild members' professions in the guild roster: as its own **Professions** column in the full roster and with skill levels in the tooltip.
The game does not pass other players' professions to addons. So every member running BiA Guild Tools sends their professions to the guild via addon message. **Skill levels only show for members who use the addon.**

- `/bia prof column`: Professions column in the guild roster on/off
- `/bia prof tooltip`: professions in the tooltip on/off
- `/bia prof sync`: request fresh data from the guild
- `/bia prof status`: show stored data of other members
- `/bia prof debug`: log addon messages in chat (for troubleshooting)

The tooltip can also be switched on the settings page (Esc → Options → AddOns → BiA Guild Tools).

### Addon Versions (`/bia version`)

Shows which guild members run which version of BiA Guild Tools. When a member has a newer version than you, you get a hint in chat once per session. The guild roster tooltip shows the version of members who use the addon.

- `/bia version`: open the overview window (online members only, or everyone with the checkbox; green = newest, yellow = outdated, grey = no answer)
- `/bia version debug`: log addon messages in chat (for troubleshooting)

Members still on 1.0.x show as "–" (no answer), since those versions don't answer yet.

### Deposit Reagents (`/bia bank`)

Adds the **Deposit Reagents** button from Retail to your bank. WoW: Forever runs the modern bank window and the game function behind Retail's button, but leaves the button out. The button sits at the bottom left of the character bank tab, next to the gold display, and calls that same function, so the game decides what to deposit, just like in Retail.

If the game doesn't offer auto deposit, the tool moves every trade good (cloth, herbs, ore and bars, leather, elementals, meat …) from your bags into the bank itself, onto existing stacks first. Grenades and devices stay in your bags. When the bank is full, the chat tells you how many stacks are left.

- `/bia bank deposit`: the same as the button, for bag addons that replace the bank window (the bank must be open)

### Alts (`/bia alts`)

Shows which characters belong to the same player. You only pick your main: the addon remembers every character on your account that has logged in while in the guild and shares the group with the guild via addon message. **Only members who use the addon show up as linked.** Characters on another WoW account (WoW1/WoW2) are not linked.

- In the guild roster, a dropdown at the top right switches the extra column between *Professions*, *Alts* and *Off*. The Alts column shows a crown for a main, "» Main name" for an alt and "(Main?)" while the player hasn't picked a main yet (then their highest-level character counts as main).
- The roster tooltip names the main and lists the player's other characters.
- `/bia alts`: open the overview window – one row per player with their guild note (search finds names and notes), your own characters on top; the chosen player's characters show on the right. There you click a crown to pick your main, and the lit crown again to take it back. The guild window also gets a tab on its right edge (below Blizzard's guild tabs) that opens and closes it.
- **Guild master and officers** (rank 1) can link characters for others, e.g. members without the addon: right-click a member in the guild roster (submenu *BiA Alts*) or in the window → *Alt of …* (search by name or guild note – the field starts with the character's note – and pick the main), *Mark as main* or *Remove assignment*. Every officer with the addon passes these links on, so they reach everyone. A player's own choice always wins: characters someone linked themselves can't be assigned, and the tooltip names the officer for assigned links.
- `/bia alts main [name]`: make the current (or the named own) character your main
- `/bia alts main clear`: take back your main choice
- `/bia alts hint`: show the login hint again – after login it asks for your main (none chosen) and reminds you to put your name in an empty guild note (the same on all your characters), until you click *Don't ask again*
- `/bia alts tooltip`: alts in the tooltip on/off
- `/bia alts sync`: request fresh data from the guild
- `/bia alts debug`: log addon messages in chat (for troubleshooting)

### Guild Recipes (`/bia recipes`)

Shows who in the guild can craft what. Every member with the addon shares the recipes they know; you pick a profession and see its recipes by category, and for the chosen recipe the reagents and everyone who can craft it. **Only members who use the addon show up.**

- Your recipes are read right after login, for every crafting profession and on every character, without opening a profession window. The addon brings the list of all recipes and their categories along (from the game's own data); newly learned recipes are picked up at once.
- `/bia recipes`: open the window – professions on the left, recipes in the middle, the chosen recipe's item, reagents and crafters on the right. A crafter counts as reachable when any character of that player is online ("online on …"). The guild window also gets a second tab on its right edge that opens and closes it.
- `/bia recipes sync`: request fresh data from the guild
- `/bia recipes status`: how many members and recipes are stored
- `/bia recipes debug`: log addon messages in chat (for troubleshooting)

### Reagent Bag (`/bia bags`)

Opens and closes the reagent bag together with your backpack. In WoW: Forever, **B** is bound to "Toggle Backpack" by default, which opens only the backpack (or the combined bags) but not the reagent bag; only "Open All Bags" (**Shift-B**) includes it. This tool puts the keys of "Toggle Backpack" (e.g. **B**, **F12**) on "Open All Bags" while you have a reagent bag, so they open it too. It uses a temporary override binding: your saved key bindings stay as they are, and `/bia bags off` gives the keys back. A click on the backpack button still opens only the backpack.

- `/bia bags on` / `off`: turn it on or off

### Markers (`/bia marker`)

A small one-row panel for raids and dungeons. A switch on the left picks **Target** or **Ground**: the eight symbols then mark your target (click: set or take off, right-click: take off) or place ground markers (click, then place the marker on the ground), and the button after them removes all target markers or all ground markers. On the right sit the ready check and the pull timer (right-click: duration). The symbol your target carries has a gold frame, a ground marker that lies has a green dot, and buttons you may not use right now are greyed out. The switch also works in combat.

Who may do what follows the game's raid manager: in a party everyone may mark, in a raid only the leader and assistants; the ready check and pull timer need the party leader or a raid leader/assistant. Right-click on the panel's frame chooses **Move** or **Lock**. Target and ground markers use the game's secure buttons (both are protected in WoW: Forever), so the panel can't be moved, shown or hidden during combat. The symbols are the addon's own (`scripts/make-marker-icons.py`).

- `/bia marker`: show or hide the panel
- `/bia marker lock` / `unlock`: lock the panel or make it movable
- `/bia marker reset`: move it back to its starting place
- `/bia marker pull <seconds>`: the pull timer's duration (default 10)
- Settings page: "Show the panel only in a group" (on by default)

### Fishing Pole (`/bia fishing`)

Cast **Fishing** without a fishing pole and the tool puts one on from your bags (the one you used last, else the first it finds). The game refuses that first cast, because Fishing needs an equipped pole; cast Fishing a second time to fish. A single click can't do both: addons may equip items but not cast spells, and even a macro with `/equip` and `/cast` needs two clicks in WoW: Forever, because the new pole doesn't count within the same click.

Before putting the pole on, the tool remembers your main hand and off hand. A **Switch back** button then appears; a click puts both back on, also in combat. The game doesn't allow changing equipment while you fish, so a click during fishing waits until you stop and then switches back. Drag the button to move it; it remembers its place and the weapons to put back across a `/reload`. It disappears once you switch back or put on another weapon yourself.

- `/bia fishing back`: put the weapons from before back on (same as the button)
- `/bia fishing reset`: move the button back to its starting place
- `/bia fishing on` / `off`: turn it on or off

### Riding Gear (`/bia mount`)

Off by default – turn it on with `/bia mount on` or on the settings page. When you get on a mount, the tool puts on your **Carrot on a Stick** from your bags (in the upper trinket slot, or the lower one if you pick that on the settings page). When you get off, it puts the trinket from before back on. It remembers that trinket across a `/reload` and a logout.

Instead of only the carrot, it can put on an **equipment set** from the game's equipment manager (character window), e.g. the carrot plus gloves and boots with riding enchantments: `/bia mount set <name>`. Getting off puts back exactly the items the set replaced – not a second, fixed set, so whatever you wore before comes back.

The game doesn't allow changing trinkets and armor in combat, while casting or while dead. If you get off in combat (or are knocked off), the riding gear stays on until combat ends, then the tool switches back. Mounting itself isn't possible in combat. A trinket with a use effect starts a 30-second cooldown when it is put on, so it can't be used right after getting off – pick the slot of a trinket without one. On a flight path nothing changes. A slot that was empty before keeps the riding gear, and a slot where you put on something else while riding is left alone.

- `/bia mount`: what the tool puts on
- `/bia mount set <name>`: put on this equipment set while riding instead of only the carrot
- `/bia mount set off`: only the carrot again
- `/bia mount on` / `off`: turn it on or off
- Settings page: "Put the carrot into the lower trinket slot"

### Target Macro (`/bia tar`)

Changes the name in a target macro on your action bar without the game's macro window. `/bia tar` opens a small dialog: type the name (or click **Current target**) and press Enter. The tool writes it into the macro's first `/tar` line and leaves the other lines alone. Conditions such as `/tar [nodead] Name` are kept. If the macro has no `/tar` line, one is added at the top. By default the tool also puts the **red X** on the target: `/cleartarget` before the `/tar` line, `/cleartarget [dead]` and `/tm [exists] !7` after it. A `/tar` that finds nobody leaves no target, so the unit you had targeted before isn't marked (hostile, neutral and friendly units alike); a dead unit is dropped again and gets no X; and `!7` keeps the X on a unit that has it already. `SetRaidTarget` is protected in WoW: Forever, so the macro can't do this with `/run`. A macro that marks already (`/tm`, `/targetmarker`) gets no second line.

By default it edits a macro called "BiA Target" (German: "BiA Ziel"). It shows the Hunter's Mark icon. If it doesn't exist, it is created on the first Apply and put on your cursor – click an action bar slot to place it. The macro icon in the dialog can also be dragged to the action bar. `/bia tar macro <name>` makes the tool edit one of your own macros instead.

The game doesn't allow changing macros in combat: a name entered in combat is written once combat ends. `/tar` also finds partial names ("Rag" finds "Ragnaros") and may hit the wrong unit; the option "Write /targetexact" only targets the exact name.

The dialog also opens from **Titan Panel** (or any other LibDataBroker display; the tool registers a launcher when such an addon is installed) and from an optional **minimap button** (drag it along the minimap's edge).

- `/bia tar`: open or close the dialog
- `/bia tar <name>`: write this name into the macro right away
- `/bia tar macro <macro name>`: edit this macro
- Settings page: "Also mark the target with the red X" (on by default), "Write /targetexact", "Show a minimap button" (both off by default)

### Reputation Tracker (`/bia rep`)

For reputation farming. Every gain gets one chat line instead of the game's message, e.g. *Thorium Brotherhood +25 · Friendly 1259/6000 (20 %) · 190× more · 1500/h*: the amount, where you stand in the current standing, how many more gains of that size to the next standing and, after a while, the rate per hour. A small window shows bars for the three factions you gained with last: standing, gain this session, rate per hour and time to the next standing. It shows itself on the first gain or turn-in item; once you close it, it stays closed until `/bia rep`.

The tool finds a gain by comparing each faction's standing before and after, so it works even when the game hides the chat text from addons (e.g. in combat). The game's message is hidden only when the tool could read it; a faction under a collapsed header in the reputation pane gets the amount from that message.

The window also lists the items to turn in that are in your bags, e.g. *Deadwood Headdress Feather 13/5 · turn in 2× (+100)*: green once they are enough, with the item's tooltip on hover, and a chat line says so each time another turn-in is full. It knows Timbermaw Hold (feathers, beads, Legashi horns, Blackmaw pouches), Argent Dawn (Scourgestones), Cenarion Circle (Encrypted Twilight Texts), Thorium Brotherhood (Dark Iron Residue and Ore, Core Leather, Fiery and Lava Core, Blood of the Mountain) and Zandalar Tribe (coin sets). The hatched part of a faction's bar is the reputation those full turn-ins would add; hovering the bar shows the percentage now and with those items, and a green check mark on the bar means they are enough for the next standing. The bank doesn't count, the reputation is without bonuses, and the tool doesn't check whether you have unlocked the turn-in quest. The table is in `Modules/Reputation/TurnIns.lua`.

**Automatic turn-in** (settings page, off by default): talk to the NPC and the tool hands in the items as often as they are enough, e.g. *Feathers for Nafien*. Only the repeatable quests in its table and only if they want nothing else; crafting materials (Dark Iron Ore, Core Leather, Fiery and Lava Core, Blood of the Mountain) are never handed in by themselves. Hold Shift while talking to the NPC to skip it. It is off because kills stop giving reputation at some standing while turn-ins go on, so saving the items can be better.

The window also opens from **Titan Panel** (or any other LibDataBroker display); the launcher's tooltip lists what you can turn in, a right-click offers to reset the session.

- `/bia rep`: show or hide the window
- `/bia rep reset`: start a new session (gains and rate per hour)
- Settings page: "Hide the game's reputation message", "Show the window on the first gain or turn-in item", "Chat line when you have enough items for another turn-in" (on by default), "Turn in reputation items automatically when talking to the NPC" (off by default)

### Item Tooltips (`/bia tooltip`)

Off by default – turn it on with `/bia tooltip on` or on the settings page. It hides the line "<Made by …>" in the tooltips of crafted items, also in linked and compared items. Gift lines ("<Gift from …>") stay.

- `/bia tooltip on` / `off`: turn it on or off

## Checks and tests

`scripts/check.sh` runs [luacheck](https://github.com/lunarmodules/luacheck) (static analysis, settings in `.luacheckrc`) and the [busted](https://lunarmodules.github.io/busted) tests in `spec/`. The tests run with LuaJIT (Lua 5.1, like the game) against a small fake of the WoW client (`spec/support/wow.lua`): it loads the addon in TOC order and lets a test log in, run `/bia` commands, receive addon messages and move the clock forward.

Setup, once:

```bash
brew install luarocks luajit
luarocks --lua-version=5.1 --local install busted
luarocks --lua-version=5.1 --local install luacheck
git config core.hooksPath .githooks
```

The last line turns on `.githooks/pre-push`: it runs `scripts/check-game-data.sh` and `scripts/check.sh` whenever a release tag (`v*`) is pushed and stops the push if a check fails. Other pushes are not checked. When the addon starts using a new game global, add it to `read_globals` in `.luacheckrc`.

## Releasing a new version

While working, add player-facing changes to `CHANGELOG.md` under `## Unreleased`. Then:

1. If Forever's client has a new build since the last release (`Version` of product `wowf` in `/Applications/World of Warcraft/.build.info`), refresh the recipe tables: `python3 scripts/make-recipe-data.py <build>`. They come from the game's own tables on wago.tools; the pre-push hook stops a release whose tables don't match the installed client. `RecipeOrder.lua` fixes each recipe's place in the recipe messages between players: the script only appends new recipes to it, so never edit or re-sort it by hand.
2. Bump `## Version:` in `BiAGuildTools/BiAGuildTools.toc`, rename `## Unreleased` in `CHANGELOG.md` to the version (e.g. `## 1.1.0 (2026-11-12)`) and commit
3. Create and push a tag: `git tag v1.1.0 && git push origin main v1.1.0` – the pre-push hook runs the checks first (see above)

The workflow `.github/workflows/release.yml` checks that the tag matches the TOC version and that `CHANGELOG.md` has a section for it, builds the zip and creates the GitHub release with that section as release notes. It then uploads the same zip to CurseForge with the same changelog. Tags containing `beta` or `alpha` (e.g. `v1.2.0-beta1`) become beta or alpha files there.

The CurseForge upload needs, under the repository's Settings → Secrets and variables → Actions:

- secret `CF_API_KEY`: a token from curseforge.com → Account → API Tokens
- variable `CF_PROJECT_ID`: the project ID from the CurseForge project page ("About Project")

Without them the upload is skipped. The game versions come from `## Interface:` in the TOC (`16001` → `1.60.1`); versions CurseForge doesn't list are skipped with a warning.

## Structure

```
BiAGuildTools/
├── BiAGuildTools.toc     ← loads the core and all modules
├── Core.lua              ← module system, events, addon messages, commands, saved data
├── Settings.lua          ← page in the game's settings
├── RosterTooltip.lua     ← shared guild roster tooltip; tools add their own section
├── RosterColumn.lua      ← shared extra column in the guild roster and its dropdown
├── Locales/              ← texts by key: enUS.lua (base) and deDE.lua
├── Media/Icon.tga        ← icon in the addon list (guild crest from the bia-2 portal, 64×64)
└── Modules/
    ├── Professions/      ← module "professions"
    ├── Version/          ← module "version"
    ├── Alts/             ← module "alts" (Groups.lua: data logic, Window.lua: overview)
    ├── Bank/             ← module "bank"
    ├── Bags/             ← module "bags"
    ├── Markers/          ← module "markers" (Markers.lua: rules and commands, Panel.lua: the panel)
    ├── Fishing/          ← module "fishing"
    ├── Mount/            ← module "mount"
    ├── Target/           ← module "target"
    ├── Tooltip/          ← module "tooltip"
    └── Reputation/       ← module "rep" (TurnIns.lua: turn-in items and counting, AutoTurnIn.lua: automatic turn-in)
spec/                     ← busted tests (not part of the release zip)
└── support/wow.lua       ← fake WoW client for the tests
scripts/check.sh          ← luacheck + busted
scripts/check-game-data.sh ← recipe tables made from the installed client build?
scripts/make-hatch.py     ← hatching of the reputation bars (Media/Hatch.tga)
scripts/make-recipe-data.py ← recipe tables (Modules/Professions/Categories.lua, Recipes.lua, RecipeOrder.lua) from the game's data
.githooks/pre-push        ← runs the checks before a release tag is pushed
```

To add a tool, create a folder under `Modules/`, add its files to `BiAGuildTools.toc` and its key to a tab in `TABS` (`Settings.lua`).
How a module is built is described at the top of `Core.lua`.
Each tool registers its command with `M:RegisterSlash("<name>", ...)` and is then reachable as `/bia <name>`. `on`, `off` and `help` are reserved in every tool command; `options`, `settings` and `help` can't be tool names.

## Translations

Texts shown to players live in `Locales/` and are used by key, e.g. `L.PROF_STATUS_COUNT:format(n)`.

- `enUS.lua` holds every key in English and is always loaded.
- `deDE.lua` overwrites the keys it translates when the client runs in German. A key missing there shows in English.
- Keys are grouped by tool and start with its prefix (`PROF_…`); texts with values use placeholders (`%s`, `%d`).

For a new text, add the key to `enUS.lua` first, then to `deDE.lua`. For another language, add e.g. `Locales/frFR.lua` (guarded by `if ns.Locale ~= "frFR" then return end`) and list it in the TOC after `enUS.lua`. Commands and debug output stay in English.
