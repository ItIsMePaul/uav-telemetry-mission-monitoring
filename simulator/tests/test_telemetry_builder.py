from __future__ import annotations

from datetime import datetime, timezone
import re

from conftest import make_runtime
from models import DroneTypeProfile
from telemetry_builder import (
    build_telemetry_packet,
    infer_gps_fix_type,
    utc_timestamp_ms,
)


def test_contract_dict_contains_required_fields(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(light_profile)
    packet = build_telemetry_packet(runtime, timestamp="2026-06-03T12:00:00.000Z")
    contract = packet.to_contract_dict()

    assert set(contract) == {
        "missionId",
        "droneId",
        "timestamp",
        "lat",
        "lon",
        "altitudeM",
        "speedMps",
        "verticalSpeedMps",
        "headingDeg",
        "batteryPct",
        "temperatureC",
        "signalQualityPct",
        "gpsSatellites",
        "gpsFixType",
        "flightMode",
        "connectionStatus",
        "armed",
    }


def test_gps_fix_type_mapping_matches_contract_thresholds() -> None:
    assert infer_gps_fix_type(8) == "THREE_D"
    assert infer_gps_fix_type(4) == "TWO_D"
    assert infer_gps_fix_type(3) == "NO_FIX"


def test_enums_and_values_are_contract_safe(light_profile: DroneTypeProfile) -> None:
    runtime = make_runtime(
        light_profile,
        gps_satellites=5,
        connection_status="DEGRADED",
        flight_mode="MISSION",
    )
    packet = build_telemetry_packet(runtime, timestamp="2026-06-03T12:00:00.000Z")

    assert -90 <= packet.lat <= 90
    assert -180 <= packet.lon < 180
    assert 0 <= packet.battery_pct <= 100
    assert 0 <= packet.signal_quality_pct <= 100
    assert packet.gps_fix_type == "TWO_D"
    assert packet.flight_mode in {"IDLE", "TAKEOFF", "MISSION", "RETURN_HOME", "LANDING", "LANDED"}
    assert packet.connection_status in {"ONLINE", "DEGRADED", "LOST"}


def test_numeric_values_are_rounded_for_frontend_readability(
    light_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(
        light_profile,
        lat=49.8397123456,
        lon=24.0297654321,
        altitude_m=100.12345,
        speed_mps=4.199999999999999,
        vertical_speed_mps=-2.555,
        heading_deg=105.555,
        battery_pct=95.999,
        temperature_c=31.476,
        signal_quality_pct=94.567,
    )

    packet = build_telemetry_packet(runtime, timestamp="2026-06-03T12:00:00.000Z")
    contract = packet.to_contract_dict()

    assert contract["lat"] == 49.8397123
    assert contract["lon"] == 24.0297654
    assert contract["altitudeM"] == 100.12
    assert contract["speedMps"] == 4.2
    assert contract["verticalSpeedMps"] == -2.56
    assert contract["headingDeg"] == 105.56
    assert contract["batteryPct"] == 96.0
    assert contract["temperatureC"] == 31.48
    assert contract["signalQualityPct"] == 94.6


def test_timestamp_is_iso_utc_with_milliseconds() -> None:
    timestamp = utc_timestamp_ms(datetime(2026, 6, 3, 12, 0, 0, 123456, tzinfo=timezone.utc))

    assert timestamp == "2026-06-03T12:00:00.123Z"
    assert re.match(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$", timestamp)
