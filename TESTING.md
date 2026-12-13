# Milestone 6 verification

## Automated checks

From the repository root with the official Luau and Rojo commands on your path:

```sh
luau tests/RoundManager.test.luau
luau-analyze src/server/RoundManager.luau src/shared/AnomalyConfig.luau tests/RoundManager.test.luau
(set -e; for script in src/*/*.luau tests/*.luau; do luau-compile "$script" >/dev/null; done)
mkdir -p build
rojo build -o build/Shift13.rbxlx
rojo sourcemap -o build/sourcemap.json
```

**Executed for this milestone:** 14 passing Luau tests covering phase deadlines, solo scoring, two- and four-player reporting, invalid or stale reports, duplicates, timeout, join and leave behavior, reconnects, empty servers, answer visibility, and clamped Evidence. Standalone Luau analysis passed for the engine-independent files, all source and test scripts compiled, and Rojo 7.7.1 built the place and generated its sourcemap. The portable checks do not simulate Roblox remotes, character physics, or GUI input.

## Studio checks executed

- In solo Play mode, the character spawned inside the office. Keyboard quick access rejected terminal use from the south side of the room. Nearby, one incorrect report gave 0 Evidence at the balance floor and one correct clock report gave +20. The HUD showed each result and team totals.
- A temporary Studio test ran four clients against the built gameplay scripts, with one deliberately incorrect selection. All four spawned inside the room, the first report left three clients investigating, active snapshots omitted the answer and results, and the four HUDs showed the same 3 correct / 1 incorrect / 0 missed summary with independent Evidence.
- Studio checked office generation twice and compared the exact baseline properties before and after all six anomaly mutations.
- On the iPhone 17 Pro landscape preset (874 × 402, effective viewport 750 × 381, Core UI safe insets), the HUD fit inside the visible area and the reporting menu scrolled to the last category. Clicking that category filed a report and showed Results. Studio’s viewport was restored after the test. Physical touch hardware remains untested.

## Lifecycle retest

- **Physical E prompt and report range — passed in solo Studio.** Holding **E** at the monitor opened the terminal with the report count still at 0/1. Moving out of range while the menu was open caused the server to reject the report and show the approach message. Filing during the death/respawn window was also rejected. The character respawned inside the office, reopened the terminal with **E**, and filed a correct report for +20 Evidence in the same audit.
- **Character reset — passed in Studio.** The tests used humanoid death and a separate engine character reload. In the three-client audit, a reporter respawned inside the office before the audit closed. Their report stayed filed, their balance stayed at its pre-results value, and the terminal would not let them report again.
- **Disconnects and late joins — passed with three Studio clients.** A filed departure kept the audit open and preserved the report. An unfiled departure reduced the quota from 1/3 to 1/2. The survivor's report ended the audit with 2 correct and 0 missed. Replacement clients could observe the active audit and became eligible in the next one.
- **Intermission and timeout — passed with three Studio clients.** The terminal explained that it only opens during Active. The next audit ran to its 60-second deadline and recorded three missed reports with no Evidence deductions.
- **Same-identity reconnect — passed with a Studio fixture.** Studio assigned new IDs to native replacement clients (−1 → −4 and −3 → −5). A temporary server-only identity map let the *new connections* reuse the preceding audit IDs for this test. The filed returner kept their submission and 15 prior Evidence, could not file again, and received exactly one +15 award when the audit closed. The unfiled returner retained 15 Evidence, stayed ineligible, and was excused from that audit. The unmodified round module also passed a same-ID replay in the Studio server. These checks use simulated clients. A real Roblox account rejoining the same hosted server remains pending.
- **Final disconnect — passed in the same Studio fixture.** All clients left during an active clock anomaly. The clock returned to baseline, the prompt disabled, and the empty server stayed idle through a full preparation window.
- **Terminal request cooldown — passed in solo Studio.** A burst of five valid terminal-open requests produced one menu-open response and recorded no report.

The fixture ran only in the disposable Studio place. The game source was restored and checked against the repository after the run. The 14 Luau tests, standalone analysis, and script compilation also passed again.

