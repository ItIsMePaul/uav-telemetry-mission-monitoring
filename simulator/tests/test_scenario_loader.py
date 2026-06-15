from __future__ import annotations

from copy import deepcopy
import json
from pathlib import Path

import pytest

from conftest import SIMULATOR_ROOT
from scenario_loader import load_scenario
from validation import ScenarioValidationError


SCENARIO_TEST_OUT = SIMULATOR_ROOT / "out" / "test-scenarios"


def _base_scenario() -> dict[str, object]:
    return {
        "backendUrl": "http://localhost:3000",
        "updateIntervalMs": 1000,
        "mode": "SINGLE_RANDOM",
        "randomSeed": 12345,
        "area": {
            "centerLat": 49.8397,
            "centerLon": 24.0297,
            "maxRadiusM": 1800,
        },
        "drones": [
            {
                "missionId": "mission-001",
                "droneId": "uav-001",
                "callsign": "UAV Alpha",
                "typeProfileId": "LIGHT_QUAD_RECON",
                "start": {
                    "lat": 49.8397,
                    "lon": 24.0297,
                    "altitudeM": 100,
                    "headingDeg": 70,
                    "speedMps": 12,
                    "batteryPct": 96,
                },
            }
        ],
        "forcedEventsByDrone": {},
    }


def _write_scenario(file_name: str, scenario: dict[str, object]) -> Path:
    # Avoid pytest's tmp_path fixture on Windows sandboxed runs. Writing these
    # tiny JSON fixtures under simulator/out keeps all test artifacts inside the
    # project workspace and makes failures easy to inspect.
    SCENARIO_TEST_OUT.mkdir(parents=True, exist_ok=True)
    path = SCENARIO_TEST_OUT / file_name
    path.write_text(json.dumps(scenario), encoding="utf-8")
    return path


def test_valid_scenario_loads() -> None:
    scenario = load_scenario(SIMULATOR_ROOT / "scenarios" / "single_random.json")

    assert scenario.mode == "SINGLE_RANDOM"
    assert scenario.random_seed == 12345
    assert len(scenario.drones) == 1
    assert scenario.drones[0].drone_id == "uav-001"


def test_missing_required_field_fails() -> None:
    scenario = _base_scenario()
    scenario.pop("backendUrl")

    with pytest.raises(ScenarioValidationError, match="backendUrl"):
        load_scenario(_write_scenario("missing-backend-url.json", scenario))


def test_duplicate_drone_ids_fail() -> None:
    scenario = _base_scenario()
    drones = scenario["drones"]
    assert isinstance(drones, list)
    drones.append(deepcopy(drones[0]))

    with pytest.raises(ScenarioValidationError, match="duplicates uav-001"):
        load_scenario(_write_scenario("duplicate-drone-id.json", scenario))


def test_forced_event_reference_to_unknown_drone_fails() -> None:
    scenario = _base_scenario()
    scenario["forcedEventsByDrone"] = {
        "missing-uav": [
            {
                "atSecond": 5,
                "type": "BATTERY_DROP",
                "targetBatteryPct": 20,
            }
        ]
    }

    with pytest.raises(ScenarioValidationError, match="unknown drone"):
        load_scenario(_write_scenario("unknown-forced-event-drone.json", scenario))


def test_forced_event_duration_must_be_positive() -> None:
    scenario = _base_scenario()
    scenario["forcedEventsByDrone"] = {
        "uav-001": [
            {
                "atSecond": 5,
                "durationSec": 0,
                "type": "LOW_SIGNAL",
            }
        ]
    }

    with pytest.raises(ScenarioValidationError, match="durationSec"):
        load_scenario(_write_scenario("zero-duration-forced-event.json", scenario))
