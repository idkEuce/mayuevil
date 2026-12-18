# Slime Design Bible — Slime Ranch: Goop Gardens

Owned by the slime designer agent. Source of truth for numbers:
`src/ReplicatedStorage/Config.lua` (stats/colors/recipes) and
`src/ServerScriptService/SlimeManager.lua` (model + animation).
This doc describes what is implemented today, flags where it breaks the
design rules, and proposes future variants. Nothing here is implemented
until it lands in Config/SlimeManager and passes the quality checker.

## 1. Design bible summary

### Identity (non-negotiable)

Reference: Euce's uploaded image `workspace/user/media_library/image/slime.jpeg`
— smooth green dome slime with scalloped melted skirt, big white round eyes,
black open mouth, floating droplet. Implemented Dec 19, 2026, replacing the
egg-voxel dome.

- **Smooth dome body:** squashed sphere (PartType.Ball), diameter
  `1.25*Size`, ball height `0.95*Size` centered at `0.32*Size` so the
  bottom clips below ground; visible dome height `0.8*Size`, semi-squished
  flat circle. Near-solid glossy jelly, Transparency **0.12**. No inner
  core, no accent cap, no voxel steps.
- **Scalloped melted skirt:** 11 flattened points around the base at ground
  level, alternating length (`0.46/0.36*Size`), pitched outer-end-down,
  color = body lerped 35% toward accent, Transparency 0.1.
- **Face:** big round **white** eyes (`0.3*Size` balls, no pupils/sparkles)
  low on the front at `0.34*Size` height, bulging; small black open mouth
  (two angled boxes) below between eyes. No cheeks.
- **Floating droplet:** teardrop stack of 3 shrinking balls above the dome
  (base center `1.14*Size`, tip ~`1.55*Size`), body color lerped 25%
  toward accent; Aqua droplet 1.35× and accent blue. Universal trait.
  Under squash animation the droplet rides the squash (offsets scale).
- **One small flair per variant**, offset to the dome side so it never
  fights the droplet: sprout, mushroom+drips, surface bubbles, flower,
  snow cap, ember cracks, shards, gas bubbles, crown.
- **Part budget max ~30.** Base model 20 parts (body, 11 skirt, gloss,
  2 eyes, 2 mouth, 3 droplet); flair adds 2–5. Range 22–26. ✔
- Name BillboardGui above the droplet (world ~`1.8*Size`, MaxDistance 70),
  boing sound in body.

### Color rules

- Two colors per slime: bright jelly **Color** + deeper **AccentColor**.
- Biome slimes match their biome palette but stay **brighter than the
  ground** so they pop against it.
- Variants distinguishable at a glance **and by silhouette**, not color
  alone (colorblind-safe): flair + size carry identity.
- Synthesis hybrids look like a fusion of their parents: blend parent
  colors, or one parent's body with the other's accent/flair.

### Squish animation spec (exact numbers from SlimeManager.lua)

Volume-preserving squash: `sxz = 1 / sqrt(sy)` — squash down, bulge out;
stretch up, pull in. All parts scale/offset from stored base values.
The dome starts semi-squished (visible height 0.8×Size vs diameter 1.25×Size), so
land squash (sy 0.5) reads as a flat jelly pancake and launch stretch
(sy 1.32) briefly makes it near-round — the contrast is the satisfaction.

| Phase | Duration | sy | Notes |
|---|---|---|---|
| Anticipation | 0.14 s | 1 → **0.55** | turns toward target while squashing |
| Launch / arc | 0.34 s | 0.55 → **1.32** (first 35%), then → 0.95 | parabolic arc, peak height **1.6 studs**, hop step max **4.5 studs** |
| Land | 0.07 s | 0.95 → **0.5** | 40% chance boing, PlaybackSpeed **1.0–1.6**, Volume 0.22, rolloff 35 |
| Jelly wobble | 0.45 s | `1 − 0.5·cos(t·28)·exp(−t·7)` | damped oscillation settling to 1 |
| Idle breathing | 0.5–1.9 s pause | `1 + 0.05·sin(t·6)` | between hop chains |

