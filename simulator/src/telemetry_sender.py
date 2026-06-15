# HTTP client for sending simulator packets to the backend.

from __future__ import annotations

from dataclasses import dataclass
import json
import socket
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

from models import TelemetryPacket


@dataclass(slots=True)
class TelemetrySendResult:
    success: bool
    status_code: int | None = None
    error: str | None = None


@dataclass(slots=True)
class TelemetrySendStats:
    packets_sent: int = 0
    send_failures: int = 0
    last_error: str | None = None


class TelemetrySender:
    # Owns backend URLs, timeout, and send counters for one simulator run.

    def __init__(self, backend_url: str, *, timeout_sec: float = 0.25) -> None:
        self.backend_url = backend_url
        self.telemetry_url = build_telemetry_url(backend_url)
        self.drones_url = build_drones_url(backend_url)
        self.geofences_url = build_geofences_url(backend_url)
        self.missions_start_url = build_missions_start_url(backend_url)
        self.fleet_missions_start_url = build_fleet_missions_start_url(backend_url)

        # A short timeout keeps local development pleasant when the backend is
        # not running. Connection-refused usually fails immediately, but timeout
        # still protects us from slow network hangs.
        self.timeout_sec = timeout_sec
        self.stats = TelemetrySendStats()

    def send_packet(self, packet: TelemetryPacket) -> TelemetrySendResult:
        return self.send_contract_dict(packet.to_contract_dict())

    def register_drone(
        self,
        *,
        drone_id: str,
        callsign: str,
        type_code: str,
        model: str | None = None,
    ) -> TelemetrySendResult:
        # Registering a drone is backend metadata, not telemetry. It lets the
        # simulator randomize type profiles while keeping the telemetry packet
        # contract unchanged. If registration fails, telemetry still continues
        # and the backend can fall back to auto-created dev drones.
        body = {
            "id": drone_id,
            "callsign": callsign,
            "typeCode": type_code,
            "model": model or "Simulator drone",
        }
        return self._post_json(self.drones_url, body, count_as_packet=False)

    def register_geofence(
        self,
        geofence: dict[str, Any],
    ) -> TelemetrySendResult:
        geofence_id = geofence.get("id")
        name = geofence.get("name") or geofence_id or "Simulator geofence"
        body: dict[str, Any] = {
            "name": name,
            "polygonJson": geofence,
            "active": geofence.get("active", True),
        }
        if isinstance(geofence_id, str) and geofence_id.strip():
            body["id"] = geofence_id

        return self._post_json(self.geofences_url, body, count_as_packet=False)

    def start_mission(
        self,
        *,
        mission_id: str,
        drone_id: str,
        name: str | None = None,
        scenario_name: str | None = None,
    ) -> TelemetrySendResult:
        body: dict[str, Any] = {
            "missionId": mission_id,
            "droneId": drone_id,
            "name": name or mission_id,
        }
        if scenario_name:
            body["scenarioName"] = scenario_name

        return self._post_json(self.missions_start_url, body, count_as_packet=False)

    def start_fleet_mission(
        self,
        *,
        fleet_mission_id: str,
        name: str,
        drones: list[dict[str, str]],
    ) -> TelemetrySendResult:
        body = {
            "fleetMissionId": fleet_mission_id,
            "name": name,
            "drones": drones,
        }
        return self._post_json(
            self.fleet_missions_start_url,
            body,
            count_as_packet=False,
        )

    def complete_mission(self, mission_id: str, reason: str | None = None) -> TelemetrySendResult:
        return self._transition_mission(mission_id, "complete", reason)

    def abort_mission(self, mission_id: str, reason: str | None = None) -> TelemetrySendResult:
        return self._transition_mission(mission_id, "abort", reason)

    def fail_mission(self, mission_id: str, reason: str | None = None) -> TelemetrySendResult:
        return self._transition_mission(mission_id, "fail", reason)

    def complete_fleet_mission(
        self,
        fleet_mission_id: str,
        reason: str | None = None,
    ) -> TelemetrySendResult:
        return self._transition_fleet_mission(fleet_mission_id, "complete", reason)

    def abort_fleet_mission(
        self,
        fleet_mission_id: str,
        reason: str | None = None,
    ) -> TelemetrySendResult:
        return self._transition_fleet_mission(fleet_mission_id, "abort", reason)

    def fail_fleet_mission(
        self,
        fleet_mission_id: str,
        reason: str | None = None,
    ) -> TelemetrySendResult:
        return self._transition_fleet_mission(fleet_mission_id, "fail", reason)

    def send_contract_dict(self, packet: dict[str, Any]) -> TelemetrySendResult:
        # Network/configuration failures are recorded, not raised, so the
        # simulator can keep running while the backend is down.
        return self._post_json(self.telemetry_url, packet, count_as_packet=True)

    def _transition_mission(
        self,
        mission_id: str,
        action: str,
        reason: str | None,
    ) -> TelemetrySendResult:
        return self._post_json(
            build_mission_transition_url(self.backend_url, mission_id, action),
            _transition_body(reason),
            count_as_packet=False,
        )

    def _transition_fleet_mission(
        self,
        fleet_mission_id: str,
        action: str,
        reason: str | None,
    ) -> TelemetrySendResult:
        return self._post_json(
            build_fleet_mission_transition_url(
                self.backend_url,
                fleet_mission_id,
                action,
            ),
            _transition_body(reason),
            count_as_packet=False,
        )

    def _post_json(
        self,
        url: str,
        payload: dict[str, Any],
        *,
        count_as_packet: bool,
    ) -> TelemetrySendResult:
        request_body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        request = Request(
            url,
            data=request_body,
            headers={
                "Content-Type": "application/json",
                "Accept": "application/json",
            },
            method="POST",
        )

        try:
            with urlopen(request, timeout=self.timeout_sec) as response:
                status_code = response.getcode()
        except HTTPError as exc:
            # HTTPError means a response came back, but the backend rejected it
            # with a non-2xx status. Count it as a send failure while preserving
            # the status code for debugging.
            return self._record_failure(
                status_code=exc.code,
                error=f"HTTP {exc.code}",
            )
        except (URLError, socket.timeout, TimeoutError, OSError, ValueError) as exc:
            # These cover backend offline, DNS errors, connection timeouts, and
            # malformed URLs. All are recoverable for the simulator loop.
            return self._record_failure(
                status_code=None,
                error=compact_send_error(exc),
            )

        if 200 <= status_code < 300:
            if count_as_packet:
                self.stats.packets_sent += 1
            return TelemetrySendResult(success=True, status_code=status_code)

        return self._record_failure(
            status_code=status_code,
            error=f"HTTP {status_code}",
        )

    def _record_failure(
        self,
        *,
        status_code: int | None,
        error: str,
    ) -> TelemetrySendResult:
        # Keep failure bookkeeping in one place so all error paths update the
        # counters the same way.
        self.stats.send_failures += 1
        self.stats.last_error = error
        return TelemetrySendResult(
            success=False,
            status_code=status_code,
            error=error,
        )


