import { ConnectionStatus, FlightMode, GpsFixType } from '@prisma/client';
import {
  IsBoolean,
  IsEnum,
  IsISO8601,
  IsInt,
  IsLatitude,
  IsLongitude,
  IsNotEmpty,
  IsNumber,
  IsString,
  Max,
  Min,
} from 'class-validator';

export class CreateTelemetryDto {
  @IsString()
  @IsNotEmpty()
  missionId: string;

  @IsString()
  @IsNotEmpty()
  droneId: string;

  @IsISO8601()
  timestamp: string;

  @IsLatitude()
  lat: number;

  @IsLongitude()
  lon: number;

  @IsNumber()
  altitudeM: number;

  @IsNumber()
  speedMps: number;

  @IsNumber()
  verticalSpeedMps: number;

  @IsNumber()
  @Min(0)
  @Max(360)
  headingDeg: number;

  @IsNumber()
  @Min(0)
  @Max(100)
  batteryPct: number;

  @IsNumber()
  temperatureC: number;

  @IsNumber()
  @Min(0)
  @Max(100)
  signalQualityPct: number;

  @IsInt()
  @Min(0)
  @Max(32)
  gpsSatellites: number;

  @IsEnum(GpsFixType)
  gpsFixType: GpsFixType;

  @IsEnum(FlightMode)
  flightMode: FlightMode;

  @IsEnum(ConnectionStatus)
  connectionStatus: ConnectionStatus;

  @IsBoolean()
  armed: boolean;
}
