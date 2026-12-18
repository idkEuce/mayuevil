# Slime Ranch: Goop Gardens

A Roblox game hybrid: **Slime Rancher** (catch wild slimes in biomes) ×
**Grow a Garden** (grow your own ranch) × **Final Fantasy** (turn-based PvP battles),
with a **dungeon garden tower** instead of a flat garden plot.

## The dungeon garden tower

Each of the **6 players** owns a tower around the hub. The tower goes up:

- **Floors 1–5: Freezone Garden** — any slime can live here, **10 slimes per floor**.
  Floor 1 starts unlocked; unlock the rest with goop, in order.
- **Floors 6–11: Biome floors** — Forest, Aqua, Desert, Frost, Magma, Crystal.
  Only that biome's slime can live there, but matching slimes generate **2× goop**.
- Every floor's capacity can be upgraded (+5 slimes) with goop.
- Use the **Tower menu** to unlock floors, upgrade capacity, and teleport between floors.
  Deposit carried slimes at each floor's gate prompt.

## How to play

1. Explore the six biomes around the hub. Each has its own tiny jelly voxel slime variant:
   - **Verdant Forest** — Forest Slime (Nature)
   - **Bubble Reef Lagoon** — Aqua Slime (Water)
   - **Sunbaked Desert** — Desert Slime (Earth)
   - **Frostpeak Tundra** — Frost Slime (Frost)
   - **Magma Fields** — Magma Slime (Fire)
   - **Crystal Hollow** — Crystal Slime (Crystal)
   - Rare **Golden Slime** can appear in any biome.
2. Hold **E** near a wild slime to catch it into your vacuum (limited carry space).
3. Bring slimes to **your tower** and deposit them on a floor. Tower slimes hop around
   with squash-and-stretch jelly animation and drop **goop orbs** over time.
   Walk over orbs to collect goop, the currency.
4. Visit the **Slime Shop** at the hub to sell carried slimes, buy new variants
   (they auto-place on their matching biome floor if unlocked), and upgrade your vacuum.
5. **PvP Arena**: two players ready up on the red and blue pads. Battles are Final Fantasy
   style: turn-based Attack / elemental Skill (MP) / Heal (potions) / Flee, with a type
   chart, critical hits, and a goop prize. Your lead slime is your strongest owned slime.

Background music shuffles randomly; toggle it with the Music button.
Progress (goop, tower floors, slimes, upgrades) saves with DataStore when the game is
published with API access enabled.

## Run it

### Option A: open the place file
Open `SlimeRanchGoopGardens.rbxl` in Roblox Studio and press **Play**.
For multiplayer/PvP testing use **Test → Start 2 Players** (up to 6).
Set **Game Settings → Places → Max Players = 6** when publishing.

### Option B: Rojo (edit code in VS Code)
```bash
rojo serve        # then connect with the Rojo Studio plugin
rojo build -o SlimeRanchGoopGardens.rbxl
```

## Project layout

```
default.project.json
src/
  ReplicatedStorage/
    Config.lua                  -- biomes, slime stats, tower floors/costs, type chart, audio
  ServerScriptService/
    Main.server.lua             -- bootstrap: remotes + manager startup
    MapBuilder.lua              -- hub, shop, arena, 6 dungeon towers, 6 biomes
    SlimeManager.lua            -- tiny jelly voxel slimes, squash hop AI, catching, goop orbs
    PlayerManager.lua           -- towers/floors, carry, goop, unlocks/upgrades, DataStore
    ShopManager.lua             -- sell / buy / vacuum upgrade
    BattleManager.lua           -- FF-style turn-based PvP
  StarterPlayerScripts/
    ClientMain.client.lua       -- HUD, shop GUI, tower GUI, battle GUI, toasts, music
```

Tuning lives in `Config.lua`: slime stats, goop rates, floor unlock costs, capacities,
battle numbers, music playlist.
