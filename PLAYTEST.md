# Milestone 9 playtest

Build from the repository root with `rojo build -o build/Shift13-M9.rbxlx` and open that file in Roblox Studio. Use **F5** for solo or select **Server & Clients**, choose four clients, and press **F7**. The [verification log](TESTING.md) records the checks already executed. [Roblox Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)

## Walkthrough

1. During the 30-second orientation, learn the center corridor and the route from far Storage back to the CRT in Reception.
2. File audits normally. One wrong solo report raises threat by 15 after progression. A missed solo report raises it by 11. Repeat with four players and compare the team's threat when everyone files the same outcome. Look for the audit answer only on Results.
3. At Watching and Disturbed, check for harmless silhouettes. During a dangerous window, look for the warning and time left. Move behind a wall or a closed side door, try a shelter, and return to Reception. Have two players try one shelter and check that the first one can leave early or is released after eight seconds. Try resetting and reconnecting an eliminated player while a teammate remains.
4. At Shift 13, follow the emergency lamps to Room 13. Activate the labeled override by the equipment meter. The return route stays open. After the manifestation warning, run to Reception and enter the vestibule before using **Evacuate**. A single escape earns team victory. Other players can keep trying until time runs out or everyone is resolved.
5. Complete one victory and one defeat. Verify the debrief counts and individual outcomes, check the spectator camera, and replay twice. The new session should start in Reception with zero threat and Evidence, full health, Room 13 locked, and no Auditor.
6. Repeat the interactions on a phone and controller. Compare reduced effects, separate audio sliders, mute, and first-person movement. Measure real device frame rate during a chase and listen to the warning and room layers after setting permissioned audio IDs.

## Tuning

`src/shared/SessionConfig.luau` holds the thresholds, durations and initial balance. Threat is clamped to 0–100. Each audit contributes +3 progression and the mean of all settled report outcomes. Correct anomaly contributes −5, correct Normal −3, wrong +12, and missed +8. Excused departures have no report contribution. Dormant, Watching, Disturbed, Hostile, and Critical begin at 0, 20, 40, 60, and 80. A perfect Normal audit holds threat steady under the default progression rate.

The Auditor manifests, patrols, investigates a sighting, chases confirmed targets, searches a recent position, and retreats before despawning. Solid walls and closed doors break sight. A moving player or their flashlight increases visibility. Pathfinding requests are throttled to at most once every 0.85 seconds per entity, and a collision sweep checks each movement. A blocked entity waits or repaths without teleporting. Reception is safe during ordinary encounters. Contact takes 35 health with a 2.25-second per-player cooldown.

The far Storage route took about 20 seconds one way in the Milestone 8 engine check. The 52/49/47-second caps leave time for the return trip. With all audit deadlines exhausted, the default phases and a complete finale total about **13 minutes** before any extra encounter windows. Three maximum-length windows can extend the ceiling to about **14 minutes 25 seconds**. Finishing each audit about ten seconds early cuts about two minutes. The intended 8–12-minute pace needs a full human playthrough to measure.

The Auditor is an original procedural rig. `EntityController.luau` owns its silhouette and limb motion. `AtmosphereConfig.Audio.Assets.ThreatWarning` and the ambience/effects slots accept approved assets. The game uses readable visual warnings with the default silent slots. End-of-session data lives in server memory.

## Hosted acceptance

Keep a teammate in the same hosted server while one account reconnects. Check both a filed and unfiled audit, then repeat after elimination. The returning account should retain its state, receive any pending reward once, and remain ineligible after elimination until replay. Compare end-to-end pacing with four people, including a solo override while teammates are elsewhere. Physical performance, controller navigation, and the audible mix require the appropriate devices and assets.
