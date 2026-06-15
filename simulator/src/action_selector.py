# Picks the next target actions for a drone. Physics applies the actual limits.

from __future__ import annotations

from dataclasses import dataclass
from random import Random

from geo import bearing_deg, distance_m, normalize_heading
from models import (
    ALTITUDE_ACTIONS,
    MOVEMENT_ACTIONS,
    SPEED_ACTIONS,
    DroneRuntime,
    DroneTypeProfile,
    SimulationArea,
)
from physics import clamp, mission_min_speed_mps


@dataclass(slots=True)
class SelectedActions:
    movement_action: str
    altitude_action: str
    speed_action: str
    duration_sec: int


def choose_next_actions(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    *,
    area: SimulationArea | None = None,
) -> SelectedActions:
    # Keep randomness outside this module so seeded scenarios stay repeatable.
    movement_action = _choose_movement_action(runtime, profile, rng, area)
    altitude_action = _choose_altitude_action(runtime, profile, rng)
    speed_action = _choose_speed_action(runtime, profile, rng, movement_action)
    duration_sec = rng.randint(6, 14)

    _require_action_category(movement_action, MOVEMENT_ACTIONS, "movement")
    _require_action_category(altitude_action, ALTITUDE_ACTIONS, "altitude")
    _require_action_category(speed_action, SPEED_ACTIONS, "speed")

    _apply_movement_target(runtime, profile, rng, movement_action, area)
    _apply_altitude_target(runtime, profile, rng, altitude_action)
    _apply_speed_target(runtime, profile, rng, speed_action, movement_action)

    runtime.movement_action = movement_action
    runtime.altitude_action = altitude_action
    runtime.speed_action = speed_action
    runtime.action_started_at_sec = runtime.time_sec
    runtime.action_duration_sec = duration_sec

    return SelectedActions(
        movement_action=movement_action,
        altitude_action=altitude_action,
        speed_action=speed_action,
        duration_sec=duration_sec,
    )


def action_timer_expired(runtime: DroneRuntime) -> bool:
    # A duration of 0 means no random action has been chosen yet.
    if runtime.action_duration_sec <= 0:
        return True
    return runtime.time_sec - runtime.action_started_at_sec >= runtime.action_duration_sec


def _choose_movement_action(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    area: SimulationArea | None,
) -> str:
    # Near the soft boundary, nudge the drone back toward the map center.
    if area is not None:
        distance_from_center = distance_m(runtime.lat, runtime.lon, area.center_lat, area.center_lon)
        if distance_from_center > area.max_radius_m * 0.85:
            return "RETURN_TO_AREA"

    return rng.choice(_movement_actions_for(runtime, profile))


def _movement_actions_for(runtime: DroneRuntime, profile: DroneTypeProfile) -> list[str]:
    # Fixed-wing aircraft avoid hover-like turns; multirotors can turn sharply.
    platform_type = profile.platform_type

    if platform_type in {"MICRO_QUAD", "MULTIROTOR_QUAD"}:
        return [
            "FLY_STRAIGHT",
            "TURN_LEFT",
            "TURN_RIGHT",
            "TURN_RANDOM_ANGLE",
            "TURN_180",
            "HOLD_HEADING",
            "LOITER_CIRCLE",
        ]

    if platform_type == "MULTIROTOR_HEXA":
        return [
            "FLY_STRAIGHT",
            "TURN_LEFT",
            "TURN_RIGHT",
            "WIDE_LEFT_ARC",
            "WIDE_RIGHT_ARC",
            "HOLD_HEADING",
            "LOITER_CIRCLE",
            "TURN_180",
        ]

    if platform_type == "FIXED_WING":
        return [
            "FLY_STRAIGHT",
            "WIDE_LEFT_ARC",
            "WIDE_RIGHT_ARC",
            "LOITER_CIRCLE",
            "RETURN_TO_AREA",
        ]

    if platform_type == "VTOL_FIXED_WING":
        if runtime.flight_mode in {"TAKEOFF", "LANDING"}:
            return [
                "FLY_STRAIGHT",
                "TURN_LEFT",
                "TURN_RIGHT",
                "HOLD_HEADING",
                "LOITER_CIRCLE",
            ]
        return [
            "FLY_STRAIGHT",
            "WIDE_LEFT_ARC",
            "WIDE_RIGHT_ARC",
            "LOITER_CIRCLE",
            "RETURN_TO_AREA",
        ]

    if platform_type == "RELAY_UAV":
        return [
            "LOITER_CIRCLE",
            "HOLD_HEADING",
            "WIDE_LEFT_ARC",
            "WIDE_RIGHT_ARC",
            "RETURN_TO_AREA",
        ]

    # Profile validation should reject unknown types, but keep the fallback tame.
    return ["FLY_STRAIGHT", "HOLD_HEADING", "RETURN_TO_AREA"]


