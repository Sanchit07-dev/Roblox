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
