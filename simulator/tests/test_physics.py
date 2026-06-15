from __future__ import annotations

import pytest

from conftest import make_runtime
from drone_simulator import DroneSimulator
from fleet_simulator import apply_soft_separation
from models import DroneTypeProfile
from physics import (
    apply_physics_tick,
    update_altitude,
    update_battery,
    update_gps,
    update_heading,
    update_signal_and_connection,
    update_signal_quality,
    update_speed,
    update_temperature,
)


def test_heading_respects_turn_rate(fixed_wing_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(
        fixed_wing_profile,
        heading_deg=0,
        target_heading_deg=180,
    )

    update_heading(runtime, fixed_wing_profile, dt_sec=1)

    assert runtime.heading_deg == pytest.approx(
        fixed_wing_profile.limits.max_turn_rate_deg_per_sec
    )


def test_speed_respects_acceleration_limit(fixed_wing_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(
        fixed_wing_profile,
        speed_mps=fixed_wing_profile.limits.min_speed_mps,
        target_speed_mps=fixed_wing_profile.limits.max_speed_mps,
    )

    update_speed(runtime, fixed_wing_profile, dt_sec=1)

    expected = (
        fixed_wing_profile.limits.min_speed_mps
        + fixed_wing_profile.limits.max_acceleration_mps2
    )
    assert runtime.speed_mps == pytest.approx(expected)


def test_altitude_respects_climb_and_descent_limits(fixed_wing_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(
        fixed_wing_profile,
        altitude_m=100,
        target_altitude_m=200,
    )

    update_altitude(runtime, fixed_wing_profile, dt_sec=1)
    assert runtime.altitude_m == pytest.approx(102)
    assert runtime.vertical_speed_mps == pytest.approx(2)

    runtime.target_altitude_m = 50
    update_altitude(runtime, fixed_wing_profile, dt_sec=1)
    assert runtime.altitude_m == pytest.approx(100)
    assert runtime.vertical_speed_mps == pytest.approx(-2)


def test_battery_never_goes_below_zero(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(
        light_profile,
        battery_pct=0.01,
        speed_mps=light_profile.limits.max_speed_mps,
        vertical_speed_mps=light_profile.limits.max_climb_rate_mps,
    )

    update_battery(runtime, light_profile, dt_sec=1000)

    assert runtime.battery_pct == 0


def test_signal_quality_maps_to_connection_status(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(light_profile, signal_quality_pct=80)
    update_signal_and_connection(runtime)
    assert runtime.connection_status == "ONLINE"

    runtime.signal_quality_pct = 40
    update_signal_and_connection(runtime)
    assert runtime.connection_status == "DEGRADED"

    runtime.signal_quality_pct = 10
    update_signal_and_connection(runtime)
    assert runtime.connection_status == "LOST"


def test_signal_quality_has_deterministic_small_variation(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(light_profile, signal_quality_pct=95)
    values: list[float] = []

    for second in range(5):
        runtime.time_sec = second
        update_signal_and_connection(runtime)
        values.append(round(runtime.signal_quality_pct, 1))

    assert len(set(values)) > 1
    assert all(88 <= value <= 98 for value in values)


def test_signal_recovery_scales_with_tick_duration(light_profile: DroneTypeProfile) -> None:
    half_second = make_runtime(light_profile, signal_quality_pct=20, time_sec=30)
    two_seconds = make_runtime(light_profile, signal_quality_pct=20, time_sec=30)

    update_signal_quality(half_second, dt_sec=0.5)
    update_signal_quality(two_seconds, dt_sec=2)

    assert half_second.signal_quality_pct == pytest.approx(21.25)
    assert two_seconds.signal_quality_pct == pytest.approx(25)


def test_gps_satellites_vary_with_good_signal(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(light_profile, signal_quality_pct=95)
    satellites: list[int] = []

    for second in range(6):
        runtime.time_sec = second
        update_gps(runtime)
        satellites.append(runtime.gps_satellites)

    assert len(set(satellites)) > 1
    assert all(12 <= value <= 15 for value in satellites)


def test_temperature_does_not_cool_below_ambient_while_flying(
    light_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(
        light_profile,
        temperature_c=30.1,
        speed_mps=light_profile.limits.cruise_speed_mps,
        vertical_speed_mps=-light_profile.limits.max_descent_rate_mps,
    )

    update_temperature(runtime, dt_sec=10)

    assert runtime.temperature_c >= 30


def test_loiter_circle_continuously_rotates_heading(
    light_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(
        light_profile,
        movement_action="LOITER_CIRCLE",
        heading_deg=30,
        target_heading_deg=70,
    )

    apply_physics_tick(runtime, light_profile, dt_sec=1)
    first_heading = runtime.heading_deg
    apply_physics_tick(runtime, light_profile, dt_sec=1)
    second_heading = runtime.heading_deg

    assert first_heading == pytest.approx(38)
    assert second_heading == pytest.approx(46)


def test_vtol_mission_speed_uses_forward_flight_floor(
    profiles: dict[str, DroneTypeProfile],
) -> None:
    profile = profiles["VTOL_FIXED_WING_MAPPING"]
    runtime = make_runtime(
        profile,
        flight_mode="MISSION",
        speed_mps=1,
        target_speed_mps=0,
    )

    update_speed(runtime, profile, dt_sec=1)

    assert runtime.speed_mps >= profile.limits.cruise_speed_mps * 0.5


def test_soft_separation_ignores_emergency_return_home(light_profile: DroneTypeProfile) -> None:
    returning = make_runtime(
        light_profile,
        flight_mode="RETURN_HOME",
        target_heading_deg=123,
    )
    nearby = make_runtime(
        light_profile,
        drone_id="uav-nearby",
        lat=returning.lat,
        lon=returning.lon,
    )

    apply_soft_separation(
        [
            DroneSimulator(runtime=returning, profile=light_profile),
            DroneSimulator(runtime=nearby, profile=light_profile),
        ]
    )

    assert returning.target_heading_deg == 123


def test_soft_separation_splits_identical_positions(light_profile: DroneTypeProfile) -> None:
    left = make_runtime(light_profile, heading_deg=0, target_heading_deg=0)
    right = make_runtime(
        light_profile,
        drone_id="uav-right",
        heading_deg=0,
        target_heading_deg=0,
        lat=left.lat,
        lon=left.lon,
    )

    apply_soft_separation(
        [
            DroneSimulator(runtime=left, profile=light_profile),
            DroneSimulator(runtime=right, profile=light_profile),
        ]
    )

    assert left.target_heading_deg == 270
    assert right.target_heading_deg == 90
