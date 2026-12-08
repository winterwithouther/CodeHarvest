# CodeHarvest

**CodeHarvest** is a multiplayer farming-automation game built in Roblox. Players write programs in a small Python-like language to control drones that move across grid-based farms, plant crops, and harvest them for coins. Those coins can be reinvested in larger farms, faster robots, and additional programmable bots.

The goal is to make programming part of the gameplay: players improve their farm by writing better automation rather than repeatedly performing every task by hand.

## Core gameplay

1. **Write code** in the in-game editor using robot commands, loops, variables, and conditionals.
2. **Run a bot** to plant crops and harvest mature crops on the player's farm.
3. **Earn coins** from successful harvests.
4. **Upgrade** farm size, robot speed, and the number of bots.
5. **Improve the programs** to automate more work efficiently.

Example program for a starting 5 × 5 farm:

```python
for x in range(5):
    for z in range(5):
        robot.move_to(x, z)
        if robot.is_empty():
            robot.plant("Carrot")
```

This code uses CodeHarvest's **custom Python-like interpreter implemented in Luau**; it is not general-purpose Python and does not execute arbitrary Python code.

## Current project status

**Status: playable prototype / pre-release testing.** The main gameplay systems have been implemented and several tested interactively in Roblox Studio. This is not a claim that all release checks or persistence tests have passed.

### Implemented and demonstrated

- **Programmable farming:** movement, planting, crop growth, harvesting, and crop readiness checks.
- **Custom language and code editor:** loops, conditions, variables, syntax highlighting, line numbers, run/stop controls, execution feedback, and program slots.
- **Multiplayer farm ownership:** players receive separate farms, robots, and currency balances.
- **Economy:** harvesting awards coins; farm expansion and robot-upgrade shops consume coins.
- **Farm expansion:** progression from 5 × 5 to 7 × 7, 10 × 10, and 15 × 15 grids, preserving existing crops during expansion.
- **Multiple bots:** players can unlock additional drones and use bot-specific editors; purchasing and spawning a second bot was tested.
- **React Luau user interface:** icon-based bottom dock, bot manager, minimization, Focus Bot, Arrange Windows, documentation, and tutorial.
- **Visual feedback:** notifications, UI transitions, drone/crop effects, and a procedural studded world generator have been added.

### Known issues, limitations, and verification still needed

- **Persistence has not been fully verified end to end.** Rejoining should restore saved coins, crops/growth, farm size, robot upgrades, unlocked bots, tutorial completion, and saved programs, but each field still needs a documented round-trip test in a published test experience.
- **Multi-bot concurrency needs final regression testing:** simultaneous programs, independent Stop behavior, and bot-specific save/load should be checked together, including with multiple players.
- **Programs have execution budgets.** Large or indefinite automation loops may stop rather than run forever. This protects the server but limits long-running automation.
- **The programming language is intentionally restricted:** only the supported grammar and robot API are available; arbitrary Python packages and Roblox APIs cannot be called from player programs.
- **Desktop-first UI:** smaller displays and touch/controller layouts may require further adjustment.
- **Visual additions and world layout need performance and collision checks** with expanded farms and multiple players.
- **DataStore access may fail in Studio** unless API access is enabled for a published test experience. Avoid testing against production player data.

See the `release/` directory, if present, for the release test plan and diagnostics.

## Requirements and development tools

