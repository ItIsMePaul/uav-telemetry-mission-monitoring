# UAV Telemetry Mission Monitoring

UAV Telemetry Mission Monitoring is a simulation-only portfolio project for real-time multi-drone telemetry monitoring. It combines a deterministic Python simulator, a NestJS/Prisma/PostgreSQL backend, Socket.IO realtime updates, backend-authoritative alerting, mission lifecycle tracking, fleet mission grouping, and a Flutter Web dashboard built with Riverpod.

## Project Overview

The system models telemetry monitoring for simulated UAVs. The simulator creates repeatable single-drone and multi-drone runs, sends telemetry to the backend, and can trigger alert-worthy conditions such as low battery, low signal, GPS weakness, high temperature, and geofence breaches. The backend validates and persists telemetry, maintains current fleet state, evaluates alerts including profile-limit violations, groups multi-drone runs under a fleet mission, and broadcasts updates to the Flutter dashboard.

This project is not a UAV autopilot, command system, or aviation safety product.

## Key Features

- Deterministic Python simulator with single-drone and multi-drone scenarios.
- Six shared drone type profiles in `contracts/samples/drone-types.json`.
- NestJS REST API with Prisma ORM and PostgreSQL persistence.
- Socket.IO events for telemetry, fleet snapshots, alerts, drone status, mission status, and fleet mission status.
- Backend-authoritative active alerts and alert resolution.
- Mission lifecycle: start, complete, abort, fail, and terminal-state protection.
- Fleet mission grouping for multi-drone simulator runs.
- Flutter Web dashboard with Riverpod state management.
- Live fleet map with separate routes per drone.
- Selected-drone telemetry cards and status badges.
- Mission history, mission details, charts, and replay.
- Geofence alert detection for simulator-registered geofences.
- Automated simulator, backend, and frontend test entry points.

## System Architecture

```mermaid
flowchart LR
  Sim[Python simulator] -->|POST /drones, /geofences, /missions, /telemetry| Api[NestJS backend]
  Api -->|Prisma ORM| Db[(PostgreSQL)]
  Api -->|Socket.IO events| Web[Flutter Web dashboard]
  Web -->|REST via Dio| Api
  Web -->|map tiles| Osm[OpenStreetMap]
```

Runtime flow:

1. The simulator loads a scenario and shared drone profiles.
2. It starts one mission for a single-drone run, or one `FleetMission` plus one child `Mission` per drone for a multi-drone run.
3. It posts telemetry packets to the backend.
4. The backend validates, persists, evaluates alerts, and updates current fleet state.
5. Socket.IO events update the Flutter dashboard in realtime.
6. Finite simulator runs complete their missions; Ctrl+C aborts them.

One `Mission` belongs to one drone. A `FleetMission` is the grouping parent for the missions created by one multi-drone simulator run.

## Technology Stack

| Area | Technologies |
| --- | --- |
| Simulator | Python 3, standard library runtime, pytest |
| Backend | Node.js, NestJS 10, TypeScript, Prisma 6, PostgreSQL 16, Socket.IO |
| Frontend | Flutter Web, Dart, Riverpod, Dio, GoRouter, Flutter Map, fl_chart |
| Contracts | Shared JSON drone type catalog and scenario contracts |
| Tooling | Docker Compose, GitHub Actions workflow, Dependabot configuration |

## Repository Structure

```text
backend/       NestJS API, Prisma schema/migrations/seed, PostgreSQL compose file.
contracts/     Shared sample contracts, including drone type profiles.
docs/          Public docs, local setup guides, troubleshooting, safety notes, and screenshots.
frontend/      Flutter Web dashboard.
simulator/     Python telemetry simulator, scenarios, and tests.
scripts/       Cross-platform release verification helpers.
.github/       CI, Dependabot, issue templates, PR template, release-note config.
```

## Quick Start

For a fuller walkthrough, see [docs/guides/quick-start.md](docs/guides/quick-start.md).

## Prerequisites

- Docker Desktop or Docker Engine with Compose.
- Node.js 22 or another current LTS compatible with the backend package.
- npm.
- Python 3.11 or newer.
- Flutter stable with Dart SDK `>=3.3.0 <4.0.0`.

## Database Setup

From `backend/`:

```bash
docker compose up -d postgres
cp .env.example .env
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
```

PowerShell equivalent:

```powershell
cd backend
docker compose up -d postgres
Copy-Item .env.example .env
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
```

The default PostgreSQL host port is `5433`; the backend default port is `3000`.

## Backend Setup

From `backend/`:

```bash
npm run start:dev
```

Useful backend checks:

```bash
npm run typecheck
npm test
npm run build
npx prisma validate
```

## Simulator Setup

From `simulator/`:

```bash
python -m pip install -r requirements.txt
python -m pytest
```

The simulator runtime itself uses the Python standard library; `pytest` is used for tests.

## Frontend Setup

From `frontend/`:

```bash
flutter pub get
flutter run -d chrome
```

Default frontend settings use:

- REST API: `http://localhost:3000`
- WebSocket: `http://localhost:3000`

For another machine or phone on the same LAN, update both URLs in the Settings screen.

## Running a Single-Drone Scenario

Start PostgreSQL and the backend first, then run from `simulator/`:

