import { PrismaClient } from '@prisma/client';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const prisma = new PrismaClient();

type ContractDroneType = {
  id: string;
  displayName: string;
  platformType: string;
  roleProfile: string;
  payloadProfile: string;
  capabilities: Record<string, unknown>;
  limits: Record<string, number>;
  batteryModel: Record<string, number>;
};

function alertThresholdsFor(profile: ContractDroneType) {
  return {
    lowBatteryPct: 25,
    criticalBatteryPct: 15,
    lowSignalPct: 45,
    lostSignalPct: 20,
    gpsWeakMinSatellites: 7,
    highTemperatureC: 80,
    minAltitudeM: profile.limits.minAltitudeM,
    maxAltitudeM: profile.limits.maxAltitudeM,
    minSpeedMps: profile.limits.minSpeedMps,
    maxSpeedMps: profile.limits.maxSpeedMps,
  };
}

async function main() {
  const profilePath = resolve(__dirname, '../../contracts/samples/drone-types.json');
  const profiles = JSON.parse(readFileSync(profilePath, 'utf-8')) as ContractDroneType[];

  for (const profile of profiles) {
    await prisma.droneTypeProfile.upsert({
      where: { code: profile.id },
      update: {
        displayName: profile.displayName,
        platformClass: profile.platformType,
        description: `${profile.roleProfile} / ${profile.payloadProfile}`,
        limits: profile.limits,
        battery: profile.batteryModel,
        alertThresholds: alertThresholdsFor(profile),
      },
      create: {
        code: profile.id,
        displayName: profile.displayName,
        platformClass: profile.platformType,
        description: `${profile.roleProfile} / ${profile.payloadProfile}`,
        limits: profile.limits,
        battery: profile.batteryModel,
        alertThresholds: alertThresholdsFor(profile),
      },
    });
  }

  console.log(`Seeded ${profiles.length} drone type profiles.`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
