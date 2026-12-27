# Reputation Tracker: turn-in items (design)

**Why:** While farming reputation you shouldn't have to open your bags to see how many turn-in items (e.g. Deadwood Headdress Feathers) you have and whether they are enough. Approved by Paul on 2026-12-27.

**What**
- Each faction in the window gets a line per turn-in item in the bags: icon, name, count/needed; green with "turn in N× (+rep)" when it is enough, else grey. Hovering shows the item's tooltip (for a coin set: each coin with its count).
- The bar shows the reputation of all full turn-ins as a hatched part after the filled one, up to the end of the current standing.
- One chat line each time another turn-in becomes full (5, 10, 15 ...). Can be switched off. No sound.
- Looting such an item brings its faction to the front of the window, like a gain. At most three factions; free places go to factions you carry items for (so `/bia rep` is useful right after login).
- Bags only, not the bank: you can't turn in from there.
- Coin sets (Zandalar): the complete set of three counts.
- "You can", not "you should": saving items until kills stop giving reputation can be better.
- No lines and no signal at the end of the highest standing, or past an item's last standing.

**Automatic turn-in** (added the same day, option, off by default): talking to the NPC hands in the items as often as they are enough. Only quests listed by ID that want nothing but the listed items; Shift skips it; it stops at a choice of rewards or money to pay. Crafting materials (Thorium Brotherhood) are never handed in automatically. Whether the NPC's list opens again after each turn-in has to be seen in game.

**Not included:** cloth and crafted goods, turn-ins that also need other materials (Incendosaur Scale, Cenarion briefings, Argent Dawn writs and insignias), the bank, quest prerequisites (the tool doesn't check whether the turn-in quest is unlocked).

**Approaches:** (1) fixed table of items per faction – chosen: works from the first item on, names come from the game in every language; (2) read the needs from the quest dialog – only known after the first visit; (3) let the player enter items – work for everyone in the guild.

**Data** (item IDs: client tables ItemSparse, build 1.60.1.71619; quantities and reputation: foreverwiki.net and zockify.com guides, December 2026, not checked in game)

| Faction | Item (ID) | Needed | Rep | Standing |
|---|---|---|---|---|
| Timbermaw Hold 576 | Deadwood Headdress Feather 21377, Winterfall Spirit Beads 21383 | 5 | 50 | all |
| | Severed Legashi Horn 235256, Blackmaw Pouch 273050 (repeatable per zockify, one-time per foreverwiki) | 5 | 100 | all |
| Argent Dawn 529 | Minion's 12840 / Invader's 12841 / Corruptor's Scourgestone 12843 | 20 / 10 / 1 | 25 | all |
| Cenarion Circle 609 | Encrypted Twilight Text 20404 | 10 | 100 | all |
| Thorium Brotherhood 59 | Dark Iron Residue 18945 | 4 | 25 | Friendly only |
| | Dark Iron Ore 11370 | 10 | 50 | from Neutral |
| | Core Leather 17012 | 2 | 150 | from Neutral |
| | Fiery Core 17010, Lava Core 17011, Blood of the Mountain 11382 | 1 | 200 | from Neutral |
| Zandalar Tribe 270 | coins 19698+19699+19700, 19701+19702+19703, 19704+19705+19706 | 1 each | 25 | all |

20739 and 20740 (feather, beads) are marked DEPRECATED in the client: not used.