- Animation steps at ~30 Hz (`task.wait(1/30)`).
- Hop chain: repeats hops toward a wander target until within 1.5 studs,
  then idle-breathes, then picks a new target.
- Wild slimes never hop out of their biome shape (border guard redirects
  toward biome center). Tower slimes hop inside their floor bounds.
- Tower slimes drop a goop orb every **20 s** (`Config.GoopInterval`),
  worth `GoopValue` (×2 on a matching biome floor).

### Balance rules

- Goop/stats scale with rarity: wild biome < synthesis hybrid < Golden.
- Buy price ≈ **2.5× sell price**.
- Each element has one clear strength and one weakness; nothing is best
  at everything.
- New variant checklist: name, element, colors, flair, size,
  HP/ATK/DEF/SPD, goop/sell/buy, home (biome floor or freezone-only),
  recipe if hybrid, one-line personality.

## 2. Variant sheet (all 9, real numbers from Config)

Home = where it lives in the tower. Biome-floor slimes get 2× goop on
their matching floor (floors 6–10: Forest, Swamp, Aqua, Desert, Tundra).
Hybrids and Golden are freezone-only (floors 1–5).

| Slime | Element | Body / Accent (RGB) | Flair | Size | HP/ATK/DEF/SPD | Goop | Sell | Buy | Home | Recipe |
|---|---|---|---|---|---|---|---|---|---|---|
| Forest | Nature | 94,204,92 / 46,139,62 | leaf sprout | 2.0 | 60/12/8/10 | 5 | 20 | 50 | Forest floor | wild |
| Swamp | Poison | 120,170,80 / 110,70,150 | mushroom cap + drips | 2.1 | 72/17/10/9 | 11 | 50 | 130 | Swamp floor | wild |
| Aqua | Water | 80,180,245 / 35,110,200 | bubbles inside jelly | 1.9 | 65/15/9/12 | 9 | 45 | 115 | Aqua floor | wild |
| Desert | Earth | 245,178,92 / 176,110,54 | cactus flower | 2.1 | 80/14/12/7 | 8 | 35 | 90 | Desert floor | wild |
| Tundra | Frost | 170,225,248 / 90,160,215 | snow cap + snowball | 2.0 | 70/16/10/11 | 12 | 55 | 140 | Tundra floor | wild |
| Magma | Fire | 245,110,60 / 150,40,25 | Neon ember cracks | 2.1 | 85/23/11/12 | 26 | 180 | — | freezone | Forest+Desert, fee 150; or Swamp+Desert, fee 180 |
| Crystal | Crystal | 196,140,240 / 120,70,190 | Neon crystal shards | 2.3 | 95/24/17/13 | 34 | 220 | — | freezone | Aqua+Tundra, fee 200 |
| Toxic | Poison | 150,230,70 / 80,40,130 | Neon gas bubbles + dark mouth | 2.0 | 88/26/12/14 | 42 | 300 | — | freezone | Swamp+Aqua, fee 250 |
| Golden | Crystal | 255,205,60 / 200,145,20 | Neon crown | 1.7 | 100/25/18/16 | 60 | 500 | — | freezone | wild 2% spawn; same-type synthesis 15%, fee 50 |

Personalities:

- **Forest** — cheerful sprout who photosynthesizes compliments.
- **Swamp** — sleepy mushroom hermit, smells faintly of pond and secrets.
- **Aqua** — bubbly daydreamer, always mid-giggle.
- **Desert** — unbothered sunbather; the flower is load-bearing.
- **Tundra** — cozy snowball who insists it is not cold.
- **Magma** — warm-hearted, literally; hugs are a safety briefing.
- **Crystal** — proud little gem who sparkles on purpose.
- **Toxic** — hyperactive lab accident with zero regrets.
- **Golden** — tiny royalty. Knows it. Expects the crown to be noticed.

### What checks out ✔

- Buy/sell ratios: 2.50–2.60× on all five shop slimes. ✔
- Buy-price payback is even: 10.0–12.8 goop orbs to earn the price back
  at 1× (half that on the matching biome floor). No trap purchases.
- Stat totals scale with rarity: wild 90–113, hybrids 131–149,
  Golden 159 (highest, as the trophy should be).
