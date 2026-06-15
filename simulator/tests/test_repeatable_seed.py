from __future__ import annotations

from drone_simulator import derive_drone_seed
from fleet_simulator import MultiDroneSimulator
from profile_loader import load_drone_type_profiles
from scenario_loader import load_scenario


def _packets_for_seed(seed: int) -> list[dict[str, object]]:
    scenario = load_scenario("scenarios/single_random.json", seed_override=seed)
    profiles = load_drone_type_profiles()
    fleet = MultiDroneSimulator.from_scenario(scenario, profiles)

    packets: list[dict[str, object]] = []
    for tick in range(10):
        result = fleet.tick(
            dt_sec=1,
            timestamp=f"2026-06-03T00:00:{tick + 1:02d}.000Z",
        )
        packets.extend(packet.to_contract_dict() for packet in result.packets)

    return packets


def test_same_seed_gives_same_action_sequence() -> None:
    assert _packets_for_seed(12345) == _packets_for_seed(12345)


def test_different_seed_changes_action_sequence() -> None:
    assert _packets_for_seed(111) != _packets_for_seed(222)


def test_drone_seed_uses_stable_hash_material() -> None:
    first = derive_drone_seed(12345, "uav-001")
    second = derive_drone_seed(12345, "uav-001")
    third = derive_drone_seed(12345, "uav-002")

    assert first == second
    assert first != third
