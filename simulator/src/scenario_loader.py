# Loads editable scenario JSON into typed simulator objects.

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from models import (
    DroneStartState,
    ForcedEvent,
    ScenarioConfig,
    ScenarioDrone,
    SimulationArea,
)
from validation import (
    ScenarioValidationError,
    require_field,
    require_int,
    require_latitude,
    require_list,
    require_longitude,
    require_mapping,
    require_non_negative_int,
    require_non_negative_number,
    require_number,
    require_percentage,
    require_positive_int,
    require_positive_number,
    require_string,
)


# Scenario modes accepted by the simulator.
SUPPORTED_SCENARIO_MODES = {
    "SINGLE_RANDOM",
    "MULTI_DRONE_RANDOM",
    "MULTI_DRONE_ALERT_DEMO",
    "MULTI_DRONE_STRESS_TEST",
    "SEEDED_REPLAY",
}


def load_scenario(
    scenario_path: str | Path,
    *,
    backend_url_override: str | None = None,
    seed_override: int | None = None,
    rate_override_ms: int | None = None,
) -> ScenarioConfig:
    path = Path(scenario_path)
    raw_data = _read_json_file(path)
    data = require_mapping(raw_data, "scenario")

    backend_url = require_string(
        backend_url_override
        if backend_url_override is not None
        else require_field(data, "backendUrl", "scenario"),
        "scenario.backendUrl",
    )

    update_interval_ms = (
        require_positive_int(rate_override_ms, "scenario.updateIntervalMs")
        if rate_override_ms is not None
        else require_positive_int(
            require_field(data, "updateIntervalMs", "scenario"),
            "scenario.updateIntervalMs",
        )
    )

    mode = require_string(require_field(data, "mode", "scenario"), "scenario.mode")
    if mode not in SUPPORTED_SCENARIO_MODES:
        allowed = ", ".join(sorted(SUPPORTED_SCENARIO_MODES))
        raise ScenarioValidationError(
            f"scenario.mode must be one of: {allowed}"
        )

    random_seed = (
        require_int(seed_override, "scenario.randomSeed")
        if seed_override is not None
        else require_int(require_field(data, "randomSeed", "scenario"), "scenario.randomSeed")
    )

    area = _parse_area(require_field(data, "area", "scenario"))
    drones = _parse_drones(require_field(data, "drones", "scenario"))
    drone_ids = {drone.drone_id for drone in drones}
    forced_events_by_drone = _parse_forced_events_by_drone(
        data.get("forcedEventsByDrone", {}),
        drone_ids,
    )
    geofences = _parse_geofences(data.get("geofences", []))

    return ScenarioConfig(
        backend_url=backend_url,
        update_interval_ms=update_interval_ms,
        mode=mode,
        random_seed=random_seed,
        area=area,
        drones=drones,
        forced_events_by_drone=forced_events_by_drone,
        geofences=geofences,
    )


def _read_json_file(path: Path) -> Any:
    # Translate file and JSON parser errors into ScenarioValidationError so the
    # CLI can show one clean message format.
    try:
        with path.open("r", encoding="utf-8") as file:
            return json.load(file)
    except FileNotFoundError as exc:
        raise ScenarioValidationError(f"scenario file not found: {path}") from exc
    except json.JSONDecodeError as exc:
        raise ScenarioValidationError(
            f"scenario file is not valid JSON at line {exc.lineno}, column {exc.colno}: {exc.msg}"
        ) from exc


def _parse_area(value: Any) -> SimulationArea:
    data = require_mapping(value, "scenario.area")
    return SimulationArea(
        center_lat=require_latitude(
            require_field(data, "centerLat", "scenario.area"),
            "scenario.area.centerLat",
        ),
        center_lon=require_longitude(
            require_field(data, "centerLon", "scenario.area"),
            "scenario.area.centerLon",
        ),
        max_radius_m=require_positive_number(
            require_field(data, "maxRadiusM", "scenario.area"),
            "scenario.area.maxRadiusM",
        ),
    )


