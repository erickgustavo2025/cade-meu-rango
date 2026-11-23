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
import { ClassroomsService } from "./classrooms.service";
import { CreateClassroomDto } from "./dto/create-classroom.dto";
import { UpdateClassroomDto } from "./dto/update-classroom.dto";

@Controller("classrooms")
export class ClassroomsController {
  constructor(private readonly classrooms: ClassroomsService) {}

  @Get()
  list(@Query("includeInactive") includeInactive?: string) {
    return this.classrooms.list(includeInactive === "true");
  }

  @Roles(UserRole.GESTOR)
  @Post()
  create(@Body() dto: CreateClassroomDto, @CurrentUser() user: AuthorizedUser) {
    return this.classrooms.create(dto, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Patch(":id")
  update(
    @Param("id") id: string,
    @Body() dto: UpdateClassroomDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.classrooms.update(id, dto, user.id);
  }
}