## Studio acceptance checklist

Run each case from a freshly built place. Use the **Server & Clients** testing mode and keep **Output** visible in the server and clients. Each client should only use its own HUD and the shared room. Use the **Server** view for environment and lifecycle verification. Use the device emulator to check touch layout at a narrow phone size and in landscape.

1. **Solo correct.** Inspect the room and file the corresponding condition. Expect Results immediately after acceptance and +20 Evidence, or +15 for Normal.
2. **Solo incorrect.** After earning Evidence, deliberately choose a different condition. Expect an incorrect team count of one and a deduction of up to 5.
3. **Two players, different reports.** Coordinate one correct and one wrong report. Expect separate evidence balances, 1 correct and 1 incorrect, and team failure.
4. **Four independent reports.** Begin with four clients. Have all four file, with the last two submitting together. Expect exactly four finalized reports and a single Results phase.
5. **First report.** With at least two eligible players, submit on one client. Expect all other clients to remain in Active and the reporting client to show “Report submitted — awaiting results” with the original evidence balance.
6. **All reports filed.** File on the last eligible client before time expires. Expect Results with the same round number and consistent totals on all clients.
7. **Timeout.** Leave at least one eligible client unfiled. Expect one Missed per such client, no penalty for missing, and an audit close at the server deadline.
8. **Duplicate.** Press a category key twice or tap rapidly in a multi-client round. Reopen the terminal on the same client after acceptance. Expect no additional report or Evidence change.
9. **Invalid category.** Confirm the menu contains only configured categories. Run the automated invalid-category and payload cases, which exercise the same validator called by the server.
10. **Distance.** Move to the south side of the room, beyond 12 studs from the desk. Use **T** or the HUD button and confirm the approach message. Open within range, then walk away before filing; expect the same message and no report recorded. Return to range and retry after the short request cooldown.
11. **Intermission.** Try the HUD terminal in Results and Intermission. Expect a phase message and no report or balance change. Verify the Intermission timer counts down separately.
12. **Late join.** Start one client, wait for Active, then use Studio’s controls to add a client. Expect “Waiting for the next shift,” no change in the active quota, and eligibility after the next Preparation.
13. **Departure.** Close an unfiled client while another has already filed. Expect immediate results if the report settled the quorum. Repeat with a client who already filed and verify its report stays in the count. If the local server remains open after all clients leave, check that no new rounds begin and that the office restores to baseline.
14. **Character reset.** Reset an eligible character before filing and confirm it respawns inside the office and can still file. Reset again after filing and confirm the HUD retains the submitted state and only one reward is awarded.
15. **Reconnect.** Rejoin the same running server with the same Roblox user account, once after filing and once without filing. Expect the submitted state or wait message respectively, no repeat reward, and previously earned Evidence. A Studio client instance that gets a different user ID is a late-join test, not a reconnect test.
16. **Environmental reset.** Check each random condition against Preparation: clock hands return to their original transforms and stop spinning, furniture returns to its transform and color, terminal text and screen colors restore, door closes, amber light fades slowly and returns to steady baseline, and the artwork restores its orientation and tint. Observe a Normal audit as well. The server should have exactly one `OfficeEnvironment` and one `AuditSpawn`, inside the room.
17. **No duplicate timers.** Play several audits including a timeout, a rapid final pair of reports, and a leave event at the boundary. Expect one transition per phase and one increment of the audit number per Preparation.
18. **Answer privacy.** During Active, confirm client snapshots have no answer, result, report category, or received Evidence delta. The world still shows the shared anomaly clues. Run the snapshot privacy assertions in the automated suite. The answer appears only after closure.
19. **Evidence floor.** Make an incorrect report with a zero balance. Expect a delta of 0 and no negative balance.
20. **HUD and controls.** Compare room phase, time, and report counts across clients. Check independent status, results, and Evidence. Test prompt **E**, quick access **T** and the HUD button, keys **1–7**, **Q**, mouse selection, touch scrolling, tapping, and dismissing at narrow sizes.
21. **Request limits and character validity.** Repeatedly press **T** and the HUD button, then file nearby. Check that only allowed requests affect the view and a valid report can still be filed. Reset while the category menu is open and attempt to file before respawn. Expect no report recorded.

