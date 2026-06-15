# Contracts

The `contracts/` folder contains shared sample contracts and catalog data used by the simulator, backend, and documentation.

## Why This Folder Exists

The simulator and backend need stable agreement on telemetry fields, enum values, drone type profile IDs, and scenario metadata. Keeping shared samples in one folder reduces drift.

## Current Contents

```text
contracts/samples/
  drone-types.json
  README.md
```

## Drone Type Profile Catalog

`samples/drone-types.json` defines the shared simulated drone catalog:

- `MICRO_QUAD_TRAINER`
- `LIGHT_QUAD_RECON`
- `HEXA_HEAVY_INSPECTION`
- `FIXED_WING_SURVEY`
- `VTOL_FIXED_WING_MAPPING`
- `RELAY_UAV_SIM`

The simulator uses these profiles for motion and battery behavior. The backend seed imports them into `DroneTypeProfile` rows and derives alert thresholds.

## Telemetry Contract Ownership

Telemetry packet fields must remain aligned across:

- `simulator/src/models.py`
- `backend/src/telemetry/dto/create-telemetry.dto.ts`
- `frontend/lib/features/telemetry/domain/telemetry_point.dart`

## Stability Rules

- Do not rename telemetry fields without updating simulator, backend, frontend, tests, docs, and migration notes.
- Additive fields should be optional at first when possible.
- Keep enum strings stable and uppercase.
- Keep drone type IDs stable; scenarios reference them by ID.
- Sample JSON must remain strict valid JSON.

## Change Process

1. Update shared samples or contracts.
2. Update simulator parsing/building.
3. Update backend DTOs, Prisma mapping if needed, and tests.
4. Update frontend parsing and UI.
5. Update public docs.
6. Run simulator, backend, Prisma, and frontend checks.
