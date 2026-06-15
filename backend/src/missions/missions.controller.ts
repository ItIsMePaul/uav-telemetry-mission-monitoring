import { Body, Controller, Get, Param, Post, Query } from '@nestjs/common';
import { ListMissionsQueryDto } from './dto/list-missions-query.dto';
import { MissionTransitionDto } from './dto/mission-transition.dto';
import { MissionTelemetryQueryDto } from './dto/mission-telemetry-query.dto';
import { StartFleetMissionDto } from './dto/start-fleet-mission.dto';
import { StartMissionDto } from './dto/start-mission.dto';
import { MissionsService } from './missions.service';

@Controller()
export class MissionsController {
  constructor(private readonly missionsService: MissionsService) {}

  @Post('missions/start')
  startMission(@Body() dto: StartMissionDto) {
    return this.missionsService.startMission(dto);
  }

  @Post('fleet-missions/start')
  startFleetMission(@Body() dto: StartFleetMissionDto) {
    return this.missionsService.startFleetMission(dto);
  }

  @Post('missions/:id/complete')
  completeMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.completeMission(id, dto);
  }

  @Post('missions/:id/abort')
  abortMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.abortMission(id, dto);
  }

  @Post('missions/:id/fail')
  failMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.failMission(id, dto);
  }

  @Post('fleet-missions/:id/complete')
  completeFleetMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.completeFleetMission(id, dto);
  }

  @Post('fleet-missions/:id/abort')
  abortFleetMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.abortFleetMission(id, dto);
  }

  @Post('fleet-missions/:id/fail')
  failFleetMission(
    @Param('id') id: string,
    @Body() dto: MissionTransitionDto,
  ) {
    return this.missionsService.failFleetMission(id, dto);
  }

  @Get('missions')
  listMissions(@Query() query: ListMissionsQueryDto) {
    return this.missionsService.listMissions(query);
  }

  @Get('missions/:id')
  getMission(@Param('id') id: string) {
    return this.missionsService.getMission(id);
  }

  @Get('missions/:id/telemetry')
  getMissionTelemetry(
    @Param('id') id: string,
    @Query() query: MissionTelemetryQueryDto,
  ) {
    return this.missionsService.getMissionTelemetry(
      id,
      query.limit ?? 100,
      query.offset ?? 0,
    );
  }

  @Get('fleet-missions/:id')
  getFleetMission(@Param('id') id: string) {
    return this.missionsService.getFleetMission(id);
  }

  @Get('fleet-missions/:id/telemetry')
  getFleetMissionTelemetry(@Param('id') id: string) {
    return this.missionsService.getFleetMissionTelemetry(id);
  }
}
