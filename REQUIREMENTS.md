# CodeHarvest — Final Requirements Document

**Project:** CodeHarvest (formerly *Grow a Bot* / *RoboFarm Tycoon*)  
**Platform:** Roblox Studio / Luau  
**Document version:** Final project submission — December 2026  
**Project status:** Playable MVP prototype; release verification in progress

## 1. Purpose and scope

CodeHarvest is a multiplayer farming-automation game in which players program drones using a restricted Python-like language. Robots move across grid-based farms, plant crops, wait for growth, and harvest produce for coins. Players can reinvest earnings into farm expansions, robot upgrades, and additional bots.

This document consolidates the project's original design goals and the features added during development. Because the original planning documents are not available for a line-by-line comparison, **this is a reconstructed final requirements inventory**, not a verbatim reproduction of the earliest specification. It records implemented, incomplete, and removed/deferred scope as of the final project submission.

### Status definitions

| Status | Meaning |
| --- | --- |
| **Done** | Implemented and exercised in development, or core behavior explicitly confirmed working. |
| **Partly Done** | Implemented in some form, but incomplete, constrained, or missing final end-to-end verification. |
| **Dropped** | Removed or deferred from the final MVP scope; not delivered as a working feature. |

**Important:** “Done” is not a claim of exhaustive automated or production testing. Requirements involving cross-session data, concurrent robots, or release readiness remain **Partly Done** where verification has not been recorded.

## 2. Functional requirements

### 2.1 Farming and world

| ID | Requirement | Status | Implementation / evidence and remaining work |
| --- | --- | --- | --- |
| FR-01 | Create a grid-based farm where positions can be addressed by coordinates. | **Done** | Initial 5 × 5 grid; coordinate-to-world conversion and bounds checking. |
| FR-02 | Allow robots to move to legal farm coordinates. | **Done** | `robot.move_to(x, z)` and animated drone motion. |
| FR-03 | Allow robots to plant supported crops on empty tiles. | **Done** | `robot.plant(...)` with crop and empty-tile checks. |
| FR-04 | Grow crops over simulated time and distinguish ready crops. | **Done** | Crop growth state and `robot.is_ready()`; no offline growth in MVP. |
| FR-05 | Allow robots to harvest mature crops and clear the tile. | **Done** | `robot.harvest()` updates farm state and harvest count. |
| FR-06 | Support several crop types with different rewards. | **Done** | Carrots, corn, and pumpkins; harvest rewards configured in game logic. |
| FR-07 | Allow players to expand the farm without removing existing crops. | **Done** | Purchasable 5 × 5 → 7 × 7 → 10 × 10 → 15 × 15 grid sizes; tested first expansion. |
| FR-08 | Display an optional coordinate overlay on farm tiles. | **Done** | Toggleable `[x, z]` labels, including newly generated tiles. |
| FR-09 | Provide a decorative 3D world around player-owned farms. | **Partly Done** | Procedural studded map generator, trees, roads, cliffs, and props supplied; final in-Studio collision/performance verification not recorded. |
| FR-10 | Let farms continue growing while a player is offline. | **Dropped** | Offline growth was explicitly excluded from the MVP; crops should instead resume from saved progress. |

### 2.2 Programming and automation

