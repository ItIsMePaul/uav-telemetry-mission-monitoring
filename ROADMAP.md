# Roadmap

## Completed

- Deterministic Python simulator with single-drone and multi-drone modes.
- Shared drone type profiles.
- Backend telemetry ingestion with validation and persistence.
- PostgreSQL schema, Prisma migrations, and seed data.
- Backend alert engine and active-alert read model.
- Geofence storage and alert evaluation.
- Socket.IO realtime events.
- Mission lifecycle start, complete, abort, and fail.
- Fleet mission grouping for multi-drone simulator runs.
- Flutter Web dashboard with Riverpod.
- Live fleet map, selected drone panel, alerts screen, mission history, mission details, charts, and replay.
- Public-release documentation and repository hygiene files.

## Before v1.0.0

- Capture real screenshots and an optional short demo video.
- Run and record full simulator, backend, Prisma, and frontend verification.
- Review `backend/.env` manually and ensure it is not committed.
- Confirm CI passes in GitHub Actions.
- Review license ownership before making the repository public.
- Decide whether to remove or keep generated local folders before first public commit.

## After v1.0.0

- Maintain `Mission.totalDistanceM` during ingestion or derive distance consistently in read models.
- Add a grouped fleet mission details view.
- Add frontend geofence management.
- Add stronger frontend handling for unknown enum values.
- Add optional backend pagination/filter improvements for high-volume telemetry.
- Add CI matrix entries if more runtime versions are supported.

## Optional Research / Future Work

- Better simulation profiles for wind, payload, and energy modeling.
- Synthetic network latency and packet-loss simulation.
- Offline telemetry import/replay workflow.
- Dashboard performance testing for larger simulated fleets.

## Out of Scope

- Real UAV command/control.
- Autopilot integration.
- Weapons, targeting, tracking for harmful use, or operational navigation.
- Aviation safety certification.
- Guaranteed collision avoidance.
