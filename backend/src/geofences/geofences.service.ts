import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../database/prisma.service';
import { CreateGeofenceDto } from './dto/create-geofence.dto';

@Injectable()
export class GeofencesService {
  constructor(private readonly prisma: PrismaService) {}

  create(dto: CreateGeofenceDto) {
    if (dto.id) {
      return this.prisma.geofence.upsert({
        where: { id: dto.id },
        update: {
          name: dto.name,
          polygonJson: dto.polygonJson as Prisma.InputJsonValue,
          active: dto.active ?? true,
        },
        create: {
          id: dto.id,
          name: dto.name,
          polygonJson: dto.polygonJson as Prisma.InputJsonValue,
          active: dto.active ?? true,
        },
      });
    }

    return this.prisma.geofence.create({
      data: {
        name: dto.name,
        polygonJson: dto.polygonJson as Prisma.InputJsonValue,
        active: dto.active ?? true,
      },
    });
  }

  async list() {
    const items = await this.prisma.geofence.findMany({
      orderBy: { createdAt: 'desc' },
    });

    return { items };
  }

  listActive() {
    return this.prisma.geofence.findMany({
      where: { active: true },
      orderBy: { createdAt: 'desc' },
    });
  }
}
