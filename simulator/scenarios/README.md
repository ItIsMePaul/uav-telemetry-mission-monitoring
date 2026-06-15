# Simulator Scenarios

This folder contains strict JSON scenario files for the Python simulator. Each scenario defines the backend URL, update rate, operating area, drone starts, and any forced demo events.

## Scenario Files

| File | Purpose |
| --- | --- |
| `single_random.json` | One light quadcopter with repeatable movement and signal degradation/recovery events. |
| `multi_drone_random.json` | Three-drone fleet run with mixed multirotor, fixed-wing, and VTOL profiles. |
| `multi_drone_alert_demo.json` | Five-drone demo that triggers battery, signal, temperature, GPS, and geofence alert conditions. |
| `multi_drone_stress_10.json` | Ten-drone local stress scenario at the normal 1 Hz update rate. |
| `multi_drone_stress_30.json` | Thirty-drone local stress scenario for heavier backend/frontend load. |
| `uav-006-live.json` | Single-drone live scenario using a random catalog profile for `uav-006`. |

## Shared Fields

Every scenario uses these core fields:

- `backendUrl`: backend base URL for REST calls.
- `updateIntervalMs`: simulator tick interval in milliseconds.
- `mode`: simulator mode, such as `SINGLE_RANDOM`, `MULTI_DRONE_RANDOM`, or `MULTI_DRONE_ALERT_DEMO`.
- `randomSeed`: seed for repeatable simulated movement.
- `area`: center latitude/longitude and soft operating radius.
- `drones`: simulated drone definitions.
- `forcedEventsByDrone`: optional scheduled demo events grouped by drone ID.
- `geofences`: optional demo geofences registered with the backend.

Each drone definition includes:

- `missionId`
- `droneId`
- `callsign`
- `typeProfileId`
- `start`

`typeProfileId` normally references `contracts/samples/drone-types.json`. It can also be `RANDOM`, which lets the simulator pick a valid catalog profile for that drone.

## Forced Events

Supported forced event types:

- `BATTERY_DROP`
- `LOW_SIGNAL`
- `SIGNAL_LOSS`
- `RECOVER_SIGNAL`
- `HIGH_TEMPERATURE`
- `GPS_WEAK`
- `GEOFENCE_BREACH`

These events shape telemetry values. The backend receives the telemetry, evaluates alert rules, persists alerts, and broadcasts active alert state.

## Validation

Run JSON validation from the `simulator/` folder:

```bash
python -m json.tool scenarios/single_random.json
python -m json.tool scenarios/multi_drone_random.json
python -m json.tool scenarios/multi_drone_alert_demo.json
python -m json.tool scenarios/multi_drone_stress_10.json
python -m json.tool scenarios/multi_drone_stress_30.json
python -m json.tool scenarios/uav-006-live.json
```

## Quick Checks

Dry-run a short scenario without backend calls:

```bash
python main.py --scenario scenarios/single_random.json --dry-run --duration-sec 5
```

Run the alert demo against a running backend:

```bash
python main.py --scenario scenarios/multi_drone_alert_demo.json --duration-sec 120
```

Write offline JSONL telemetry:

```bash
python main.py --scenario scenarios/multi_drone_random.json --duration-sec 30 --dry-run --offline-log out/demo.jsonl
```

`out/` is local output and should not be committed.
