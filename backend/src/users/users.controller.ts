import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from "@nestjs/common";
import { UserRole } from "@prisma/client";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Roles } from "../common/decorators/roles.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { AssignMonitoringTeamDto } from "./dto/assign-monitoring-team.dto";
import { CreateUserDto } from "./dto/create-user.dto";
import { UpdateUserDto } from "./dto/update-user.dto";
import { UsersService } from "./users.service";

@Controller("users")
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Roles(UserRole.GESTOR)
  @Get()
  listAll() {
    return this.users.listAll();
  }

  @Roles(UserRole.GESTOR, UserRole.REPRESENTANTE)
  @Get("students")
  listStudents(
    @Query("classroomId") classroomId: string,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.users.listStudents(classroomId, user);
  }

  @Roles(UserRole.GESTOR)
  @Get("monitoring-team")
  monitoringTeam(@Query("candidates") candidates?: string) {
    return this.users.monitoringTeam(candidates !== "false");
  }

  @Roles(UserRole.GESTOR)
  @Patch("monitoring-team")
  assignMonitoringTeam(
    @Body() dto: AssignMonitoringTeamDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.users.assignMonitoringTeam(dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Post()
  create(@Body() dto: CreateUserDto, @CurrentUser() user: AuthorizedUser) {
    return this.users.create(dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Patch(":id")
  update(
    @Param("id") id: string,
    @Body() dto: UpdateUserDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.users.update(id, dto, user.id);
  }
}
