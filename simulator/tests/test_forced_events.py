from __future__ import annotations

from conftest import make_runtime
from fleet_simulator import MultiDroneSimulator
from forced_events import apply_forced_events
from models import ForcedEvent, SimulationArea
from profile_loader import load_drone_type_profiles
from scenario_loader import load_scenario


def test_recover_signal_restores_link_and_gps(light_profile) -> None:
    runtime = make_runtime(
        light_profile,
        time_sec=100,
        signal_quality_pct=10,
        gps_satellites=2,
        connection_status="LOST",
    )
    event = ForcedEvent(
        at_second=100,
        event_type="RECOVER_SIGNAL",
        parameters={
            "targetSignalQualityPct": 95,
            "targetGpsSatellites": 14,
        },
    )
    area = SimulationArea(center_lat=49.8397, center_lon=24.0297, max_radius_m=1800)

    applied = apply_forced_events(
        runtime,
        light_profile,
        [event],
        dt_sec=1,
        area=area,
    )

    assert applied == ["RECOVER_SIGNAL"]
    assert runtime.signal_quality_pct == 95
    assert runtime.connection_status == "ONLINE"
    assert runtime.gps_satellites == 14


def test_forced_signal_updates_gps_in_the_same_tick() -> None:
    scenario = load_scenario("scenarios/single_random.json")
    profiles = load_drone_type_profiles()
    fleet = MultiDroneSimulator.from_scenario(scenario, profiles)

    packet = None
    for second in range(1, 41):
        result = fleet.tick(dt_sec=1, timestamp=f"2026-06-03T00:00:{second:02d}.000Z")
        packet = result.packets[0].to_contract_dict()

    assert packet is not None
    assert packet["signalQualityPct"] == 34.0
    assert packet["connectionStatus"] == "DEGRADED"
    assert 4 <= packet["gpsSatellites"] <= 6
    assert packet["gpsFixType"] == "TWO_D"


def test_one_shot_event_at_second_zero_applies_on_first_tick(light_profile) -> None:
    runtime = make_runtime(light_profile, time_sec=1, battery_pct=80)
    event = ForcedEvent(
        at_second=0,
        event_type="BATTERY_DROP",
        parameters={"targetBatteryPct": 24},
    )
    area = SimulationArea(center_lat=49.8397, center_lon=24.0297, max_radius_m=1800)

    applied = apply_forced_events(
        runtime,
        light_profile,
        [event],
        dt_sec=1,
        area=area,
    )

    assert applied == ["BATTERY_DROP"]
    assert runtime.battery_pct == 24
