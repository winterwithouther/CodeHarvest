# CodeHarvest: RoboFarm Tycoon

**A 3D multiplayer farming automation game on Roblox where players program robots to manage, automate, and expand their farms.**

## Overview

CodeHarvest is a 3D multiplayer farming automation game that combines programming, resource management, and tycoon-style progression.

Players own individual farms within a shared multiplayer world. Rather than performing every farming task manually, players develop programs that control autonomous robots responsible for planting, watering, harvesting, and maintaining crops.

The game features a hybrid programming system that allows players to create automation programs using either visual programming blocks or a custom Python-like scripting language.

As players progress, they can purchase upgrades, unlock new farming technologies, complete automation contracts, and optimize their farming operations.

## Technology Stack

| Component | Technology |
|---|---|
| Game Engine | Roblox Studio |
| Programming Language | Luau |
| Development Environment | VS Code + WSL2 Ubuntu |
| Project Synchronization | Rojo |
| Toolchain Management | Rokit |
| Version Control | Git + GitHub |
| Continuous Integration | GitHub Actions |
| Data Persistence | Roblox DataStoreService |
| Analytics | Roblox AnalyticsService |

## Core Features and Requirements

The following features define the intended functionality of CodeHarvest.

### 1. 3D Farming System
- Players receive individual farming plots within a shared 3D world.
- Farms consist of grid-based tiles used for planting and harvesting crops.
- Crops progress through multiple growth stages using a tick-based simulation.
- Players can plant, water, grow, and harvest different crop types.

### 2. Programmable Farming Robots
- Players can deploy robots to automate farming operations.
- Robots execute instructions to move, plant, water, and harvest.
- Robots navigate using grid-based movement.
- Players can start, stop, and modify automation programs.

### 3. Hybrid Programming System
- Players can create programs through visual programming blocks.
- Players can also write programs using a custom Python-like scripting language.
- The scripting language supports basic commands, loops, and conditional statements.
- Both programming interfaces use a shared interpreter.
- Invalid instructions produce understandable error messages.

### 4. Multiplayer Farming
- Each player owns an independent farm within a shared multiplayer server.
- Players can visit and observe other players' farms.
- Players cannot modify another player's farm or robots without authorization.
- Farming operations and robot execution are validated by the server.

### 5. Farming Economy
- Players earn currency by harvesting and selling crops.
- Different crops have different growth times and selling prices.
- Players can purchase additional seeds, robots, and farm upgrades.
- Players can complete automation contracts for additional rewards.
- Efficient automation strategies can earn bonuses.

### 6. Player Progression and Persistence
- Players can unlock additional farming capabilities.
- Farm upgrades increase automation and production potential.
- Player currency, inventory, farm progression, robots, and saved programs persist between sessions.
- Returning players can continue developing their farms.

### 7. Automation Execution
- A centralized scheduler coordinates robot execution.
- Robot programs execute within defined instruction limits.
- Farming operations update through a tick-based simulation.
- Invalid or excessive programs cannot disrupt the multiplayer server.

## Development Phases

Development will follow an incremental approach, with each phase building upon the previous implementation.

### Phase 1 — Project Foundation
- Configure the development environment and project structure.
- Establish the modular client-server codebase.
- Implement service initialization and shared configuration modules.
- Create the initial 3D farming environment.

### Phase 2 — Core Farming Gameplay
- Implement the grid-based farming system.
- Develop crop planting, watering, growth, and harvesting.
- Implement the simulation tick system.
- Create basic inventory and farming interactions.

### Phase 3 — Robot Automation
- Create the first programmable farming robot.
- Implement grid-based robot navigation.
- Develop the centralized robot scheduler.
- Implement basic farming commands and robot controls.

### Phase 4 — Programming System
- Implement the custom Python-like language.
- Develop the tokenizer, parser, and interpreter.
- Create the text-based programming editor.
- Build the visual programming interface.
- Connect both programming methods to the shared execution system.

### Phase 5 — Multiplayer and Persistence
- Implement individual farm ownership.
- Support visiting and observing other players' farms.
- Implement server-side permissions and validation.
- Integrate DataStoreService for persistent progression.

### Phase 6 — Economy and Progression
- Implement crop selling and in-game currency.
- Create robot and farm upgrades.
- Develop automation contracts and rewards.
- Introduce progression-based unlocks.

### Phase 7 — Final Integration and Release
- Integrate the remaining gameplay systems.
- Resolve bugs identified through development and player feedback.
- Optimize robot execution and farm simulation performance.
- Prepare and publish the playable Roblox experience.

## Stretch Features and Future Goals

The following features are optional enhancements beyond the initial project requirements.

### Advanced Automation
- Multiple specialized robots with different capabilities.
- Cooperative robot scheduling and task delegation.
- Robot-to-robot communication.
- Advanced programming features, including custom functions and reusable scripts.
- Automated pathfinding and obstacle avoidance.

### Expanded Farming Systems
- Weather systems that influence crop growth.
- Seasonal farming cycles.
- Soil fertility, irrigation, and fertilizer mechanics.
- Greenhouses and automated production facilities.
- Expanded farm sizes and additional crop varieties.

### Advanced Economy
- Dynamic crop prices influenced by supply and demand.
- Player-to-player trading and marketplaces.
- Automated transportation and delivery systems.
- Production chains that convert raw crops into valuable products.
- Competitive farming contracts.

### Multiplayer and Social Features
- Collaborative farms with shared permissions.
- Farm visits with interactive demonstrations.
- Automation efficiency leaderboards.
- Community programming challenges.
- Sharing and importing automation programs.

### Programming and Education
- Interactive programming tutorials.
- Automation puzzles with increasingly difficult objectives.
- Code debugging tools and execution visualization.
- Step-by-step program execution.
- Programming challenges that reward efficient algorithms.

### Long-Term Goals
- Procedurally generated farming environments.
- Player-created automation challenges.
- Advanced factory-style automation.
- A community library of reusable robot programs.
- Cross-server competitions and seasonal events.

## Project Structure

```text
CodeHarvest/
├── src/
│   ├── client/
│   ├── server/
│   └── shared/
├── tests/
├── default.project.json
├── rokit.toml
└── README.md
```

## License

No open-source license has been selected at this time.

---

*CodeHarvest is developed as an individual university software engineering project.*