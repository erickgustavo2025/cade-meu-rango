import { createParamDecorator, ExecutionContext } from "@nestjs/common";
import { AuthorizedUser } from "../types/authorized-user";

export const CurrentUser = createParamDecorator(
  (_data: unknown, context: ExecutionContext): AuthorizedUser => {
    const request = context.switchToHttp().getRequest<{
      user: AuthorizedUser;
    }>();
    return request.user;
  },
);
