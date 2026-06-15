# Builds contract-shaped telemetry packets from runtime state.

from __future__ import annotations

from datetime import datetime, timezone

from models import DroneRuntime, TelemetryPacket


def build_telemetry_packet(
    runtime: DroneRuntime,
    *,
    timestamp: str | None = None,
) -> TelemetryPacket:
    # This is the single conversion point from live simulator state to telemetry
    # contract data.
    return TelemetryPacket(
        mission_id=runtime.mission_id,
        drone_id=runtime.drone_id,
        timestamp=timestamp if timestamp is not None else utc_timestamp_ms(),
        # Keep full precision inside physics, but round at the telemetry
        # boundary so JSON logs and frontend cards do not show artifacts like
        # 4.199999999999999.
        lat=round(runtime.lat, 7),
        lon=round(runtime.lon, 7),
        altitude_m=round(runtime.altitude_m, 2),
        speed_mps=round(runtime.speed_mps, 2),
        vertical_speed_mps=round(runtime.vertical_speed_mps, 2),
        heading_deg=round(runtime.heading_deg, 2),
        battery_pct=round(runtime.battery_pct, 2),
        temperature_c=round(runtime.temperature_c, 2),
        signal_quality_pct=round(runtime.signal_quality_pct, 1),
        gps_satellites=runtime.gps_satellites,
        gps_fix_type=infer_gps_fix_type(runtime.gps_satellites),
        flight_mode=runtime.flight_mode,
        connection_status=runtime.connection_status,
        armed=runtime.armed,
    )


def utc_timestamp_ms(now: datetime | None = None) -> str:
    # Backend/database code should receive UTC timestamps. We include
    # millisecond precision because the PDF sample uses ISO strings like:
    #
    #   2026-06-02T14:30:00.000Z
    #
    # Python's `isoformat()` uses "+00:00" for UTC, so we format manually and
    # add the trailing Z expected by the contract examples.
    current = now if now is not None else datetime.now(timezone.utc)

    if current.tzinfo is None:
        # Treat naive datetimes as UTC only inside this helper.
        current = current.replace(tzinfo=timezone.utc)
    else:
        current = current.astimezone(timezone.utc)

    milliseconds = current.microsecond // 1000
    return current.strftime(f"%Y-%m-%dT%H:%M:%S.{milliseconds:03d}Z")


def infer_gps_fix_type(gps_satellites: int) -> str:
    # The PDF specs define a simple relationship:
    # - THREE_D above 7 satellites
    # - TWO_D from 4 to 6 satellites
    # - NO_FIX below 4 satellites
    if gps_satellites >= 7:
        return "THREE_D"
    if gps_satellites >= 4:
        return "TWO_D"
    return "NO_FIX"
