import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpStatus,
} from "@nestjs/common";
import { Prisma } from "@prisma/client";
import { Response } from "express";

@Catch(Prisma.PrismaClientKnownRequestError)
export class PrismaExceptionFilter implements ExceptionFilter {
  catch(exception: Prisma.PrismaClientKnownRequestError, host: ArgumentsHost) {
    const response = host.switchToHttp().getResponse<Response>();
    const [status, message] = this.describe(exception.code);
    response.status(status).json({ statusCode: status, message });
  }

  private describe(code: string): [number, string] {
    switch (code) {
      case "P2002":
        return [HttpStatus.CONFLICT, "Já existe um registro com esses dados"];
      case "P2003":
        return [
          HttpStatus.BAD_REQUEST,
          "O registro informado está em uso ou não existe",
        ];
      // P2007 e P2023: o código do endereço nem tem o formato de um código.
      case "P2007":
      case "P2023":
      case "P2025":
        return [HttpStatus.NOT_FOUND, "Registro não encontrado"];
      default:
        return [HttpStatus.INTERNAL_SERVER_ERROR, "Falha ao acessar os dados"];
    }
  }
}
