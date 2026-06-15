from __future__ import annotations

from types import SimpleNamespace

import pytest

import cli
from cli import _run_fleet_loop, build_parser, main
from drone_simulator import format_tick_summary
from fleet_simulator import MultiDroneSimulator
from profile_loader import load_drone_type_profiles
from scenario_loader import load_scenario


def _single_drone_fleet() -> MultiDroneSimulator:
    scenario = load_scenario("scenarios/single_random.json")
    profiles = load_drone_type_profiles()
    return MultiDroneSimulator.from_scenario(scenario, profiles)


def _multi_drone_fleet() -> MultiDroneSimulator:
    scenario = load_scenario("scenarios/multi_drone_random.json")
    profiles = load_drone_type_profiles()
    return MultiDroneSimulator.from_scenario(scenario, profiles)


class _FakeTelemetrySender:
    instances: list["_FakeTelemetrySender"] = []
    raise_on_send = False
    fail_finalize = False

    def __init__(self, backend_url: str) -> None:
        self.backend_url = backend_url
        self.calls: list[tuple[str, object]] = []
        self.sent_mission_ids: list[str] = []
        self.stats = SimpleNamespace(
            packets_sent=0,
            send_failures=0,
            last_error=None,
        )
        self.__class__.instances.append(self)

    def register_drone(self, **kwargs):
        self.calls.append(("register_drone", kwargs["drone_id"]))
        return _success()

    def register_geofence(self, geofence):
        self.calls.append(("register_geofence", geofence.get("id")))
        return _success()

    def start_mission(self, **kwargs):
        self.calls.append(("start_mission", kwargs))
        return _success()

    def start_fleet_mission(self, **kwargs):
        self.calls.append(("start_fleet_mission", kwargs))
        return _success()

    def complete_mission(self, mission_id: str, reason: str | None = None):
        self.calls.append(("complete_mission", mission_id))
        return _success()

    def abort_mission(self, mission_id: str, reason: str | None = None):
        self.calls.append(("abort_mission", mission_id))
        return _success()

    def fail_mission(self, mission_id: str, reason: str | None = None):
        self.calls.append(("fail_mission", mission_id))
        return _failure() if self.fail_finalize else _success()

    def complete_fleet_mission(self, fleet_mission_id: str, reason: str | None = None):
        self.calls.append(("complete_fleet_mission", fleet_mission_id))
        return _success()

    def abort_fleet_mission(self, fleet_mission_id: str, reason: str | None = None):
        self.calls.append(("abort_fleet_mission", fleet_mission_id))
        return _success()

    def fail_fleet_mission(self, fleet_mission_id: str, reason: str | None = None):
        self.calls.append(("fail_fleet_mission", fleet_mission_id))
        return _failure() if self.fail_finalize else _success()

    def send_packet(self, packet):
        if self.raise_on_send:
            raise RuntimeError("send blew up")
        self.sent_mission_ids.append(packet.mission_id)
        self.stats.packets_sent += 1
        return _success()


def _success():
    return SimpleNamespace(success=True, status_code=200, error=None)


def _failure():
    return SimpleNamespace(success=False, status_code=500, error="HTTP 500")


@pytest.fixture()
def fake_sender(monkeypatch):
    _FakeTelemetrySender.instances = []
    _FakeTelemetrySender.raise_on_send = False
    _FakeTelemetrySender.fail_finalize = False
    monkeypatch.setattr(cli, "TelemetrySender", _FakeTelemetrySender)
    return _FakeTelemetrySender


def test_parser_accepts_forever_without_duration() -> None:
    parser = build_parser()

    args = parser.parse_args(
        [
            "--scenario",
            "scenarios/single_random.json",
            "--dry-run",
            "--forever",
        ]
    )

    assert args.forever is True
    assert args.duration_sec is None


def test_duration_and_forever_cannot_be_combined(capsys) -> None:
    exit_code = main(
        [
            "--scenario",
            "scenarios/single_random.json",
            "--dry-run",
            "--duration-sec",
            "1",
            "--forever",
        ]
    )

    captured = capsys.readouterr()

    assert exit_code == 2
    assert "use either --duration-sec or --forever" in captured.err


def test_forever_loop_stops_cleanly_on_keyboard_interrupt(capsys) -> None:
    fleet = _single_drone_fleet()
    sleep_calls: list[float] = []

    def stop_after_first_tick(seconds: float) -> None:
        # Replace real sleeping with one tick plus Ctrl+C.
        sleep_calls.append(seconds)
        raise KeyboardInterrupt

    _run_fleet_loop(
        fleet,
        duration_sec=None,
        run_forever=True,
        update_interval_ms=100,
        offline_log_path=None,
        dry_run=True,
        backend_url="http://localhost:3000",
        sleep_func=stop_after_first_tick,
    )

    captured = capsys.readouterr()

    assert sleep_calls == [0.1]
    assert "Single-drone dry-run live loop:" in captured.out
    assert "ticks=forever" in captured.out
    assert "stopWith=Ctrl+C" in captured.out
    assert "telemetry=" in captured.out
    assert "stoppedByUser=true" in captured.out


