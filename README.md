# Slime Ranch: Goop Gardens

A Roblox game hybrid: **Slime Rancher** (catch wild slimes in biomes) ×
**Grow a Garden** (grow your own ranch) × **Final Fantasy** (turn-based PvP battles),
on an organic **continent map** with a **dungeon garden tower** per player.

## The continent

Flat land, but no square biomes: five huge biomes merge into one continent with
noise-blended borders (Ant Evolution style), surrounded by ocean. Mountains, rocks,
trees, ice and other features gather where biomes meet.

- **Verdant Forest** — Forest Slime (Nature)
- **Murkmire Swamp** — Swamp Slime (Poison)
- **Bubble Reef Lagoon** — Aqua Slime (Water)
- **Frostfall Tundra** — Tundra Slime (Frost)
- **Sunbaked Desert** — Desert Slime (Earth)
- Rare **Golden Slime** can appear in any biome.

The **garden area** sits in the middle: central exchange building, PvP arena, and the
six player towers, ringed by a hedge with **exactly one entrance gate per biome**.

## Central building: buy, sell, synthesize

The Slime Exchange in the middle has three stations:

- **Buy** slimes and vacuum upgrades
- **Sell** carried slimes for goop
- **Synthesize**: combine two carried slimes + a goop fee into hybrid slimes
  that don't exist in the wild:
  - Forest + Desert = **Magma Slime**
  - Aqua + Tundra = **Crystal Slime**
  - Swamp + Aqua = **Toxic Slime**
  - Same-type pair = 15% chance of a **Golden Slime**

## The dungeon garden tower

Each of the **6 players** owns a tower. The tower goes up:

- **Floors 1–5: Freezone Garden** — any slime, **10 slimes per floor**.
  Floor 1 starts unlocked; unlock the rest with goop, in order.
- **Floors 6–10: Biome floors** — Forest, Swamp, Aqua, Desert, Tundra.
  Only that biome's slime lives there, but it generates **2× goop**.
- Floor capacity upgrades (+5) and teleporting via the **Tower menu**.
- Deposit carried slimes at each floor's gate prompt.

Tower slimes are dome jelly slimes with scalloped skirt and floating droplet with squash-and-stretch hop animation;
they drop **goop orbs** over time — walk over orbs to collect goop, the currency.

## PvP arena

Two players ready up on the red and blue pads. Final Fantasy style turn-based
battle: Attack / elemental Skill (MP) / Heal (potions) / Flee, type chart,
critical hits, goop prize. Your lead slime is your strongest owned slime.

Background music shuffles randomly (Music button toggles). Progress saves with
DataStore when published with API access enabled.

## Run it

### Option A: open the place file
Open `SlimeRanchGoopGardens.rbxl` in Roblox Studio and press **Play**.
Multiplayer/PvP: **Test → Start 2 Players** (up to 6).
Set **Game Settings → Places → Max Players = 6** when publishing.

### Option B: Rojo (edit code in VS Code)
```bash
rojo serve        # then connect with the Rojo Studio plugin
rojo build -o SlimeRanchGoopGardens.rbxl  # WARNING: overwrites the baked editor place with a runtime-build place; re-bake with Lune after
```

## Project layout

```
default.project.json
src/
  ReplicatedStorage/
    Config.lua                  -- continent/biome blend math, slime stats, tower, synthesis, audio
  ServerScriptService/
    Main.server.lua             -- bootstrap: remotes + manager startup
    MapBuilder.lua              -- continent tiles, hedge+gates, exchange building, towers, arena
    SlimeManager.lua            -- dome jelly slimes, squash hop AI, catching, goop orbs
    PlayerManager.lua           -- towers/floors, carry, goop, unlocks/upgrades, DataStore
    ShopManager.lua             -- buy / sell / vacuum upgrade
    SynthesisManager.lua        -- combine two slimes into hybrids
    BattleManager.lua           -- FF-style turn-based PvP
    BakedMapRefs.lua            -- collects mapRefs from baked Workspace/Map (Role attributes)
  StarterPlayerScripts/
    ClientMain.client.lua       -- HUD, shop/tower/synthesis GUIs, battle GUI, toasts, music
```

Tuning lives in `Config.lua`.

## Editor workflow (see everything in Studio, not only at runtime)

`SlimeRanchGoopGardens.rbxl` is **baked** with Lune: the whole map exists in
the place file, so opening it in Roblox Studio shows everything in editor
mode. Re-bake after code/map changes:

```bash
~/.local/bin/lune run tools/bake.luau
```

Explorer tree in the baked place:

```
Workspace
  Map/                 -- continent, garden, hedge+gates, exchange, arena
    Towers/Tower1..6   -- round dungeon towers (floors, gates, signs, prompts)
    Biomes/  Borders/
  Slimes/  GoopOrbs/   -- runtime folders (empty in editor)
  SpawnLocation
ServerStorage
  Library/             -- 3D library: copy models from here into the map
    Slimes/            -- one display model per slime variant
    Decor/  Structures/
ReplicatedStorage/Config
ServerScriptService/Main + manager ModuleScripts
StarterPlayer/StarterPlayerScripts/ClientMain
Lighting (Atmosphere, fog, afternoon sun)
```

Place your own models/designs by copying from `ServerStorage/Library` into
`Workspace/Map` (or building new folders beside it). At runtime the game
uses the baked map when present (`BakedMapRefs.Collect()` reads the `Role`
attributes on gates, signs, prompts and floor markers), so **editor edits
persist** — but keep those tagged parts/attributes intact or the collector
rejects the map. Delete `Workspace/Map` to force a full runtime rebuild
from `MapBuilder.Build()` (Rojo-built places work this way too).
