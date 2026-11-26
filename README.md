# Reservas de equipamentos — Laboratório UMEC (INEGI)

Página web para reservar equipamentos em blocos de 1 h (8h–19h), com vista por **dia** e por **semana**.
Pública e sem login: quem tem o link escreve o nome e reserva.

- **Página:** `public/`, publicada no GitHub Pages: https://baroucamaia.github.io/reservas-equipamentos/
- **Dados:** Supabase. É a base de dados que garante as regras (ver abaixo), não a página.
- **Cópia de segurança:** o GitHub descarrega todas as reservas para CSV uma vez por dia (`scripts/backup.py`).

```
public/index.html      a página
public/config.js       endereço e chave PÚBLICA do Supabase
public/vendor/         biblioteca do Supabase (incluída, para não depender de outros sites)
supabase/schema.sql    tabelas, regras e permissões — correr uma vez no Supabase
scripts/backup.py      cópia de segurança diária
.github/workflows/     GitHub: publica a página e faz a cópia de segurança diária
.gitlab-ci.yml         o mesmo para o GitLab, se um dia o projeto mudar para lá
```

## Regras garantidas pela base de dados

- Não há duas reservas no mesmo equipamento à mesma hora, mesmo que cliquem no mesmo segundo.
- Não se reserva no passado nem a mais de um ano.
- Não se cancela uma reserva que já começou (exceto nos 15 min a seguir a tê-la feito, para enganos).
- Ninguém altera reservas: cancela-se e faz-se outra.
- **Cada cancelamento fica guardado** na tabela `reservas_canceladas`, que a página não vê. Só tu, no painel.

## Instalação

### 1. Supabase
1. *SQL Editor* → *New query* → colar todo o `supabase/schema.sql` → *Run* → deve dizer *Success*.
2. *Project Settings* → *API Keys*: copiar a **Publishable key** (`sb_publishable_...`) para `public/config.js`.
   ⚠️ Nunca a *secret* / *service_role*.

### 2. GitHub
- A página publica-se sozinha sempre que algo muda em `public/` (*Actions* → "Publicar página").
- *Settings* → *Pages* → *Source* deve estar em **GitHub Actions**.

### 3. Cópia de segurança diária
- Corre sozinha todos os dias (*Actions* → "Cópia de segurança"). Para correr já: *Run workflow*.
- O CSV fica na execução do dia → *Artifacts* (guardado 90 dias).
- Também evita que o Supabase gratuito pause o projeto (pausa ao fim de 7 dias sem uso; se acontecer: *Restore project*).
- O GitHub desliga tarefas agendadas em projetos sem alterações há 60 dias e avisa por email:
  quando chegar esse email, carregar em *Enable workflow*.

### Mudar para o GitLab mais tarde
No GitLab: *New project* → *Import project* → *GitHub* → escolher este repositório.
O `.gitlab-ci.yml` já está pronto; esse GitLab precisa de ter o **Pages** ligado.

## Gerir (no painel do Supabase)

- **Equipamentos:** *Table Editor* → `equipamentos`. Acrescentar uma linha; mudar o `nome` (as reservas acompanham);
  `ativo` = false para retirar sem perder o histórico; `ordem` para a posição na lista.
- **Apagar ou corrigir qualquer reserva:** *Table Editor* → `reservas`.
- **Recuperar uma reserva cancelada:** *Table Editor* → `reservas_canceladas` (copiar a linha de volta para `reservas`).

## Atenção

- É público: quem tiver o link vê os nomes e pode reservar e cancelar. A página está escondida dos motores de busca,
  mas o link pode circular. Os cancelamentos ficam registados, por isso os estragos recuperam-se.
- Os nomes das colegas ficam visíveis a quem tiver o link: avisá-las (ou usar só o primeiro nome).
- Os dados estão no Supabase em Londres (o Reino Unido tem regras de proteção de dados equivalentes às da UE).
