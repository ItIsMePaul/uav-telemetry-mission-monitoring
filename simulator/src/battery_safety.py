# Low-battery behavior for simulated drones.

from __future__ import annotations

from geo import bearing_deg
from models import DroneRuntime, DroneTypeProfile, SimulationArea
from physics import clamp


RETURN_HOME_BATTERY_PCT = 10.0
LAND_NOW_BATTERY_PCT = 2.0
LANDED_ALTITUDE_M = 0.35


def apply_battery_safety_targets(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    area: SimulationArea,
) -> bool:
    """Apply emergency targets when battery is low.

    Returns True when normal random action selection should be skipped for this
    tick. The function mutates only runtime targets and flight-mode fields; the
    physics module still moves the drone gradually toward those targets.
    """
    if runtime.flight_mode == "LANDED" or runtime.battery_pct <= 0:
        _mark_landed(runtime)
        return True

    if runtime.battery_pct <= LAND_NOW_BATTERY_PCT:
        _set_land_now(runtime)
        return True

    if runtime.battery_pct <= RETURN_HOME_BATTERY_PCT:
        _set_return_home(runtime, profile, area)
        return True

    return False


def _set_return_home(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    area: SimulationArea,
) -> None:
    runtime.flight_mode = "RETURN_HOME"
    runtime.movement_action = "RETURN_TO_AREA"
    runtime.altitude_action = "KEEP_ALTITUDE"
    runtime.speed_action = "CRUISE_SPEED"
    runtime.target_heading_deg = bearing_deg(
        runtime.lat,
        runtime.lon,
        area.center_lat,
        area.center_lon,
    )
    runtime.target_speed_mps = clamp(
        profile.limits.cruise_speed_mps,
        0,
        profile.limits.max_speed_mps,
    )
    runtime.target_altitude_m = clamp(
        runtime.altitude_m,
        profile.limits.min_altitude_m,
        profile.limits.max_altitude_m,
    )
    runtime.action_started_at_sec = runtime.time_sec
    runtime.action_duration_sec = 1


def _set_land_now(runtime: DroneRuntime) -> None:
    runtime.flight_mode = "LANDING"
    runtime.movement_action = "HOLD_HEADING"
    runtime.altitude_action = "DESCEND"
    runtime.speed_action = "DECELERATE"
    runtime.target_heading_deg = runtime.heading_deg
    runtime.target_speed_mps = 0
    runtime.target_altitude_m = 0
    runtime.action_started_at_sec = runtime.time_sec
    runtime.action_duration_sec = 1

    if runtime.altitude_m <= LANDED_ALTITUDE_M or runtime.battery_pct <= 0:
        _mark_landed(runtime)


def _mark_landed(runtime: DroneRuntime) -> None:
    runtime.flight_mode = "LANDED"
    runtime.armed = False
    runtime.movement_action = "HOLD_HEADING"
    runtime.altitude_action = "KEEP_ALTITUDE"
    runtime.speed_action = "KEEP_SPEED"
    runtime.target_heading_deg = runtime.heading_deg
    runtime.target_speed_mps = 0
    runtime.speed_mps = 0
    runtime.vertical_speed_mps = 0
    runtime.target_altitude_m = 0
    runtime.altitude_m = 0
    runtime.battery_pct = clamp(runtime.battery_pct, 0, 100)
    runtime.action_started_at_sec = runtime.time_sec
    runtime.action_duration_sec = 1