- [Roblox Studio](https://create.roblox.com/docs/studio) on Windows for running and testing the game.
- [Rojo](https://rojo.space/) to synchronize local Luau files with Roblox Studio.
- [Rokit](https://github.com/rojo-rbx/rokit) for pinned development-tool versions (`rokit.toml`).
- [Wally](https://wally.run/) for Luau dependencies (`wally.toml`).
- [React Luau and ReactRoblox](https://github.com/jsdotlua/react-lua) for the client UI.
- A terminal and code editor (for example, VS Code; Ubuntu on WSL is supported for local development).

> Roblox Studio itself runs on Windows. The development commands below can run in a WSL Ubuntu terminal if the tools have been installed there.

## Build and run locally

CodeHarvest is a **Roblox experience**, not a standalone executable. The local workflow installs dependencies, serves the source through Rojo, then starts the experience in Roblox Studio.

1. Clone the repository and enter its root:

   ```bash
   git clone <YOUR-GITHUB-REPOSITORY-URL>
   cd CodeHarvest
   ```

2. Install the development tools listed in `rokit.toml` (Rokit must already be installed):

   ```bash
   rokit install
   ```

3. Install dependencies using Wally:

   ```bash
   wally install
   ```

   This creates `Packages/`, including React and ReactRoblox. The Rojo project should map this directory to `ReplicatedStorage.Packages`.

4. Start Rojo from the repository root:

   ```bash
   rojo serve
   ```

5. Open the game's place in **Roblox Studio**, connect using the **Rojo Studio plugin**, and synchronize the project. Press **Play (F5)** to test.

6. For multiplayer testing, use Studio's **Server & Clients** test mode with at least two clients. Verify that each client receives its own farm and can control its own bots.

If `rojo`, `wally`, or `rokit` is not on the PATH, check that it was installed successfully and restart your terminal. If the UI does not load, confirm `Packages/` exists and that `default.project.json` maps it under `ReplicatedStorage`.

### Publishing and persistent data

Publish a **separate test experience** before testing saved progress. For that test experience, enable Studio API access in Roblox Studio's security settings where applicable. Join, earn coins and save crops/upgrades/programs, leave, then rejoin with the same account and compare the restored values. Disable or restrict test-only access as appropriate. Do not assume persistence works based only on one Play session.

## Project organization

```text
CodeHarvest/
├── default.project.json       # Rojo DataModel mapping
├── rokit.toml                 # Development tool versions
├── wally.toml                 # Luau dependencies
├── src/
│   ├── client/               # React dock, editor, shops, tutorial, effects
│   ├── server/               # Farm, bots, programs, persistence, world generation
│   └── shared/               # Configuration, tokenizer, parser, utilities
├── release/                  # Optional audit scripts and release test notes
└── tools/                    # Optional development/install scripts
```

The exact optional files and folders may vary between development branches. `default.project.json` is the source of truth for how local files are mapped into Roblox Studio.

## External code, libraries, APIs, and assets

| Dependency/source | How it is used | Link |
| --- | --- | --- |
| Roblox engine and Luau | Game runtime, scripting, physics, rendering, and UI | https://create.roblox.com/docs/luau |
| Roblox DataStoreService | Intended persistent player progression | https://create.roblox.com/docs/cloud-services/data-stores |
| Roblox TweenService | Robot movement and visual/UI animations | https://create.roblox.com/docs/reference/engine/classes/TweenService |
| Rojo | Synchronizes local project files into Studio | https://rojo.space/ |
| Rokit | Manages local Roblox-development tools | https://github.com/rojo-rbx/rokit |
| Wally | Installs Luau packages | https://wally.run/ |
| React Luau / ReactRoblox | Component-based dock and interface | https://github.com/jsdotlua/react-lua |

The game logic, restricted language, farming economy, and bot-management systems are implemented in project Luau files. No external dataset is required for the gameplay described above. Custom drone/crop meshes and any imported Roblox assets should be credited individually here if they were created by someone else (include Creator Store/asset links and license information). Generated concept art is not the same as a shipped game asset; include it only if actually used in the project.

## How LLMs were used

**Primary assistant:** OpenAI **ChatGPT** (models used during development varied across sessions).

ChatGPT assisted with:

- Breaking the initial idea into requirements, development phases, and concrete tasks.
- Designing the farm, multi-bot, economy, interpreter, and persistence architecture.
- Drafting Luau modules, React Luau UI components, scripts, and documentation.
- Debugging integration problems using Studio Output and terminal logs.
- Creating gameplay examples, test checklists, and release-readiness materials.

**What worked:** It accelerated prototyping, helped explain unfamiliar Roblox APIs, and offered an iterative approach to implementing features. It was particularly useful for generating first drafts and translating errors into specific fixes.

**What did not work:** Some generated packages assumed incorrect folder layouts or contained integration mistakes. For example, the multi-bot editor installation required repairing a missing factory module and a mismatched function name. Several UI dock buttons initially lacked working connections to older interfaces. These issues were found through hands-on testing rather than from generated code alone.

**What I would change:** Provide the assistant with the current repository files before requesting changes; prefer smaller patches over large file replacements; keep changes on feature branches; introduce repeatable automated tests earlier; and verify persistence, multiplayer behavior, and performance before declaring a feature complete.

**Expected future use:** Continue using LLMs as an assistant for design, debugging, and documentation while treating generated code as code that requires review, testing, and version control—not as automatically correct output.

## Testing and release

At minimum, the final demonstration should cover:

1. One bot planting crops via a player-written program.
2. Another bot harvesting ready crops and earning coins.
3. Purchasing and using an upgrade or farm expansion.
4. Two players having independent farms and currency.
5. Saving, leaving, and rejoining to confirm persisted progress (when the persistence test passes).

**Release status:** Do not treat the game as fully release-verified until the persistence, concurrency, security, and multiplayer checks have been completed and recorded.
