# Colosseum Legends

A Rojo-synced Roblox project. Gladiator combat themed around the Roman Colosseum, riding the hype of the *Gladiator* and *Odyssey* films. Five game modes, full economy, persistent progression.

## Quickstart

```bash
# Install toolchain (rojo via rokit)
rokit install

# Sync into Roblox Studio
rojo serve
```

Then in Roblox Studio: **Plugins → Rojo → Connect**.

## Project layout

```
default.project.json       # Rojo manifest
src/
  ReplicatedStorage/
    Shared/                # Modules shared by client + server
      Config.luau          # All tunable knobs (currencies, payouts, products)
      Weapons.luau         # Weapon catalog
      Armor.luau           # Armor catalog
      GameModes.luau       # Mode metadata
      Remotes.luau         # RemoteEvent/Function factory
      Util.luau            # Shared helpers (retry, shuffle, deepCopy)
  ServerScriptService/
    Main.server.luau       # Bootstrap
    Services/              # Long-lived server systems
      PlayerDataService.luau
      EconomyService.luau
      MatchService.luau
      CombatService.luau
      ArenaService.luau
      CareerService.luau
      MonsterService.luau
    Modes/                 # Per-mode match logic
      _Common.luau
      OneVsOne.luau
      TeamVsTeam.luau
      TeamVsMonster.luau
      FreeForAll.luau
      Career.luau
  ServerStorage/
  StarterPlayer/
    StarterPlayerScripts/  # Client modules (LobbyUI, LoadoutUI, CombatUI, ShopUI, CombatController)
    StarterCharacterScripts/
  StarterGui/
```

## Game modes

| Mode | Players | Style | Payout × |
|---|---|---|---|
| Duel of Champions | 1v1 | Best-of-3 rounds, full loadout choice | 1.0 |
| Cohort War       | 4v4–8v8 | Team deathmatch with friendly-fire off | 1.2 |
| Beasts of the Arena | 2–6 co-op | Three escalating waves + boss | 1.5 |
| Sands of Slaughter | 3–12 FFA | 3 lives, last gladiator wins | 1.1 |
| Path to Champion | Solo | Career stages with story beats | 1.3 |

## Economy

- **Denarii** — soft currency. Earned in matches, daily login, first-win-of-day bonus.
- **Aurei** — hard currency. Earned sparingly; bought with Robux.
- **Robux dev products** — `DenariiPouch` (S/M/L), `Aurei` (100/600/1500). Defined in `Config.DevProducts`.
- **Robux gamepasses** — `VIPPatrician` (1.5× Denarii, daily Aurei drip), `XPBoost2x`, `ExtraLoadout`, `GoldenSkinPack`.
- **Daily reward** — 7-day streak with day-7 jackpot.

> Product/pass IDs are currently `0` placeholders. Set them in `Config.luau` after creating products in the Roblox dev dashboard.

## Engagement levers

- **Career mode** with 6 story stages (Pit Fighter → Champion of Rome → Return of the King). Unlocks high-tier gear.
- **Rank gating** on weapons/armor — short-term goal at every rank.
- **First-win-of-the-day** soft-currency boost (200 Denarii).
- **Daily streak rewards** climaxing on day 7.
- **Rarity tiers** with colored UI strokes (Common → Mythic).
- **Themed legendary items** (`Odyssean Greatbow`, `Emperor's Gladius`, `Ithacan King's Mail`) for cross-media hype.

## Controls

| Key | Action |
|---|---|
| LMB / E | Attack closest player in front |
| F | Hold to block; tap for parry window |
| L | Loadout / armory |
| B | Shop |
| M | Lobby (mode picker) |

## Combat: server-authoritative

All damage decisions happen server-side. Clients only request: `AttackRequest(targetUserId)`. The server validates:
- Weapon cooldown (`max(GlobalCooldown, 1/weapon.speed)`)
- Distance vs `weapon.range` (+ small forgiveness)
- Applies armor damage reduction, block, parry reflect

Tune `Config.luau` for balance changes — no code edits needed.

## Persistence

`PlayerDataService` uses `DataStoreService` with `UpdateAsync`, exponential-backoff retries, periodic auto-save (60s), save-on-leave, and a `BindToClose` flush. Bump `Config.DataVersion` when changing the profile shape; `migrate()` will forward-fill missing fields.

## What's not in this build

- 3D weapon and armor meshes (combat uses raw stats; visuals are placeholder).
- Mocap/anim sets. Add `AnimateScript` overrides or weapon-swing animations in `StarterCharacterScripts`.
- Cross-server leaderboards. Stubbed: `Remotes.func("GetLeaderboard")` exists but returns nil.
- Bot AI for OneVsOne / TeamVsTeam fill (the matchmaker calls modes even with a single human queued for TvT — modes early-return rather than spawn bots).

## Testing

Two layers — fast unit tests outside Roblox, integration tests inside Studio.

### Unit tests (Lune, runs in milliseconds)

