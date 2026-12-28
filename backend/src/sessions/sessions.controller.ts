import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Put,
  Query,
  Res,
  StreamableFile,
} from "@nestjs/common";
import { UserRole } from "@prisma/client";
import { Response } from "express";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Roles } from "../common/decorators/roles.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { BulkAttendanceDto } from "./dto/bulk-attendance.dto";
import { CreateSessionDto } from "./dto/create-session.dto";
import { SetIntentDto } from "./dto/set-intent.dto";
import { UpdateIntervalsDto } from "./dto/update-intervals.dto";
import { UpdateOrderDto } from "./dto/update-order.dto";
import { UpdateSessionSettingsDto } from "./dto/update-session-settings.dto";
import { SessionsService } from "./sessions.service";

@Controller("sessions")
export class SessionsController {
  constructor(private readonly sessions: SessionsService) {}

  @Roles(UserRole.GESTOR, UserRole.LIDER_MONITORIA)
  @Get()
  list() {
    return this.sessions.list();
  }

  @Get("today")
  today(@CurrentUser() user: AuthorizedUser) {
    return this.sessions.today(user);
  }

  @Get(":id")
  byId(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.byId(id, user);
  }

  @Roles(UserRole.GESTOR)
  @Get(":id/forecast")
  forecast(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.forecast(id, user);
  }

  @Roles(UserRole.GESTOR)
  @Post()
  create(@Body() dto: CreateSessionDto, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.create(dto, user.id);
  }

  @Roles(UserRole.ALUNO, UserRole.MONITORIA_GERAL, UserRole.LIDER_MONITORIA)
  @Post(":id/intents/me")
  setOwnIntent(
    @Param("id") id: string,
    @Body() dto: SetIntentDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.setOwnIntent(id, dto, user);
  }

  @Roles(UserRole.GESTOR, UserRole.REPRESENTANTE)
  @Get(":id/attendance/classroom")
  classroomAttendance(
    @Param("id") id: string,
    @Query("classroomId") classroomId: string | undefined,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.classroomAttendance(id, classroomId, user);
  }

  @Roles(UserRole.GESTOR, UserRole.REPRESENTANTE)
  @Post(":id/attendance/bulk")
  setBulkAttendance(
    @Param("id") id: string,
    @Body() dto: BulkAttendanceDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.setBulkAttendance(id, dto, user);
  }

  @Roles(UserRole.GESTOR)
  @Get(":id/attendance/details")
  attendanceDetails(@Param("id") id: string) {
    return this.sessions.attendanceDetails(id);
  }

  @Roles(UserRole.GESTOR)
  @Get(":id/reports/attendance")
  async attendanceReport(
    @Param("id") id: string,
    @Query("format") format: string,
    @CurrentUser() user: AuthorizedUser,
    @Res({ passthrough: true }) response: Response,
  ): Promise<StreamableFile> {
    const report = await this.sessions.attendanceReport(id, format, user.id);
    response.setHeader("Content-Type", report.contentType);
    response.setHeader(
      "Content-Disposition",
      `attachment; filename="${report.filename}"`,
    );
    return new StreamableFile(report.buffer);
  }

  @Roles(UserRole.GESTOR, UserRole.MONITORIA_GERAL, UserRole.LIDER_MONITORIA)
  @Get(":id/monitor")
  monitor(@Param("id") id: string) {
    return this.sessions.monitor(id);
  }

  @Roles(UserRole.GESTOR, UserRole.LIDER_MONITORIA)
  @Put(":id/order")
  updateOrder(
    @Param("id") id: string,
    @Body() dto: UpdateOrderDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.updateOrder(id, dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Put(":id/intervals")
  updateIntervals(
    @Param("id") id: string,
    @Body() dto: UpdateIntervalsDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.updateIntervals(id, dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Patch(":id/settings")
  updateSettings(
    @Param("id") id: string,
    @Body() dto: UpdateSessionSettingsDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.sessions.updateSettings(id, dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/publish")
  publish(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.publish(id, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/start")
  start(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.start(id, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/pause")
  pause(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.pause(id, user.id);
  }

  @Roles(UserRole.GESTOR, UserRole.MONITORIA_GERAL, UserRole.LIDER_MONITORIA)
  @Post(":id/release-next")
  releaseNext(
    @Param("id") id: string,
    @CurrentUser() user: AuthorizedUser,
    @Body("releaseId") releaseId?: string,
  ) {
    return this.sessions.releaseNext(id, user, releaseId);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/reopen")
  reopen(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.reopen(id, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/undo-release")
  undoRelease(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.undoRelease(id, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post(":id/end")
  end(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.sessions.end(id, user.id);
  }
}