```bash
python main.py --scenario scenarios/single_random.json --duration-sec 60
```

Dry-run without backend:

```bash
python main.py --scenario scenarios/single_random.json --duration-sec 10 --dry-run
```

## Running a Multi-Drone Scenario

From `simulator/`:

```bash
python main.py --scenario scenarios/multi_drone_random.json --duration-sec 60
```

This creates one fleet mission and one child mission per drone.

## REST API Overview

Core routes include:

- `GET /health`
- `GET /drone-types`
- `POST /drones`, `GET /drones`
- `POST /geofences`, `GET /geofences`
- `POST /telemetry`, `POST /telemetry/batch`, `GET /telemetry/latest/:droneId`
- `POST /missions/start`
- `POST /fleet-missions/start`
- `POST /missions/:id/complete|abort|fail`
- `POST /fleet-missions/:id/complete|abort|fail`
- `GET /missions`, `GET /missions/:id`, `GET /missions/:id/telemetry`
- `GET /fleet/summary`, `GET /fleet/map-state`, `GET /fleet/active`
- `GET /alerts`, `GET /fleet/alerts/active`, `POST /alerts/:id/resolve`

## WebSocket Events

The backend emits:

- `telemetry.update`
- `fleet.snapshot`
- `alert.created`
- `alert.resolved`
- `drone.status`
- `mission.status`
- `fleet-mission.status`

The Flutter socket controller updates fleet state, active alerts, missions, and the currently open mission details screen.

## Mission Lifecycle

Supported transitions:

- `CREATED -> RUNNING`
- `RUNNING -> COMPLETED`
- `RUNNING -> ABORTED`
- `RUNNING -> FAILED`
- `CREATED -> ABORTED`

Terminal missions are not reopened by subsequent telemetry. Multi-drone simulator runs use one `FleetMission` parent and child missions for each drone.

## Alert Types

Implemented alert types:

- `LOW_BATTERY`
- `CRITICAL_BATTERY`
- `GEOFENCE_BREACH`
- `LOST_TELEMETRY`
- `HIGH_TEMPERATURE`
- `LOW_SIGNAL`
- `GPS_WEAK`
- `DRONE_LIMIT_EXCEEDED`

Active alert UI is driven by unresolved backend `Alert` rows for live drones.

## Drone Types

The shared catalog currently includes:

- `MICRO_QUAD_TRAINER`
- `LIGHT_QUAD_RECON`
- `HEXA_HEAVY_INSPECTION`
- `FIXED_WING_SURVEY`
- `VTOL_FIXED_WING_MAPPING`
- `RELAY_UAV_SIM`

See [contracts/samples/drone-types.json](contracts/samples/drone-types.json) and [contracts/README.md](contracts/README.md).

## Testing

Simulator:

```bash
cd simulator
python -m pytest
```

Backend:

```bash
cd backend
npm run typecheck
npm test
npm run build
npx prisma validate
```

Frontend:

```bash
cd frontend
flutter analyze
flutter test
flutter build web
```

All-in-one helper scripts are in [scripts/](scripts/).

## Documentation

- [Documentation](docs/README.md)
- [Quick start](docs/guides/quick-start.md)
- [Troubleshooting](docs/guides/troubleshooting.md)
- [Safety and scope](docs/guides/safety-and-scope.md)
- [Screenshot gallery](docs/images/README.md)

## Screenshots

Screenshots below were captured from the running local app with simulator and backend data.

| Dashboard | Fleet Map |
| --- | --- |
| ![Dashboard with fleet summary, live map, selected drone, and alerts](docs/images/dashboard.png) | ![Live fleet map with multiple simulated drones](docs/images/fleet-map.png) |

| Selected Drone | Alerts |
| --- | --- |
| ![Selected drone telemetry cards and status badges](docs/images/selected-drone.png) | ![Alerts screen with backend-created alerts](docs/images/alerts.png) |

| Mission History | Mission Details |
| --- | --- |
| ![Mission history list with mission statuses](docs/images/mission-history.png) | ![Mission detail screen with stats and route view](docs/images/mission-details.png) |

| Charts | Replay |
| --- | --- |
| ![Telemetry charts for altitude, speed, battery, and signal](docs/images/charts.png) | ![Replay screen with route map and playback controls](docs/images/replay.png) |

## Current Limitations

- Mission distance storage exists but is not yet maintained by ingestion.
- Geofences can be registered and evaluated, but no frontend geofence editor is implemented.
- Simulator sends telemetry one packet at a time; backend batch ingestion exists but is not used by the simulator.
- Replay is frontend/client-side only.
- Map tiles depend on OpenStreetMap network availability.
- The project has not been certified or designed for real aircraft operations.

## Safety and Intended Use

This repository is for simulation, telemetry monitoring, diagnostics, visualization, education, and portfolio showcase only. It does not control real UAVs, does not provide aviation safety guarantees, and must not be used for weapons, targeting, or harmful operations. See [docs/guides/safety-and-scope.md](docs/guides/safety-and-scope.md).

## Roadmap

See [ROADMAP.md](ROADMAP.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Keep changes within the simulation and monitoring scope, and update contracts/docs when API or WebSocket payloads change.

## License

MIT License. See [LICENSE](LICENSE).
