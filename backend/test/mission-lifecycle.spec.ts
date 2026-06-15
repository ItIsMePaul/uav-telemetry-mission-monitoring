import assert from 'node:assert/strict';
import { ConnectionStatus, DroneStatus, MissionStatus } from '@prisma/client';
import { FleetService } from '../src/fleet/fleet.service';
import {
  canTransitionMissionStatus,
  deriveFleetTerminalStatus,
} from '../src/missions/mission-lifecycle.util';
import { MissionsService } from '../src/missions/missions.service';

type MissionRow = {
  id: string;
  fleetMissionId: string | null;
  droneId: string;
  name: string;
  routeName: string | null;
  scenarioName: string | null;
  status: MissionStatus;
  startTime: Date | null;
  endTime: Date | null;
  totalDistanceM: number;
  alertCount: number;
};

type FleetMissionRow = {
  id: string;
  name: string;
  status: MissionStatus;
  startTime: Date | null;
  endTime: Date | null;
};

type DroneRow = {
  id: string;
  status: DroneStatus;
  lastSeenAt: Date | null;
  lastBatteryPct: number | null;
  lastSignalQualityPct: number | null;
  lastConnectionStatus: ConnectionStatus | null;
};

function missionRow(
  id: string,
  status: MissionStatus,
  override: Partial<MissionRow> = {},
): MissionRow {
  return {
    id,
    fleetMissionId: null,
    droneId: 'uav-001',
    name: id,
    routeName: null,
    scenarioName: null,
    status,
    startTime: new Date('2026-06-12T10:00:00.000Z'),
    endTime: null,
    totalDistanceM: 0,
    alertCount: 0,
    ...override,
  };
}

function fleetMissionRow(
  id: string,
  status: MissionStatus,
  override: Partial<FleetMissionRow> = {},
): FleetMissionRow {
  return {
    id,
    name: id,
    status,
    startTime: new Date('2026-06-12T10:00:00.000Z'),
    endTime: null,
    ...override,
  };
}

function droneRow(id: string, override: Partial<DroneRow> = {}): DroneRow {
  return {
    id,
    status: DroneStatus.ACTIVE,
    lastSeenAt: new Date('2026-06-12T10:01:00.000Z'),
    lastBatteryPct: 75,
    lastSignalQualityPct: 95,
    lastConnectionStatus: ConnectionStatus.ONLINE,
    ...override,
  };
}

class FakePrisma {
  missions = new Map<string, MissionRow>();
  fleetMissions = new Map<string, FleetMissionRow>();
  drones = new Map<string, DroneRow>();

  mission = {} as any;
  fleetMission = {} as any;
  drone = {} as any;
  alert = {} as any;

  constructor() {
    this.mission = {
      findUnique: async ({ where }: any) => this.missions.get(where.id) ?? null,
      findMany: async ({ where }: any = {}) =>
        Array.from(this.missions.values()).filter((mission) => {
          if (where?.fleetMissionId !== undefined) {
            return mission.fleetMissionId === where.fleetMissionId;
          }
          return true;
        }),
      update: async ({ where, data }: any) => {
        const existing = this.missions.get(where.id);
        assert(existing, `missing mission ${where.id}`);
        const updated = { ...existing, ...cleanData(data) };
        this.missions.set(where.id, updated);
        return updated;
      },
      create: async ({ data }: any) => {
        const created = missionRow(data.id, data.status, {
          fleetMissionId: data.fleetMissionId ?? null,
          droneId: data.droneId,
          name: data.name,
          routeName: data.routeName ?? null,
          scenarioName: data.scenarioName ?? null,
          startTime: data.startTime ?? null,
          endTime: data.endTime ?? null,
        });
        this.missions.set(created.id, created);
        return created;
      },
      count: async ({ where }: any = {}) =>
        Array.from(this.missions.values()).filter((mission) => {
          if (where?.status !== undefined && mission.status !== where.status) {
            return false;
          }
          if (where?.droneId !== undefined && mission.droneId !== where.droneId) {
            return false;
          }
          return true;
        }).length,
    };

    this.fleetMission = {
      findUnique: async ({ where, include }: any) => {
        const fleetMission = this.fleetMissions.get(where.id);
        if (!fleetMission) return null;
        if (include?.missions) {
          return {
            ...fleetMission,
            missions: Array.from(this.missions.values()).filter(
              (mission) => mission.fleetMissionId === fleetMission.id,
            ),
          };
        }
        return fleetMission;
      },
      update: async ({ where, data }: any) => {
        const existing = this.fleetMissions.get(where.id);
        assert(existing, `missing fleet mission ${where.id}`);
        const updated = { ...existing, ...cleanData(data) };
        this.fleetMissions.set(where.id, updated);
        return updated;
      },
      create: async ({ data }: any) => {
        const created = fleetMissionRow(data.id, data.status, {
          name: data.name,
          startTime: data.startTime ?? null,
          endTime: data.endTime ?? null,
        });
        this.fleetMissions.set(created.id, created);
        return created;
      },
    };

    this.drone = {
      findUnique: async ({ where }: any) => this.drones.get(where.id) ?? null,
      findMany: async () => Array.from(this.drones.values()),
      update: async ({ where, data }: any) => {
        const existing = this.drones.get(where.id);
        assert(existing, `missing drone ${where.id}`);
        const updated = { ...existing, ...cleanData(data) };
        this.drones.set(where.id, updated);
        return updated;
      },
    };
    this.alert = {
      findMany: async () => [],
    };
  }

