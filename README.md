# Roblox Luau Showcase — Military Warfare Systems

Core systems for a team-based military shooter on Roblox: hitscan weapons, capture points, a round-based match loop and AI bots. Written in Luau, no external libraries.

## Systems

| Script | What it does |
| --- | --- |
| `WeaponService` | Server-authoritative hitscan shooting. The client only sends where it shot from and the direction. The server checks fire rate, ammo, reload state and that the shot starts near the player's head, then does its own raycast. Damage falloff over distance, headshot multiplier, no friendly fire, and kill credit for the last attacker. |
| `CaptureService` | Capture zones placed as Parts in a `CapturePoints` folder. Capture speed grows with players in the zone (capped), contested zones freeze, and an enemy has to drain the progress back to neutral before taking it. Owned zones give points to the team over time. |
| `MatchService` | Two teams with auto-balance, a waiting / active / intermission loop, team scores from kills and zones, win by score limit or by time. Kills and deaths on the leaderboard. |
| `WeaponController` | Client input (click to shoot, hold for automatic, R to reload, 1-4 to switch), weapon spread, bullet tracers, hitmarker and ammo HUD. |
| `WeaponModelService` | Builds a weapon model from parts for each gun and puts it in the player's hand. Everyone sees it, and it swaps when the player switches weapon. Shapes live in `WeaponModelConfig`. |
| `WeaponEffects` | Muzzle flash with light on every shot, and a crosshair that opens up with weapon spread and recoil. |
| `WeaponHotbar` | Weapon hotbar (1-4) at the bottom of the screen. The equipped weapon lights up, slots can be clicked or tapped on mobile, with a controls hint. |
| `MatchHud` | Team scores and round timer, live A/B/C capture status with progress bars, kill feed with headshot tag, and a winner banner. |
| `BotService` | AI bots that fill teams up to 3 players. They pathfind to capture points, spot enemies with line-of-sight raycasts, react with a delay and imperfect aim, reload and respawn, and deal damage through the same server path as players. Settings in `BotConfig`. |
| `Bootstrap` | Creates the RemoteEvents, loads every service, runs `Init` on all of them and then `Start`. |

## Structure

```
src/
  ReplicatedStorage/Shared/Config/
    WeaponConfig.lua      weapon stats (damage, fire rate, mag, range, spread)
    WeaponModelConfig.lua weapon shapes and muzzle points
    BotConfig.lua         bot count, names, reaction time, accuracy, sight range
    MatchConfig.lua       teams, round time, score limit, capture settings
    LogConfig.lua
  ServerScriptService/
    Bootstrap.server.lua
    Services/
      WeaponService.lua
      CaptureService.lua
      MatchService.lua
      WeaponModelService.lua
      BotService.lua
  StarterPlayer/StarterPlayerScripts/
    WeaponController.client.lua
    WeaponEffects.client.lua
    MatchHud.client.lua
    WeaponHotbar.client.lua
```

All balancing numbers live in the Config modules, so tuning a weapon or the round length doesn't touch game logic.

## Design notes

- **Never trust the client**: every shot is re-checked and re-cast on the server. The client only handles input and visuals.
- **Services stay separate**: `MatchService` listens to kills through `WeaponService:OnKill` instead of reaching into its data.
- **Bots use the real systems**: bots shoot, capture and score through the same services as players, so the demo is playable solo.
- **Typed Luau**: weapon stats, player state and callbacks have type annotations.

## Setup

1. Sync `src` with Rojo, or copy each script into the matching place in Studio.
2. Add a `CapturePoints` folder in Workspace with flat Parts as zones.
3. Add SpawnLocations with `TeamColor` set to Bright blue and Bright red, and `Neutral` turned off.

## Contact

Discord: `myluvv8`
