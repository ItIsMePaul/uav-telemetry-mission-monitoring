export type GeoPoint = {
  lat: number;
  lon: number;
};

const EARTH_RADIUS_M = 6_371_000;

export function distanceMeters(left: GeoPoint, right: GeoPoint): number {
  const lat1 = degreesToRadians(left.lat);
  const lat2 = degreesToRadians(right.lat);
  const deltaLat = degreesToRadians(right.lat - left.lat);
  const deltaLon = degreesToRadians(right.lon - left.lon);

  const a =
    Math.sin(deltaLat / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(deltaLon / 2) ** 2;
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return EARTH_RADIUS_M * c;
}

export function pointInPolygon(point: GeoPoint, polygon: GeoPoint[]): boolean {
  if (polygon.length < 3) {
    return false;
  }

  let inside = false;

  for (let index = 0, previous = polygon.length - 1; index < polygon.length; previous = index++) {
    const currentPoint = polygon[index];
    const previousPoint = polygon[previous];
    const crossesLatitude =
      currentPoint.lon > point.lon !== previousPoint.lon > point.lon;

    if (!crossesLatitude) {
      continue;
    }

    const intersectionLat =
      ((previousPoint.lat - currentPoint.lat) * (point.lon - currentPoint.lon)) /
        (previousPoint.lon - currentPoint.lon) +
      currentPoint.lat;

    if (point.lat < intersectionLat) {
      inside = !inside;
    }
  }

  return inside;
}

function degreesToRadians(value: number): number {
  return (value * Math.PI) / 180;
}