**Remaining acceptance:** Confirm a real Roblox account rejoining the same hosted test server, with another player keeping the audit active, and touch gestures on a physical phone. The checklist above remains the regression checklist for future changes.

## Milestone 7

### Automated checks

```sh
luau tests/FlashlightBattery.test.luau
luau tests/RoundManager.test.luau
luau-analyze src/shared/*.luau src/server/FlashlightBattery.luau src/server/RoundManager.luau tests/*.luau
(set -e; for script in src/*/*.luau tests/*.luau; do luau-compile "$script" >/dev/null; done)
rojo build -o build/Shift13.rbxlx
rojo sourcemap -o build/sourcemap.json
```

The 13 battery assertions cover the 180-second depletion rate, phase boundaries, off-state consumption, recharge, caps, low warning reachability, and the battery bypass. The 14 existing round tests guard multiplayer eligibility, scoring, and result privacy.

### Studio checks executed

- Desktop solo Play started in first person. **F** toggled the light and the beam stayed aligned with the camera. The **E** prompt opened the terminal with the mouse released. Selecting **Normal** with the mouse awarded +15 Evidence and immediately restored first-person cursor capture.
- Two Studio clients saw each other's spotlights and both filed independently. A disposable configuration shortened the battery and cue timers to verify the amber warning, depletion shutoff, no drain while off or in Results, recharge during Intermission, and flashlight use after respawn. The same run checked cue spacing and phase gating, and confirmed that cues left the Normal office unchanged.
- Studio checked all six anomaly mutations and their baseline resets. The door lever and chair backrest followed their moving props. The office still generated once.
- Desktop Settings changed separate ambience and effects group levels, mute, Low graphics, reduced effects, camera motion, and a third-person camera distance. The iPhone 17 Pro landscape simulator toggled the light. The gamepad Y binding was exercised using Studio virtual input. The phone run exposed overlap with the default touch controls, so the touch layout now places both buttons higher. A repeat launch confirmed the revised positioning and found a client-module load-order race. After the client was changed to wait for both modules, first-person controls initialized on the phone preset. Studio later stopped rendering that viewport, so a repeat tap on the relocated Settings button remains pending.
- No gameplay script errors remained in the passing Studio run. Studio did emit network warnings when fetching Roblox avatar assets. Audio slots remain empty, so audible playback and permission checks require approved assets.

**Pending acceptance:** Confirm the revised touch layout and settings interaction on a physical phone, test on a physical controller, collect performance numbers on lower-end devices, and listen to all layers with permissioned audio. The hosted, same-account reconnect check from Milestone 6 also remains open.

### Studio acceptance checklist

1. Toggle the light with **F**, the screen button, and **Y** on a controller. Turn the camera horizontally and vertically with the light on and compare the beam direction across two clients.
2. Keep the light on in Active, then wait through Results, Intermission and Preparation. Confirm only Active consumes charge, Results holds it, and the other two timed phases recharge it. Leave the light off during Active and confirm the balance holds.
3. For a short battery test, set `Flashlight.DrainSeconds` temporarily to 9 in a disposable place. Check the amber warning, depletion turning off the beam, and red empty indicator. Restore normal settings afterward.
4. Reset a character with its light on. Confirm the beam switches off and that the new character can toggle it. Repeat after the next audit and confirm one local beam and at most one beam per teammate.
5. Use the phone simulator, a physical phone, and a controller to open Settings, choose a report, and return to the investigation. Confirm the mobile light button and the controller bindings still work after respawn.
6. Configure approved asset IDs before testing playback. Balance the four continuous layers and three spatial loops. Check the flashlight switches and each director cue. Confirm the independent sliders and mute, smooth phase gain, maximum one cue at a time, and silence from director cues after Active ends.
7. Run early and late audits. Confirm later director tiers schedule cues more frequently and that a cosmetic cue cannot change any reportable clue. Check Output during multiple phase transitions and client departures.
8. Trigger every anomaly and compare it with the baseline. Check the moving chair and door attachments, clock markers and hands, CRT, fluorescent fixture, and framed artwork. Confirm all six conditions remain identifiable with the flashlight off.
9. File one correct Normal report and one correct anomaly report in first person. Verify mouse selection, report range, evidence, and that the cursor recaptures when the menu closes. In multiplayer, verify the first report never ends the audit early.
10. Compare Low, Medium and High. Verify Low turns off bloom and shadows, High adds shadows to the local beam, and reduced effects remove sway and bloom. Check third person, the motion toggle, and frame rate on a lower-end phone.

