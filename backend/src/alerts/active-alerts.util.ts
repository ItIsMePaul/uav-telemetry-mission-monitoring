import { AlertSeverity, AlertType } from '@prisma/client';
import { highestSeverity, SeverityName } from '../common/utils/math.util';

export type ActiveAlertLike = {
  id: string;
  droneId: string;
  type: AlertType;
  severity: AlertSeverity;
  resolved?: boolean;
};

export type ActiveAlertState<T extends ActiveAlertLike> = {
  alerts: T[];
  alertsByDroneId: Map<string, T[]>;
  activeAlertTypesByDroneId: Map<string, AlertType[]>;
  alertSeverityByDroneId: Map<string, AlertSeverity | null>;
  warningAlerts: number;
  criticalAlerts: number;
};

export function buildActiveAlertState<T extends ActiveAlertLike>(
  alerts: T[],
  liveDroneIds?: Iterable<string>,
): ActiveAlertState<T> {
  const liveDroneIdSet =
    liveDroneIds === undefined ? null : new Set(liveDroneIds);
  const dedupedAlerts = new Map<string, T>();

  for (const alert of alerts) {
    if (alert.resolved === true) {
      continue;
    }
    if (liveDroneIdSet !== null && !liveDroneIdSet.has(alert.droneId)) {
      continue;
    }
    dedupedAlerts.set(alert.id, alert);
  }

  const activeAlerts = Array.from(dedupedAlerts.values());
  const alertsByDroneId = new Map<string, T[]>();

  for (const alert of activeAlerts) {
    const droneAlerts = alertsByDroneId.get(alert.droneId) ?? [];
    droneAlerts.push(alert);
    alertsByDroneId.set(alert.droneId, droneAlerts);
  }

  const activeAlertTypesByDroneId = new Map<string, AlertType[]>();
  const alertSeverityByDroneId = new Map<string, AlertSeverity | null>();

  for (const [droneId, droneAlerts] of alertsByDroneId) {
    activeAlertTypesByDroneId.set(
      droneId,
      Array.from(new Set(droneAlerts.map((alert) => alert.type))),
    );
    alertSeverityByDroneId.set(droneId, activeAlertSeverity(droneAlerts));
  }

  return {
    alerts: activeAlerts,
    alertsByDroneId,
    activeAlertTypesByDroneId,
    alertSeverityByDroneId,
    warningAlerts: activeAlerts.filter(
      (alert) => alert.severity === AlertSeverity.WARNING,
    ).length,
    criticalAlerts: activeAlerts.filter(
      (alert) => alert.severity === AlertSeverity.CRITICAL,
    ).length,
  };
}

export function activeAlertSeverity<T extends ActiveAlertLike>(
  alerts: T[],
): AlertSeverity | null {
  return highestSeverity(
    alerts.map((alert) => alert.severity as SeverityName),
  ) as
    | AlertSeverity
    | null;
}
