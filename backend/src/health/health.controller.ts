import { Controller, Get } from "@nestjs/common";
import { Public } from "../common/decorators/public.decorator";

@Controller("health")
export class HealthController {
  @Public()
  @Get()
  status() {
    return {
      status: "ok",
      service: "cade-meu-rango-api",
      timestamp: new Date().toISOString(),
    };
  }
}
