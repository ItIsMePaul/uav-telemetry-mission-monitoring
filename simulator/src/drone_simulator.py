# Single-drone runtime setup and ticking.

from __future__ import annotations

from dataclasses import dataclass
from hashlib import sha256
from random import Random

from action_selector import action_timer_expired, choose_next_actions
from battery_safety import apply_battery_safety_targets
from models import (
    DroneRuntime,
    DroneTypeProfile,
    ScenarioConfig,
    ScenarioDrone,
    SimulationArea,
    TelemetryPacket,
)
from physics import apply_physics_tick, mission_min_speed_mps
from telemetry_builder import build_telemetry_packet


class RuntimeInitializationError(ValueError):
    # The scenario and profile are valid on their own, but not as a pair.
    pass


@dataclass(slots=True)
class DroneSimulator:
    runtime: DroneRuntime
    profile: DroneTypeProfile

    @classmethod
    def from_scenario_drone(
        cls,
        scenario: ScenarioConfig,
        drone: ScenarioDrone,
        profile: DroneTypeProfile,
    ) -> "DroneSimulator":
        # Keep startup defaults in one place.
        _validate_start_state(drone, profile)

        runtime = DroneRuntime(
            mission_id=drone.mission_id,
            drone_id=drone.drone_id,
            callsign=drone.callsign,
            type_profile_id=drone.type_profile_id,
            platform_type=profile.platform_type,
            role_profile=profile.role_profile,
            payload_profile=profile.payload_profile,
            time_sec=0,
            lat=drone.start.lat,
            lon=drone.start.lon,
            altitude_m=drone.start.altitude_m,
            heading_deg=drone.start.heading_deg,
            target_heading_deg=drone.start.heading_deg,
            speed_mps=drone.start.speed_mps,
            target_speed_mps=drone.start.speed_mps,
            vertical_speed_mps=0,
            target_altitude_m=drone.start.altitude_m,
            battery_pct=drone.start.battery_pct,
            temperature_c=35,
            signal_quality_pct=95,
            gps_satellites=14,
            flight_mode="MISSION",
            connection_status="ONLINE",
            armed=True,
            movement_action="HOLD_HEADING",
            altitude_action="KEEP_ALTITUDE",
            speed_action="KEEP_SPEED",
            action_started_at_sec=0,
            action_duration_sec=0,
            random_seed=derive_drone_seed(scenario.random_seed, drone.drone_id),
        )

        return cls(runtime=runtime, profile=profile)

    def tick(
        self,
        rng: Random,
        *,
        area: SimulationArea,
        dt_sec: float,
        timestamp: str | None = None,
    ) -> TelemetryPacket:
        # The first tick picks an action immediately; later ticks reuse it until
        # its timer expires.
        emergency_active = apply_battery_safety_targets(self.runtime, self.profile, area)
        if not emergency_active and action_timer_expired(self.runtime):
            choose_next_actions(self.runtime, self.profile, rng, area=area)

        apply_physics_tick(self.runtime, self.profile, dt_sec=dt_sec)
        apply_battery_safety_targets(self.runtime, self.profile, area)
        return build_telemetry_packet(self.runtime, timestamp=timestamp)


def create_drone_simulators(
    scenario: ScenarioConfig,
    profiles_by_id: dict[str, DroneTypeProfile],
) -> list[DroneSimulator]:
    simulators: list[DroneSimulator] = []

    for drone in scenario.drones:
        profile = profiles_by_id[drone.type_profile_id]
        simulators.append(DroneSimulator.from_scenario_drone(scenario, drone, profile))

    return simulators


def derive_drone_seed(scenario_seed: int, drone_id: str) -> int:
    # Python's built-in hash() is intentionally randomized between processes, so
    # SHA-256 gives us the same per-drone seed every process:
    #
    #   same scenario seed + same drone ID -> same drone seed every process
    #
    # The scenario seed still controls the whole run, while the drone ID keeps
    # fleet members from making identical random choices.
    seed_material = f"{scenario_seed}:{drone_id}".encode("utf-8")
    digest = sha256(seed_material).hexdigest()

    # Use the first 8 hex chars to stay in a practical 32-bit range for random
    # number generators while still being stable and well distributed.
    return int(digest[:8], 16)


def format_runtime_summary(runtime: DroneRuntime) -> list[str]:
    return [
        f"Runtime created: {runtime.drone_id} {runtime.type_profile_id}",
        (
            f"lat={_fmt(runtime.lat)} "
            f"lon={_fmt(runtime.lon)} "
            f"alt={_fmt(runtime.altitude_m)} "
            f"speed={_fmt(runtime.speed_mps)} "
            f"heading={_fmt(runtime.heading_deg)} "
            f"battery={_fmt(runtime.battery_pct)}"
        ),
    ]


def format_tick_summary(runtime: DroneRuntime) -> str:
    # Compact tick output for dry runs and local troubleshooting.
    return (
        f"[{_fmt(runtime.time_sec)}s] "
        f"{runtime.drone_id} "
        f"type={runtime.type_profile_id} "
        f"action={runtime.movement_action}/{runtime.altitude_action}/{runtime.speed_action} "
        f"lat={runtime.lat:.6f} "
        f"lon={runtime.lon:.6f} "
        f"alt={runtime.altitude_m:.2f}m "
        f"targetAlt={runtime.target_altitude_m:.2f}m "
        f"spd={runtime.speed_mps:.2f}mps "
        f"targetSpd={runtime.target_speed_mps:.2f}mps "
        f"hdg={runtime.heading_deg:.2f} "
        f"bat={runtime.battery_pct:.2f}% "
        f"sig={runtime.signal_quality_pct:.1f}%"
    )


def _validate_start_state(drone: ScenarioDrone, profile: DroneTypeProfile) -> None:
    # Profile limits can only be checked after type resolution.
    start = drone.start
    limits = profile.limits

    if start.altitude_m < limits.min_altitude_m or start.altitude_m > limits.max_altitude_m:
        raise RuntimeInitializationError(
            f"{drone.drone_id} start.altitudeM must be between "
            f"{_fmt(limits.min_altitude_m)} and {_fmt(limits.max_altitude_m)} "
            f"for {profile.id}"
        )

    min_mission_speed_mps = mission_min_speed_mps(profile)
    if start.speed_mps < min_mission_speed_mps or start.speed_mps > limits.max_speed_mps:
        raise RuntimeInitializationError(
            f"{drone.drone_id} start.speedMps must be between "
            f"{_fmt(min_mission_speed_mps)} and {_fmt(limits.max_speed_mps)} "
            f"for {profile.id}"
        )


def _fmt(value: float | int) -> str:
    # `:g` keeps output compact: 100.0 becomes "100", while 49.8397 stays
    # readable.
    return f"{value:g}"
