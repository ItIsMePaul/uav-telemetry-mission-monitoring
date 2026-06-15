import { MissionStatus } from '@prisma/client';

export const TERMINAL_MISSION_STATUSES = new Set<MissionStatus>([
  MissionStatus.COMPLETED,
  MissionStatus.ABORTED,
  MissionStatus.FAILED,
]);

export function isTerminalMissionStatus(status: MissionStatus): boolean {
  return TERMINAL_MISSION_STATUSES.has(status);
}

export function canTransitionMissionStatus(
  current: MissionStatus,
  target: MissionStatus,
): boolean {
  if (current === target) {
    return true;
  }

  if (current === MissionStatus.CREATED) {
    return target === MissionStatus.RUNNING || target === MissionStatus.ABORTED;
  }

  if (current === MissionStatus.RUNNING) {
    return (
      target === MissionStatus.COMPLETED ||
      target === MissionStatus.ABORTED ||
      target === MissionStatus.FAILED
    );
  }

  return false;
}

export function deriveFleetTerminalStatus(
  childStatuses: MissionStatus[],
): MissionStatus | null {
  if (
    childStatuses.length === 0 ||
    childStatuses.some((status) => !isTerminalMissionStatus(status))
  ) {
    return null;
  }

  if (childStatuses.some((status) => status === MissionStatus.FAILED)) {
    return MissionStatus.FAILED;
  }

  if (childStatuses.every((status) => status === MissionStatus.COMPLETED)) {
    return MissionStatus.COMPLETED;
  }

  if (childStatuses.some((status) => status === MissionStatus.ABORTED)) {
    return MissionStatus.ABORTED;
  }

  return null;
}