def _parse_drones(value: Any) -> list[ScenarioDrone]:
    raw_drones = require_list(value, "scenario.drones")
    if not raw_drones:
        raise ScenarioValidationError("scenario.drones must contain at least one drone")

    drones: list[ScenarioDrone] = []
    seen_drone_ids: set[str] = set()

    for index, raw_drone in enumerate(raw_drones):
        path = f"scenario.drones[{index}]"
        data = require_mapping(raw_drone, path)
        drone_id = require_string(require_field(data, "droneId", path), f"{path}.droneId")

        # Duplicate drone IDs would make runtime maps ambiguous, so fail before
        # the simulator loop starts.
        if drone_id in seen_drone_ids:
            raise ScenarioValidationError(f"{path}.droneId duplicates {drone_id}")
        seen_drone_ids.add(drone_id)

        drones.append(
            ScenarioDrone(
                mission_id=require_string(
                    require_field(data, "missionId", path),
                    f"{path}.missionId",
                ),
                drone_id=drone_id,
                callsign=require_string(
                    require_field(data, "callsign", path),
                    f"{path}.callsign",
                ),
                # Scenario authors can use "RANDOM" or omit typeProfileId to
                # let the simulator pick a deterministic random profile from
                # contracts/samples/drone-types.json after the catalog loads.
                type_profile_id=require_string(
                    data.get("typeProfileId", "RANDOM"),
                    f"{path}.typeProfileId",
                ),
                start=_parse_start_state(require_field(data, "start", path), path),
            )
        )

    return drones


def _parse_start_state(value: Any, drone_path: str) -> DroneStartState:
    path = f"{drone_path}.start"
    data = require_mapping(value, path)
    return DroneStartState(
        lat=require_latitude(require_field(data, "lat", path), f"{path}.lat"),
        lon=require_longitude(require_field(data, "lon", path), f"{path}.lon"),
        altitude_m=require_non_negative_number(
            require_field(data, "altitudeM", path),
            f"{path}.altitudeM",
        ),
        heading_deg=require_heading(require_field(data, "headingDeg", path), f"{path}.headingDeg"),
        speed_mps=require_non_negative_number(
            require_field(data, "speedMps", path),
            f"{path}.speedMps",
        ),
        battery_pct=require_percentage(
            require_field(data, "batteryPct", path),
            f"{path}.batteryPct",
        ),
    )


def require_heading(value: Any, path: str) -> float:
    # Heading is stored as degrees where 0 is north and 90 is east. We accept
    # only the normalized range in scenario JSON so authors see mistakes early.
    heading = require_number(value, path)
    if heading < 0 or heading >= 360:
        raise ScenarioValidationError(f"{path} must be between 0 and less than 360")
    return heading


def _parse_forced_events_by_drone(
    value: Any,
    known_drone_ids: set[str],
) -> dict[str, list[ForcedEvent]]:
    data = require_mapping(value, "scenario.forcedEventsByDrone")
    parsed: dict[str, list[ForcedEvent]] = {}

    for drone_id, raw_events in data.items():
        if not isinstance(drone_id, str) or not drone_id.strip():
            raise ScenarioValidationError(
                "scenario.forcedEventsByDrone keys must be non-empty drone IDs"
            )
        if drone_id not in known_drone_ids:
            raise ScenarioValidationError(
                f"scenario.forcedEventsByDrone.{drone_id} references an unknown drone"
            )

        events = require_list(raw_events, f"scenario.forcedEventsByDrone.{drone_id}")
        parsed[drone_id] = [
            _parse_forced_event(event, f"scenario.forcedEventsByDrone.{drone_id}[{index}]")
            for index, event in enumerate(events)
        ]

    return parsed


def _parse_forced_event(value: Any, path: str) -> ForcedEvent:
    data = require_mapping(value, path)
    event_type = require_string(require_field(data, "type", path), f"{path}.type")

    # The event engine owns event-specific parameter validation.
    parameters = {
        key: parameter_value
        for key, parameter_value in data.items()
        if key not in {"atSecond", "type", "durationSec"}
    }

    duration_sec = None
    if "durationSec" in data:
        duration_sec = require_positive_int(data["durationSec"], f"{path}.durationSec")

    return ForcedEvent(
        at_second=require_non_negative_int(require_field(data, "atSecond", path), f"{path}.atSecond"),
        event_type=event_type,
        duration_sec=duration_sec,
        parameters=parameters,
    )


def _parse_geofences(value: Any) -> list[dict[str, Any]]:
    raw_geofences = require_list(value, "scenario.geofences")
    geofences: list[dict[str, Any]] = []

    for index, raw_geofence in enumerate(raw_geofences):
        path = f"scenario.geofences[{index}]"
        geofence = require_mapping(raw_geofence, path)
        # Make a shallow dict copy so ScenarioConfig owns a regular dictionary
        # even if a different Mapping implementation was supplied in tests.
        geofences.append(dict(geofence))

    return geofences