- Part counts 22–26 (dome+skirt body), inside the max-30 budget. ✔
- Size carries identity at the extremes: Golden smallest (1.7),
  Crystal biggest (2.3). ✔

### Flags ⚠ (against the skill rules)

1. **Crystal element has no weakness.** As attacker it hits everything
   for 1.25× (only Crystal-vs-Crystal is 0.75×); as defender nothing in
   the chart hits it above 1.0×. Both Crystal-element slimes (Crystal,
   Golden) are therefore best-in-class in PvP, breaking "one strength,
   one weakness." *Proposal: Earth → Crystal 1.5× ("shatter"), so the
   cheap Desert slime is the gem-cracker.*
2. **Toxic outclasses Magma.** Toxic beats Magma on goop (42 vs 26),
   ATK (26 vs 23) and SPD (14 vs 12) at similar HP/DEF; the higher fee
   (250 vs 150/180) pays back faster because goop income is 62% higher.
   Magma is the synthesis players skip. *Proposal: Magma goop 26 → 32,
   or Toxic goop 42 → 36.*
3. **Three green slimes.** Forest (94,204,92), Swamp (120,170,80) and
   Toxic (150,230,70) are all green bodies. Silhouettes save them
   (sprout / mushroom cap / gas bubbles), but at distance or for
   colorblind players Forest-vs-Swamp is the weakest pair.
   *Proposal: darken/desaturate Swamp body toward murk, e.g.
   (105,145,75), keeping the purple cap as its pop color.*
4. **Desert camouflages on its own biome.** Body (245,178,92) vs desert
   ground (230,198,140) is nearly identical — breaks "brighter than the
   ground." Only the pink flower reads. *Proposal: body toward pale
   cream (245,220,165) or deepen accent contrast on the cap.*
   Same issue, milder: Tundra body (170,225,248) + white snow cap on
   snow ground (228,242,250). *Proposal: Tundra body a touch deeper
   blue (140,205,240).*
5. **Aqua's flair is internal.** Bubbles inside the jelly are the only
   flair that doesn't change the silhouette, and Aqua/Tundra are both
   blue-family. *Proposal: one bubble perched on top of the cap
   (like a bubble hat) so the outline reads.*
