export type TelemetryIngestResult = {
  accepted: boolean;
  telemetryId?: string;
  missionId: string;
  droneId: string;
  alertsCreated: string[];
  error?: string;
};

export type BatchTelemetryResult = {
  accepted: boolean;
  received: number;
  saved: number;
  failed: number;
  results: TelemetryIngestResult[];
};
