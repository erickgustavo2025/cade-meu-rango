# Acessos iniciais

## Gestão

- Usuário: `gestor`
- Senha: `Rango@2026`

## Representante e vice

Cada turma usa um único acesso compartilhado para fazer a chamada. A senha é
formada por `Rango@` e o código da turma sem hífen.

| Turma | Usuário | Senha |
| --- | --- | --- |
| 1º A ADM — Wardens | `rep.1a-adm` | `Rango@1AADM` |
| 1º A DS — Olympus | `rep.1a-ds` | `Rango@1ADS` |
| 1º B ADM — Zenith | `rep.1b-adm` | `Rango@1BADM` |
| 1º B DS — Ragnarok | `rep.1b-ds` | `Rango@1BDS` |
| 2º A ADM — Spartta | `rep.2a-adm` | `Rango@2AADM` |
| 2º A DS — Arcania | `rep.2a-ds` | `Rango@2ADS` |
| 2º B ADM — Electra | `rep.2b-adm` | `Rango@2BADM` |
| 2º B DS — Valhalla | `rep.2b-ds` | `Rango@2BDS` |
| 3º A ADM — Midgard | `rep.3a-adm` | `Rango@3AADM` |
| 3º A DS — Monarcas | `rep.3a-ds` | `Rango@3ADS` |
| 3º B ADM — Atlantis | `rep.3b-adm` | `Rango@3BADM` |
| 3º B DS — Ardharia | `rep.3b-ds` | `Rango@3BDS` |

> Estes são acessos de demonstração. Antes de colocar o sistema em produção,
> configure `DEMO_PASSWORD` e `REPRESENTATIVE_PASSWORD_PREFIX` no `.env`.

## Alunos

No primeiro acesso, o aluno informa matrícula e data de nascimento. Depois ele
cadastra seu próprio e-mail e uma senha. A gestão escolhe pelo aplicativo um
líder e exatamente três integrantes da monitoria geral.
