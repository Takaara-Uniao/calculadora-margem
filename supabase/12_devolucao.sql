-- Devolucao esperada por cliente (calculada no ERP pelo sync_devolucao.ps1). Pode rodar de novo.
create table if not exists public.devolucao_cliente (
  cod_cliente int primary key,
  faturado numeric(14,2),            -- vendas da empresa 503 na janela
  devolvido numeric(14,2),           -- devolucoes (empresas 1 e 3) na janela
  perc numeric(8,4),                 -- devolvido / faturado x 100
  dias int,
  atualizado_em timestamptz not null default now()
);
alter table public.devolucao_cliente enable row level security;
drop policy if exists devolucao_cliente_ler on public.devolucao_cliente;
create policy devolucao_cliente_ler on public.devolucao_cliente for select to authenticated
  using (public.papel_atual() in ('admin','diretoria'));
grant select on public.devolucao_cliente to authenticated;
grant all on public.devolucao_cliente to service_role;

-- regra: perda = % da devolucao que vira perda (100 = tudo); min = faturado minimo para confiar no percentual
insert into public.config (chave, valor) values ('devolucao', '{"perda":100,"min":5000}'::jsonb)
on conflict (chave) do nothing;
