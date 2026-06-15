import { Injectable, NotFoundException } from '@nestjs/common';
import { DroneTypeProfile } from '@prisma/client';
import { PrismaService } from '../database/prisma.service';

@Injectable()
export class DroneTypesService {
  constructor(private readonly prisma: PrismaService) {}

  async list() {
    const items = await this.prisma.droneTypeProfile.findMany({
      orderBy: { code: 'asc' },
    });

    return { items };
  }

  async getRequired(code: string): Promise<DroneTypeProfile> {
    const profile = await this.prisma.droneTypeProfile.findUnique({
      where: { code },
    });

    if (!profile) {
      throw new NotFoundException(`drone type profile not found: ${code}`);
    }

    return profile;
  }

  async getDefaultProfile(): Promise<DroneTypeProfile> {
    const code = process.env.DEFAULT_DRONE_TYPE_CODE ?? 'LIGHT_QUAD_RECON';
    return this.getRequired(code);
  }
}
