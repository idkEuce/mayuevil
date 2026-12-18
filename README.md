# Slime Ranch: Goop Gardens

A Roblox game hybrid: **Slime Rancher** (catch wild slimes in biomes) ×
**Grow a Garden** (your own ranch plot where slimes generate currency) ×
**Final Fantasy** (turn-based PvP battles with elemental skills).

## How to play

1. Explore the five biomes around the hub. Each biome has its own slime variant:
   - **Meadow Fields** — Meadow Slime (Nature)
   - **Sunbaked Desert** — Desert Slime (Earth)
   - **Frostpeak Tundra** — Frost Slime (Frost)
   - **Magma Fields** — Magma Slime (Fire)
   - **Crystal Hollow** — Crystal Slime (Crystal)
   - Rare **Golden Slime** can appear in any biome.
2. Walk up to a wild slime and hold **E** to catch it into your vacuum (limited carry space).
3. Bring slimes back to **your plot** (ring around the hub) and use the pen gate prompt to deposit them.
4. Pen slimes hop around and drop **goop orbs** over time. Walk over orbs to collect goop, the currency.
5. Visit the **Slime Shop** at the hub to sell carried slimes, buy new variants, and upgrade your vacuum tank / pen space.
6. **PvP Arena**: two players stand on the red and blue pads and hold **E** to ready up.
   Battles are Final Fantasy style: turn-based Attack / elemental Skill (MP) / Heal (potions) / Flee,
   with a type chart (Fire > Nature/Frost, Nature > Earth, Earth > Fire, Frost > Nature, Crystal > almost everything),
   critical hits, and a goop prize for the winner. Your lead slime is your strongest owned slime.

Slimes are blocky voxel cubes with squash-and-stretch hop animation and boing sounds.
Background music shuffles randomly; toggle it with the Music button. Progress (goop, pen slimes,
upgrades) saves with DataStore when the game is published with API access enabled.

## Run it

### Option A: open the place file
Open `SlimeRanchGoopGardens.rbxl` in Roblox Studio and press **Play**.
For multiplayer PvP testing use **Test → Start 2 Players**.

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
    Config.lua                  -- biomes, slime stats, prices, type chart, audio
  ServerScriptService/
    Main.server.lua             -- bootstrap: remotes + manager startup
    MapBuilder.lua              -- hub, shop, arena, plots, 5 biomes, decor
    SlimeManager.lua            -- voxel slime models, squash hop AI, catching, goop orbs
    PlayerManager.lua           -- plots, carry/pen, goop, upgrades, DataStore
    ShopManager.lua             -- sell / buy / upgrade actions
    BattleManager.lua           -- FF-style turn-based PvP
  StarterPlayerScripts/
    ClientMain.client.lua       -- HUD, shop GUI, battle GUI, toasts, music player
```

Tuning lives in `Config.lua`: slime stats, goop rates, prices, spawn counts, battle numbers, music playlist.
