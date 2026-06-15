-- CreateEnum
CREATE TYPE "MissionStatus" AS ENUM ('CREATED', 'RUNNING', 'PAUSED', 'COMPLETED', 'FAILED', 'ABORTED');

-- CreateEnum
CREATE TYPE "DroneStatus" AS ENUM ('IDLE', 'ACTIVE', 'OFFLINE', 'MAINTENANCE');

-- CreateEnum
CREATE TYPE "FlightMode" AS ENUM ('IDLE', 'TAKEOFF', 'MISSION', 'RETURN_HOME', 'LANDING', 'LANDED');

-- CreateEnum
CREATE TYPE "ConnectionStatus" AS ENUM ('ONLINE', 'DEGRADED', 'LOST');

-- CreateEnum
CREATE TYPE "GpsFixType" AS ENUM ('NO_FIX', 'TWO_D', 'THREE_D');

-- CreateEnum
CREATE TYPE "AlertType" AS ENUM ('LOW_BATTERY', 'CRITICAL_BATTERY', 'GEOFENCE_BREACH', 'LOST_TELEMETRY', 'HIGH_TEMPERATURE', 'LOW_SIGNAL', 'GPS_WEAK', 'DRONE_LIMIT_EXCEEDED');

-- CreateEnum
CREATE TYPE "AlertSeverity" AS ENUM ('INFO', 'WARNING', 'CRITICAL');

-- CreateTable
CREATE TABLE "DroneTypeProfile" (
    "code" TEXT NOT NULL,
    "displayName" TEXT NOT NULL,
    "platformClass" TEXT NOT NULL,
    "description" TEXT,
    "limits" JSONB NOT NULL,
    "battery" JSONB NOT NULL,
    "alertThresholds" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "DroneTypeProfile_pkey" PRIMARY KEY ("code")
);

