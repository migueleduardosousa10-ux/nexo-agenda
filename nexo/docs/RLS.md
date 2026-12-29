# Políticas RLS

RLS está ativa nas 9 tabelas. `anon` não tem nenhum privilégio. Admin só vale com MFA (`aal2`).

| Tabela | Política | Permite | Como protege |
|---|---|---|---|
| businesses | membro_le | SELECT a membros ativos | Outra empresa não aparece |
| businesses | admin_altera | UPDATE de nome e fuso | Sem INSERT/DELETE pela API |
| business_members | proprio_ou_admin | SELECT do próprio vínculo, ou admin | Sem escrita: ninguém muda o próprio papel |
| professionals, services, professional_services, working_hours, blocked_times | membro_le | SELECT a membros | Isola por business_id |
| (mesmas 5) | admin_cria, admin_altera, admin_apaga | INSERT, UPDATE, DELETE ao admin | USING filtra a linha atual; WITH CHECK valida a nova |
| customers | admin_tudo | Tudo ao admin da empresa | Outra empresa é invisível |
| customers | cliente_le | SELECT do próprio cadastro | user_id não é gravável pela API |
| appointments | le_agendamento | SELECT ao admin, profissional ou cliente do registro | Sem escrita direta |

## Além da RLS
- UPDATE concedido por coluna: `business_id` não pode ser alterado.
- Chaves estrangeiras compostas impedem misturar registros de empresas diferentes.
- `book_appointment`: autoriza, valida serviço, expediente e bloqueios, copia o preço do banco, é idempotente.
- `sem_sobreposicao`: o banco recusa reservas sobrepostas do mesmo profissional.
- `set_appointment_status` e `my_customers`: únicas exceções controladas (SECURITY DEFINER, search_path vazio).

## Limitações conhecidas
- Um bloqueio criado no mesmo instante de uma reserva pode não ser visto por ela.
- Suspensão de empresa, convites de membros, reserva pública e ações do cliente ainda não existem.

## Como testar (requer Docker e Supabase CLI)
    supabase init
    supabase start
    supabase db reset
    supabase test db
O banco só está aprovado se todos os testes passarem.
