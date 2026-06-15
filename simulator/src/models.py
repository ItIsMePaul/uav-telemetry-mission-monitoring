# Shared simulator models. JSON payloads stay camelCase at the boundaries;
# Python code uses snake_case internally.

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any


# Keep action categories separate so a speed label cannot enter a movement slot.
MOVEMENT_ACTIONS = frozenset(
    {
        "FLY_STRAIGHT",
        "TURN_LEFT",
        "TURN_RIGHT",
        "TURN_RANDOM_ANGLE",
        "TURN_180",
        "HOLD_HEADING",
        "LOITER_CIRCLE",
        "WIDE_LEFT_ARC",
        "WIDE_RIGHT_ARC",
        "RETURN_TO_AREA",
    }
)

ALTITUDE_ACTIONS = frozenset(
    {
        "KEEP_ALTITUDE",
        "CLIMB",
        "DESCEND",
        "CLIMB_TO_RANDOM_ALTITUDE",
        "DESCEND_TO_RANDOM_ALTITUDE",
    }
)

SPEED_ACTIONS = frozenset(
    {
        "KEEP_SPEED",
        "ACCELERATE",
        "DECELERATE",
        "RANDOM_SPEED",
        "CRUISE_SPEED",
        "SLOW_APPROACH",
    }
)


# `slots=True` catches typo bugs such as `battery_percent` vs `battery_pct`.


@dataclass(slots=True)
class SimulationArea:
    # Center point of the simulated operating area.
    center_lat: float
    center_lon: float

    # Soft operating radius in meters.
    max_radius_m: float


@dataclass(slots=True)
class DroneStartState:
    # Initial geographic position.
    lat: float
    lon: float

    # Initial movement and vehicle state. The scenario loader will validate
    # these against the selected drone type profile.
    altitude_m: float
    heading_deg: float
    speed_mps: float
    battery_pct: float


@dataclass(slots=True)
class ScenarioDrone:
    mission_id: str
    drone_id: str
    callsign: str

    # This must match a DroneTypeProfile.id loaded from contracts/samples.
    type_profile_id: str

    # Starting state from the scenario JSON.
    start: DroneStartState


@dataclass(slots=True)
class ForcedEvent:
    # Tick time when the event starts. A value of 60 means "apply at second 60".
    at_second: int

    # Internal name for the JSON field called `type`. We avoid naming the field
    # `type` in Python because it shadows the built-in `type`.
    event_type: str

    # `None` means one-shot; a value means an active window.
    duration_sec: int | None = None

    # Event-specific values are intentionally flexible. For example:
    # - BATTERY_DROP uses {"targetBatteryPct": 22}
    # - LOW_SIGNAL uses {"targetSignalQualityPct": 30}
    # - HIGH_TEMPERATURE may use {"targetTemperatureC": 85}
    parameters: dict[str, Any] = field(default_factory=dict)


@dataclass(slots=True)
class ScenarioConfig:
    # Backend base URL from the scenario file, optionally overridden by CLI.
    backend_url: str

    # Main loop interval in milliseconds.
    update_interval_ms: int

    # Scenario mode, for example SINGLE_RANDOM or MULTI_DRONE_ALERT_DEMO.
    mode: str

    # Seed for repeatable random behavior.
    random_seed: int

    # Geographic boundary and fleet definition.
    area: SimulationArea
    drones: list[ScenarioDrone]

    # Map from drone ID to scheduled forced events.
    forced_events_by_drone: dict[str, list[ForcedEvent]] = field(default_factory=dict)

    # Kept generic because the backend stores the polygon payload as JSON.
    geofences: list[dict[str, Any]] = field(default_factory=list)


@dataclass(slots=True)
class DroneCapabilities:
    # These booleans determine which behavior rules are legal for a type.
    # Example: fixed-wing drones should have hover_capable=False, which prevents
    # the action selector from choosing hover-like movement.
    hover_capable: bool
    vertical_takeoff: bool
    fixed_wing_cruise: bool
    supports_loiter: bool


