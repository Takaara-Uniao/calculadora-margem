-- Data da tabela de preço. Rode depois do 01..03. Pode rodar mais de uma vez.
alter table public.tabelas_preco add column if not exists data_vigencia date;
alter table public.tabelas_preco add column if not exists atualizado_em timestamptz;

-- sempre que um preço é gravado/alterado/excluído, a tabela passa a ter a data de hoje
create or replace function public._carimba_tabela() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text := coalesce(new.tabela, old.tabela);
begin
  update public.tabelas_preco set data_vigencia = (now() at time zone 'America/Sao_Paulo')::date, atualizado_em = now() where codigo = t;
  return null;
end $$;
drop trigger if exists trg_carimba_tabela on public.precos;
create trigger trg_carimba_tabela after insert or update or delete on public.precos
  for each row execute function public._carimba_tabela();

-- o administrador pode corrigir a data manualmente (ex.: tabela de outro dia)
revoke update on public.tabelas_preco from authenticated;
grant update (data_vigencia) on public.tabelas_preco to authenticated;
drop policy if exists tabelas_preco_esc on public.tabelas_preco;
create policy tabelas_preco_esc on public.tabelas_preco for update to authenticated
  using (public.papel_atual() = 'admin') with check (public.papel_atual() = 'admin');

-- quem já tem preços carregados ganha a data de hoje
update public.tabelas_preco t set data_vigencia = (now() at time zone 'America/Sao_Paulo')::date, atualizado_em = now()
 where data_vigencia is null and exists (select 1 from public.precos p where p.tabela = t.codigo);
