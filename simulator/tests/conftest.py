# Test imports mirror `python main.py` without installing the simulator package.

from __future__ import annotations

from pathlib import Path
import sys

import pytest


SIMULATOR_ROOT = Path(__file__).resolve().parents[1]
PROJECT_ROOT = SIMULATOR_ROOT.parent
SRC_ROOT = SIMULATOR_ROOT / "src"

if str(SRC_ROOT) not in sys.path:
    sys.path.insert(0, str(SRC_ROOT))

from models import DroneRuntime, DroneTypeProfile  # noqa: E402
from profile_loader import load_drone_type_profiles  # noqa: E402


@pytest.fixture(scope="session")
def profiles() -> dict[str, DroneTypeProfile]:
    # Loading the shared profile catalog once keeps tests fast while still using
    # the same contract sample file as real simulator runs.
    return load_drone_type_profiles()


@pytest.fixture()
def light_profile(profiles: dict[str, DroneTypeProfile]) -> DroneTypeProfile:
    return profiles["LIGHT_QUAD_RECON"]


@pytest.fixture()
def fixed_wing_profile(profiles: dict[str, DroneTypeProfile]) -> DroneTypeProfile:
    return profiles["FIXED_WING_SURVEY"]


def make_runtime(profile: DroneTypeProfile, **overrides: object) -> DroneRuntime:
    # Build a valid runtime object for unit tests. Individual tests override only
    # the field they care about, which keeps each assertion focused on one rule.
    values: dict[str, object] = {
        "mission_id": "mission-test",
        "drone_id": "uav-test",
        "callsign": "UAV Test",
        "type_profile_id": profile.id,
        "platform_type": profile.platform_type,
        "role_profile": profile.role_profile,
        "payload_profile": profile.payload_profile,
        "time_sec": 0.0,
        "lat": 49.8397,
        "lon": 24.0297,
        "altitude_m": max(profile.limits.min_altitude_m, 100),
        "heading_deg": 0.0,
        "target_heading_deg": 0.0,
        "speed_mps": profile.limits.cruise_speed_mps,
        "target_speed_mps": profile.limits.cruise_speed_mps,
        "vertical_speed_mps": 0.0,
        "target_altitude_m": max(profile.limits.min_altitude_m, 100),
        "battery_pct": 90.0,
        "temperature_c": 35.0,
        "signal_quality_pct": 95.0,
        "gps_satellites": 14,
        "flight_mode": "MISSION",
        "connection_status": "ONLINE",
        "armed": True,
        "movement_action": "HOLD_HEADING",
        "altitude_action": "KEEP_ALTITUDE",
        "speed_action": "KEEP_SPEED",
        "action_started_at_sec": 0.0,
        "action_duration_sec": 0.0,
        "random_seed": 12345,
    }
    values.update(overrides)
    return DroneRuntime(**values)
