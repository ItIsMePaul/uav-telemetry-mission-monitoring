from __future__ import annotations

from random import Random

from conftest import make_runtime
from action_selector import _movement_actions_for, choose_next_actions
from models import ALTITUDE_ACTIONS, MOVEMENT_ACTIONS, SPEED_ACTIONS, DroneTypeProfile


def test_fixed_wing_cannot_select_hover_like_actions(
    fixed_wing_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(fixed_wing_profile)
    actions = set(_movement_actions_for(runtime, fixed_wing_profile))

    assert "SLOW_APPROACH" not in actions
    assert "TURN_180" not in actions
    assert "TURN_RANDOM_ANGLE" not in actions
    assert "RETURN_TO_AREA" in actions


def test_multirotor_can_select_sharp_and_loiter_actions(
    light_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(light_profile)
    actions = set(_movement_actions_for(runtime, light_profile))

    assert "TURN_180" in actions
    assert "TURN_RANDOM_ANGLE" in actions
    assert "SLOW_APPROACH" not in actions
    assert "LOITER_CIRCLE" in actions


def test_relay_prefers_stable_or_loiter_actions(
    profiles: dict[str, DroneTypeProfile],
) -> None:
    relay_profile = profiles["RELAY_UAV_SIM"]
    runtime = make_runtime(relay_profile)
    actions = set(_movement_actions_for(runtime, relay_profile))

    assert actions == {
        "LOITER_CIRCLE",
        "HOLD_HEADING",
        "WIDE_LEFT_ARC",
        "WIDE_RIGHT_ARC",
        "RETURN_TO_AREA",
    }


def test_vtol_actions_depend_on_flight_mode(
    profiles: dict[str, DroneTypeProfile],
) -> None:
    vtol_profile = profiles["VTOL_FIXED_WING_MAPPING"]

    mission_runtime = make_runtime(vtol_profile, flight_mode="MISSION")
    mission_actions = set(_movement_actions_for(mission_runtime, vtol_profile))
    assert "RETURN_TO_AREA" in mission_actions
    assert "SLOW_APPROACH" not in mission_actions

    takeoff_runtime = make_runtime(vtol_profile, flight_mode="TAKEOFF")
    takeoff_actions = set(_movement_actions_for(takeoff_runtime, vtol_profile))
    assert "SLOW_APPROACH" not in takeoff_actions
    assert "TURN_LEFT" in takeoff_actions


def test_selected_actions_stay_in_their_own_categories(
    light_profile: DroneTypeProfile,
) -> None:
    runtime = make_runtime(light_profile)
    rng = Random(12345)

    for _index in range(20):
        selected = choose_next_actions(runtime, light_profile, rng)

        assert selected.movement_action in MOVEMENT_ACTIONS
        assert selected.altitude_action in ALTITUDE_ACTIONS
        assert selected.speed_action in SPEED_ACTIONS
        assert selected.movement_action not in SPEED_ACTIONS
