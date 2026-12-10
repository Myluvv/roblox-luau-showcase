# Roblox Luau Showcase — Military Warfare Systems

Core systems for a team-based military shooter on Roblox: hitscan weapons, capture points and a round-based match loop. Written in Luau, no external libraries.

## Systems

| Script | What it does |
| --- | --- |
| `WeaponService` | Server-authoritative hitscan shooting. The client only sends where it shot from and the direction. The server checks fire rate, ammo, reload state and that the shot starts near the player's head, then does its own raycast. Damage falloff over distance, headshot multiplier, no friendly fire, and kill credit for the last attacker. |
| `CaptureService` | Capture zones placed as Parts in a `CapturePoints` folder. Capture speed grows with players in the zone (capped), contested zones freeze, and an enemy has to drain the progress back to neutral before taking it. Owned zones give points to the team over time. |
| `MatchService` | Two teams with auto-balance, a waiting / active / intermission loop, team scores from kills and zones, win by score limit or by time. Kills and deaths on the leaderboard. |
| `WeaponController` | Client input (click to shoot, hold for automatic, R to reload, 1-4 to switch), weapon spread, bullet tracers, hitmarker and ammo HUD. |
| `Bootstrap` | Creates the RemoteEvents, loads every service, runs `Init` on all of them and then `Start`. |

## Structure

```
src/
  ReplicatedStorage/Shared/Config/
    WeaponConfig.lua      weapon stats (damage, fire rate, mag, range, spread)
    MatchConfig.lua       teams, round time, score limit, capture settings
    LogConfig.lua
  ServerScriptService/
    Bootstrap.server.lua
    Services/
      WeaponService.lua
      CaptureService.lua
      MatchService.lua
  StarterPlayer/StarterPlayerScripts/
    WeaponController.client.lua
```

All balancing numbers live in the Config modules, so tuning a weapon or the round length doesn't touch game logic.

## Design notes

- **Never trust the client**: every shot is re-checked and re-cast on the server. The client only handles input and visuals.
- **Services stay separate**: `MatchService` listens to kills through `WeaponService:OnKill` instead of reaching into its data.
- **Typed Luau**: weapon stats, player state and callbacks have type annotations.

## Setup

1. Sync `src` with Rojo, or copy each script into the matching place in Studio.
2. Add a `CapturePoints` folder in Workspace with flat Parts as zones.
3. Add SpawnLocations with `TeamColor` set to Bright blue and Bright red, and `Neutral` turned off.

## Contact

Discord: `myluvv8`
