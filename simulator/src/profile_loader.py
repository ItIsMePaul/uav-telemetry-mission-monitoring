# Loads the shared drone type catalog used by simulator scenarios.

from __future__ import annotations

import json
from pathlib import Path
from random import Random
from typing import Any

from models import (
    BatteryModel,
    DroneCapabilities,
    DroneLimits,
    DroneTypeProfile,
    ScenarioConfig,
)
from physics import mission_min_speed_mps
from validation import (
    ProfileValidationError,
    ScenarioValidationError,
    require_bool,
    require_field,
    require_list,
    require_mapping,
    require_non_negative_number,
    require_positive_number,
    require_string,
)


# Keep the full catalog available so scenario IDs resolve consistently.
REQUIRED_PROFILE_IDS = {
    "MICRO_QUAD_TRAINER",
    "LIGHT_QUAD_RECON",
    "HEXA_HEAVY_INSPECTION",
    "FIXED_WING_SURVEY",
    "VTOL_FIXED_WING_MAPPING",
    "RELAY_UAV_SIM",
}

RANDOM_PROFILE_SENTINELS = {"RANDOM", "RANDOM_FROM_CONTRACTS", "*"}


def default_profile_path() -> Path:
    # `profile_loader.py` lives at:
    #
    #   simulator/src/profile_loader.py
    #
    # `parents[2]` is the project root, so this builds the shared contracts path
    # without assuming the user's current working directory.
    project_root = Path(__file__).resolve().parents[2]
    return project_root / "contracts" / "samples" / "drone-types.json"


def load_drone_type_profiles(profile_path: str | Path | None = None) -> dict[str, DroneTypeProfile]:
    path = Path(profile_path) if profile_path is not None else default_profile_path()

    try:
        raw_profiles = _read_json_file(path)
        profiles = _parse_profile_catalog(raw_profiles)
        _require_all_required_profiles(profiles)
        return profiles
    except ScenarioValidationError as exc:
        # The shared validation helpers currently raise ScenarioValidationError.
        # Convert that into the profile-specific error type so the CLI can print
        # a clearer "Profile error" message.
        raise ProfileValidationError(str(exc)) from exc


def ensure_scenario_profiles_resolve(
    scenario: ScenarioConfig,
    profiles_by_id: dict[str, DroneTypeProfile],
) -> None:
    # The scenario loader validates scenario shape, but it deliberately does not
    # know whether contract samples exist. This function connects both worlds:
    # every scenario drone must reference a loaded profile ID.
    missing_profile_ids = sorted(
        {
            drone.type_profile_id
            for drone in scenario.drones
            if drone.type_profile_id not in profiles_by_id
        }
    )
    if missing_profile_ids:
        missing = ", ".join(missing_profile_ids)
        raise ProfileValidationError(
            f"scenario references unknown drone type profile(s): {missing}"
        )


def resolve_random_scenario_profiles(
    scenario: ScenarioConfig,
    profiles_by_id: dict[str, DroneTypeProfile],
    *,
    force_random: bool = False,
) -> None:
    # Mutate scenario drones before runtime initialization so a scenario can
    # request "pick any contract profile" without duplicating several scenario
    # files. The choice is deterministic from scenario.random_seed, which keeps
    # local runs repeatable while still mixing drone types.
    if not profiles_by_id:
        raise ProfileValidationError("cannot choose random profile from an empty catalog")

    sorted_profiles = [profiles_by_id[key] for key in sorted(profiles_by_id)]
    rng = Random(scenario.random_seed)

    for index, drone in enumerate(scenario.drones):
        should_randomize = force_random or drone.type_profile_id in RANDOM_PROFILE_SENTINELS
        if not should_randomize:
            continue

        profile = sorted_profiles[rng.randrange(len(sorted_profiles))]
        drone.type_profile_id = profile.id
        _fit_start_state_to_profile(drone.start, profile, f"scenario.drones[{index}]")


def _fit_start_state_to_profile(
    start: Any,
    profile: DroneTypeProfile,
    path: str,
) -> None:
    # Random profile selection can pair an existing start state with a stricter
    # platform. Example: a fixed-wing profile may require higher speed than a
    # quad start state. Adjust only values that violate the selected profile so
    # randomization remains useful instead of causing startup validation errors.
    limits = profile.limits
    start.altitude_m = _clamp(start.altitude_m, limits.min_altitude_m, limits.max_altitude_m)

    min_mission_speed_mps = mission_min_speed_mps(profile)
    if start.speed_mps < min_mission_speed_mps or start.speed_mps > limits.max_speed_mps:
        start.speed_mps = _clamp(
            limits.cruise_speed_mps,
            min_mission_speed_mps,
            limits.max_speed_mps,
        )


def _clamp(value: float, minimum: float, maximum: float) -> float:
    return max(minimum, min(value, maximum))


def _read_json_file(path: Path) -> Any:
    try:
        with path.open("r", encoding="utf-8") as file:
            return json.load(file)
    except FileNotFoundError as exc:
        raise ProfileValidationError(f"profile file not found: {path}") from exc
    except json.JSONDecodeError as exc:
        raise ProfileValidationError(
            f"profile file is not valid JSON at line {exc.lineno}, column {exc.colno}: {exc.msg}"
        ) from exc


def _parse_profile_catalog(value: Any) -> dict[str, DroneTypeProfile]:
    raw_profiles = require_list(value, "profiles")
    if not raw_profiles:
        raise ProfileValidationError("profiles must contain at least one drone type profile")

    profiles_by_id: dict[str, DroneTypeProfile] = {}

    for index, raw_profile in enumerate(raw_profiles):
        profile = _parse_profile(raw_profile, f"profiles[{index}]")

        # Duplicate IDs would make scenario resolution ambiguous. Fail early
        # before any simulator code can choose the wrong profile.
        if profile.id in profiles_by_id:
            raise ProfileValidationError(f"profiles[{index}].id duplicates {profile.id}")

        profiles_by_id[profile.id] = profile

    return profiles_by_id