| ID | Requirement | Status | Implementation / evidence and remaining work |
| --- | --- | --- | --- |
| FR-11 | Provide a text-based programming interface for robots. | **Done** | In-game multi-line code editor with Run and Stop. |
| FR-12 | Parse and execute a restricted Python-like language in Luau. | **Done** | Custom tokenizer, parser, and interpreter; not general-purpose Python. |
| FR-13 | Support variables, arithmetic, conditions, and loops. | **Done** | Supported subset includes assignments, `if`/`elif`/`else`, `for`/`range`, and `while`. |
| FR-14 | Expose a safe robot API for movement, planting, waiting, harvesting, and tile checks. | **Done** | `move_to`, `plant`, `wait`, `harvest`, `is_empty`, `is_ready`. |
| FR-15 | Validate programs and enforce execution limits. | **Done** | Restricted language/API and instruction, loop, wait, and source-length limits. |
| FR-16 | Show code line numbers, syntax feedback, and execution state. | **Done** | Syntax highlighting, line numbers, error feedback, live execution highlighting. |
| FR-17 | Allow players to save and load robot programs. | **Partly Done** | Multiple program slots and per-bot save/load flow implemented; final cross-session verification remains. |
| FR-18 | Allow a running robot program to be stopped. | **Done** | Stop control and cooperative cancellation support developed. |
| FR-19 | Allow each bot to execute its own program independently. | **Partly Done** | Multi-bot architecture and editor routing implemented; simultaneous execution and independent-stop regression test not fully recorded. |
| FR-20 | Allow unrestricted indefinite programs to run continuously. | **Dropped** | Total instruction budgets remain in the MVP. A resumable per-tick scheduler was discussed but not completed. |
| FR-21 | Provide drag-and-drop visual-block programming linked to the text language. | **Dropped** | Original hybrid block/text idea was not delivered; MVP uses the text editor. |

### 2.3 Multiplayer, economy, and progression

| ID | Requirement | Status | Implementation / evidence and remaining work |
| --- | --- | --- | --- |
| FR-22 | Give each player a separate farm in a shared multiplayer server. | **Done** | Player-owned farm instances tested with multiple players. |
| FR-23 | Separate players' drones, crop state, and currency. | **Partly Done** | Per-player state implemented; comprehensive adversarial and concurrent multiplayer testing pending. |
| FR-24 | Award coins for successfully harvested crops. | **Done** | Server-managed currency and coin HUD tested. |
| FR-25 | Allow players to spend coins to expand their farm. | **Done** | Server-validated expansion shop; cost deduction and 5 × 5 → 7 × 7 verified. |
| FR-26 | Allow players to purchase robot speed/farming upgrades. | **Done** | Movement speed levels and farming speed upgrade; shop behavior tested. |
| FR-27 | Let players unlock multiple programmable robots. | **Done** | Up to three bots planned/implemented; Bot 02 purchasing and spawning confirmed. |
| FR-28 | Use the server to validate purchases and ownership. | **Partly Done** | Server-side validation implemented; security/remote-abuse test plan still needs execution. |
| FR-29 | Add automation contracts or quests as an additional income source. | **Dropped** | Not delivered in the MVP. |
| FR-30 | Add fluctuating/dynamic crop market prices. | **Dropped** | Fixed crop rewards retained; dynamic prices deferred beyond MVP. |

### 2.4 User interface and onboarding

| ID | Requirement | Status | Implementation / evidence and remaining work |
| --- | --- | --- | --- |
| FR-31 | Provide a unified bottom toolbar for primary actions. | **Done** | React Luau icon-only dock; Docs, Grid, editor, farms, upgrades, tutorial, bots. |
| FR-32 | Allow bot-specific editor windows to be opened, hidden, and minimized. | **Done** | Multi-bot editor factory and independent window visibility. |
| FR-33 | Provide window organization controls. | **Done** | Focus Bot, Arrange Open Editors, and compact dock tested. |
| FR-34 | Provide in-game programming documentation. | **Done** | Standalone language reference with syntax, API, examples, and limits; tested. |
| FR-35 | Provide an interactive first-time-player tutorial. | **Done** | Guided programming/harvesting tutorial implemented and reportedly working. |
| FR-36 | Save tutorial completion and avoid automatically repeating it. | **Partly Done** | Tutorial flag and save/load integration added; persistence across actual rejoin still needs documented test. |
| FR-37 | Notify players about rewards, purchases, unlocks, and code errors. | **Done** | Notification HUD tested; subsequent fade effects added. |
| FR-38 | Provide polished animations and effects for drones, crops, and UI. | **Partly Done** | Trails, glow, particles, and window/notification transitions implemented; full visual/performance regression testing pending. |
| FR-39 | Support a complete mobile/controller-friendly interface. | **Partly Done** | Desktop-first responsive work; dedicated touch/controller usability not fully implemented or tested. |

