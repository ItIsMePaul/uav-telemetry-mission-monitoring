import { BadRequestException } from '@nestjs/common';

export function parseTelemetryTimestamp(value: string): Date {
  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    throw new BadRequestException('timestamp must be a valid ISO date string');
  }

  return date;
}

export function isoNow(): string {
  return new Date().toISOString();
}