@dataclass(slots=True)
class DroneLimits:
    # Altitude range in meters for mission flight.
    min_altitude_m: float
    max_altitude_m: float

    # Speed range in meters per second. Fixed-wing drones use min_speed_mps as a
    # hard lower bound during mission flight because they cannot hover.
    min_speed_mps: float
    cruise_speed_mps: float
    max_speed_mps: float

    # Movement smoothing limits. These stop telemetry from jumping unrealistically.
    max_turn_rate_deg_per_sec: float
    max_climb_rate_mps: float
    max_descent_rate_mps: float
    max_acceleration_mps2: float

    # Reference endurance only; not a shutdown timer.
    nominal_endurance_min: float


@dataclass(slots=True)
class BatteryModel:
    # Base drain happens every second even when the drone flies gently.
    base_drain_pct_per_sec: float

    # Extra drain caused by horizontal speed.
    speed_drain_factor: float

    # Extra drain caused by positive vertical speed. Descending should not use
    # this factor directly because climbing is the expensive case.
    climb_drain_factor: float

    # Payload multiplier. A heavier sensor package can make the same movement
    # drain more battery.
    payload_drain_factor: float


@dataclass(slots=True)
class DroneTypeProfile:
    # Stable profile ID used by scenarios, backend storage, frontend badges, and
    # simulator behavior. Example: LIGHT_QUAD_RECON.
    id: str
    display_name: str

    # Type dimensions from the PDF specs.
    platform_type: str
    role_profile: str
    payload_profile: str

    # Behavior-driving details.
    capabilities: DroneCapabilities
    limits: DroneLimits
    battery_model: BatteryModel


@dataclass(slots=True)
class DroneRuntime:
    # Static identity copied from the scenario/profile at startup.
    mission_id: str
    drone_id: str
    callsign: str
    type_profile_id: str
    platform_type: str
    role_profile: str
    payload_profile: str

    # Simulation clock in seconds since this scenario started.
    time_sec: float

    # Current position and movement state.
    lat: float
    lon: float
    altitude_m: float
    heading_deg: float
    target_heading_deg: float
    speed_mps: float
    target_speed_mps: float
    vertical_speed_mps: float
    target_altitude_m: float

    # Health and link state used by telemetry and alert rules.
    battery_pct: float
    temperature_c: float
    signal_quality_pct: float
    gps_satellites: int
    flight_mode: str
    connection_status: str
    armed: bool

    # Current chosen actions. These are useful for debugging and for producing
    # believable movement over several ticks instead of choosing a new random
    # direction every second.
    movement_action: str
    altitude_action: str
    speed_action: str
    action_started_at_sec: float
    action_duration_sec: float

    # Per-drone seed used to make movement repeatable without every drone making
    # the same choices.
    random_seed: int


@dataclass(slots=True)
class TelemetryPacket:
    # Internal representation of the universal telemetry packet. It mirrors the
    # shared contract but uses Python field names.
    mission_id: str
    drone_id: str
    timestamp: str
    lat: float
    lon: float
    altitude_m: float
    speed_mps: float
    vertical_speed_mps: float
    heading_deg: float
    battery_pct: float
    temperature_c: float
    signal_quality_pct: float
    gps_satellites: int
    gps_fix_type: str
    flight_mode: str
    connection_status: str
    armed: bool

    def to_contract_dict(self) -> dict[str, Any]:
        # Keep the snake_case to camelCase mapping in one place.
        return {
            "missionId": self.mission_id,
            "droneId": self.drone_id,
            "timestamp": self.timestamp,
            "lat": self.lat,
            "lon": self.lon,
            "altitudeM": self.altitude_m,
            "speedMps": self.speed_mps,
            "verticalSpeedMps": self.vertical_speed_mps,
            "headingDeg": self.heading_deg,
            "batteryPct": self.battery_pct,
            "temperatureC": self.temperature_c,
            "signalQualityPct": self.signal_quality_pct,
            "gpsSatellites": self.gps_satellites,
            "gpsFixType": self.gps_fix_type,
            "flightMode": self.flight_mode,
            "connectionStatus": self.connection_status,
            "armed": self.armed,
        }
