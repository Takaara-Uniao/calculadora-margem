-- Desconto concedido e desconto financeiro por rede de clientes. Pode rodar de novo.
-- padrao = trecho do nome do cliente (minusculo, sem acento). Vale para todas as lojas cujo nome contem o trecho.
-- concedido = % de desconto concedido (troca o desconto padrao do cadastro; no pedido do ERP ele ja vem dentro do preco).
-- financeiro = % de desconto financeiro (nao vem no preco do ERP; entra na margem de todos os pedidos).
create table if not exists public.descontos_cliente (
  padrao text primary key,
  concedido numeric(6,2),
  financeiro numeric(6,2) not null default 0,
  atualizado_em timestamptz not null default now()
);
alter table public.descontos_cliente enable row level security;
drop policy if exists descontos_cliente_ler on public.descontos_cliente;
create policy descontos_cliente_ler on public.descontos_cliente for select to authenticated
  using (public.papel_atual() in ('admin','diretoria'));
grant select on public.descontos_cliente to authenticated;
grant all on public.descontos_cliente to service_role;
-- Os percentuais de cada rede ficam fora do repositorio publico: rode a carga local (03_carga_descontos.sql).