  async $transaction<T>(callback: (tx: this) => Promise<T>): Promise<T> {
    return callback(this);
  }
}

function cleanData(data: Record<string, unknown>) {
  return Object.fromEntries(
    Object.entries(data).filter(([, value]) => value !== undefined),
  );
}

function createService(fake: FakePrisma) {
  const emitted: Array<{ event: string; id: string; status?: string }> = [];
  const gateway = {
    emitMissionStatus: (id: string, _droneId: string, status: MissionStatus) => {
      emitted.push({ event: 'mission.status', id, status });
    },
    emitFleetMissionStatus: (id: string, status: MissionStatus) => {
      emitted.push({ event: 'fleet-mission.status', id, status });
    },
    emitDroneStatus: (id: string, status: DroneStatus) => {
      emitted.push({ event: 'drone.status', id, status });
    },
    emitFleetSnapshot: () => {
      emitted.push({ event: 'fleet.snapshot', id: 'fleet' });
    },
  };
  const dronesService = {
    ensureForTelemetry: async () => ({}),
  };
  const fleetService = {
    buildSnapshot: async () => ({
      timestamp: new Date('2026-06-12T10:02:00.000Z').toISOString(),
      summary: {
        totalDrones: fake.drones.size,
        activeDrones: 0,
        offlineDrones: fake.drones.size,
        activeMissions: 0,
        warningAlerts: 0,
        criticalAlerts: 0,
        averageBatteryPct: null,
        averageSignalQualityPct: null,
      },
      drones: [],
      activeAlerts: [],
    }),
  };

  return {
    service: new MissionsService(
      fake as any,
      dronesService as any,
      fleetService as any,
      gateway as any,
    ),
    emitted,
  };
}

async function testMissionTransitions() {
  assert.equal(
    canTransitionMissionStatus(MissionStatus.RUNNING, MissionStatus.COMPLETED),
    true,
  );
  assert.equal(
    canTransitionMissionStatus(MissionStatus.COMPLETED, MissionStatus.RUNNING),
    false,
  );

  const fake = new FakePrisma();
  fake.missions.set('mission-complete', missionRow('mission-complete', MissionStatus.RUNNING));
  fake.missions.set('mission-abort', missionRow('mission-abort', MissionStatus.RUNNING));
  fake.missions.set('mission-fail', missionRow('mission-fail', MissionStatus.RUNNING));
  const { service, emitted } = createService(fake);

  const completed = await service.completeMission('mission-complete');
  const aborted = await service.abortMission('mission-abort');
  const failed = await service.failMission('mission-fail');

  assert.equal(completed.status, MissionStatus.COMPLETED);
  assert.equal(aborted.status, MissionStatus.ABORTED);
  assert.equal(failed.status, MissionStatus.FAILED);
  assert(completed.endTime instanceof Date);
  assert.equal(
    emitted.filter((event) => event.event === 'mission.status').length,
    3,
  );

  const previousEndTime = completed.endTime;
  const completedAgain = await service.completeMission('mission-complete');
  assert.equal(completedAgain.endTime, previousEndTime);
}

