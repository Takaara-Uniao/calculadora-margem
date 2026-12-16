-- Validade da tabela lançada na mão (planilha Custo / Ceasa). Rode depois do 06. Pode rodar mais de uma vez.
alter table public.tabelas_preco add column if not exists valido_fim date;

-- ao editar um preço na mão, a tabela passa a valer só hoje (o fim volta a vazio)
create or replace function public._carimba_tabela() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text := coalesce(new.tabela, old.tabela);
begin
  update public.tabelas_preco set data_vigencia = (now() at time zone 'America/Sao_Paulo')::date, valido_fim = null, atualizado_em = now() where codigo = t;
  return null;
end $$;

-- o administrador pode ajustar o início e o fim da validade
revoke update on public.tabelas_preco from authenticated;
grant update (data_vigencia, valido_fim) on public.tabelas_preco to authenticated;
