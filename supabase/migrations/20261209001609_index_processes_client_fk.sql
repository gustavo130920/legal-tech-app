-- Índice que cobre a chave estrangeira (client_id, user_id) dos processos.
drop index if exists public.processes_client_idx;
create index processes_client_user_idx on public.processes (client_id, user_id);