def _choose_altitude_action(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
) -> str:
    # Favor level flight so charts do not bounce on every action change.
    limits = profile.limits
    actions = ["KEEP_ALTITUDE", "KEEP_ALTITUDE", "CLIMB", "DESCEND", "CLIMB_TO_RANDOM_ALTITUDE", "DESCEND_TO_RANDOM_ALTITUDE"]

    if runtime.altitude_m <= limits.min_altitude_m + 5:
        return rng.choice(["KEEP_ALTITUDE", "CLIMB", "CLIMB_TO_RANDOM_ALTITUDE"])

    if runtime.altitude_m >= limits.max_altitude_m - 5:
        return rng.choice(["KEEP_ALTITUDE", "DESCEND", "DESCEND_TO_RANDOM_ALTITUDE"])

    return rng.choice(actions)


def _choose_speed_action(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    movement_action: str,
) -> str:
    # Returning to the area works best at a predictable cruise speed.
    if movement_action == "RETURN_TO_AREA":
        return "CRUISE_SPEED"

    min_speed = _min_allowed_speed(runtime, profile)
    max_speed = profile.limits.max_speed_mps

    if runtime.speed_mps <= min_speed + 1:
        return rng.choice(["KEEP_SPEED", "ACCELERATE", "CRUISE_SPEED"])

    if runtime.speed_mps >= max_speed - 1:
        return rng.choice(["KEEP_SPEED", "DECELERATE", "CRUISE_SPEED"])

    choices = [
        "KEEP_SPEED",
        "ACCELERATE",
        "DECELERATE",
        "RANDOM_SPEED",
        "CRUISE_SPEED",
    ]

    if _can_slow_approach(runtime, profile):
        choices.append("SLOW_APPROACH")

    return rng.choice(choices)


def _apply_movement_target(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    movement_action: str,
    area: SimulationArea | None,
) -> None:
    # Movement actions set targets; physics decides how fast the drone turns.
    if movement_action in {"FLY_STRAIGHT", "HOLD_HEADING"}:
        runtime.target_heading_deg = runtime.heading_deg
        return

    if movement_action == "TURN_LEFT":
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg - rng.uniform(25, 90))
        return

    if movement_action == "TURN_RIGHT":
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg + rng.uniform(25, 90))
        return

    if movement_action == "TURN_RANDOM_ANGLE":
        runtime.target_heading_deg = rng.uniform(0, 360)
        return

    if movement_action == "TURN_180":
        # Multirotors may target a 180 turn, but physics still limits the rate.
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg + 180)
        return

    if movement_action == "WIDE_LEFT_ARC":
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg - rng.uniform(20, 55))
        return

    if movement_action == "WIDE_RIGHT_ARC":
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg + rng.uniform(20, 55))
        return

    if movement_action == "LOITER_CIRCLE":
        direction = -1 if rng.random() < 0.5 else 1
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg + direction * rng.uniform(25, 45))
        return

    if movement_action == "RETURN_TO_AREA" and area is not None:
        runtime.target_heading_deg = bearing_deg(runtime.lat, runtime.lon, area.center_lat, area.center_lon)
        return

    # SLOW_APPROACH belongs to speed actions, not movement actions.
    runtime.target_heading_deg = runtime.heading_deg


