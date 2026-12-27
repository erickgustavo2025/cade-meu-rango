import { HttpException, HttpStatus, Injectable } from "@nestjs/common";

const WINDOW_MS = 15 * 60_000;
const MAX_FAILURES = 10;
const CLEAN_ABOVE = 5_000;

/**
 * Conta senha errada por conta. A escola inteira sai pela mesma rede, então
 * contar só por endereço bloquearia quem não errou nada.
 */
@Injectable()
export class LoginAttempts {
  private readonly failures = new Map<
    string,
    { count: number; until: number }
  >();

  assertAllowed(key: string, now = Date.now()): void {
    const entry = this.failures.get(key);
    if (!entry || entry.until <= now || entry.count < MAX_FAILURES) return;
    const minutes = Math.ceil((entry.until - now) / 60_000);
    throw new HttpException(
      `Muitas tentativas nesta conta. Tente de novo em ${minutes} min.`,
      HttpStatus.TOO_MANY_REQUESTS,
    );
  }

  fail(key: string, now = Date.now()): void {
    if (this.failures.size > CLEAN_ABOVE) this.clean(now);
    const entry = this.failures.get(key);
    if (entry && entry.until > now) entry.count += 1;
    else this.failures.set(key, { count: 1, until: now + WINDOW_MS });
  }

  succeed(key: string): void {
    this.failures.delete(key);
  }

  private clean(now: number): void {
    for (const [key, entry] of this.failures) {
      if (entry.until <= now) this.failures.delete(key);
    }
  }
}
