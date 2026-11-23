import { Body, Controller, Get, Post, Query } from "@nestjs/common";
import { UserRole } from "@prisma/client";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Public } from "../common/decorators/public.decorator";
import { Roles } from "../common/decorators/roles.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { AppReleasesService } from "./app-releases.service";
import { CheckUpdateDto } from "./dto/check-update.dto";
import { CreateAppReleaseDto } from "./dto/create-app-release.dto";

@Controller("app-releases")
export class AppReleasesController {
  constructor(private readonly releases: AppReleasesService) {}

  @Public()
  @Get("check")
  check(@Query() dto: CheckUpdateDto) {
    return this.releases.check(dto);
  }

  @Roles(UserRole.GESTOR)
  @Get()
  list() {
    return this.releases.list();
  }

  @Roles(UserRole.GESTOR)
  @Post()
  create(
    @Body() dto: CreateAppReleaseDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.releases.create(dto, user.id);
  }
}