def _apply_altitude_target(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    altitude_action: str,
) -> None:
    limits = profile.limits

    if altitude_action == "KEEP_ALTITUDE":
        runtime.target_altitude_m = runtime.altitude_m
        return

    if altitude_action == "CLIMB":
        runtime.target_altitude_m = clamp(runtime.altitude_m + rng.uniform(10, 40), limits.min_altitude_m, limits.max_altitude_m)
        return

    if altitude_action == "DESCEND":
        runtime.target_altitude_m = clamp(runtime.altitude_m - rng.uniform(10, 40), limits.min_altitude_m, limits.max_altitude_m)
        return

    if altitude_action == "CLIMB_TO_RANDOM_ALTITUDE":
        runtime.target_altitude_m = rng.uniform(runtime.altitude_m, limits.max_altitude_m)
        return

    if altitude_action == "DESCEND_TO_RANDOM_ALTITUDE":
        runtime.target_altitude_m = rng.uniform(limits.min_altitude_m, runtime.altitude_m)
        return

    runtime.target_altitude_m = runtime.altitude_m


def _apply_speed_target(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    rng: Random,
    speed_action: str,
    movement_action: str,
) -> None:
    limits = profile.limits
    min_speed = _min_allowed_speed(runtime, profile)
    max_speed = limits.max_speed_mps

    if speed_action == "KEEP_SPEED":
        runtime.target_speed_mps = clamp(runtime.speed_mps, min_speed, max_speed)
        return

    if speed_action == "ACCELERATE":
        runtime.target_speed_mps = clamp(runtime.speed_mps + rng.uniform(2, 6), min_speed, max_speed)
        return

    if speed_action == "DECELERATE":
        runtime.target_speed_mps = clamp(runtime.speed_mps - rng.uniform(2, 6), min_speed, max_speed)
        return

    if speed_action == "RANDOM_SPEED":
        runtime.target_speed_mps = rng.uniform(min_speed, max_speed)
        return

    if speed_action == "SLOW_APPROACH":
        # Hover-capable aircraft can approach very slowly. Fixed-wing platforms
        # never select SLOW_APPROACH, but the clamp still protects us.
        slow_target = max(min_speed, min(limits.cruise_speed_mps * 0.35, max_speed))
        runtime.target_speed_mps = slow_target
        return

    if speed_action == "CRUISE_SPEED" or movement_action == "RETURN_TO_AREA":
        runtime.target_speed_mps = clamp(limits.cruise_speed_mps, min_speed, max_speed)
        return

    runtime.target_speed_mps = clamp(runtime.speed_mps, min_speed, max_speed)


def _min_allowed_speed(runtime: DroneRuntime, profile: DroneTypeProfile) -> float:
    # Same rule as physics: in mission mode, fixed-wing-style minimum speed must
    # be respected. Takeoff and landing can allow lower speed.
    if runtime.flight_mode == "MISSION":
        return mission_min_speed_mps(profile)
    return 0


def _can_slow_approach(runtime: DroneRuntime, profile: DroneTypeProfile) -> bool:
    # SLOW_APPROACH is a speed behavior, not a movement behavior. It is legal
    # only for platforms that can safely slow down without fixed-wing cruise
    # requirements. VTOL can use it during vertical phases, but in MISSION mode
    # it behaves more like a fixed-wing aircraft.
    if not profile.capabilities.hover_capable:
        return False
    if profile.platform_type == "VTOL_FIXED_WING" and runtime.flight_mode == "MISSION":
        return False
    return True


def _require_action_category(action: str, allowed_actions: frozenset[str], category: str) -> None:
    # Catch mistakes where a speed action lands in a movement slot, or vice versa.
    if action not in allowed_actions:
        raise ValueError(f"{category} action {action} is not in the {category} action category")
