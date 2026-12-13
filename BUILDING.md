# Meridian Records, Floor 01

Milestone 8 uses one fixed procedural floor plan. The reference screenshots guide the room order and atmosphere. The game builds its own walls, signs, screens, fixtures, and props.

```text
                       NORTH / SEALED EXIT
  ┌────────────────┐   ┌─────────┐   ┌────────────────┐
  │ 03 Storage     ├───┤         ├───┤ 06 Room 13     │
  │ shelves + files│   │ 02 Hall │   │ restricted     │
  └────────────────┘   │         │   └────────────────┘
                       │         │
  ┌────────────────┐   │         │   ┌────────────────┐
  │ 04 Break Room  ├───┤         ├───┤ 05 Security    │
  │ kitchen + seats│   └────┬────┘   │ static CRTs    │
  └────────────────┘        │        └────────────────┘
                ┌───────────┴──────────┐
                │ 01 Reception         │
                │ spawn + audit terminal│
                └──────────────────────┘
```

- **01 Reception** is the warm starting area. The sign-in book, directory, clock, waiting chairs, and audit terminal establish the baseline and give players a place to return.
- **02 Main Corridor** is a cold, straight navigation spine. Lintel signs number the wings. Side fixtures, conduit, the house phone, and the sealed service panel give the hall landmarks.
- **03 Storage** pairs utilitarian lighting with shelving, archive boxes, files, cleaning gear, and a broad center path.
- **04 Break Room** uses warmer light, a dining table, kitchen appliances, a vending cabinet, and a wall calendar.
- **05 Security** uses greenish light, a three-screen static CRT bank, a printed directory, a radio, and duty records.
- **06 Room 13** contains isolated equipment, a covered chair, documents, and a sealed instrument case. The door unlocks at the start of Shift 5 preparation by default and remains available for the rest of that server session. Change `BuildingConfig.Access.Room13Shift` to tune it.

The repeating side doors are ordinary sliding doors. Use the door prompt on either side. They stay where the team leaves them and won't close onto a character. The **sealed service hatch** midway down the hall has no player-operated prompt and is the only reportable door change.

## Reporting and pacing

Start with a 30-second baseline orientation. Milestone 9 uses 52-, 49-, and 47-second investigation limits. The final shift sends players to the Room 13 override and the emergency exit at Reception. See [PLAYTEST.md](PLAYTEST.md) for session timing and survival fixtures. A shift has a 75% chance of one anomaly. At the physical terminal in Reception, choose **Normal** or **Report anomaly**, then choose the room and category for anomalies and confirm. Invalid or inaccessible combinations are rejected. Valid reports require the correct room and category to earn 20 Evidence, Normal earns 15, and incorrect reports deduct up to five. The full answer and behavior name appear at Results.

## Anomaly catalog

**Reception**

- Impossible clock — Clock / Time · Easy
- Corrupted audit terminal — Terminal Glitch · Easy
- Displaced waiting chair — Furniture Shift · Easy
- Inverted landscape — Painting / Decor · Medium

**Main Corridor**

- Sealed service door ajar — Door / Passage · Easy
- Amber fixture — Electrical / Lights · Medium
- Incorrect route plate — Signage / Records · Medium

**Storage Room**

- Levitating archive box — Furniture Shift · Easy
- Displaced file cabinet — Furniture Shift · Medium
- Missing shelf radio — Missing Object · Medium

**Employee Break Room**

- Chair on dining table — Furniture Shift · Easy
- Impossible calendar date — Signage / Records · Medium
- Cup on the refrigerator — Furniture Shift · Hard

**Security Office**

- Surveillance warning — Terminal Glitch · Easy
- Rotated employee portrait — Painting / Decor · Hard
- Impossible shift entry — Signage / Records · Medium

**Room 13**

- Displaced covered chair — Furniture Shift · Easy
- Energized electrical cabinet — Electrical / Lights · Medium
- Unexplained wall symbol — Painting / Decor · Hard

Choose difficulty weights and each behavior’s weight and minimum shift in `src/shared/AnomalyCatalog.luau`. Shifts 1–2 use Easy, 3–5 mix Easy and Medium, and 6+ favor Medium with occasional Hard picks. The server removes locked rooms before sampling. No director cue changes a clue.

Tune the hall, wing bounds, door spacing and light tints in `src/shared/BuildingConfig.luau`. Keep the side bays at least 42 × 46 studs for the authored prop clearances. The Rojo build disables instance streaming for this compact map. Room-specific audio anchors move with their zone definitions and remain silent until approved assets are configured.
