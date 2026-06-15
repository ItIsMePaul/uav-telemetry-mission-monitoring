from __future__ import annotations

from profile_loader import REQUIRED_PROFILE_IDS
from models import DroneTypeProfile


def test_required_profiles_exist(profiles: dict[str, DroneTypeProfile]) -> None:
    assert REQUIRED_PROFILE_IDS.issubset(profiles.keys())


def test_profile_limits_are_consistent(profiles: dict[str, DroneTypeProfile]) -> None:
    for profile in profiles.values():
        limits = profile.limits

        assert limits.max_altitude_m > limits.min_altitude_m
        assert limits.max_speed_mps > limits.min_speed_mps
        assert limits.min_speed_mps <= limits.cruise_speed_mps <= limits.max_speed_mps
        assert limits.max_turn_rate_deg_per_sec > 0
        assert limits.max_climb_rate_mps > 0
        assert limits.max_descent_rate_mps > 0
        assert limits.max_acceleration_mps2 > 0


def test_profile_motion_limits_match_monitoring_tuning(
    profiles: dict[str, DroneTypeProfile],
) -> None:
    expected_limits = {
        "MICRO_QUAD_TRAINER": (25, 2.5, 2),
        "LIGHT_QUAD_RECON": (35, 3, 2.5),
        "HEXA_HEAVY_INSPECTION": (18, 2.5, 2),
        "FIXED_WING_SURVEY": (7, 2, 2),
        "VTOL_FIXED_WING_MAPPING": (12, 2.5, 2.5),
        "RELAY_UAV_SIM": (6, 2, 2),
    }

    for profile_id, (turn_rate, climb_rate, descent_rate) in expected_limits.items():
        limits = profiles[profile_id].limits

        assert limits.max_turn_rate_deg_per_sec == turn_rate
        assert limits.max_climb_rate_mps == climb_rate
        assert limits.max_descent_rate_mps == descent_rate


def test_battery_models_exist_and_are_usable(profiles: dict[str, DroneTypeProfile]) -> None:
    for profile in profiles.values():
        battery = profile.battery_model

        assert battery.base_drain_pct_per_sec >= 0
        assert battery.speed_drain_factor >= 0
        assert battery.climb_drain_factor >= 0
        assert battery.payload_drain_factor > 0
