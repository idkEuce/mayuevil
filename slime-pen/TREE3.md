# tree_3 in game
- `src/Tree3.lua` ModuleScript: `require(...).build(CFrame, scale)` -> Model `tree_3_Tree`, Wood (trunk solid, branches no-sway) + 4 leaf sub-Models (Top/Inner/Outer/Canopy Bottom). Leaves: Anchored, CanCollide/CanQuery/CanTouch=false, Massless -- walk through them.
- `src/Tree3Spawner.server.lua` places 5 outside pen.
- Sway fix: TreeSway is a CLIENT script. Rojo used to map all of `src/` into ServerScriptService, where a LocalScript never runs, so sway never started (and old 0.06-stud ball rotation was invisible anyway). `default.project.json` now also maps TreeSway + SlimeJelly into StarterPlayer > StarterPlayerScripts, where they run. The dead copies Rojo leaves in ServerScriptService are harmless; delete them in Studio if you paste manually.
- Manual paste (no Rojo): Tree3 + Tree3Spawner -> ServerScriptService. TreeSway -> StarterPlayerScripts as a **LocalScript**, OR ReplicatedStorage as a **Script** with RunContext=Client. One copy only, not both. A LocalScript in ReplicatedStorage/ServerScriptService will not run.
- Serve Rojo from slime-pen/ only (never repo root).

- Sway targeting: ONLY LeafGroup_* sub-Models directly under tree_3_Tree/tree_3 sway. Other/placeholder trees, Wood/trunk/branches never sway or get made non-solid.
