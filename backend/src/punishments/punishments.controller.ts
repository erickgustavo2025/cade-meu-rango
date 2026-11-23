import { Body, Controller, Get, Param, Patch, Post } from "@nestjs/common";
import { UserRole } from "@prisma/client";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Roles } from "../common/decorators/roles.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { CreatePunishmentDto } from "./dto/create-punishment.dto";
import { PunishmentsService } from "./punishments.service";

@Roles(UserRole.GESTOR, UserRole.LIDER_MONITORIA)
@Controller("punishments")
export class PunishmentsController {
  constructor(private readonly punishments: PunishmentsService) {}

  @Get()
  list() {
    return this.punishments.list();
  }

  @Post()
  create(
    @Body() dto: CreatePunishmentDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.punishments.create(dto, user.id);
  }

  @Patch(":id/cancel")
  cancel(@Param("id") id: string, @CurrentUser() user: AuthorizedUser) {
    return this.punishments.cancel(id, user.id);
  }
}