def test_tick_summary_includes_type_and_targets() -> None:
    fleet = _single_drone_fleet()
    runtime = fleet.drones[0].runtime
    runtime.time_sec = 30
    runtime.movement_action = "LOITER_CIRCLE"
    runtime.altitude_action = "DESCEND_TO_RANDOM_ALTITUDE"
    runtime.speed_action = "ACCELERATE"
    runtime.altitude_m = 110.3
    runtime.target_altitude_m = 108.23
    runtime.speed_mps = 15
    runtime.target_speed_mps = 17.37
    runtime.heading_deg = 95.82
    runtime.battery_pct = 94.5
    runtime.signal_quality_pct = 95.8

    summary = format_tick_summary(runtime)

    assert "[30s] uav-001 type=LIGHT_QUAD_RECON" in summary
    assert "action=LOITER_CIRCLE/DESCEND_TO_RANDOM_ALTITUDE/ACCELERATE" in summary
    assert "alt=110.30m targetAlt=108.23m" in summary
    assert "spd=15.00mps targetSpd=17.37mps" in summary
    assert "hdg=95.82 bat=94.50% sig=95.8%" in summary


def test_multi_drone_backend_run_starts_one_fleet_and_completes(fake_sender) -> None:
    fleet = _multi_drone_fleet()

    _run_fleet_loop(
        fleet,
        duration_sec=1,
        run_forever=False,
        update_interval_ms=1000,
        offline_log_path=None,
        dry_run=False,
        backend_url="http://localhost:3000",
        run_id="run-test",
    )

    sender = fake_sender.instances[0]
    start_call = _call(sender, "start_fleet_mission")
    assert start_call["fleet_mission_id"] == "fleet-multi_drone_random-run-test"
    assert {
        drone["missionId"] for drone in start_call["drones"]
    } == set(sender.sent_mission_ids)
    assert ("complete_fleet_mission", "fleet-multi_drone_random-run-test") in sender.calls


def test_single_drone_backend_run_finalizes_one_mission(fake_sender) -> None:
    fleet = _single_drone_fleet()
    mission_id = fleet.drones[0].runtime.mission_id

    _run_fleet_loop(
        fleet,
        duration_sec=1,
        run_forever=False,
        update_interval_ms=1000,
        offline_log_path=None,
        dry_run=False,
        backend_url="http://localhost:3000",
        run_id="run-test",
    )

    sender = fake_sender.instances[0]
    assert _call(sender, "start_mission")["mission_id"] == mission_id
    assert ("complete_mission", mission_id) in sender.calls


def test_ctrl_c_aborts_backend_run(fake_sender) -> None:
    fleet = _multi_drone_fleet()

    def stop_after_first_tick(seconds: float) -> None:
        raise KeyboardInterrupt

    _run_fleet_loop(
        fleet,
        duration_sec=None,
        run_forever=True,
        update_interval_ms=100,
        offline_log_path=None,
        dry_run=False,
        backend_url="http://localhost:3000",
        run_id="abort-test",
        sleep_func=stop_after_first_tick,
    )

    sender = fake_sender.instances[0]
    assert ("abort_fleet_mission", "fleet-multi_drone_random-abort-test") in sender.calls


def test_unhandled_failure_marks_backend_run_failed(fake_sender, capsys) -> None:
    fake_sender.raise_on_send = True
    fake_sender.fail_finalize = True
    fleet = _multi_drone_fleet()

    with pytest.raises(RuntimeError, match="send blew up"):
        _run_fleet_loop(
            fleet,
            duration_sec=1,
            run_forever=False,
            update_interval_ms=1000,
            offline_log_path=None,
            dry_run=False,
            backend_url="http://localhost:3000",
            run_id="fail-test",
        )

    sender = fake_sender.instances[0]
    assert ("fail_fleet_mission", "fleet-multi_drone_random-fail-test") in sender.calls
    assert "lifecycleError=HTTP 500" in capsys.readouterr().out


def test_dry_run_never_calls_lifecycle_endpoints(fake_sender) -> None:
    fleet = _multi_drone_fleet()

    _run_fleet_loop(
        fleet,
        duration_sec=1,
        run_forever=False,
        update_interval_ms=1000,
        offline_log_path=None,
        dry_run=True,
        backend_url="http://localhost:3000",
        run_id="dry-test",
    )

    assert fake_sender.instances == []


def _call(sender: _FakeTelemetrySender, name: str):
    for call_name, payload in sender.calls:
        if call_name == name:
            return payload
    raise AssertionError(f"missing call {name}")
