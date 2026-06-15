# Physics updates move a runtime toward its selected targets for one tick.

from __future__ import annotations

import math

from geo import move_position, normalize_heading, shortest_angle_diff
from models import DroneRuntime, DroneTypeProfile


def apply_physics_tick(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # Standalone tick: motion first, then link/GPS state.
    _require_positive_dt(dt_sec)

    apply_motion_physics_tick(runtime, profile, dt_sec=dt_sec)
    update_signal_quality(runtime, dt_sec=dt_sec)
    update_gps(runtime)
    update_connection_status(runtime)


def apply_motion_physics_tick(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # The fleet loop inserts forced events after this phase, then derives GPS
    # and connection state from the final signal value.
    _require_positive_dt(dt_sec)

    if runtime.flight_mode == "LANDED" or not runtime.armed:
        _freeze_landed_motion(runtime)
        update_battery(runtime, profile, dt_sec=dt_sec)
        update_temperature(runtime, dt_sec=dt_sec)
        runtime.time_sec += dt_sec
        return

    update_heading(runtime, profile, dt_sec=dt_sec)
    update_altitude(runtime, profile, dt_sec=dt_sec)
    update_speed(runtime, profile, dt_sec=dt_sec)
    update_position(runtime, dt_sec=dt_sec)
    update_battery(runtime, profile, dt_sec=dt_sec)
    update_temperature(runtime, dt_sec=dt_sec)
    runtime.time_sec += dt_sec


def update_heading(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # Turn smoothly toward `target_heading_deg` without exceeding the profile's
    # maximum turn rate. This prevents impossible heading jumps like 70 -> 220
    # in one second for fixed-wing aircraft.
    _require_positive_dt(dt_sec)

    if runtime.flight_mode == "LANDED" or not runtime.armed:
        runtime.target_heading_deg = runtime.heading_deg
        return

    if runtime.movement_action == "LOITER_CIRCLE":
        # LOITER_CIRCLE is a continuous orbit-like action, not a one-time turn
        # toward a fixed heading. The action selector stores the initial turn
        # direction in target_heading_deg; physics keeps rotating in that
        # direction every tick.
        diff = shortest_angle_diff(runtime.heading_deg, runtime.target_heading_deg)
        direction = -1 if diff < 0 else 1
        loiter_step = _loiter_turn_rate_deg_per_sec(profile) * dt_sec
        runtime.heading_deg = normalize_heading(runtime.heading_deg + direction * loiter_step)
        runtime.target_heading_deg = normalize_heading(runtime.heading_deg + direction * 45)
        return

    diff = shortest_angle_diff(runtime.heading_deg, runtime.target_heading_deg)
    max_step = profile.limits.max_turn_rate_deg_per_sec * dt_sec
    step = clamp(diff, -max_step, max_step)
    runtime.heading_deg = normalize_heading(runtime.heading_deg + step)


def update_speed(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # Speed changes are limited by acceleration. The target can jump instantly,
    # but the runtime speed moves gradually.
    _require_positive_dt(dt_sec)

    min_speed = _min_allowed_speed(runtime, profile)
    max_speed = profile.limits.max_speed_mps
    target_speed = clamp(runtime.target_speed_mps, min_speed, max_speed)

    max_step = profile.limits.max_acceleration_mps2 * dt_sec
    diff = target_speed - runtime.speed_mps
    runtime.speed_mps = clamp(runtime.speed_mps + clamp(diff, -max_step, max_step), min_speed, max_speed)


def update_altitude(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # Altitude changes are represented through vertical speed. Positive means
    # climb, negative means descent. The runtime altitude is clamped to the
    # profile's normal mission envelope.
    _require_positive_dt(dt_sec)

    limits = profile.limits
    min_altitude = 0 if runtime.flight_mode in {"LANDING", "LANDED"} else limits.min_altitude_m
    target_altitude = clamp(runtime.target_altitude_m, min_altitude, limits.max_altitude_m)
    diff = target_altitude - runtime.altitude_m

    if diff > 0:
        runtime.vertical_speed_mps = min(limits.max_climb_rate_mps, diff / dt_sec)
    elif diff < 0:
        runtime.vertical_speed_mps = max(-limits.max_descent_rate_mps, diff / dt_sec)
    else:
        runtime.vertical_speed_mps = 0

    runtime.altitude_m = clamp(
        runtime.altitude_m + runtime.vertical_speed_mps * dt_sec,
        min_altitude,
        limits.max_altitude_m,
    )


def update_position(runtime: DroneRuntime, *, dt_sec: float) -> None:
    # Convert speed over time into meters, then move the lat/lon position using
    # the heading convention from `geo.py`.
    _require_positive_dt(dt_sec)

    if runtime.flight_mode == "LANDED" or not runtime.armed:
        _freeze_landed_motion(runtime)
        return

    distance_meters = runtime.speed_mps * dt_sec
    runtime.lat, runtime.lon = move_position(
        runtime.lat,
        runtime.lon,
        runtime.heading_deg,
        distance_meters,
    )


def update_battery(
    runtime: DroneRuntime,
    profile: DroneTypeProfile,
    *,
    dt_sec: float,
) -> None:
    # Simplified battery model from the profile:
    #
    #   base drain + speed drain + climb drain, multiplied by payload factor
    #
    # Descent does not use climbDrainFactor because climbing is the expensive
    # case. Battery never goes below 0.
    _require_positive_dt(dt_sec)

    if runtime.flight_mode == "LANDED" and not runtime.armed:
        runtime.battery_pct = clamp(runtime.battery_pct, 0, 100)
        return

    battery_model = profile.battery_model
    positive_vertical_speed = max(runtime.vertical_speed_mps, 0)
    drain_per_sec = (
        battery_model.base_drain_pct_per_sec
        + battery_model.speed_drain_factor * runtime.speed_mps
        + battery_model.climb_drain_factor * positive_vertical_speed
    )
    drain_per_sec *= battery_model.payload_drain_factor
    runtime.battery_pct = clamp(runtime.battery_pct - drain_per_sec * dt_sec, 0, 100)


def update_signal_and_connection(
    runtime: DroneRuntime,
    *,
    apply_variation: bool = True,
    dt_sec: float = 1.0,
) -> None:
    # Backward-compatible helper for tests and one-off callers. The fleet loop
    # uses the split helpers below so its final order is signal -> GPS ->
    # connection status after forced events.
    update_signal_quality(runtime, apply_variation=apply_variation, dt_sec=dt_sec)
    update_connection_status(runtime)


def update_signal_quality(
    runtime: DroneRuntime,
    *,
    apply_variation: bool = True,
    dt_sec: float = 1.0,
) -> None:
    # The baseline signal should move a little even without forced events;
    # otherwise local runs look frozen at exactly 95%. The variation is deterministic
    # from runtime time + drone seed, so repeatable-seed tests remain stable.
    _require_positive_dt(dt_sec)

    if not apply_variation:
        runtime.signal_quality_pct = clamp(runtime.signal_quality_pct, 0, 100)
        return

    natural_signal = _natural_signal_quality_pct(runtime)

    if runtime.signal_quality_pct < natural_signal:
        # Recover from a degraded/lost link gradually unless a forced recovery
        # event explicitly restores the signal after physics. This makes signal
        # charts believable and prevents one bad tick from snapping back to 95.
        runtime.signal_quality_pct = min(natural_signal, runtime.signal_quality_pct + 2.5 * dt_sec)
    else:
        runtime.signal_quality_pct = natural_signal

    runtime.signal_quality_pct = clamp(runtime.signal_quality_pct, 0, 100)

def update_connection_status(runtime: DroneRuntime) -> None:
    # Final mapping from signal quality to the backend/frontend connection enum.
    # Keep it separate so forced signal events can set signal first, GPS can
    # react to that signal, and then the connection status can be finalized.
    runtime.signal_quality_pct = clamp(runtime.signal_quality_pct, 0, 100)

    if runtime.signal_quality_pct >= 60:
        runtime.connection_status = "ONLINE"
    elif runtime.signal_quality_pct >= 25:
        runtime.connection_status = "DEGRADED"
    else:
        runtime.connection_status = "LOST"


def update_gps(runtime: DroneRuntime) -> None:
    # GPS quality follows signal quality, but high-signal flight still receives
    # a small deterministic satellite-count wobble. That gives frontend cards
    # and logs natural movement without introducing non-repeatable randomness.
    high_signal_variation = _deterministic_int(runtime, salt=17, minimum=-1, maximum=1)
    medium_signal_variation = _deterministic_int(runtime, salt=29, minimum=-1, maximum=1)

    if runtime.signal_quality_pct >= 80:
        runtime.gps_satellites = int(clamp(14 + high_signal_variation, 12, 15))
    elif runtime.signal_quality_pct >= 60:
        runtime.gps_satellites = int(clamp(10 + medium_signal_variation, 9, 11))
    elif runtime.signal_quality_pct >= 40:
        runtime.gps_satellites = int(clamp(7 + medium_signal_variation, 6, 8))
    elif runtime.signal_quality_pct >= 25:
        runtime.gps_satellites = int(clamp(5 + medium_signal_variation, 4, 6))
    else:
        runtime.gps_satellites = int(clamp(2 + medium_signal_variation, 0, 3))


def update_temperature(runtime: DroneRuntime, *, dt_sec: float) -> None:
    # Temperature trends toward a load-based target instead of jumping. The
    # target is:
    #
    #   ambient + speed heat + climb heat + motor-load heat
    #
    # Cooling is deliberately slower than heating and the value is clamped to
    # the ambient floor. That avoids unnatural drops below normal outdoor/idle
    # operating temperature while the drone is still flying.
    _require_positive_dt(dt_sec)

    ambient_c = 30.0
    max_temperature_c = 120.0
    positive_vertical_speed = max(runtime.vertical_speed_mps, 0)
    cruise_speed = max(runtime.speed_mps, 0.1)
    speed_heat = min(10.0, cruise_speed * 0.22)
    climb_heat = positive_vertical_speed * 1.1
    motor_load_heat = 2.0 if runtime.armed else 0.0
    if abs(runtime.vertical_speed_mps) > 0.1:
        motor_load_heat += 0.8

    target_temperature = ambient_c + speed_heat + climb_heat + motor_load_heat

    # Heat can rise faster under load than it cools after load decreases.
    heat_step = 1.2 * dt_sec
    cool_step = 0.35 * dt_sec
    diff = target_temperature - runtime.temperature_c
    max_step = heat_step if diff > 0 else cool_step
    runtime.temperature_c = clamp(
        runtime.temperature_c + clamp(diff, -max_step, max_step),
        ambient_c,
        max_temperature_c,
    )


def clamp(value: float, minimum: float, maximum: float) -> float:
    # Tiny helper used throughout physics. Keeping it here avoids repeating the
    # same min/max expression and makes intent obvious at call sites.
    if minimum > maximum:
        raise ValueError("minimum must be <= maximum")
    return max(minimum, min(value, maximum))


def _min_allowed_speed(runtime: DroneRuntime, profile: DroneTypeProfile) -> float:
    # Fixed-wing-style aircraft must keep moving during mission flight. Hover
    # capable platforms can use a profile min speed of 0. VTOL currently has
    # minSpeedMps=0, so vertical phases still work.
    if runtime.flight_mode == "MISSION":
        return mission_min_speed_mps(profile)
    return 0


def mission_min_speed_mps(profile: DroneTypeProfile) -> float:
    # VTOL profiles may advertise minSpeedMps=0 because they can hover during
    # takeoff and landing. In MISSION mode this simulator treats VTOL fixed-wing
    # profiles as forward-flight aircraft, so keep a practical cruise floor.
    if profile.platform_type == "VTOL_FIXED_WING" and profile.capabilities.fixed_wing_cruise:
        return max(
            profile.limits.min_speed_mps,
            min(profile.limits.cruise_speed_mps * 0.5, profile.limits.max_speed_mps),
        )
    return profile.limits.min_speed_mps


def _freeze_landed_motion(runtime: DroneRuntime) -> None:
    # A landed drone should continue reporting telemetry, but it should not keep
    # accepting heading/speed/position mutations from fleet spacing or old
    # targets. This keeps the map marker visually still on the ground.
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


def _loiter_turn_rate_deg_per_sec(profile: DroneTypeProfile) -> float:
    # Loiter should visibly circle, but it should not use the most aggressive
    # turn rate of a quad. Capping at 8 deg/s keeps circular motion readable
    # while still respecting slower fixed-wing and relay profile limits.
    return min(profile.limits.max_turn_rate_deg_per_sec, 8.0)


def _natural_signal_quality_pct(runtime: DroneRuntime) -> float:
    # Deterministic "noise" made from two sine waves. It creates values like
    # 95 -> 94 -> 96 -> 92 without touching Python's random module, so runs with
    # the same seed still produce the same packet sequence.
    phase = (runtime.random_seed % 360) / 57.2958
    primary_wave = math.sin(runtime.time_sec * 0.31 + phase) * 3.2
    secondary_wave = math.sin(runtime.time_sec * 0.73 + phase * 0.5) * 1.1
    return clamp(94.0 + primary_wave + secondary_wave, 88.0, 98.0)


def _deterministic_int(
    runtime: DroneRuntime,
    *,
    salt: int,
    minimum: int,
    maximum: int,
) -> int:
    # Convert a deterministic wave into a small integer bucket. This is useful
    # for GPS satellites where fractional noise would not make sense.
    if minimum > maximum:
        raise ValueError("minimum must be <= maximum")

    span = maximum - minimum + 1
    wave = math.sin(runtime.time_sec * 0.41 + runtime.random_seed * 0.001 + salt)
    bucket = int(abs(wave) * 1000) % span
    return minimum + bucket


def _require_positive_dt(dt_sec: float) -> None:
    # A zero or negative tick would break formulas such as diff / dt and would
    # make time move backward. Fail loudly so tests catch it immediately.
    if dt_sec <= 0:
        raise ValueError("dt_sec must be greater than 0")