-- CreateTable
CREATE TABLE "Drone" (
    "id" TEXT NOT NULL,
    "callsign" TEXT NOT NULL,
    "model" TEXT,
    "typeCode" TEXT NOT NULL,
    "status" "DroneStatus" NOT NULL DEFAULT 'IDLE',
    "lastSeenAt" TIMESTAMP(3),
    "lastLat" DOUBLE PRECISION,
    "lastLon" DOUBLE PRECISION,
    "lastBatteryPct" DOUBLE PRECISION,
    "lastSignalQualityPct" DOUBLE PRECISION,
    "lastConnectionStatus" "ConnectionStatus",
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Drone_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "FleetMission" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "status" "MissionStatus" NOT NULL DEFAULT 'CREATED',
    "startTime" TIMESTAMP(3),
    "endTime" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "FleetMission_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Mission" (
    "id" TEXT NOT NULL,
    "fleetMissionId" TEXT,
    "droneId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "routeName" TEXT,
    "scenarioName" TEXT,
    "status" "MissionStatus" NOT NULL DEFAULT 'CREATED',
    "startTime" TIMESTAMP(3),
    "endTime" TIMESTAMP(3),
    "totalDistanceM" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "alertCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Mission_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "TelemetryPoint" (
    "id" TEXT NOT NULL,
    "missionId" TEXT NOT NULL,
    "droneId" TEXT NOT NULL,
    "timestamp" TIMESTAMP(3) NOT NULL,
    "lat" DOUBLE PRECISION NOT NULL,
    "lon" DOUBLE PRECISION NOT NULL,
    "altitudeM" DOUBLE PRECISION NOT NULL,
    "speedMps" DOUBLE PRECISION NOT NULL,
    "verticalSpeedMps" DOUBLE PRECISION NOT NULL,
    "headingDeg" DOUBLE PRECISION NOT NULL,
    "batteryPct" DOUBLE PRECISION NOT NULL,
    "temperatureC" DOUBLE PRECISION NOT NULL,
    "signalQualityPct" DOUBLE PRECISION NOT NULL,
    "gpsSatellites" INTEGER NOT NULL,
    "gpsFixType" "GpsFixType" NOT NULL,
    "flightMode" "FlightMode" NOT NULL,
    "connectionStatus" "ConnectionStatus" NOT NULL,
    "armed" BOOLEAN NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "TelemetryPoint_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Alert" (
    "id" TEXT NOT NULL,
    "missionId" TEXT NOT NULL,
    "droneId" TEXT NOT NULL,
    "type" "AlertType" NOT NULL,
    "severity" "AlertSeverity" NOT NULL,
    "message" TEXT NOT NULL,
    "timestamp" TIMESTAMP(3) NOT NULL,
    "resolved" BOOLEAN NOT NULL DEFAULT false,
    "resolvedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Alert_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Geofence" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "polygonJson" JSONB NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Geofence_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "Drone_typeCode_idx" ON "Drone"("typeCode");

-- CreateIndex
CREATE INDEX "Drone_status_idx" ON "Drone"("status");

-- CreateIndex
CREATE INDEX "Drone_lastSeenAt_idx" ON "Drone"("lastSeenAt");

-- CreateIndex
CREATE INDEX "FleetMission_status_idx" ON "FleetMission"("status");

-- CreateIndex
CREATE INDEX "FleetMission_startTime_idx" ON "FleetMission"("startTime");

-- CreateIndex
CREATE INDEX "Mission_fleetMissionId_idx" ON "Mission"("fleetMissionId");

-- CreateIndex
CREATE INDEX "Mission_droneId_idx" ON "Mission"("droneId");

-- CreateIndex
CREATE INDEX "Mission_status_idx" ON "Mission"("status");

-- CreateIndex
CREATE INDEX "Mission_startTime_idx" ON "Mission"("startTime");

-- CreateIndex
CREATE INDEX "TelemetryPoint_missionId_timestamp_idx" ON "TelemetryPoint"("missionId", "timestamp");

-- CreateIndex
CREATE INDEX "TelemetryPoint_droneId_timestamp_idx" ON "TelemetryPoint"("droneId", "timestamp");

-- CreateIndex
CREATE INDEX "TelemetryPoint_missionId_droneId_timestamp_idx" ON "TelemetryPoint"("missionId", "droneId", "timestamp");

-- CreateIndex
CREATE INDEX "TelemetryPoint_timestamp_idx" ON "TelemetryPoint"("timestamp");

-- CreateIndex
CREATE INDEX "Alert_missionId_idx" ON "Alert"("missionId");

-- CreateIndex
CREATE INDEX "Alert_droneId_idx" ON "Alert"("droneId");

-- CreateIndex
CREATE INDEX "Alert_missionId_droneId_idx" ON "Alert"("missionId", "droneId");

-- CreateIndex
CREATE INDEX "Alert_type_idx" ON "Alert"("type");

-- CreateIndex
CREATE INDEX "Alert_severity_idx" ON "Alert"("severity");

-- CreateIndex
CREATE INDEX "Alert_resolved_idx" ON "Alert"("resolved");

-- CreateIndex
CREATE INDEX "Geofence_active_idx" ON "Geofence"("active");

-- AddForeignKey
ALTER TABLE "Drone" ADD CONSTRAINT "Drone_typeCode_fkey" FOREIGN KEY ("typeCode") REFERENCES "DroneTypeProfile"("code") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Mission" ADD CONSTRAINT "Mission_fleetMissionId_fkey" FOREIGN KEY ("fleetMissionId") REFERENCES "FleetMission"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Mission" ADD CONSTRAINT "Mission_droneId_fkey" FOREIGN KEY ("droneId") REFERENCES "Drone"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "TelemetryPoint" ADD CONSTRAINT "TelemetryPoint_missionId_fkey" FOREIGN KEY ("missionId") REFERENCES "Mission"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "TelemetryPoint" ADD CONSTRAINT "TelemetryPoint_droneId_fkey" FOREIGN KEY ("droneId") REFERENCES "Drone"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Alert" ADD CONSTRAINT "Alert_missionId_fkey" FOREIGN KEY ("missionId") REFERENCES "Mission"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Alert" ADD CONSTRAINT "Alert_droneId_fkey" FOREIGN KEY ("droneId") REFERENCES "Drone"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
