# Geographic helpers for local simulator movement.

from __future__ import annotations

import math


# Mean Earth radius in meters; good enough for local movement simulation.
EARTH_RADIUS_M = 6_371_000


def normalize_heading(heading_deg: float) -> float:
    # Normal simulator heading range: 0 <= heading < 360.
    normalized = heading_deg % 360

    # Avoid printing "-0" or "-0.0" in summaries after floating-point math.
    if normalized == 0:
        return 0.0
    return normalized


def shortest_angle_diff(current_deg: float, target_deg: float) -> float:
    # Return the smallest signed turn from current heading to target heading.
    #
    # Positive means turn clockwise/right.
    # Negative means turn counterclockwise/left.
    #
    # Examples:
    # - current 350, target 10 => +20
    # - current 10, target 350 => -20
    #
    # The exact 180-degree case is equally valid in either direction. We return
    # +180 to keep that edge case deterministic and easy to read.
    diff = (normalize_heading(target_deg) - normalize_heading(current_deg) + 180) % 360 - 180
    if diff == -180:
        return 180.0
    return diff


def move_position(
    lat: float,
    lon: float,
    heading_deg: float,
    distance_meters: float,
) -> tuple[float, float]:
    # Local tangent-plane movement: 0 degrees is north, 90 is east.
    heading_rad = math.radians(normalize_heading(heading_deg))
    north_m = distance_meters * math.cos(heading_rad)
    east_m = distance_meters * math.sin(heading_rad)

    lat_rad = math.radians(lat)
    new_lat = lat + math.degrees(north_m / EARTH_RADIUS_M)

    # Longitude degrees get narrower near the poles because meridians converge.
    # Our scenarios are far from the poles, but this guard prevents division by
    # a near-zero number if someone later tests extreme coordinates.
    cos_lat = math.cos(lat_rad)
    if abs(cos_lat) < 1e-12:
        new_lon = lon
    else:
        new_lon = lon + math.degrees(east_m / (EARTH_RADIUS_M * cos_lat))

    return new_lat, normalize_longitude(new_lon)


def distance_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    # Haversine distance between two lat/lon points.
    #
    # This is used for checks like "how far is the drone from the scenario
    # center?" A haversine calculation is still compact, but more accurate than
    # trying to reverse the local movement approximation for arbitrary points.
    lat1_rad = math.radians(lat1)
    lat2_rad = math.radians(lat2)
    delta_lat = math.radians(lat2 - lat1)
    delta_lon = math.radians(lon2 - lon1)

    a = (
        math.sin(delta_lat / 2) ** 2
        + math.cos(lat1_rad) * math.cos(lat2_rad) * math.sin(delta_lon / 2) ** 2
    )
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return EARTH_RADIUS_M * c


def bearing_deg(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    # Initial bearing from point 1 to point 2, using the simulator heading
    # convention where north is 0 and east is 90.
    lat1_rad = math.radians(lat1)
    lat2_rad = math.radians(lat2)
    delta_lon = math.radians(lon2 - lon1)

    x = math.sin(delta_lon) * math.cos(lat2_rad)
    y = (
        math.cos(lat1_rad) * math.sin(lat2_rad)
        - math.sin(lat1_rad) * math.cos(lat2_rad) * math.cos(delta_lon)
    )

    return normalize_heading(math.degrees(math.atan2(x, y)))


def normalize_longitude(lon: float) -> float:
    # Keep longitude in the standard range:
    #
    #   -180 <= lon < 180
    #
    # This matters once movement accumulates over time. Without normalization, a
    # long simulation could drift past 180 degrees and create awkward map values.
    normalized = ((lon + 180) % 360) - 180
    if normalized == 0:
        return 0.0
    return normalized
