-- Frete esperado por cliente (calculado no ERP pelo sync_devolucao.ps1). Pode rodar de novo.
create table if not exists public.frete_cliente (
  cod_cliente int primary key,
  valor numeric(14,2),               -- valor dos pedidos entregues na janela (empresa 503)
  frete numeric(14,2),               -- custo de frete rateado pelo ERP nesses pedidos
  perc numeric(8,4),                 -- frete / valor x 100
  dias int,
  atualizado_em timestamptz not null default now()
);
alter table public.frete_cliente enable row level security;
drop policy if exists frete_cliente_ler on public.frete_cliente;
create policy frete_cliente_ler on public.frete_cliente for select to authenticated
  using (public.papel_atual() in ('admin','diretoria'));
grant select on public.frete_cliente to authenticated;
grant all on public.frete_cliente to service_role;

-- perda = % do frete que entra na margem (100 = tudo); min = valor minimo para confiar no percentual do cliente
insert into public.config (chave, valor) values ('frete', '{"perda":100,"min":5000}'::jsonb)
on conflict (chave) do nothing;
