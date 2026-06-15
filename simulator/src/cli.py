from __future__ import annotations

import argparse
from collections.abc import Callable
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import json
import math
import sys
import time

from drone_simulator import (
    RuntimeInitializationError,
    format_runtime_summary,
    format_tick_summary,
)
from fleet_simulator import MultiDroneSimulator
from forced_events import ForcedEventError
from offline_log import OfflineTelemetryLog
from profile_loader import (
    ProfileValidationError,
    ensure_scenario_profiles_resolve,
    load_drone_type_profiles,
    resolve_random_scenario_profiles,
)
from scenario_loader import load_scenario
from telemetry_builder import build_telemetry_packet, utc_timestamp_ms
from telemetry_sender import TelemetrySender
from validation import ScenarioValidationError


def build_parser() -> argparse.ArgumentParser:
    """Create the simulator argument parser.

    Tests can call this directly without starting the simulator loop.
    """
    parser = argparse.ArgumentParser(
        prog="uav-simulator",
        description="Generate simulated UAV telemetry for development.",
    )
    parser.add_argument(
        "--scenario",
        required=True,
        help="Path to the scenario JSON file.",
    )
    parser.add_argument(
        "--backend-url",
        default=None,
        help="Override the backend base URL from the scenario file.",
    )
    parser.add_argument(
        "--duration-sec",
        type=int,
        default=None,
        help="Stop automatically after this many seconds.",
    )
    parser.add_argument(
        "--forever",
        action="store_true",
        # Without a duration or --forever, the command prints one snapshot.
        help="Run continuously until Ctrl+C is pressed.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Run without sending telemetry to the backend.",
    )
    parser.add_argument(
        "--offline-log",
        default=None,
        help="Optional JSONL output path for generated telemetry.",
    )
    parser.add_argument(
        "--seed",
        type=int,
        default=None,
        help="Override the scenario random seed.",
    )
    parser.add_argument(
        "--rate",
        type=int,
        default=None,
        help="Override the update interval in milliseconds.",
    )
    parser.add_argument(
        "--randomize-drone-types",
        action="store_true",
        help="Choose each drone type randomly from contracts/samples/drone-types.json.",
    )
    parser.add_argument(
        "--run-id",
        default=None,
        help="Suffix mission IDs with this run identifier.",
    )
    parser.add_argument(
        "--reuse-mission-ids",
        action="store_true",
        help="Send the mission IDs exactly as written in the scenario file.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    """Parse CLI arguments and run the simulator."""
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.forever and args.duration_sec is not None:
        # A run should have exactly one stopping rule.
        print("Runtime error: use either --duration-sec or --forever, not both", file=sys.stderr)
        return 2

    try:
        scenario = load_scenario(
            args.scenario,
            backend_url_override=args.backend_url,
            seed_override=args.seed,
            rate_override_ms=args.rate,
        )
    except ScenarioValidationError as exc:
        print(f"Scenario error: {exc}", file=sys.stderr)
        return 2

    try:
        profiles_by_id = load_drone_type_profiles()
        resolve_random_scenario_profiles(
            scenario,
            profiles_by_id,
            force_random=args.randomize_drone_types,
        )
        ensure_scenario_profiles_resolve(scenario, profiles_by_id)
    except ProfileValidationError as exc:
        print(f"Profile error: {exc}", file=sys.stderr)
        return 2

    try:
        run_id = _resolve_run_id(
            explicit_run_id=args.run_id,
            reuse_mission_ids=args.reuse_mission_ids,
            dry_run=args.dry_run,
        )
    except ValueError as exc:
        print(f"Runtime error: {exc}", file=sys.stderr)
        return 2
    if run_id is not None:
        _suffix_scenario_mission_ids(scenario, run_id)

    try:
        fleet_simulator = MultiDroneSimulator.from_scenario(scenario, profiles_by_id)
    except RuntimeInitializationError as exc:
        # Runtime initialization errors mean the scenario and profile files were
        # valid separately, but their combination produced an impossible start
        # state for a simulated drone.
        print(f"Runtime error: {exc}", file=sys.stderr)
        return 2

    # Print a small run summary before emitting telemetry.
    print("Simulator CLI started")
    print(f"scenario={args.scenario}")
    print(f"dryRun={str(args.dry_run).lower()}")

    print(f"Loaded scenario: {scenario.mode}")
    print(f"drones={len(scenario.drones)}")
    print(f"seed={scenario.random_seed}")
    print(f"backendUrl={scenario.backend_url}")
    print(f"updateIntervalMs={scenario.update_interval_ms}")
    if run_id is not None:
        print(f"runId={run_id}")
    print(f"Loaded drone type profiles: {len(profiles_by_id)}")
    print("All scenario drones resolved to profiles")

    # Print one compact resolution line per drone.
    for drone in scenario.drones:
        profile = profiles_by_id[drone.type_profile_id]
        print(f"Resolved {drone.drone_id} -> {profile.id}")

    for simulator in fleet_simulator.drones:
        for line in format_runtime_summary(simulator.runtime):
            print(line)

    if args.duration_sec is not None or args.forever:
        if args.duration_sec is not None and args.duration_sec <= 0:
            print("Runtime error: durationSec must be greater than 0", file=sys.stderr)
            return 2
        try:
            _run_fleet_loop(
                fleet_simulator,
                duration_sec=args.duration_sec,
                run_forever=args.forever,
                update_interval_ms=scenario.update_interval_ms,
                offline_log_path=args.offline_log,
                dry_run=args.dry_run,
                backend_url=scenario.backend_url,
                run_id=run_id,
            )
        except ForcedEventError as exc:
            # Forced event problems mean the scenario loaded correctly, but an
            # event-specific value was invalid. Keep the message concise because
            # scenario authors need to know exactly which forced event to fix.
            print(f"Forced event error: {exc}", file=sys.stderr)
            return 2
    else:
        # Without a duration, print one snapshot packet per drone and exit.
        for simulator in fleet_simulator.drones:
            telemetry_packet = build_telemetry_packet(simulator.runtime)
            print("Telemetry packet:")
            print(json.dumps(telemetry_packet.to_contract_dict(), indent=2))

    if args.duration_sec is not None:
        print(f"durationSec={args.duration_sec}")
    if args.forever:
        print("forever=true")

    return 0


def _run_fleet_loop(
    fleet_simulator: MultiDroneSimulator,
    *,
    duration_sec: int | None,
    run_forever: bool,
    update_interval_ms: int,
    offline_log_path: str | None,
    dry_run: bool,
    backend_url: str,
    run_id: str | None = None,
    sleep_func: Callable[[float], None] = time.sleep,
) -> None:
    # Finite runs still advance simulated time quickly without sleeping in real
    # time. That keeps automated tests, stress checks, and repeatable log
    # generation fast.
    #
    # Forever mode is different: it sleeps between ticks using the same interval
    # as the scenario. That turns the simulator into a live local telemetry
    # stream that the user can stop with Ctrl+C.
    dt_sec = update_interval_ms / 1000
    if run_forever:
        tick_count = None
    else:
        assert duration_sec is not None
        tick_count = math.ceil(duration_sec / dt_sec)
    real_time_sleep_sec = dt_sec if run_forever else None

    # Movement is repeatable from the seed; timestamps use wall-clock UTC.
    loop_started_at = datetime.now(timezone.utc)
    telemetry_sender = None if dry_run else TelemetrySender(backend_url)
    lifecycle = None
    if telemetry_sender is not None:
        _register_simulator_geofences(fleet_simulator, telemetry_sender)
        _register_simulator_drones(fleet_simulator, telemetry_sender)
        lifecycle = _start_backend_run(
            fleet_simulator,
            telemetry_sender,
            run_id=run_id,
        )

    live_label = " live" if run_forever else ""
    if len(fleet_simulator.drones) == 1:
        loop_label = f"Single-drone dry-run{live_label} loop:" if dry_run else f"Single-drone backend{live_label} loop:"
    else:
        loop_label = f"Fleet dry-run{live_label} loop:" if dry_run else f"Fleet backend{live_label} loop:"

    print(loop_label)
    print(f"drones={len(fleet_simulator.drones)}")
    print("ticks=forever" if tick_count is None else f"ticks={tick_count}")
    print(f"dtSec={dt_sec:g}")
    if run_forever:
        print("stopWith=Ctrl+C")

    stopped_by_user = False
    try:
        if offline_log_path is None:
            try:
                _run_fleet_ticks(
                    fleet_simulator,
                    tick_count=tick_count,
                    dt_sec=dt_sec,
                    loop_started_at=loop_started_at,
                    offline_log=None,
                    telemetry_sender=telemetry_sender,
                    real_time_sleep_sec=real_time_sleep_sec,
                    sleep_func=sleep_func,
                )
            except KeyboardInterrupt:
                stopped_by_user = True
        else:
            with OfflineTelemetryLog(offline_log_path) as offline_log:
                try:
                    _run_fleet_ticks(
                        fleet_simulator,
                        tick_count=tick_count,
                        dt_sec=dt_sec,
                        loop_started_at=loop_started_at,
                        offline_log=offline_log,
                        telemetry_sender=telemetry_sender,
                        real_time_sleep_sec=real_time_sleep_sec,
                        sleep_func=sleep_func,
                    )
                except KeyboardInterrupt:
                    stopped_by_user = True
                print(f"offlineLog={offline_log.path}")
                print(f"offlinePacketsWritten={offline_log.packets_written}")
    except BaseException:
        if lifecycle is not None and telemetry_sender is not None:
            _finalize_backend_run(
                lifecycle,
                telemetry_sender,
                outcome="fail",
                reason="Simulator run failed unexpectedly",
            )
        raise

    if stopped_by_user:
        # Keep Ctrl+C graceful after closing logs and finalizing the backend run.
        print("stoppedByUser=true")

    if lifecycle is not None and telemetry_sender is not None:
        if stopped_by_user:
            _finalize_backend_run(
                lifecycle,
                telemetry_sender,
                outcome="abort",
                reason="Simulator run interrupted by user",
            )
        elif tick_count is not None:
            _finalize_backend_run(
                lifecycle,
                telemetry_sender,
                outcome="complete",
                reason="Simulator run completed normally",
            )

    if telemetry_sender is not None:
        print(f"packetsSent={telemetry_sender.stats.packets_sent}")
        print(f"sendFailures={telemetry_sender.stats.send_failures}")
        if telemetry_sender.stats.last_error is not None:
            print(f"lastSendError={telemetry_sender.stats.last_error}")


@dataclass(slots=True)
class BackendRunLifecycle:
    kind: str
    run_id: str


def _start_backend_run(
    fleet_simulator: MultiDroneSimulator,
    telemetry_sender: TelemetrySender,
    *,
    run_id: str | None,
) -> BackendRunLifecycle | None:
    if len(fleet_simulator.drones) == 1:
        runtime = fleet_simulator.drones[0].runtime
        result = telemetry_sender.start_mission(
            mission_id=runtime.mission_id,
            drone_id=runtime.drone_id,
            name=runtime.mission_id,
            scenario_name=fleet_simulator.scenario.mode,
        )
        if result.success:
            return BackendRunLifecycle(kind="mission", run_id=runtime.mission_id)

        _print_lifecycle_warning("mission start failed", result)
        return None

    fleet_mission_id = _fleet_mission_id(fleet_simulator.scenario.mode, run_id)
    result = telemetry_sender.start_fleet_mission(
        fleet_mission_id=fleet_mission_id,
        name=fleet_mission_id,
        drones=[
            {
                "missionId": simulator.runtime.mission_id,
                "droneId": simulator.runtime.drone_id,
                "scenarioName": fleet_simulator.scenario.mode,
            }
            for simulator in fleet_simulator.drones
        ],
    )

    if result.success:
        print(f"fleetMissionId={fleet_mission_id}")
        return BackendRunLifecycle(kind="fleet", run_id=fleet_mission_id)

    _print_lifecycle_warning("fleet mission start failed", result)
    return None


def _finalize_backend_run(
    lifecycle: BackendRunLifecycle,
    telemetry_sender: TelemetrySender,
    *,
    outcome: str,
    reason: str,
) -> None:
    if lifecycle.kind == "fleet":
        method = {
            "complete": telemetry_sender.complete_fleet_mission,
            "abort": telemetry_sender.abort_fleet_mission,
            "fail": telemetry_sender.fail_fleet_mission,
        }[outcome]
    else:
        method = {
            "complete": telemetry_sender.complete_mission,
            "abort": telemetry_sender.abort_mission,
            "fail": telemetry_sender.fail_mission,
        }[outcome]

    result = method(lifecycle.run_id, reason)
    if result.success:
        print(f"{lifecycle.kind}Finalized={outcome}")
        return

    _print_lifecycle_warning(f"{lifecycle.kind} finalization failed", result)


def _print_lifecycle_warning(label: str, result) -> None:
    print(f"{label}: backend unavailable")
    if result.error is not None:
        print(f"lifecycleError={result.error}")


def _fleet_mission_id(scenario_mode: str, run_id: str | None) -> str:
    suffix = run_id or datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    scenario_name = _clean_run_id(scenario_mode.lower())
    return f"fleet-{scenario_name}-{suffix}"


def _register_simulator_drones(
    fleet_simulator: MultiDroneSimulator,
    telemetry_sender: TelemetrySender,
) -> None:
    # Register type metadata before telemetry starts. Telemetry packets still
    # keep the strict backend contract, but the backend no longer has to guess
    # each drone type when simulator scenarios randomize profiles.
    warning_printed = False
    for simulator in fleet_simulator.drones:
        runtime = simulator.runtime
        result = telemetry_sender.register_drone(
            drone_id=runtime.drone_id,
            callsign=runtime.callsign,
            type_code=runtime.type_profile_id,
            model=runtime.platform_type,
        )
        if not result.success and not warning_printed:
            print("drone registration failed: backend unavailable")
            print("continuing telemetry stream")
            warning_printed = True


def _register_simulator_geofences(
    fleet_simulator: MultiDroneSimulator,
    telemetry_sender: TelemetrySender,
) -> None:
    warning_printed = False
    for geofence in fleet_simulator.scenario.geofences:
        result = telemetry_sender.register_geofence(geofence)
        if not result.success and not warning_printed:
            print("geofence registration failed: backend unavailable")
            print("continuing telemetry stream")
            warning_printed = True


def _resolve_run_id(
    *,
    explicit_run_id: str | None,
    reuse_mission_ids: bool,
    dry_run: bool,
) -> str | None:
    # Backend runs should not append telemetry to an old mission just because a
    # scenario file uses stable IDs like mission-alert-001. By default,
    # only non-dry-run backend streams get a generated suffix. Dry runs keep
    # stable IDs unless the user explicitly provides --run-id.
    if reuse_mission_ids:
        return None

    if explicit_run_id is not None:
        cleaned = _clean_run_id(explicit_run_id)
        if not cleaned:
            raise ValueError("run id must contain at least one letter or number")
        return cleaned

    if dry_run:
        return None

    return datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def _suffix_scenario_mission_ids(scenario, run_id: str) -> None:
    for drone in scenario.drones:
        drone.mission_id = f"{drone.mission_id}-{run_id}"


def _clean_run_id(value: str) -> str:
    # Keep mission IDs URL-friendly and readable in the frontend history page.
    cleaned = []
    for char in value.strip():
        if char.isalnum() or char in {"-", "_"}:
            cleaned.append(char)
        elif char.isspace():
            cleaned.append("-")
    return "".join(cleaned)


def _run_fleet_ticks(
    fleet_simulator: MultiDroneSimulator,
    *,
    tick_count: int | None,
    dt_sec: float,
    loop_started_at: datetime,
    offline_log: OfflineTelemetryLog | None,
    telemetry_sender: TelemetrySender | None,
    real_time_sleep_sec: float | None = None,
    sleep_func: Callable[[float], None] = time.sleep,
) -> None:
    # Shared tick body for dry-run, backend-send, and offline-log modes. Keeping
    # it in one function avoids one-drone and multi-drone loops drifting apart.
    #
    # `tick_count=None` means live mode. The loop keeps producing ticks until
    # Ctrl+C raises KeyboardInterrupt. Tests can inject a custom `sleep_func`
    # so they can verify live-loop behavior without actually waiting forever.
    send_warning_printed = False
    index = 0

    while tick_count is None or index < tick_count:
        # Generate a simulated timestamp for each packet. Finite runs advance
        # these timestamps quickly without sleeping; live forever runs sleep
        # after each tick so the stream follows the scenario interval.
        packet_timestamp = utc_timestamp_ms(loop_started_at + timedelta(seconds=(index + 1) * dt_sec))
        tick_result = fleet_simulator.tick(dt_sec=dt_sec, timestamp=packet_timestamp)

        for simulator, telemetry_packet in zip(fleet_simulator.drones, tick_result.packets):
            print(format_tick_summary(simulator.runtime))
            print("telemetry=" + json.dumps(telemetry_packet.to_contract_dict(), separators=(",", ":")))

            if offline_log is not None:
                offline_log.write_packet(telemetry_packet)

            if telemetry_sender is not None:
                result = telemetry_sender.send_packet(telemetry_packet)
                if not result.success and not send_warning_printed:
                    # Print only once. A missing backend should not bury the
                    # useful simulator output under identical connection errors.
                    print("send failed: backend unavailable")
                    print("continuing simulation")
                    send_warning_printed = True

        index += 1

        if real_time_sleep_sec is not None:
            # Only forever mode sleeps. Fixed-duration runs intentionally stay
            # fast so the test suite and stress scenarios finish quickly.
            sleep_func(real_time_sleep_sec)
