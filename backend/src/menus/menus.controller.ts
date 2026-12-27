import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UploadedFile,
  UseInterceptors,
} from "@nestjs/common";
import { FileInterceptor } from "@nestjs/platform-express";
import { UserRole } from "@prisma/client";
import { memoryStorage } from "multer";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Public } from "../common/decorators/public.decorator";
import { Roles } from "../common/decorators/roles.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { UpdateMenuDto } from "./dto/update-menu.dto";
import { UpsertMenuDto } from "./dto/upsert-menu.dto";
import { MenusService } from "./menus.service";

const MENU_MIME_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);

@Controller("menus")
export class MenusController {
  constructor(private readonly menus: MenusService) {}

  @Public()
  @Get("current")
  current() {
    return this.menus.current();
  }

  @Get()
  list(@CurrentUser() user: AuthorizedUser) {
    return this.menus.list(user.role);
  }

  @Roles(UserRole.GESTOR)
  @Post()
  @UseInterceptors(
    FileInterceptor("image", {
      storage: memoryStorage(),
      limits: { fileSize: 5 * 1024 * 1024, files: 1 },
      fileFilter: (_request, file, callback) => {
        if (!MENU_MIME_TYPES.has(file.mimetype)) {
          callback(
            new BadRequestException("Use imagem JPG, PNG ou WEBP"),
            false,
          );
          return;
        }
        callback(null, true);
      },
    }),
  )
  upsert(
    @Body() dto: UpsertMenuDto,
    @UploadedFile() file: Express.Multer.File | undefined,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.menus.upsert(dto, file, user.id);
  }

  @Roles(UserRole.GESTOR)
  @Patch(":id")
  update(
    @Param("id") id: string,
    @Body() dto: UpdateMenuDto,
    @CurrentUser() user: AuthorizedUser,
  ) {
    return this.menus.update(id, dto, user.id);
  }
}
