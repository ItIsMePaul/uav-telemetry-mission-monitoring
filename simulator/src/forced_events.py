# Forced events make alert conditions repeatable without replacing normal flight.

from __future__ import annotations

from typing import Iterable

from geo import bearing_deg, distance_m, move_position
from models import DroneRuntime, DroneTypeProfile, ForcedEvent, SimulationArea


class ForcedEventError(ValueError):
    # Raised when a forced event is known but its parameters are unusable.
    # Scenario loading validates generic schedule shape; this error handles
    # event-specific data like `targetBatteryPct` or `targetLat`.
    pass


def apply_forced_events(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    events: Iterable[ForcedEvent],
    *,
    dt_sec: float,
    area: SimulationArea,
) -> list[str]:
    # Apply all events that should affect the current telemetry tick.
    #
    # `runtime.time_sec` has already been advanced by physics when this function
    # runs. For a 1 Hz loop, an event at second 10 is visible in the packet whose
    # runtime time is 10.
    #
    # Returning names lets tests confirm which conditions were active.
    if dt_sec <= 0:
        raise ValueError("dt_sec must be greater than 0")

    applied_event_types: list[str] = []
    current_time_sec = runtime.time_sec
    previous_time_sec = max(0, current_time_sec - dt_sec)

    for event in events:
        if _should_apply_event(event, previous_time_sec, current_time_sec):
            _apply_one_event(runtime, profile, event, dt_sec=dt_sec, area=area)
            applied_event_types.append(event.event_type)

    return applied_event_types


def _should_apply_event(
    event: ForcedEvent,
    previous_time_sec: float,
    current_time_sec: float,
) -> bool:
    # One-shot events fire once when the simulation crosses `atSecond`.
    # Duration events apply throughout their active window.
    if event.duration_sec is None:
        if event.at_second == 0:
            return previous_time_sec == 0 and current_time_sec > 0
        return previous_time_sec < event.at_second <= current_time_sec

    return event.at_second <= current_time_sec < event.at_second + event.duration_sec


def _apply_one_event(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    event: ForcedEvent,
    *,
    dt_sec: float,
    area: SimulationArea,
) -> None:
    event_type = event.event_type

    if event_type == "BATTERY_DROP":
        _apply_battery_drop(runtime, event)
    elif event_type == "LOW_SIGNAL":
        _apply_low_signal(runtime, event)
    elif event_type == "SIGNAL_LOSS":
        _apply_signal_loss(runtime, event)
    elif event_type == "RECOVER_SIGNAL":
        _apply_recover_signal(runtime, event)
    elif event_type == "HIGH_TEMPERATURE":
        _apply_high_temperature(runtime, event)
    elif event_type == "GPS_WEAK":
        _apply_gps_weak(runtime, event)
    elif event_type == "GEOFENCE_BREACH":
        _apply_geofence_breach(runtime, profile, event, dt_sec=dt_sec, area=area)
    else:
        raise ForcedEventError(f"unsupported forced event type: {event_type}")


