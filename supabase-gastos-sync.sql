-- YA APLICADO en tu proyecto de Supabase (migración "gastos_sync_init", 2026-12-07).
-- Se guarda solo como registro; NO hace falta subirlo a GitHub ni volver a ejecutarlo.
create table public.gastos_sync (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  data jsonb not null,
  rev bigint not null default 1,
  updated_at timestamptz not null default now(),
  constraint gastos_sync_tamano check (pg_column_size(data) < 5000000)
);
alter table public.gastos_sync enable row level security;
create policy "gastos_sync_select_propio" on public.gastos_sync for select to authenticated using ((select auth.uid()) = user_id);
create policy "gastos_sync_insert_propio" on public.gastos_sync for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "gastos_sync_update_propio" on public.gastos_sync for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "gastos_sync_delete_propio" on public.gastos_sync for delete to authenticated using ((select auth.uid()) = user_id);
revoke all on public.gastos_sync from anon;
grant select, insert, update, delete on public.gastos_sync to authenticated;
create or replace function public.gastos_push(p_data jsonb, p_rev bigint) returns bigint
language plpgsql security invoker set search_path = '' as $$
declare r bigint;
begin
  if auth.uid() is null then raise exception 'no autenticado'; end if;
  if p_rev = 0 then
    insert into public.gastos_sync(user_id, data, rev) values (auth.uid(), p_data, 1) on conflict (user_id) do nothing returning rev into r;
  else
    update public.gastos_sync set data = p_data, rev = rev + 1, updated_at = now() where user_id = auth.uid() and rev = p_rev returning rev into r;
  end if;
  return coalesce(r, -1);
end $$;
revoke all on function public.gastos_push(jsonb, bigint) from public, anon;
grant execute on function public.gastos_push(jsonb, bigint) to authenticated;
