-- =====================================================================
-- Reservas de equipamentos — base de dados no Supabase (versão PÚBLICA, sem login)
-- Como usar: Supabase → SQL Editor → New query → colar TUDO → Run.
-- Pode ser corrido mais do que uma vez sem estragar nada.
--
-- Quem abre a página pode ver, reservar e cancelar (sem login).
-- A base de dados garante: sem sobreposições, nada no passado, o passado não se apaga,
-- e cada cancelamento fica guardado em "reservas_canceladas" (só visível no painel do Supabase).
-- =====================================================================

create extension if not exists btree_gist with schema extensions;

-- 1. Equipamentos (editar no Table Editor; mudar o nome atualiza as reservas)
create table if not exists public.equipamentos (
  nome  text primary key check (length(trim(nome)) between 1 and 60),
  ordem int not null default 100,
  ativo boolean not null default true   -- false = deixa de aparecer, mas o histórico fica
);

-- 2. Reservas. "sem_sobreposicao" impede duas reservas no mesmo equipamento à mesma hora,
--    mesmo que duas pessoas cliquem no mesmo segundo.
create table if not exists public.reservas (
  id          bigint generated always as identity primary key,
  equipamento text not null references public.equipamentos(nome) on update cascade,
  data        date not null,
  inicio      smallint not null,
  fim         smallint not null,
  utilizador  text not null check (length(trim(utilizador)) between 1 and 80),
  nota        text not null default '' check (length(nota) <= 300),
  criado      timestamptz not null default now(),
  constraint horario_valido check (inicio >= 8 and fim <= 22 and inicio < fim),
  constraint sem_sobreposicao exclude using gist
    (equipamento with =, data with =, int4range(inicio, fim) with &&)
);
create index if not exists reservas_data on public.reservas (data);
-- horário 8h–22h (também atualiza bases de dados criadas com a versão anterior, 8h–19h)
alter table public.reservas drop constraint if exists horario_valido;
alter table public.reservas add constraint horario_valido check (inicio >= 8 and fim <= 22 and inicio < fim);

-- 3. Registo de cancelamentos (para recuperar reservas apagadas por engano ou por abuso)
create table if not exists public.reservas_canceladas (
  id          bigint primary key,
  equipamento text, data date, inicio smallint, fim smallint,
  utilizador  text, nota text, criado timestamptz,
  cancelado   timestamptz not null default now()
);

create or replace function public.guardar_cancelamento() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.reservas_canceladas (id, equipamento, data, inicio, fim, utilizador, nota, criado)
  values (old.id, old.equipamento, old.data, old.inicio, old.fim, old.utilizador, old.nota, old.criado)
  on conflict (id) do nothing;
  return old;
end $$;
revoke all on function public.guardar_cancelamento() from public, anon, authenticated;

drop trigger if exists guardar_cancelamento on public.reservas;
create trigger guardar_cancelamento after delete on public.reservas
  for each row execute function public.guardar_cancelamento();

-- 4. Permissões para quem usa a página (papel "anon" = qualquer visitante)
alter table public.equipamentos        enable row level security;
alter table public.reservas            enable row level security;
alter table public.reservas_canceladas enable row level security;  -- sem regras = invisível pela página

revoke all on public.equipamentos, public.reservas, public.reservas_canceladas from anon, authenticated;
grant select on public.equipamentos to anon, authenticated;
grant select, delete on public.reservas to anon, authenticated;
grant insert (equipamento, data, inicio, fim, utilizador, nota) on public.reservas to anon, authenticated;
-- (sem UPDATE: uma reserva cancela-se e faz-se outra; "criado" é sempre a hora do servidor)

drop policy if exists "ler equipamentos" on public.equipamentos;
create policy "ler equipamentos" on public.equipamentos
  for select to anon, authenticated using (true);

drop policy if exists "ler reservas" on public.reservas;
create policy "ler reservas" on public.reservas
  for select to anon, authenticated using (true);

-- Só para horas que ainda não passaram (hora de Portugal; a hora atual ainda conta), em equipamentos ativos
drop policy if exists "criar reservas" on public.reservas;
create policy "criar reservas" on public.reservas
  for insert to anon, authenticated with check (
    data + make_time(inicio, 0, 0) >= date_trunc('hour', now() at time zone 'Europe/Lisbon')
    and data <= (now() at time zone 'Europe/Lisbon')::date + 366
    and exists (select 1 from public.equipamentos e where e.nome = equipamento and e.ativo)
  );

-- Cancelar: só antes de começar, ou nos 15 min a seguir a reservar (engano). O passado fica no histórico.
drop policy if exists "cancelar reservas" on public.reservas;
create policy "cancelar reservas" on public.reservas
  for delete to anon, authenticated using (
    data + make_time(inicio, 0, 0) > now() at time zone 'Europe/Lisbon'
    or criado > now() - interval '15 minutes'
  );

-- 5. Tempo real: as colegas veem as reservas novas sem recarregar
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'reservas') then
    alter publication supabase_realtime add table public.reservas;
  end if;
end $$;

-- 6. Equipamentos iniciais
insert into public.equipamentos (nome, ordem) values
  ('Balança Densidades', 10), ('Banho Ultrassons', 20), ('DSC', 30), ('Estufa Binder', 40),
  ('Estufa de vácuo Grande', 50), ('Estufa de vácuo Pequena', 60), ('Mist. Laranja 1', 70),
  ('Misturador Grande', 80), ('Moinho 3 rolos', 90), ('Mufla', 100), ('Permeabilímetro', 110),
  ('Placa A. Branca', 120), ('Placa agitação IKA', 130), ('Viscosímetro', 140), ('Wet-spinning', 150),
  ('Dr. Blade', 160), ('Glovebox', 170), ('Calandra', 180)
on conflict (nome) do nothing;
