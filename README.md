# SHIFT 13: The Night Audit

A cooperative Roblox observation horror game for 1–4 players. Explore the six-zone Meridian Records building and file one report at the Audit Terminal in Reception. File **Normal** for an unchanged building, or identify the room and category of the shared anomaly. [Floor plan and all 19 anomaly behaviors](BUILDING.md)

## Playing a session

1. **Orientation.** Explore the unchanged building for 30 seconds. Shifts 1–12 share one server-selected condition per audit. The audit limits are 52 seconds for Shifts 1–3, 49 for Shifts 4–8, and 47 for Shifts 9–12.
2. **Report in Reception.** Hold **E** at the CRT, select **Audit Terminal**, or press **T** nearby. Choose **Normal** or select a room and category, then confirm. Use **Q** or **Back** to revise a selection. The server rechecks proximity when the report is filed. The audit closes once everyone eligible submits or the deadline arrives.
3. **Results and threat.** Correct anomaly reports earn +20 Evidence, correct Normal earns +15, and incorrect reports deduct up to 5. Results share three seconds, followed by a three-second intermission. The team's threat changes once per audit. High threat can turn an intermission into a survival encounter.
4. **Survive.** Break sight around walls and doors. Use one of the five marked shelters or reach Reception during an ordinary encounter. Shelters hold one player for up to eight seconds. During a dangerous encounter, a character reset eliminates that player for the session.
5. **Shift 13.** Reach the emergency override in Room 13, then return to Reception and use the exit prompt inside the vestibule. The override awakens The Auditor. At least one escape earns team victory. The debrief shows individual outcomes and offers **Replay**.

A disconnect preserves a filed audit and excuses an unfiled player from that audit. Evidence and elimination follow the player ID for the running session. A new session starts everyone at full health and zero Evidence. After elimination or evacuation, use **N**, gamepad **RB**, or the spectator button to cycle living teammates.

[Playtest walkthrough and configuration](PLAYTEST.md) · [Verification log](TESTING.md)

## Exploration controls

- **Flashlight.** Press **F**, press gamepad **Y**, or use the light button. Each player gets their own 45-stud, 55° cone. The server owns the on/off state and charge. A full battery lasts about 180 seconds of continuous use during investigations and survival stages. Preparation and intermission recharge it at 1.8 percentage points per second. The indicator warns at 20%. The building remains readable with the light off.
- **Settings.** Press **G**, click the left stick on a gamepad, or select **Settings**. You can change the camera, disable motion, reduce effects, select Low/Medium/High graphics, adjust ambience and effects separately, or mute both. The camera starts in first person, and the terminal releases the cursor while its menu is open.
- **Atmosphere.** The desk, fixtures, artwork and office details are procedural. The surroundings keep their baseline appearance each audit. The ambience director increases activity with shift and threat. During desynchronization, the emergency guide lamps, terminal, and visual grade change outside the investigation. Reduced effects disable the additional color grade and pitch shift.

`src/shared/AtmosphereConfig.luau` controls the flashlight, battery, lighting, audio and cue progression. Set `Flashlight.ConsumeBattery = false` for a full battery throughout the playtest. Graphics, sound and camera preferences are local to the game session.

### Audio assets

The audio system ships **silent**. The asset slots in `AtmosphereConfig.Audio.Assets` are blank because there were no verified, permissioned audio assets in the repository.

1. Import audio you own or are licensed to use into Roblox. Confirm the experience can use each approved asset. [Roblox audio assets and permissions](https://create.roblox.com/docs/sound/assets)
2. Set each desired slot to its approved `rbxassetid://<ID>`. Use seamless loops for the background emitters, quiet one-shots up to three seconds for the director, and short clips for the two flashlight switches.
3. Rebuild or sync with Rojo, then playtest from inside the building. Check that you can hear the intended layers, that each volume control works independently, and that no cues spill into Results.

The background emitters cover fluorescent hum, ventilation, drone, machinery, clock, electrical buzz and terminal fan, plus room tones for Storage, Break Room, Security, and Room 13. The director uses footsteps, knocks, metallic impacts, door creaks, interference, whispers and a single telephone ring. Use the optional `ThreatWarning` slot for the encounter cue. Blank or malformed IDs are skipped.

## Architecture

| Location | Responsibility |
| --- | --- |
| `PrototypeController.server.luau` | Single server clock, session and audit broadcasts, validated terminal, override, escape, and replay |
| `SessionManager.luau`, `RoundManager.luau` | Threat and session outcomes, per-audit eligibility and scoring |
| `EncounterDirector.luau`, `EntityController.luau`, `EntityNavigation.luau` | One procedural Auditor, warning and pursuit states, throttled pathfinding and collision checks |
| `EncounterLayout.luau`, `HidingService.luau`, `SurvivalService.luau` | Map fixtures, hiding occupancy, health, elimination and escape |
| `LocalHUDController.client.luau`, `SessionResults.luau`, `SpectatorController.client.luau` | Audit and survival HUD, debrief, replay, and survivor camera |
| `SessionConfig.luau` | Configurable timing, threat, encounter and survival settings |

Rojo maps the source to Studio services. The server creates the building and its interaction prompts at runtime. Clients receive a shared countdown and threat level, with individual reporting state. The current audit answer stays on the server until Results.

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
   rojo build -o build/Shift13-M9.rbxlx
   open -a RobloxStudio build/Shift13-M9.rbxlx
   ```

   A built place can run without a live Rojo connection. Use the generated file or a fresh empty place for sync. A previously hand-imported place can contain older copies of the same scripts.

3. For live editing, run `rojo serve` from the repository root and leave it running. Open the **Rojo** plugin in Studio and connect to `localhost:34872` (or the address printed in the terminal). [Rojo setup guide](https://rojo.space/docs/v7/getting-started/new-game/)

4. For a solo check, choose **Test** and press **F5**. For co-op, choose **Server & Clients** in Studio’s testing-mode dropdown, set the client count to **2** or **4**, then press **Play** or **F7**. Use **End Session** to close the local server and all clients. Function-key behavior on macOS may require **Fn**. [Roblox Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)

See [TESTING.md](TESTING.md) for automated commands and the Studio acceptance checklist.