## Milestone 8

See [BUILDING.md](BUILDING.md) for the floor plan, tuning, and the complete list of 19 anomaly behaviors.

### Automated checks executed

- `luau tests/BuildingInvestigation.test.luau` passed. It verifies six connected zone footprints, all catalog IDs and category mappings, weighted selection across shifts 1–12, locked-room exclusions, Normal validation, 30-second orientation, 75-second audits, hidden answers, and independent scoring for four participants including wrong room and wrong category.
- The 14 round regression tests and 13 flashlight battery assertions passed. Shared configuration, pure game modules and tests passed Luau analysis. All scripts compiled and Rojo built the place and generated its sourcemap.

### Studio checks executed

- A four-client test of the Milestone 8 scripts placed every client in Reception with a working HUD. Clients saw the same door state. Three clients walked through separate doors into Storage, Break Room, and Security while the fourth navigated the far hallway. Room 13 rejected the prompt while locked. The fourth client entered after unlock. The test used shortened phase timers and Shift 2 for the unlock transition. The standalone tests checked the production timings and the default Shift 5 threshold.
- The server applied and reset all 19 anomaly behaviors and verified that Normal preserved the baseline. Studio counted 269 building parts. Pathfinding measured 320.6 studs from the Reception entry to far Storage, about 20 seconds at the default 16-stud walk speed. Client HUDs identified Storage, the Break Room, and the Security Office.
- In solo Studio, a client-driven traversal walked from Reception through the Main Corridor, entered and exited the Break Room, Security, and far Storage, and stayed at floor height. The Break Room door refused to close while a character occupied the opening. A server raycast check hit solid geometry at all 4,624 sampled floor, ceiling, exterior-wall, and sealed-end positions.
- Four clients filed independent reports. Wrong rooms and wrong categories counted as incorrect. The correct pair earned +20 Evidence. The server rejected out-of-range, locked-room, and duplicate reports. Players could keep investigating after the first report, and answer details stayed private until Results.
- In a separate solo run with the production timings, the terminal prompt stayed disabled during orientation. Holding **E** at the CRT during Active opened the terminal and released the first-person cursor. Esc closed it and restored cursor capture.
- A solo desktop run used the report shortcut and keyboard selections to file a confirmed Storage Room furniture report. Results identified the levitating archive box and awarded +20. A Normal report during that anomaly earned a 5-point deduction. Closing the terminal restored first-person cursor capture.
- On the iPhone 17 Pro landscape preset, Studio reported touch enabled and a 750 × 381 viewport. Simulated clicks on the HUD audit button, Normal, and Confirm filed a room-free report during a guaranteed Normal audit. Results awarded +15 and the terminal released control back to the player.

### December 14 acceptance rerun

