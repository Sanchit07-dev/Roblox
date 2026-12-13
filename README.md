# SHIFT 13: The Night Audit

A cooperative Roblox observation horror game for 1–4 players. Explore the six-zone Meridian Records building and file one report at the Audit Terminal in Reception. File **Normal** for an unchanged building, or identify the room and category of the shared anomaly. [Floor plan and all 19 anomaly behaviors](BUILDING.md)

## Playing an audit

1. **Waiting for players.** The building stays at baseline until someone connects.
2. **Orientation and preparation.** The first orientation lasts 30 seconds. Later preparations last eight seconds. Explore the baseline. Everyone connected at the end of preparation is eligible.
3. **Active (75 seconds).** Everyone investigates the same condition. Each eligible player reports independently. Approach the desk and hold **E** at its prompt, use the HUD’s **Audit Terminal** button, or press **T**. Choose **Normal** or select a room and category, then confirm. Use the mouse, touch, controller selection, or the numbered shortcuts. Press **Q** or use **Back** to revise a selection. The server requires a living character in Reception within 12 studs and checks location again when accepting a report.
4. **Results (6 seconds).** The audit closes when every still-eligible player has filed, or when time expires. The condition, individual result, Evidence change, and team totals appear together. A report gets +20 for a correct anomaly, +15 for a correct Normal report, or up to −5 if incorrect. A missed report is worth 0 and balances stay at or above zero.
5. **Intermission (8 seconds).** Your result and the team totals stay visible during the countdown. The next preparation starts if players are still connected.

**Team success** requires at least one correct report, zero incorrect reports, and zero missed reports. Disconnecting without filing excuses the player from the current audit. A filed report stays in the totals and is scored even if its author disconnects. The HUD denominator counts the filed reports plus anyone still expected to file.

Anyone connecting after Active begins waits for the next audit. Reconnecting to the same server does not restore a forfeited reporting slot or erase a filed report. Resetting your character keeps eligibility and submission status intact. If everyone leaves, the server settles any accepted reports, restores the building’s anomaly props, and returns to standby. Evidence is kept by Roblox user ID in server memory and is lost when you move to another server or that server closes.

## Exploration controls

- **Flashlight.** Press **F**, press gamepad **Y**, or use the light button. Each player gets their own 45-stud, 55° cone. The server owns the on/off state and charge. A full battery lasts about 180 seconds of continuous investigation. Preparation and Intermission recharge it at 1.8 percentage points per second. The indicator warns at 20%. The building remains readable with the light off.
- **Settings.** Press **G**, click the left stick on a gamepad, or select **Settings**. You can change the camera, disable motion, reduce effects, select Low/Medium/High graphics, adjust ambience and effects separately, or mute both. The camera starts in first person, and the terminal releases the cursor while its menu is open.
- **Atmosphere.** The desk, fixtures, artwork and office details are procedural. The surroundings keep their baseline appearance each audit. The director spaces out audio-only cues and raises their frequency and gain over shifts 1–12. It does not modify the clues. Shift 13 has no signature encounter in this build.

`src/shared/AtmosphereConfig.luau` controls the flashlight, battery, lighting, audio and cue progression. Set `Flashlight.ConsumeBattery = false` for a full battery throughout the playtest. Graphics, sound and camera preferences are local to the game session.

### Audio assets

The audio system ships **silent**. The asset slots in `AtmosphereConfig.Audio.Assets` are blank because there were no verified, permissioned audio assets in the repository.

1. Import audio you own or are licensed to use into Roblox. Confirm the experience can use each approved asset. [Roblox audio assets and permissions](https://create.roblox.com/docs/sound/assets)
2. Set each desired slot to its approved `rbxassetid://<ID>`. Use seamless loops for the background emitters, quiet one-shots up to three seconds for the director, and short clips for the two flashlight switches.
3. Rebuild or sync with Rojo, then playtest from inside the building. Check that you can hear the intended layers, that each volume control works independently, and that no cues spill into Results.

The background emitters cover fluorescent hum, ventilation, drone, machinery, clock, electrical buzz and terminal fan, plus room tones for Storage, Break Room, Security, and Room 13. The director uses footsteps, knocks, metallic impacts, door creaks, interference, whispers and a single telephone ring. Blank or malformed IDs are skipped.

## Project layout

```text
Roblox/
├── .gitignore
├── BUILDING.md
├── default.project.json
├── README.md
├── TESTING.md
├── src/
│   ├── client/
│   │   ├── AtmospherePanel.luau
│   │   ├── HorrorAudio.luau
│   │   ├── ImmersionController.client.luau
│   │   └── LocalHUDController.client.luau
│   ├── server/
│   │   ├── AnomalyManager.luau
│   │   ├── AtmosphereDirector.luau
│   │   ├── BuildingManager.luau
│   │   ├── DoorService.luau
│   │   ├── FlashlightBattery.luau
│   │   ├── FlashlightService.luau
│   │   ├── OfficeDressing.luau
│   │   ├── OfficeManager.luau
│   │   ├── PrototypeController.server.luau
│   │   ├── RoomBuilder.luau
│   │   └── RoundManager.luau
│   └── shared/
│       ├── AnomalyCatalog.luau
│       ├── AnomalyConfig.luau
│       ├── AtmosphereConfig.luau
│       └── BuildingConfig.luau
└── tests/
    ├── BuildingInvestigation.test.luau
    ├── FlashlightBattery.test.luau
    └── RoundManager.test.luau
```

Rojo maps client code to `StarterPlayer.StarterPlayerScripts`, server code to `ServerScriptService`, and shared configuration to `ReplicatedStorage`. The server creates `Workspace.Shift13Building` and the `ReplicatedStorage.Shift13Remotes` folder when it starts. The answer lives in the round module’s server state. During Active, the replicated world shows the clues and the HUD gets attendance totals and each player’s own submission status and Evidence.

## macOS setup

1. Install and sign in to Roblox Studio. Download the macOS archive for your chip (Apple Silicon `aarch64` or Intel `x86_64`) from the [official Rojo releases](https://github.com/rojo-rbx/rojo/releases). Extract the binary and put it on your `PATH`. For example, from the directory containing the extracted binary:

   ```sh
   mkdir -p "$HOME/.local/bin"
   install -m 755 ./rojo "$HOME/.local/bin/rojo"
   export PATH="$HOME/.local/bin:$PATH"
   rojo --version
   ```

   Add the `export PATH` line to your shell startup file if you want the command available in new Terminal windows. Install the matching Studio plugin with `rojo plugin install`, then restart Studio. [Rojo installation guide](https://rojo.space/docs/v7/getting-started/installation/)

2. From the repository root, build and open a local place:

   ```sh
   mkdir -p build
   rojo build -o build/Shift13-M8.rbxlx
   open -a RobloxStudio build/Shift13-M8.rbxlx
   ```

   A built place can run without a live Rojo connection. Use the generated file or a fresh empty place for sync. A previously hand-imported place can contain older copies of the same scripts.

3. For live editing, run `rojo serve` from the repository root and leave it running. Open the **Rojo** plugin in Studio and connect to `localhost:34872` (or the address printed in the terminal). [Rojo setup guide](https://rojo.space/docs/v7/getting-started/new-game/)

4. For a solo check, choose **Test** and press **F5**. For co-op, choose **Server & Clients** in Studio’s testing-mode dropdown, set the client count to **2** or **4**, then press **Play** or **F7**. Use **End Session** to close the local server and all clients. Function-key behavior on macOS may require **Fn**. [Roblox Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)

See [TESTING.md](TESTING.md) for automated commands and the Studio acceptance checklist.
