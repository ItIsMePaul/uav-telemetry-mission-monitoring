# Backend

NestJS backend for UAV telemetry ingestion, persistence, mission lifecycle, fleet state, backend-authoritative alerts, geofence checks, and Socket.IO realtime events.

## Responsibilities

- Validate telemetry packets from the simulator.
- Persist drones, missions, fleet missions, telemetry points, alerts, geofences, and drone type profiles.
- Maintain latest drone state for fast fleet reads.
- Evaluate alert candidates from battery, signal, GPS, temperature, geofences, and profile limits.
- Broadcast telemetry, fleet snapshots, alert events, drone status, mission status, and fleet mission status.
- Protect terminal missions from being reopened by subsequent telemetry.

## Architecture

```text
src/main.ts
  -> AppModule
     -> DatabaseModule / PrismaService
     -> DroneTypesModule
     -> DronesModule
     -> MissionsModule
     -> TelemetryModule
     -> FleetModule
     -> AlertsModule
     -> GeofencesModule
```

Prisma schema and migrations live in `prisma/`. PostgreSQL local development is defined in `docker-compose.yml`.

## Environment Variables

Copy `.env.example` to `.env` for local development.

| Variable | Default/example | Purpose |
| --- | --- | --- |
| `DATABASE_URL` | PostgreSQL URL on port `5433` | Prisma database connection. |
| `PORT` | `3000` | Backend HTTP and Socket.IO port. |
| `NODE_ENV` | `development` | Node runtime mode. |
| `BACKEND_CORS_ORIGIN` | `*` | CORS origin for local demo. |
| `DEFAULT_DRONE_TYPE_CODE` | `LIGHT_QUAD_RECON` | Profile used for auto-created simulator drones. |
| `DRONE_STALE_MS` | `10000` | Stale telemetry threshold for offline/lost fleet state. |
| `FLEET_IDLE_SNAPSHOT_MS` | `5000` | Idle snapshot interval so stopped simulators age out. |
| `FLEET_SNAPSHOT_DEBOUNCE_MS` | `350` | Delay before live fleet snapshots so multi-drone ticks settle. |

Do not commit `.env`.

Fleet freshness uses backend receive time, not the telemetry packet timestamp. This prevents slow multi-drone simulator loops from appearing `LOST` while packets are still arriving.

## PostgreSQL Startup

```bash
docker compose up -d postgres
```

The compose file maps host port `5433` to container port `5432`.

## Install and Database Setup

```bash
npm ci
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
```

The seed reads `../contracts/samples/drone-types.json`.

## Run Commands

```bash
npm run start:dev
```

Production-style build/start:

```bash
npm run build
npm run start
```

## Tests and Checks

```bash
npm run typecheck
npm test
npm run build
npx prisma validate
```

## REST Documentation

Common routes:

- `GET /health`
- `POST /telemetry`
- `GET /fleet/summary`
- `GET /fleet/map-state`
- `GET /fleet/alerts/active`
- `GET /missions`
- `GET /missions/:id/telemetry`
- `POST /missions/:id/complete|abort|fail`
- `POST /fleet-missions/:id/complete|abort|fail`

## WebSocket Events

- `telemetry.update`
- `fleet.snapshot`
- `alert.created`
- `alert.resolved`
- `drone.status`
- `mission.status`
- `fleet-mission.status`

## Troubleshooting

- `DATABASE_URL` errors: confirm PostgreSQL is running and the host port is `5433`.
- Prisma client errors: run `npx prisma generate`.
- Missing drone profiles: run `npm run prisma:seed`.
- Port in use: change `PORT` in `.env`.
- Socket disconnected in frontend: confirm backend is running at the configured WebSocket URL.
