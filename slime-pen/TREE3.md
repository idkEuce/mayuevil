# tree_3 in game
- `src/Tree3.lua` ModuleScript: `require(...).build(CFrame, scale)` -> Model `tree_3_Tree`, Wood (trunk/branches, no sway) + 4 leaf sub-Models (Top/Inner/Outer/Canopy Bottom), colors from Tree Drawer.
- `src/Tree3Spawner.server.lua` places 5 outside pen. TreeSway (ReplicatedStorage, RunContext=Client) sways each leaf group on its own SwayPhase.
- Studio: git pull, paste Tree3 + Tree3Spawner into ServerScriptService, TreeSway into ReplicatedStorage. Or Rojo serve from slime-pen/ only (never repo root).
