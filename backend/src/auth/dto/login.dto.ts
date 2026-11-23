import { IsOptional, IsString, Length } from "class-validator";

export class LoginDto {
  @IsOptional()
  @IsString()
  @Length(3, 254)
  identifier?: string;

  // Mantido para que uma versão anterior do app continue acessando a API
  // durante a atualização do APK.
  @IsOptional()
  @IsString()
  @Length(3, 30)
  enrollment?: string;

  @IsString()
  @Length(8, 128)
  password!: string;
}