def _apply_battery_drop(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # Battery drops should never recharge the drone. If the runtime is already
    # below the target, keep the lower value.
    target_battery_pct = _percentage_param(event, "targetBatteryPct", default=24)
    runtime.battery_pct = min(runtime.battery_pct, target_battery_pct)


def _apply_low_signal(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # LOW_SIGNAL is intended to produce DEGRADED connection status. The default
    # value of 32 is safely between the physics thresholds 25 and 60.
    target_signal_pct = _percentage_param(event, "targetSignalQualityPct", default=32)
    runtime.signal_quality_pct = min(runtime.signal_quality_pct, target_signal_pct)
    runtime.connection_status = _connection_status_for_signal(runtime.signal_quality_pct)


def _apply_signal_loss(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # SIGNAL_LOSS uses a lower default than LOW_SIGNAL so the connection maps to
    # LOST. Scenarios can still override the exact percentage if needed.
    target_signal_pct = _percentage_param(event, "targetSignalQualityPct", default=12)
    runtime.signal_quality_pct = min(runtime.signal_quality_pct, target_signal_pct)
    runtime.connection_status = _connection_status_for_signal(runtime.signal_quality_pct)


def _apply_recover_signal(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # Forced recovery should be visible in the same packet as the event.
    target_signal_pct = _percentage_param(event, "targetSignalQualityPct", default=95)
    target_satellites = int(
        _number_param(
            event,
            "targetGpsSatellites",
            default=14,
            minimum=0,
            maximum=32,
        )
    )
    runtime.signal_quality_pct = max(runtime.signal_quality_pct, target_signal_pct)
    runtime.connection_status = _connection_status_for_signal(runtime.signal_quality_pct)
    runtime.gps_satellites = max(runtime.gps_satellites, target_satellites)


def _apply_high_temperature(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # Temperature events should create a visible alert condition without being
    # immediately smoothed back down by physics. Because this runs after physics,
    # the packet for this tick will show the forced value.
    target_temperature_c = _number_param(
        event,
        "targetTemperatureC",
        default=86,
        minimum=-40,
        maximum=140,
    )
    runtime.temperature_c = max(runtime.temperature_c, target_temperature_c)


def _apply_gps_weak(runtime: DroneRuntime, event: ForcedEvent) -> None:
    # TelemetryBuilder derives gpsFixType from this satellite count:
    # - 7+  -> THREE_D
    # - 4-6 -> TWO_D
    # - 0-3 -> NO_FIX
    #
    # The default 3 therefore guarantees NO_FIX during the active window.
    target_satellites = int(
        _number_param(
            event,
            "targetGpsSatellites",
            default=3,
            minimum=0,
            maximum=32,
        )
    )
    runtime.gps_satellites = min(runtime.gps_satellites, target_satellites)


def _apply_geofence_breach(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    event: ForcedEvent,
    *,
    dt_sec: float,
    area: SimulationArea,
) -> None:
    # This is a scenario aid, not navigation logic.
    if runtime.flight_mode == "LANDED" or not runtime.armed:
        return

    target_lat = _number_param(
        event,
        "targetLat",
        default=_default_breach_target_lat(area),
        minimum=-90,
        maximum=90,
    )
    target_lon = _number_param(
        event,
        "targetLon",
        default=area.center_lon,
        minimum=-180,
        maximum=180,
    )

    separation_m = distance_m(runtime.lat, runtime.lon, target_lat, target_lon)
    if separation_m <= 0.5:
        return

    heading_to_target = bearing_deg(runtime.lat, runtime.lon, target_lat, target_lon)
    runtime.target_heading_deg = heading_to_target

    # Move fast enough to breach on schedule, but avoid teleport-looking jumps.
    remaining_ticks = _remaining_event_ticks(event, runtime.time_sec, dt_sec)
    required_step_m = separation_m / remaining_ticks
    profile_step_m = max(profile.limits.max_speed_mps * dt_sec, profile.limits.cruise_speed_mps * dt_sec)
    max_step_m = _number_param(event, "maxStepM", default=70, minimum=1, maximum=250)
    step_m = min(separation_m, max(required_step_m, profile_step_m), max_step_m)

    runtime.lat, runtime.lon = move_position(
        runtime.lat,
        runtime.lon,
        heading_to_target,
        step_m,
    )

    # Keep telemetry speed believable for the drone type even though the forced
    # position nudge may be slightly stronger than normal physics.
    runtime.speed_mps = min(profile.limits.max_speed_mps, max(runtime.speed_mps, profile.limits.cruise_speed_mps))
    runtime.target_speed_mps = runtime.speed_mps


def _remaining_event_ticks(event: ForcedEvent, current_time_sec: float, dt_sec: float) -> float:
    # Estimate how many ticks remain in the active event. For events without a
    # duration, use one tick. This helper prevents division by zero near the end
    # of a duration window.
    if event.duration_sec is None:
        return 1

    event_end_sec = event.at_second + event.duration_sec
    remaining_sec = max(dt_sec, event_end_sec - current_time_sec)
    return max(1, remaining_sec / dt_sec)


def _default_breach_target_lat(area: SimulationArea) -> float:
    # If a scenario does not provide a target, choose a point north of the soft
    # simulation boundary.
    target_lat, _target_lon = move_position(
        area.center_lat,
        area.center_lon,
        0,
        area.max_radius_m * 1.15,
    )
    return target_lat


def _connection_status_for_signal(signal_quality_pct: float) -> str:
    # Mirror the connection mapping used by physics after signal changes. This
    # is needed because forced events run after physics and must update the
    # already-computed connection status.
    if signal_quality_pct >= 60:
        return "ONLINE"
    if signal_quality_pct >= 25:
        return "DEGRADED"
    return "LOST"


def _percentage_param(event: ForcedEvent, name: str, *, default: float) -> float:
    return _number_param(event, name, default=default, minimum=0, maximum=100)


def _number_param(
    event: ForcedEvent,
    name: str,
    *,
    default: float,
    minimum: float,
    maximum: float,
) -> float:
    # Read a numeric parameter from the flexible `ForcedEvent.parameters` dict.
    # Missing values use a sensible event-specific default. Invalid values fail
    # loudly so a broken scenario is caught during simulator testing.
    raw_value = event.parameters.get(name, default)

    if isinstance(raw_value, bool) or not isinstance(raw_value, (int, float)):
        raise ForcedEventError(f"{event.event_type}.{name} must be a number")

    value = float(raw_value)
    if value < minimum or value > maximum:
        raise ForcedEventError(
            f"{event.event_type}.{name} must be between {minimum:g} and {maximum:g}"
        )

    return value
