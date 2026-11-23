import { IsEmail, IsString, Length, Matches } from "class-validator";

export class CompleteRegistrationDto {
  @IsString()
  @Length(20, 2048)
  setupToken!: string;

  @IsEmail()
  @Length(5, 254)
  email!: string;

  @IsString()
  @Length(8, 128)
  @Matches(/^(?=.*[A-Za-z])(?=.*\d).+$/, {
    message: "A senha precisa ter ao menos uma letra e um número",
  })
  password!: string;
}
