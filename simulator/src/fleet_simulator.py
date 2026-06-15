# Multi-drone runtime: one scenario tick in, one telemetry packet per drone out.

from __future__ import annotations

from dataclasses import dataclass
from random import Random

from action_selector import action_timer_expired, choose_next_actions
from battery_safety import apply_battery_safety_targets
from drone_simulator import DroneSimulator, create_drone_simulators
from forced_events import apply_forced_events
from geo import bearing_deg, distance_m, normalize_heading
from models import DroneTypeProfile, ScenarioConfig, TelemetryPacket
from physics import (
    apply_motion_physics_tick,
    update_connection_status,
    update_gps,
    update_signal_quality,
)
from telemetry_builder import build_telemetry_packet


@dataclass(slots=True)
class FleetTickResult:
    time_sec: float
    packets: list[TelemetryPacket]


@dataclass(slots=True)
class MultiDroneSimulator:
    scenario: ScenarioConfig
    drones: list[DroneSimulator]

    fleet_rng: Random

    # Independent RNG streams keep one drone's action timing from affecting another.
    rng_by_drone_id: dict[str, Random]

    @classmethod
    def from_scenario(
        cls,
        scenario: ScenarioConfig,
        profiles_by_id: dict[str, DroneTypeProfile],
    ) -> "MultiDroneSimulator":
        drones = create_drone_simulators(scenario, profiles_by_id)
        fleet_rng = Random(scenario.random_seed)
        rng_by_drone_id = {
            simulator.runtime.drone_id: Random(simulator.runtime.random_seed)
            for simulator in drones
        }
        return cls(
            scenario=scenario,
            drones=drones,
            fleet_rng=fleet_rng,
            rng_by_drone_id=rng_by_drone_id,
        )

    def tick(
        self,
        *,
        dt_sec: float,
        timestamp: str,
    ) -> FleetTickResult:
        # One shared timestamp keeps backend fleet snapshots easy to compare.
        for simulator in self.drones:
            runtime = simulator.runtime
            emergency_active = apply_battery_safety_targets(
                runtime,
                simulator.profile,
                self.scenario.area,
            )
            if not emergency_active and action_timer_expired(runtime):
                choose_next_actions(
                    runtime,
                    simulator.profile,
                    self.rng_by_drone_id[runtime.drone_id],
                    area=self.scenario.area,
                )

        apply_soft_separation(self.drones)

        packets: list[TelemetryPacket] = []
        for simulator in self.drones:
            runtime = simulator.runtime
            apply_motion_physics_tick(runtime, simulator.profile, dt_sec=dt_sec)
            apply_battery_safety_targets(runtime, simulator.profile, self.scenario.area)

            # Forced signal events must affect GPS/status in the same packet.
            applied_event_types = apply_forced_events(
                runtime,
                simulator.profile,
                self.scenario.forced_events_by_drone.get(runtime.drone_id, []),
                dt_sec=dt_sec,
                area=self.scenario.area,
            )
            apply_battery_safety_targets(runtime, simulator.profile, self.scenario.area)

            signal_forced = any(
                event_type in {"LOW_SIGNAL", "SIGNAL_LOSS", "RECOVER_SIGNAL"}
                for event_type in applied_event_types
            )
            gps_forced = any(
                event_type in {"GPS_WEAK", "RECOVER_SIGNAL"}
                for event_type in applied_event_types
            )

            # Preserve forced signal first, then derive GPS and connection state.
            update_signal_quality(runtime, apply_variation=not signal_forced, dt_sec=dt_sec)
            if not gps_forced:
                update_gps(runtime)
            update_connection_status(runtime)

            packets.append(build_telemetry_packet(runtime, timestamp=timestamp))

        # Scenarios always contain at least one drone.
        return FleetTickResult(time_sec=self.drones[0].runtime.time_sec, packets=packets)


def apply_soft_separation(
    drones: list[DroneSimulator],
    *,
    min_separation_m: float = 80,
) -> None:
    # This is only visual spacing for simulated traffic, not collision avoidance.
    active_drones = [
        simulator
        for simulator in drones
        if simulator.runtime.armed and simulator.runtime.flight_mode == "MISSION"
    ]

    for index, left in enumerate(active_drones):
        for right in active_drones[index + 1 :]:
            left_runtime = left.runtime
            right_runtime = right.runtime
            separation = distance_m(
                left_runtime.lat,
                left_runtime.lon,
                right_runtime.lat,
                right_runtime.lon,
            )

            if separation >= min_separation_m:
                continue

            if separation <= 0.5:
                # Identical positions have no bearing, so split them left/right.
                left_runtime.target_heading_deg = normalize_heading(left_runtime.heading_deg - 90)
                right_runtime.target_heading_deg = normalize_heading(left_runtime.heading_deg + 90)
                continue

            left_runtime.target_heading_deg = bearing_deg(
                right_runtime.lat,
                right_runtime.lon,
                left_runtime.lat,
                left_runtime.lon,
            )

            right_runtime.target_heading_deg = bearing_deg(
                left_runtime.lat,
                left_runtime.lon,
                right_runtime.lat,
                right_runtime.lon,
            )