def _parse_profile(value: Any, path: str) -> DroneTypeProfile:
    data = require_mapping(value, path)
    return DroneTypeProfile(
        id=require_string(require_field(data, "id", path), f"{path}.id"),
        display_name=require_string(
            require_field(data, "displayName", path),
            f"{path}.displayName",
        ),
        platform_type=require_string(
            require_field(data, "platformType", path),
            f"{path}.platformType",
        ),
        role_profile=require_string(
            require_field(data, "roleProfile", path),
            f"{path}.roleProfile",
        ),
        payload_profile=require_string(
            require_field(data, "payloadProfile", path),
            f"{path}.payloadProfile",
        ),
        capabilities=_parse_capabilities(require_field(data, "capabilities", path), path),
        limits=_parse_limits(require_field(data, "limits", path), path),
        battery_model=_parse_battery_model(require_field(data, "batteryModel", path), path),
    )


def _parse_capabilities(value: Any, profile_path: str) -> DroneCapabilities:
    path = f"{profile_path}.capabilities"
    data = require_mapping(value, path)
    return DroneCapabilities(
        hover_capable=require_bool(
            require_field(data, "hoverCapable", path),
            f"{path}.hoverCapable",
        ),
        vertical_takeoff=require_bool(
            require_field(data, "verticalTakeoff", path),
            f"{path}.verticalTakeoff",
        ),
        fixed_wing_cruise=require_bool(
            require_field(data, "fixedWingCruise", path),
            f"{path}.fixedWingCruise",
        ),
        supports_loiter=require_bool(
            require_field(data, "supportsLoiter", path),
            f"{path}.supportsLoiter",
        ),
    )


def _parse_limits(value: Any, profile_path: str) -> DroneLimits:
    path = f"{profile_path}.limits"
    data = require_mapping(value, path)

    limits = DroneLimits(
        min_altitude_m=require_non_negative_number(
            require_field(data, "minAltitudeM", path),
            f"{path}.minAltitudeM",
        ),
        max_altitude_m=require_positive_number(
            require_field(data, "maxAltitudeM", path),
            f"{path}.maxAltitudeM",
        ),
        min_speed_mps=require_non_negative_number(
            require_field(data, "minSpeedMps", path),
            f"{path}.minSpeedMps",
        ),
        cruise_speed_mps=require_positive_number(
            require_field(data, "cruiseSpeedMps", path),
            f"{path}.cruiseSpeedMps",
        ),
        max_speed_mps=require_positive_number(
            require_field(data, "maxSpeedMps", path),
            f"{path}.maxSpeedMps",
        ),
        max_turn_rate_deg_per_sec=require_positive_number(
            require_field(data, "maxTurnRateDegPerSec", path),
            f"{path}.maxTurnRateDegPerSec",
        ),
        max_climb_rate_mps=require_positive_number(
            require_field(data, "maxClimbRateMps", path),
            f"{path}.maxClimbRateMps",
        ),
        max_descent_rate_mps=require_positive_number(
            require_field(data, "maxDescentRateMps", path),
            f"{path}.maxDescentRateMps",
        ),
        max_acceleration_mps2=require_positive_number(
            require_field(data, "maxAccelerationMps2", path),
            f"{path}.maxAccelerationMps2",
        ),
        nominal_endurance_min=require_positive_number(
            require_field(data, "nominalEnduranceMin", path),
            f"{path}.nominalEnduranceMin",
        ),
    )

    _validate_limit_relationships(limits, path)
    return limits


def _validate_limit_relationships(limits: DroneLimits, path: str) -> None:
    # These cross-field checks catch profiles that are individually numeric but
    # physically contradictory.
    if limits.max_altitude_m <= limits.min_altitude_m:
        raise ProfileValidationError(f"{path}.maxAltitudeM must be greater than minAltitudeM")

    if limits.max_speed_mps <= limits.min_speed_mps:
        raise ProfileValidationError(f"{path}.maxSpeedMps must be greater than minSpeedMps")

    if limits.cruise_speed_mps < limits.min_speed_mps:
        raise ProfileValidationError(f"{path}.cruiseSpeedMps must be >= minSpeedMps")

    if limits.cruise_speed_mps > limits.max_speed_mps:
        raise ProfileValidationError(f"{path}.cruiseSpeedMps must be <= maxSpeedMps")


def _parse_battery_model(value: Any, profile_path: str) -> BatteryModel:
    path = f"{profile_path}.batteryModel"
    data = require_mapping(value, path)
    return BatteryModel(
        base_drain_pct_per_sec=require_non_negative_number(
            require_field(data, "baseDrainPctPerSec", path),
            f"{path}.baseDrainPctPerSec",
        ),
        speed_drain_factor=require_non_negative_number(
            require_field(data, "speedDrainFactor", path),
            f"{path}.speedDrainFactor",
        ),
        climb_drain_factor=require_non_negative_number(
            require_field(data, "climbDrainFactor", path),
            f"{path}.climbDrainFactor",
        ),
        payload_drain_factor=require_positive_number(
            require_field(data, "payloadDrainFactor", path),
            f"{path}.payloadDrainFactor",
        ),
    )


def _require_all_required_profiles(profiles_by_id: dict[str, DroneTypeProfile]) -> None:
    missing_ids = sorted(REQUIRED_PROFILE_IDS - set(profiles_by_id))
    if missing_ids:
        missing = ", ".join(missing_ids)
        raise ProfileValidationError(f"profile catalog is missing required profile(s): {missing}")
