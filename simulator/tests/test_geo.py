from __future__ import annotations

import pytest

from geo import (
    bearing_deg,
    distance_m,
    move_position,
    normalize_heading,
    normalize_longitude,
    shortest_angle_diff,
)


def test_heading_zero_moves_north() -> None:
    start_lat = 49.8397
    start_lon = 24.0297
    lat, lon = move_position(start_lat, start_lon, 0, 100)

    assert lat > start_lat
    assert lon == pytest.approx(start_lon)
    assert distance_m(start_lat, start_lon, lat, lon) == pytest.approx(100, abs=0.1)


def test_heading_ninety_moves_east() -> None:
    start_lat = 49.8397
    start_lon = 24.0297
    lat, lon = move_position(start_lat, start_lon, 90, 100)

    assert lat == pytest.approx(start_lat)
    assert lon > start_lon
    assert bearing_deg(start_lat, start_lon, lat, lon) == pytest.approx(90, abs=0.1)


def test_heading_normalization_wraps_into_standard_range() -> None:
    assert normalize_heading(-10) == 350
    assert normalize_heading(360) == 0
    assert normalize_heading(725) == 5


def test_longitude_normalization_uses_half_open_range() -> None:
    assert normalize_longitude(180) == -180
    assert normalize_longitude(181) == -179
    assert normalize_longitude(-181) == 179


def test_shortest_angle_diff_handles_zero_crossing() -> None:
    assert shortest_angle_diff(350, 10) == 20
    assert shortest_angle_diff(10, 350) == -20
    assert shortest_angle_diff(0, 180) == 180