def build_telemetry_url(backend_url: str) -> str:
    # Join the scenario's backend base URL with the telemetry endpoint.
    #
    # Examples:
    # - http://localhost:3000 -> http://localhost:3000/telemetry
    # - http://localhost:3000/api -> http://localhost:3000/api/telemetry
    #
    # Bad URLs are reported as send failures instead of crashing the run.
    return backend_url.rstrip("/") + "/telemetry"


def build_drones_url(backend_url: str) -> str:
    # POST /drones is used once before backend streaming starts so random
    # simulator profile choices become visible in backend/frontend state.
    return backend_url.rstrip("/") + "/drones"


def build_geofences_url(backend_url: str) -> str:
    # Register scenario boundaries before telemetry so backend alerts can use them.
    return backend_url.rstrip("/") + "/geofences"


def build_missions_start_url(backend_url: str) -> str:
    return backend_url.rstrip("/") + "/missions/start"


def build_fleet_missions_start_url(backend_url: str) -> str:
    return backend_url.rstrip("/") + "/fleet-missions/start"


def build_mission_transition_url(
    backend_url: str,
    mission_id: str,
    action: str,
) -> str:
    return backend_url.rstrip("/") + f"/missions/{mission_id}/{action}"


def build_fleet_mission_transition_url(
    backend_url: str,
    fleet_mission_id: str,
    action: str,
) -> str:
    return backend_url.rstrip("/") + f"/fleet-missions/{fleet_mission_id}/{action}"


def _transition_body(reason: str | None) -> dict[str, Any]:
    if reason is None:
        return {}
    return {"reason": reason}


def compact_send_error(exc: BaseException) -> str:
    # Convert verbose urllib/socket exceptions into a short summary that is
    # useful for logs but not overwhelming during a long simulator run.
    if isinstance(exc, URLError) and exc.reason is not None:
        return str(exc.reason)

    message = str(exc).strip()
    if message:
        return message

    return exc.__class__.__name__


def looks_like_http_url(url: str) -> bool:
    # Advisory check only; send failures still stay recoverable.
    parsed = urlsplit(url)
    return parsed.scheme in {"http", "https"} and bool(parsed.netloc)