Pure-Luau modules (`Config`, `Util`, `Weapons`, `Armor`, `GameModes`) are tested with [Lune](https://github.com/lune-org/lune), a standalone Luau runtime. No Roblox Studio needed.

```bash
./scripts/test.sh
# or: cd tests && lune run runner
```

Add new specs under `tests/specs/*.spec.luau`. The tiny framework lives at `tests/framework.luau` (`describe`, `it`, `expect(...).toEqual/toBeTruthy/...`).

This is the loop to use while writing or refactoring shared logic — sub-second feedback, no Studio restart.

### Integration tests (in-Studio)

For code that needs real Roblox APIs (DataStores, Players, RemoteEvents, Humanoids), run `src/ServerScriptService/Tests/StudioRunner.server.luau` inside Studio:

1. In Studio Explorer, add a `BoolValue` to `ReplicatedStorage` named **RunTests**, set `Value = true`.
2. Press Play.
3. Results print to Output.

The runner exercises player profile loading, economy grants/spending, career rank-up, and rank-gated purchases against a real `Player`.

### When to use which

| Question | Layer |
|---|---|
| "Does my balance math work?" | Unit |
| "Does the weapon table contain valid data?" | Unit |
| "Does PlayerDataService persist after rejoin?" | Integration |
| "Does the match start when 2 players queue?" | Integration |
| "Do RemoteEvents fire client-side?" | Manual play test (no good headless solution) |

## Publishing & monetization setup

### 1. Publish the place to Roblox

In Studio: `File → Publish to Roblox As...` → create a new experience (or pick an existing one). This is required for DataStore to work and for Robux purchases to register.

### 2. Enable Studio API access (so DataStore works while testing)

`Home → Game Settings → Security → Enable Studio Access to API Services` → ON → Save.

When `[PlayerDataService] DataStore unavailable...` stops showing in Output, you're connected. Currency, rank, and inventory will now persist across sessions.

### 3. Create dev products (consumables) on roblox.com

1. Visit your experience page → **Configure Experience → Monetization → Developer Products → Create New**.
2. Create one product per row below. Names are display-only; IDs are the integer Roblox assigns.

| Config key | Suggested name | Robux price |
|---|---|---|
| `SmallDenariiPouch` | Pouch of Denarii (1,000) | 99 |
| `MediumDenariiPouch` | Sack of Denarii (5,500) | 499 |
| `LargeDenariiPouch` | Chest of Denarii (12,000) | 999 |
| `Aurei100` | Aurei (100) | 99 |
| `Aurei600` | Aurei (600) | 499 |
| `Aurei1500` | Aurei (1,500) | 999 |

3. Open `src/ReplicatedStorage/Shared/Config.luau` and paste each numeric ID into `Config.DevProducts.<key>.id`. Save — Rojo syncs.

### 4. Create gamepasses on roblox.com

`Configure Experience → Monetization → Game Passes → Create New`. Same pattern as dev products, but these grant permanent perks.

| Config key | Suggested name | Robux price | Perk |
|---|---|---|---|
| `VIPPatrician` | VIP Patrician | 499 | 1.5× Denarii, daily Aurei, VIP chat tag |
| `XPBoost2x` | 2× XP Boost | 399 | Doubles XP gain |
| `ExtraLoadout` | Extra Loadouts | 199 | Unlocks loadout slots 2 and 3 |
| `GoldenSkinPack` | Golden Skin Pack | 599 | Cosmetic |

Paste IDs into `Config.GamePasses.<key>.id`.

### 5. Test purchases in Studio

With API access enabled and IDs pasted, open the shop in Studio (B key or mobile menu). Click any product — Studio runs a sandbox purchase. Output should show the grant and `ProcessReceipt` confirmation. The grant is saved immediately so a server crash mid-receipt is safe.

## Mobile testing

### In Studio (fastest iteration)
1. Click `View → Device → set to iPhone X / iPad / etc.`
2. Press Play. Touch is emulated by your mouse. The **MobileUI** scripts auto-detect touch and render on-screen Attack ⚔ / Block 🛡 buttons + an M/L/B menu strip top-right.
3. Verify each touch button fires its action; verify the keyboard hotkeys still work in parallel.

### On a real device (only path to verify performance)
1. Publish the place (if you haven't).
2. Set the experience to **Public** or **Friends Only** under `Configure → Permissions`.
3. On your phone/tablet, open the Roblox app and search by experience name.
4. Test:
   - Tutorial appears on first launch and adapts copy to touch hints.
   - Camera control feels right (right-thumb drag should rotate; default Roblox behavior).
   - Attack button can target both players and NPCs.
   - All five modes load without UI overflow.
   - Shop and Armory are scrollable on small screens.

### Things to check that often break on mobile
- Buttons that are too small (target size should be ≥ 50pt).
- Notification text getting clipped.
- Z-order: tutorial overlay should sit above all other UI.
- Camera obstruction by mobile UI (move the joystick or HUD if it covers the action).

## Tuning checklist before launch

1. **Publish + enable DataStore API access** (see above).
2. **Paste all 10 product/pass IDs into `Config.luau`.**
3. **Playtest with real users on PC + mobile** for at least one session.
4. **Watch the Output during a full mode rotation** — any red warnings need triage.
5. **Bake in cosmetics** — currently weapons render as colored blocks; replace `WeaponVisuals` with imported meshes once you have them.
6. **Decide on Career stage gating** — players currently lose nothing on Career defeat, so it's a soft loop. If you want hardcore Career, add stage demotion on death.
7. **Adjust `Config.Payouts` and `Config.XPCurve`** based on early-tester data.
8. **Replace placeholder arena geometry** in `ArenaService` with a real Colosseum model in `ServerStorage`.