async function testTerminalTelemetryRejectedAndDroneReuseProtected() {
  const fake = new FakePrisma();
  fake.missions.set(
    'mission-terminal',
    missionRow('mission-terminal', MissionStatus.COMPLETED),
  );
  fake.missions.set('mission-owner', missionRow('mission-owner', MissionStatus.RUNNING));
  const { service } = createService(fake);

  await assert.rejects(() =>
    service.ensureForTelemetry('mission-terminal', 'uav-001', new Date()),
  );
  await assert.rejects(() =>
    service.ensureForTelemetry('mission-owner', 'uav-999', new Date()),
  );
}

async function testFleetMissionTransitionsAndDerivation() {
  const fake = new FakePrisma();
  fake.fleetMissions.set('fleet-001', fleetMissionRow('fleet-001', MissionStatus.RUNNING));
  fake.missions.set(
    'mission-a',
    missionRow('mission-a', MissionStatus.RUNNING, {
      fleetMissionId: 'fleet-001',
      droneId: 'uav-001',
    }),
  );
  fake.missions.set(
    'mission-b',
    missionRow('mission-b', MissionStatus.ABORTED, {
      fleetMissionId: 'fleet-001',
      droneId: 'uav-002',
      endTime: new Date('2026-06-12T10:01:00.000Z'),
    }),
  );
  const { service } = createService(fake);

  const fleet = await service.completeFleetMission('fleet-001');
  assert.equal(fleet.status, MissionStatus.COMPLETED);
  assert.equal(fake.missions.get('mission-a')?.status, MissionStatus.COMPLETED);
  assert.equal(fake.missions.get('mission-b')?.status, MissionStatus.ABORTED);

  fake.fleetMissions.set('fleet-002', fleetMissionRow('fleet-002', MissionStatus.RUNNING));
  fake.missions.set(
    'mission-c',
    missionRow('mission-c', MissionStatus.RUNNING, {
      fleetMissionId: 'fleet-002',
      droneId: 'uav-003',
    }),
  );
  fake.missions.set(
    'mission-d',
    missionRow('mission-d', MissionStatus.RUNNING, {
      fleetMissionId: 'fleet-002',
      droneId: 'uav-004',
    }),
  );

  await service.completeMission('mission-c');
  assert.equal(fake.fleetMissions.get('fleet-002')?.status, MissionStatus.RUNNING);
  await service.failMission('mission-d');
  assert.equal(fake.fleetMissions.get('fleet-002')?.status, MissionStatus.FAILED);

  assert.equal(
    deriveFleetTerminalStatus([
      MissionStatus.COMPLETED,
      MissionStatus.ABORTED,
    ]),
    MissionStatus.ABORTED,
  );
}

async function testActiveMissionCountDecreases() {
  const fake = new FakePrisma();
  fake.missions.set('mission-active', missionRow('mission-active', MissionStatus.RUNNING));
  const { service } = createService(fake);
  const fleetService = new FleetService(fake as any);

  assert.equal((await fleetService.getSummary()).activeMissions, 1);
  await service.completeMission('mission-active');
  assert.equal((await fleetService.getSummary()).activeMissions, 0);
}

async function testDroneMarkedOfflineAfterLastMissionStops() {
  const fake = new FakePrisma();
  fake.drones.set('uav-001', droneRow('uav-001'));
  fake.missions.set('mission-active', missionRow('mission-active', MissionStatus.RUNNING));
  const { service, emitted } = createService(fake);

  await service.completeMission('mission-active');

  const drone = fake.drones.get('uav-001');
  assert.equal(drone?.status, DroneStatus.OFFLINE);
  assert.equal(drone?.lastConnectionStatus, ConnectionStatus.LOST);
  assert.deepEqual(
    emitted
      .filter((event) => event.event === 'drone.status')
      .map((event) => [event.id, event.status]),
    [['uav-001', DroneStatus.OFFLINE]],
  );
  assert.equal(
    emitted.filter((event) => event.event === 'fleet.snapshot').length,
    1,
  );
}

async function main() {
  await testMissionTransitions();
  await testTerminalTelemetryRejectedAndDroneReuseProtected();
  await testFleetMissionTransitionsAndDerivation();
  await testActiveMissionCountDecreases();
  await testDroneMarkedOfflineAfterLastMissionStops();

  console.log('mission lifecycle tests passed');
}

void main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
