# Contract Samples

This folder contains shared sample data used by the simulator and backend. JSON files in this folder must stay strict valid JSON.

## `drone-types.json`

`drone-types.json` defines the simulated drone type catalog used by scenario files, simulator profile loading, backend seeding, and alert threshold setup.

The catalog currently contains:

- `MICRO_QUAD_TRAINER`
- `LIGHT_QUAD_RECON`
- `HEXA_HEAVY_INSPECTION`
- `FIXED_WING_SURVEY`
- `VTOL_FIXED_WING_MAPPING`
- `RELAY_UAV_SIM`

## Profile Fields

Each profile contains:

- `id`: stable machine-readable profile ID.
- `displayName`: UI/log-friendly profile label.
- `platformType`: platform behavior category.
- `roleProfile`: simulated role for demos and labels.
- `payloadProfile`: simulated payload type.
- `capabilities`: hover, vertical takeoff, fixed-wing cruise, and loiter flags.
- `limits`: altitude, speed, turn, climb, descent, acceleration, and endurance tuning.
- `batteryModel`: simple battery drain tuning for simulation.

The simulator uses these fields for motion limits and battery drain. The backend seed imports them into `DroneTypeProfile` rows and derives alert thresholds from the same catalog.

## Current Platform Types

- `MICRO_QUAD`
- `MULTIROTOR_QUAD`
- `MULTIROTOR_HEXA`
- `FIXED_WING`
- `VTOL_FIXED_WING`
- `RELAY_UAV`

## Current Role Profiles

- `TRAINING`
- `MONITORING`
- `INSPECTION`
- `SURVEY`
- `MAPPING`
- `RELAY`

## Current Payload Profiles

- `TELEMETRY_ONLY`
- `RGB_CAMERA`
- `THERMAL_CAMERA`
- `MULTISPECTRAL_CAMERA`
- `LIGHT_LIDAR`

## Battery Model

The simulator uses a simple deterministic battery model:

```text
drain = baseDrainPctPerSec
      + speedDrainFactor * speedMps
      + climbDrainFactor * max(verticalSpeedMps, 0)

drain = drain * payloadDrainFactor
```

This is demo tuning, not a real aircraft battery model.

## Validation

Run from the project root:

```bash
python -m json.tool contracts/samples/drone-types.json
```