6. **Hybrid color lineage is weak for Magma and Crystal.** Toxic is the
   model fusion (Swamp's green + purple accent carried over). Magma's
   orange comes from neither Forest green nor Desert sand; Crystal's
   purple from neither Aqua nor Tundra blue. Conceptually fine
   (fire/gem), but per the fusion rule: *proposal — Crystal accent
   toward icy aqua (90,190,230) to show its parents; Magma cap toward
   charred sand-brown.*
7. **No wild Fire or Crystal access.** Fire exists only as Magma
   (synthesis), Crystal only as hybrids/Golden. Early PvP has no Fire
   answer to Nature/Frost. See the Ash proposal in §3.
8. **Nature has three weaknesses** (Fire, Frost, Poison all hit it
   1.5×) while Poison has two (Earth 1.25× against it, self 0.75×).
   Forest is the weakest PvP pick and also the lowest goop — it is the
   starter slime, so this is acceptable, but it should be a conscious
   choice, not an accident.

## 3. Future variant proposals (design only, not implemented)

### 3a. New biome slime: Ash Slime (Ashfall Wastes)

Fills the missing wild Fire slot (flag 7) and adds a grey silhouette no
current slime has.

- **Name/element:** Ash Slime, Fire.
- **Colors:** body smoky grey (155,152,158), accent charcoal (72,70,80);
  the Neon core reads as the ember inside — no extra flair parts needed
  for glow.
- **Flair:** smoke puff — two translucent grey cubes drifting above the
  cap (like Toxic's gas bubbles but matte, Transparency 0.5, no Neon),
  plus a cracked-shell look via a darker cap. Silhouette: chimney puff.
- **Size:** 2.0. **Stats:** HP 78 / ATK 18 / DEF 9 / SPD 10 (total 115,
  top of wild tier, priced like it).
- **Goop 13 / Sell 60 / Buy 150** (2.5× ratio ✔, payback 11.5 orbs ✔).
- **Home:** new Ashfall Wastes biome + Ash biome floor (tower floor 11)
  when a sixth biome is added; until then it cannot ship — biome slimes
  need a biome.
- **Personality:** a tiny campfire that went out and decided it prefers
  it that way.

### 3b. New synthesis hybrid: Storm Slime (Aqua + Desert)

Uses an unused recipe pair; desert heat + lagoon water = storm.

- **Name/element:** Storm Slime, Water (no new element; chart untouched).
- **Colors:** body stormy blue-grey (110,160,205) — Aqua desaturated by
  Desert; accent lightning yellow (245,210,85) — Desert's sun carried
  over. Fusion lineage readable. ✔
- **Flair:** rain cloud — flat white-grey cloud cube above the cap with
  three thin blue rain streaks under it and one small yellow lightning
  bolt cube. Silhouette: wearing its own weather.
- **Size:** 2.0. **Stats:** HP 90 / ATK 25 / DEF 13 / SPD 15 (total 143,
  between Crystal 149 and Toxic 140 — fast glass cannon).
- **Goop 38 / Sell 260 / Buy —** (synthesis only; goop between Crystal
  34 and Toxic 42, does not dethrone Toxic).
- **Home:** freezone-only, like all hybrids.
- **Recipe:** Aqua + Desert, fee 220 (between Crystal 200 and Toxic 250).
- **Personality:** dramatic little thunderhead; rains only on itself,
  emotionally.

## 4. Squish feel tuning proposals (exact numbers, not implemented)

Today every slime hops with identical timing/depth regardless of stats.
The skill says Speed drives tempo and heavier variants squash deeper.
Proposals, all as formulas over existing Config stats so new variants
inherit the feel automatically:

1. **Idle tempo by Speed:**
   `idleTime = clamp(2.3 − Speed * 0.1, 0.5, 1.9) + rand * 0.7`
   → Desert (SPD 7): 1.6–2.3 s pauses, lazy. Golden (SPD 16):
   0.7–1.4 s, eager. Aqua (12): 1.1–1.8 s.
2. **Hop launch duration by Speed:**
   `launchTime = 0.34 * sqrt(11 / Speed)`, clamped 0.26–0.44 s.
   → Desert 0.43 s floaty, Golden 0.28 s snappy, mid-tier ~0.34 s
   (unchanged feel for SPD 11).
3. **Squash depth by Size (weight):**
   `landSy = 0.5 − (Size − 2.0) * 0.25` → Crystal (2.3) lands at 0.425
   (deep splat), Golden (1.7) at 0.575 (light bounce).
   `stretchSy = 1.32 + (2.0 − Size) * 0.3` → Golden stretches to 1.41,
   Crystal only 1.23. Anticipation sy scales the same way from 0.55.
4. **Wobble frequency by Size:** `freq = 28 * (2.0 / Size)` → Golden
   32.9 rad/s (tight jiggle), Crystal 24.3 rad/s (slow jelly sway).
   Decay stays `exp(−t·7)`, duration 0.45 s.
5. **Boing pitch by Size:** `pitch = 1.9 − Size * 0.35 + rand * 0.3`
   → Golden 1.31–1.61, Crystal 1.10–1.40, typical 2.0 slime
   1.20–1.50. Keeps the current 1.0–1.6 band but makes pitch identify
   the slime. Boing chance stays 40%.
6. **Breathing amplitude by element (flavor, optional):** Aqua/Toxic
   0.07 (bubbly), Desert/Tundra 0.035 (sleepy), others 0.05 as now.
   Frequency stays `sin(t·6)`.

None of §3–§4 or the flag fixes are implemented. Each needs a Config /
SlimeManager change plus quality-checker verification before delivery.

> Update Dec 19, 2026: flag fixes 1 (Earth→Crystal 1.5×), 2 (Magma goop 32),
> 4-Desert (body color deepened to 245,178,92), and 5 (Aqua droplet flair)
> are implemented in Config/SlimeManager. Egg voxel dome was the identity until the Dec 19 reference redesign (smooth dome + skirt + white eyes + droplet).
