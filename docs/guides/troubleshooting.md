# Troubleshooting

## PostgreSQL Port Mismatch

Symptom: Prisma cannot connect.

Checks:

- `backend/docker-compose.yml` maps host `5433` to container `5432`.
- `backend/.env` should use port `5433`.
- Docker container should be running and healthy.

## Prisma Connection Problems

Run from `backend/`:

```bash
npx prisma validate
npx prisma generate
```

If migrations are missing locally:

```bash
npx prisma migrate dev
npm run prisma:seed
```

## Backend Port Already in Use

Default backend port is `3000`. Change `PORT` in `backend/.env` and update frontend Settings to match.

## Flutter Cannot Access Localhost

- Browser on the same machine: use `http://localhost:3000`.
- Android emulator: use `http://10.0.2.2:3000`.
- Physical device: use the host machine LAN IP, for example `http://192.168.1.20:3000`.

Update both REST and WebSocket URLs in Settings.

## WebSocket Disconnected

Checks:

- Backend is running.
- WebSocket URL matches backend base URL.
- Browser was refreshed after changing app startup/socket code.
- CORS origin allows the frontend.

## Simulator Registration Failure

The simulator logs registration failures but may continue sending telemetry. Confirm:

- Backend is running.
- `--backend-url` is correct.
- Database is migrated and seeded.

## Stale Missions or Drones

- Graceful simulator completion or Ctrl+C should finalize missions.
- Hard-killed simulator processes rely on `DRONE_STALE_MS` and idle fleet snapshots.
- Default stale threshold is `10000` ms.
- Default idle snapshot interval is `5000` ms.
- Fleet freshness is based on backend receive time, not telemetry packet timestamp. If `Seen` advances but status stays `LOST`, restart the backend/frontend and confirm the backend build includes the receive-time freshness logic.

## Missing Map Tiles

The frontend uses OpenStreetMap tile URLs. Confirm internet access and avoid excessive refreshes that can hit tile limits.

## CORS Issues

For local development, `BACKEND_CORS_ORIGIN="*"` is used in `.env.example`. Restrict this for non-local deployments.

## Generated Client or Migration Issues

Run from `backend/`:

```bash
npx prisma generate
npx prisma migrate dev
npm run prisma:seed
```

Do not commit generated Prisma clients or build output.