- **Four-player Studio playtest — passed.** Four separate Studio clients spawned in Reception and agreed on the countdown with the production 30-second orientation and 75-second investigation. With a second character standing in the Break Room opening, the closing prompt left the panel open and noncolliding. It closed when the teammate moved clear and reopened from the room side. All four flashlights worked in separate zones and drained during Active. Four Normal reports awarded +15 per player and produced identical team totals. The disposable test forced Normal for deterministic scoring.
- **Default Room 13 threshold — passed in Studio.** A solo run with shortened phases kept the production unlock threshold. The door stayed locked and refused the prompt during Shift 4. It unlocked at the start of Shift 5 preparation, opened on interaction, and the flashlight worked inside.
- **Same-identity Studio replay — passed for both cases.** Studio's replacement launcher timed out, so each case used three active clients and a standby connection. After the original Studio client left, the fixture admitted the standby under the departed account ID. A filed Storage Room furniture report and the original 20 Evidence survived. A second submission was rejected, and settlement added exactly 20 Evidence. An unfiled returner kept 20 Evidence, stayed out of the active quota, and received no missed report or penalty. Both returners were eligible in the next audit. The test-only identity map stayed in the disposable Studio place.
- **Phone simulator — passed.** On the iPhone 17 Pro landscape preset, the 750 × 381 viewport accepted thumbstick movement and the relocated flashlight and Settings buttons. Settings changed ambience volume, mute set both sound groups to zero, and Done closed the overlay and restored first-person control. The viewport was restored afterward.
- **Controller bindings — passed with injected key codes.** Y toggled the flashlight, pressing the left stick opened Settings, and B closed it. Physical controller navigation and selection still need a hardware check.
- **Automated checks — passed again.** Building investigation, 14 round tests, 13 battery checks, Luau analysis and compilation, and a fresh Rojo build.

**Pending acceptance:** Run a human four-player session to evaluate clue readability and pacing, and rejoin the same hosted server with the same Roblox account after filing and before filing. Keep a teammate connected and verify the server identity and Evidence on both reconnects. For the filed case, check that the submission survives, a second report is refused, and the reward posts once. For the unfiled case, check that the returner keeps their balance, stays excused from the current audit, and can file in the next one. Physical phone and controller checks, a lower-end device performance sample, and listening tests with approved audio assets are also open.

### Studio checklist

1. **Layout and collisions.** Start a solo playtest. Check that only one `Workspace.Shift13Building` exists and all six zone folders are present. Spawn and reset in Reception. Walk both directions through every unlocked opening, around tables and shelves, and along the outer walls. Check the floor joins, accessible aisle widths, ceilings, and sealed exterior.
2. **Co-op traversal.** Use Server & Clients with four players. Open a door from both sides and confirm all clients see the same state. Try closing while a teammate stands in the opening. Keep the Room 13 door closed through Shift 4, then verify it opens from either side after Shift 5 preparation starts.
3. **Anomaly catalog.** Apply and reset each of the 19 entries in a disposable Studio copy. Compare the changed prop with the baseline. Watch for lingering clock motion, fixtures that keep pulsing, props that fail to return, and labels that remain changed. Check a Normal audit and verify the director never moves or changes clues.
4. **Investigation.** Verify the first 30 seconds have no active anomaly. Observe normal transitions and synchronized 75-second timers. Check a late join during Active and confirm the player is eligible only on the next audit. Verify no locked-room behavior is selected.
5. **Reporting.** Return to Reception. Open the terminal with its prompt and quick-access button. File Normal, then test an anomaly through room, category, and confirmation. Check the Back action, wrong room, wrong category, invalid pair, duplicate, and proximity. Verify the first report leaves teammates free to investigate and results reveal the selected room only after the shift.
6. **Accessibility and atmosphere.** Compare room names while moving. Toggle the flashlight in every wing and check charge over multiple investigations. With approved IDs, test spatial sound in each room and mute/volume routing. Enter rooms, submit reports, and use Settings on physical mobile and controller hardware. Review performance and Output after several cycles and reconnects.

## Milestone 9

Milestone 9 uses Milestone 8 commit `62a1c31` as its base. The local and remote histories had no separate Milestone 8.5 branch or tag when checked. The hosted account and human multiplayer checks recorded above remain separate from these local results.

### Automated checks executed

- `luau tests/SessionSurvival.test.luau` passed. It checks solo and four-player threat normalization, incorrect and missed reports, clamping and level thresholds, one settlement per audit, encounter cooldown and limits, override and escape deadlines, victory and defeat, replay, timing tiers, and stale audit IDs.
- The 14 round regression tests, the 19-behavior building and composite-report checks, and 16 flashlight battery checks passed. Standalone Luau analysis passed for the pure modules and tests. All Luau files compiled, and Rojo built the place and generated its sourcemap.

