# GitHub pelo Android

Use o navegador (Chrome), de preferência com "Site para computador" ativado.

## 1. Criar e enviar
1. Em github.com, toque em **+ > New repository**, nome `nexo-agenda`, **Private**, marque **Add a README file**.
2. No repositório: **Add file > Upload files**, escolha só o `nexo-agenda-github.zip` e confirme em **Commit changes**.
3. **Code > Codespaces > Create codespace on main**. Há uma cota gratuita mensal; confira a sua em Settings > Billing.
4. No terminal do Codespace, um comando por vez:

        unzip -o nexo-agenda-github.zip
        git rm nexo-agenda-github.zip
        git add -A
        git commit -m "Organiza o projeto NEXO AGENDA"
        git push

5. Se o push for recusado por causa de permissão de `workflow`:

        unset GITHUB_TOKEN
        gh auth login -h github.com -p https -w -s workflow
        gh auth setup-git
        git push

6. Depois, pare o codespace em github.com/codespaces.

## 2. GitHub Actions
Abra a aba **Actions**. Os workflows rodam a cada push; para rodar à mão, escolha um e toque em **Run workflow**.

| Workflow | O que faz | O que não faz |
|---|---|---|
| testes-banco | Aplica a migration em banco temporário, lint e testes pgTAP | Não toca em banco real |
| testes-automatizados | Arquivos essenciais e ausência de `.env` real | Não testa funcionalidades |
| seguranca | Busca de segredos; `npm audit` só se houver dependências | Não é teste de invasão |
| verificacao-build | Avisa que não há build; falha se surgir `package.json` sem build configurado | Não compila nada hoje |

Se algo falhar, abra o item vermelho e copie o log, sem segredos.

## 3. Secrets e variáveis
Os workflows atuais **não precisam de nenhum**. Não cadastre chaves agora.

Futuro frontend (já em `.env.example`): `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY`. A chave `service_role` nunca vai para o frontend nem para o repositório.
