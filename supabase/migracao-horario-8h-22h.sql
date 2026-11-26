-- =====================================================================
-- Alargar o horário das reservas até às 22h (último bloco: 21h–22h).
-- Correr UMA vez: Supabase → SQL Editor → New query → colar → Run.
-- Não apaga nem altera nenhuma reserva: só muda o limite de horas permitido.
-- =====================================================================
alter table public.reservas drop constraint if exists horario_valido;
alter table public.reservas add constraint horario_valido check (inicio >= 8 and fim <= 22 and inicio < fim);
