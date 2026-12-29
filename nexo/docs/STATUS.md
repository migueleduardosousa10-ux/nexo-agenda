# Situação

## Pronto (escrito, sem execução no banco)
Migration com 9 tabelas e RLS, testes de isolamento entre administradores, teste de RLS ativa, workflows, verificações e documentação.

## Testes ausentes
- Permissões de profissionais e de clientes: **não há nenhum caso**.
- Reservas simultâneas em duas sessões.
- Autenticação, MFA, sessões, rate limiting, APIs, uploads, backup e restauração.
- Testes e build de aplicação: não existe aplicação.

## Falta implementar
Planos, assinaturas, auditoria, lista de espera, notificações, primeiro administrador, login e demais telas, monitoramento, LGPD.

## Pendências de configuração
Fixar actions por SHA e a versão do Supabase CLI.

## Decisão
BLOQUEADO para publicação. Segurança não aprovada.
