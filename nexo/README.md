# NEXO AGENDA

SaaS de agendamentos para barbearias e salões (NEXO FUTURO). "Sua agenda trabalhando para você."

**Situação: fundação do banco, ainda não testada. Não publicar.**

- `supabase/` migration e testes pgTAP
- `scripts/` verificações de integridade e de segredos
- `docs/RLS.md` políticas de acesso
- `docs/GITHUB.md` GitHub, Actions e secrets
- `docs/STATUS.md` o que está pronto e o que falta

Teste local (requer Docker e Supabase CLI): `supabase init`, `supabase db start`, `supabase test db`.

## Demonstração visual
`demo/index.html` abre no navegador. Dados fictícios, sem ligação com o backend. Ícones e manifest permitem instalar quando hospedada em HTTPS.
