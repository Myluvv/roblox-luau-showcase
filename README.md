# Roblox Luau Showcase

Server-side systems from **Slime Zoo**, a Roblox simulator I'm building solo. Players dig through a layered voxel field, collect materials of different rarities, and craft them into slimes.

All code is written in Luau with no external libraries.

## Scripts

| File | What it does |
| --- | --- |
| `PlayerDataService` | Loads and saves player data with DataStore. Session lock so two servers can't overwrite each other, retries, autosave every 120s, safe shutdown with `BindToClose`, and a schema check that throws away bad or unknown saved values. |
| `DigService` | Keeps track of each player's own dig field (which blocks are mined, block HP). A block can only be dug if it touches an open block, so players can't dig through walls. Includes a "teleport to surface" button with cooldown. |
| `MiningService` | Handles the mine request from the client. Checks everything on the server: argument types, pickaxe cooldown, distance to the block and pickaxe power. Then rolls coins, diamonds and a material with luck from potions, events and special blocks. |

## Structure

```
src/
  ServerScriptService/
    Services/
      DigService.lua
      MiningService.lua
      PlayerDataService.lua
```

Each service has `Init` (get references to other services) and `Start` (connect events). One Bootstrap script requires every service, calls `Init` on all of them, then `Start`. Tunable numbers live in Config modules in `ReplicatedStorage.Shared.Config`, so balancing doesn't need code changes.

## Things I focused on

- **Server-authoritative**: the client only says "I hit this block". The server decides if that's allowed and what the reward is.
- **No data loss**: session locking, retries and a save on leave and on shutdown.
- **Services talk through callbacks** (`OnLoaded`, `OnSaving`, `OnReset`, `OnRemoved`) instead of reaching into each other's data.

## Contact

Discord: `myluvv8`