## 3. Data persistence and non-functional requirements

| ID | Requirement | Status | Implementation / evidence and remaining work |
| --- | --- | --- | --- |
| NFR-01 | Save and restore player coins. | **Partly Done** | DataStore code exists; published-experience leave/rejoin test not recorded. |
| NFR-02 | Save and restore farm dimensions and crop growth state. | **Partly Done** | State serialization planned/implemented; verify exact tiles and growth after rejoin. |
| NFR-03 | Save and restore purchased bots and robot upgrades. | **Partly Done** | Persistence hooks added; verify each value after rejoin. |
| NFR-04 | Save and restore each bot's program slots. | **Partly Done** | Program storage integrated; verify per-bot cross-session restoration. |
| NFR-05 | Keep simulation and command authority on the server. | **Partly Done** | Server-side farm and robot execution architecture exists; complete authorization/security audit pending. |
| NFR-06 | Prevent player programs from freezing or monopolizing the server. | **Done** | Restricted grammar and bounded instruction/work budgets; tradeoff is limited long-running programs. |
| NFR-07 | Keep normal farm simulation predictable using server ticks. | **Done** | Fixed-step crop growth; no offline catch-up simulation. |
| NFR-08 | Support at least two simultaneous players with separate farms. | **Done** | Multiplayer farm spawning/ownership tested in Studio. |
| NFR-09 | Remain performant with expanded farms and multiple bots. | **Partly Done** | Some safeguards in place; stress/benchmark results not yet documented. |
| NFR-10 | Provide reproducible local setup and release documentation. | **Done** | Rojo/Wally/Rokit setup and Phase 7 release checklist documented. |
| NFR-11 | Pass final release tests (persistence, multiplayer, security, UI). | **Partly Done** | Release test plan and diagnostics prepared; full results not recorded. |

## 4. Development tools and external dependencies

- **Roblox Studio / Luau:** game engine and programming language — https://create.roblox.com/docs/luau
- **Rojo:** filesystem-to-Roblox Studio synchronization — https://rojo.space/
- **Rokit:** development tool/version manager — https://github.com/rojo-rbx/rokit
- **Wally:** Luau package manager — https://wally.run/
- **React Luau / ReactRoblox:** component-based UI — https://github.com/jsdotlua/react-lua
- **Roblox DataStoreService:** server-side player persistence — https://create.roblox.com/docs/cloud-services/data-stores

Any imported meshes or third-party Roblox Creator Store assets used in the final build should be credited separately in `README.md` with their asset links and licenses.

## 5. LLM assistance and validation

OpenAI ChatGPT was used for requirements refinement, architecture planning, Luau/React implementation drafts, debugging, writing documentation, and generating test plans. All generated code required developer review and Roblox Studio verification. Notable integration issues included installer path assumptions, a missing multi-bot editor factory, and disconnected UI event listeners; these were addressed during iterative testing.

## 6. Final acceptance and remaining work

**Confirmed working during development:** core farming operations, harvest income, farm purchases, a second bot's unlock/spawn flow, multiplayer farm creation, major toolbar actions, documentation, and UI window management.

**Still required before claiming a fully verified release:**

1. Complete a published-test-experience DataStore round trip (coins, crops/growth, upgrades, bots, programs, tutorial flag).
2. Run multiple bot programs concurrently, including independent Stop behavior and save/load per bot.
3. Exercise invalid coordinates, invalid scripts, overspending, and cross-player remote calls.
4. Inspect expanded-farm/world collisions, animation performance, and smaller-screen layouts.
5. Record the outcomes in the Phase 7 results sheet and update any **Partly Done** entries that pass.

The statuses above represent the **most defensible assessment from implementation history and reported manual tests**, not a guarantee that the latest repository revision has been audited end to end.
