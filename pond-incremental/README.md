# Pond Incremental

A Roblox incremental game centered on pond progression, frog collection, exploration, and upgrades.

This repository contains the Luau source scripts extracted from a saved Roblox Studio place file and organized as a [Rojo](https://rojo.space/) project.

## Project contents

- **27 Luau scripts**: 1 server Script, 1 client LocalScript, and 25 ModuleScripts.
- `ServerScriptService/`: server entry point and server-side systems for game logic, profiles, hazards, and guilds.
- `ReplicatedStorage/Shared/`: shared configuration, rules, geometry, and icon data.
- `ReplicatedStorage/Client/`: client-side rendering, entities, UI, world, shop, audio, and controller modules.
- `ReplicatedStorage/ThumbnailLab/`: thumbnail and presentation-related modules.
- `StarterPlayer/StarterPlayerScripts/`: client entry point.

## Development

The project is mapped by `default.project.json`.

Install [Rojo](https://rojo.space/) and run:

```bash
rojo serve default.project.json
```

Then connect to the running Rojo server from the Rojo plugin in Roblox Studio.

> Back up the existing place before syncing. Rojo may replace matching instances in Studio.

## Source and assets

This repository contains the Luau scripts extracted from the supplied `.rbxlx` place file. It does not include the complete place binary, external assets, or a guarantee that every runtime dependency is represented in source control. Keep the original Roblox place file as the authoritative backup.

## Security

Do not commit API keys, credentials, private player data, or unpublished secrets. Review future changes before pushing them to a public repository.
