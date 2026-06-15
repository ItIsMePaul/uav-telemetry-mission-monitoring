# Simulator

Python telemetry simulator for deterministic single-drone and multi-drone UAV monitoring demos.

## Python Version

Use Python 3.11 or newer. Runtime code uses the Python standard library. `pytest` is the only declared development/test dependency.

```bash
python -m pip install -r requirements.txt
```

## Entry Point

Run from `simulator/`:

```bash
python main.py --scenario scenarios/single_random.json --duration-sec 10 --dry-run
```

`main.py` loads `src/` modules and delegates to `src/cli.py`.

## Scenario Format

Scenarios are strict JSON files under `scenarios/`. They include:

- `backendUrl`
- `updateIntervalMs`
- `mode`
- `randomSeed`
- `area`
- `drones`
- optional `forcedEventsByDrone`
- optional `geofences`

See [scenarios/README.md](scenarios/README.md) for field details.

## Drone Profile Source

Scenarios reference `typeProfileId` values from:

```text
../contracts/samples/drone-types.json
```

The profile loader validates required profile fields, capabilities, limits, and battery models.

## CLI Options

Common options:

- `--scenario`: scenario JSON path.
- `--backend-url`: override scenario backend URL.
- `--duration-sec`: finite run duration.
- `--forever`: live run until Ctrl+C.
- `--dry-run`: no backend calls.
- `--offline-log`: write JSONL telemetry.
- `--seed`: override scenario random seed.
- `--rate`: override update interval in milliseconds.
- `--randomize-drone-types`: assign random valid profile IDs.
- `--run-id`: suffix backend mission IDs with an explicit run ID.
- `--reuse-mission-ids`: send scenario mission IDs unchanged.

## Single-Drone Example

```bash
python main.py --scenario scenarios/single_random.json --duration-sec 60
```

## Multi-Drone Example

```bash
python main.py --scenario scenarios/multi_drone_random.json --duration-sec 60
```

## Alert Demo Example

```bash
python main.py --scenario scenarios/multi_drone_alert_demo.json --duration-sec 120
```

## Dry Run Example

```bash
python main.py --scenario scenarios/single_random.json --duration-sec 10 --dry-run
```

## Offline Logging

```bash
python main.py --scenario scenarios/multi_drone_random.json --duration-sec 30 --dry-run --offline-log out/demo.jsonl
```

JSONL logs and `out/` are local outputs and should not be committed.

## Backend Lifecycle Behavior

For backend-connected runs:

- Single-drone runs call `POST /missions/start`.
- Multi-drone runs call `POST /fleet-missions/start`.
- Finite runs call `complete`.
- Ctrl+C calls `abort`.
- Unexpected simulator errors attempt `fail`.

The backend stores one mission per drone. Multi-drone runs are grouped under one fleet mission parent.

## Forced Events

Implemented forced event types:

- `BATTERY_DROP`
- `LOW_SIGNAL`
- `SIGNAL_LOSS`
- `RECOVER_SIGNAL`
- `HIGH_TEMPERATURE`
- `GPS_WEAK`
- `GEOFENCE_BREACH`

## Tests

```bash
python -m pytest
```

The suite covers CLI behavior, scenario loading, profile loading, action selection, physics, forced events, repeatability, and telemetry packet building.

## Safety Limitations

The simulator is for monitoring demos only. Motion, battery, signal, geofence, and soft-separation behavior are simplified and not suitable for real aircraft operations.
