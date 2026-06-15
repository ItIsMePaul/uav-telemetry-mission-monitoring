import { Module } from '@nestjs/common';
import { AlertsController } from './alerts.controller';
import { AlertEngineService } from './alert-engine.service';
import { AlertsService } from './alerts.service';

@Module({
  controllers: [AlertsController],
  providers: [AlertEngineService, AlertsService],
  exports: [AlertEngineService, AlertsService],
})
export class AlertsModule {}