### Studio checks executed

- **Production audit and HUD.** Solo Play spawned in Reception with 100 health and 0 threat. The actual terminal flow accepted a Normal report during a furniture anomaly, closed the terminal, and showed the incorrect result with 15 threat.
- **Solo Shift 13 and replay.** A disposable build shortened the phase timers and used a deterministic Normal audit. It kept the answer private during Active, awarded +15 Evidence, and advanced through all 12 ordinary shifts. The native Room 13 prompt opened the exit and spawned the Auditor outside the exclusion radius. The native exit prompt registered evacuation and showed Victory. Replay locked Room 13, closed the exit, reset health, threat and Evidence, and allocated fresh IDs.
- **Pursuit, hiding, and elimination.** In a forced hostile window, a solid corridor wall blocked detection. The shelter prompt hid and anchored the player, and a second interaction released them. Once the player entered the hall, the Auditor moved to pursue and dealt 35 damage. A second hit was blocked inside the damage cooldown. The first run found that an engine character reload could bypass elimination. The rerun confirmed that replacing the character during pursuit leaves the player eliminated, parks the new avatar, removes the Auditor, and ends the solo session in Defeat.
- **Four-client finale.** Four Studio clients filed independently with the answer hidden until Results. The Normal audit awarded +15 each. The Room 13 override enabled a shared exit, all four evacuated in sequence, and the first player out spectated a survivor. Shared Victory contained four escapes and the correct team Evidence. Replay reset world and player state and issued fresh IDs. Roblox's built-in legacy chat script logged a `CoreGuiChatConnections` startup error for one client. All gameplay assertions completed before the fixture's final Output assertion flagged that error.
- **Blocked route recovery.** A navigator stayed outside the closed Break Room and initially stalled at the jamb of the opened door. Increasing the path agent's clearance and tightening waypoint tolerance fixed the stall. The same navigator remained outside with the door closed, then reached within 0.38 studs of its target after the door opened.
- **Final timer.** A disposable run shortened the session and left the override untouched. Expiration produced Defeat with no exit prompt and no lingering entity.
- **Phone simulator.** The 750 × 381 iPhone 17 Pro landscape viewport showed the health and threat meters. Simulated touch opened Settings, enabled Reduced Effects, disabled bloom, and closed Settings. Studio's default viewport was restored.

**Pending hosted and hardware acceptance:** Human pacing and balance, an eliminated account rejoining the same hosted server, contested shelter occupancy, physical phone and controller interactions, target device profiling, and audible warnings and ambience with approved assets.

### Acceptance checklist

1. **Audit balance.** Complete correct Normal and anomaly reports, wrong reports, and timeouts in solo and with four real players. Compare threat after Results, verify every player's Evidence, and measure the longest walk from the far rooms back to the CRT.
2. **Encounters and navigation.** Move through doors while the Auditor is in pursuit, close a door with a teammate or the Auditor in its path, and block a route after a chase starts. Verify that the Auditor repaths or disengages, that only one entity is present, and that the next audit starts with its full timer.
3. **Survival and spectator.** Try one shelter with two players, disconnect while occupying it, let it expire, and test retries. Eliminate one player while others remain. Cycle the spectator camera and confirm the eliminated account cannot report or use a final objective after reconnecting to the same hosted server.
4. **Finale.** Complete the override and evacuation solo and with a team split across rooms. Try using the exit before the override, entering the final corridor from either side, timing out with nobody escaped, and timing out after one teammate has escaped. Check the individual and team outcomes.
5. **Replay and accessibility.** Replay multiple sessions without restarting the server and inspect Output and the instance tree. On a physical phone and controller, check the prompts, spectator buttons, replay focus, HUD readability, Settings, and reduced effects. Record performance on representative hardware and verify the warning and ambient mix with approved assets.

[Full walkthrough and pacing notes](PLAYTEST.md)
