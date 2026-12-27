# Reputation Turn-Ins Implementation Plan

**Goal:** The Reputation Tracker counts turn-in items and says when they are enough.

**Spec:** `docs/superpowers/specs/2026-12-27-reputation-turn-ins-design.md`

**Architecture:** New `Modules/Reputation/TurnIns.lua` (`ns.RepTurnIns`): the item table and the counting, no UI. `Reputation.lua` listens to `BAG_UPDATE_DELAYED`, prints the chat line and draws the item lines.

**Constraints:** Lua 5.1; texts in enUS and deDE; `scripts/check.sh` green; work in the main folder.

## Review Focus
- Bags still loading at login: no signal for items already owned.
- Turning in or banking items: no signal, the window updates.
- Highest standing reached, or standing outside the item's range: no signal.
- An incomplete coin set is not ready, however many of one coin there are.
- Long item names must not push the count out of the window.

### Task 1: counting (`TurnIns.lua`)
- [x] `ForFaction(factionID, reaction)` -> list of `{ entry, have, need, times }` for carried items (times 0 while the standing is too low)
- [x] `Remember()` takes the counts as known; `Changes()` -> `{ entry, more }` for items that became more (more: another turn-in is full)

### Task 2: window, chat line, option (`Reputation.lua`, locales)
- [x] Tests in `spec/reputation_spec.lua`, then the code
- [x] README, CHANGELOG
