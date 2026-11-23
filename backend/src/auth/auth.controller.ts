import { Body, Controller, Get, Post } from "@nestjs/common";
import { CurrentUser } from "../common/decorators/current-user.decorator";
import { Public } from "../common/decorators/public.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { AuthService } from "./auth.service";
import { CompleteRegistrationDto } from "./dto/complete-registration.dto";
import { FirstAccessDto } from "./dto/first-access.dto";
import { LoginDto } from "./dto/login.dto";

@Controller("auth")
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public()
  @Post("login")
  login(@Body() dto: LoginDto) {
    return this.auth.login(dto);
  }

  @Public()
  @Post("first-access")
  firstAccess(@Body() dto: FirstAccessDto) {
    return this.auth.firstAccess(dto);
  }

  @Public()
  @Post("complete-registration")
  completeRegistration(@Body() dto: CompleteRegistrationDto) {
    return this.auth.completeRegistration(dto);
  }

  @Get("me")
  me(@CurrentUser() user: AuthorizedUser): AuthorizedUser {
    return user;
  }
}
