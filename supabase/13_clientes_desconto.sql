-- Clientes do ERP (nome, CNPJ e desconto padrao do cadastro). Alimentada pelo sync_devolucao.ps1. Pode rodar de novo.
create table if not exists public.clientes_erp (
  cod_cliente int primary key,
  nome text,
  cnpj text,
  desc_padrao numeric(6,2) not null default 0,   -- % Desconto do cadastro (ja vem dentro do pedido do ERP)
  atualizado_em timestamptz not null default now()
);
alter table public.clientes_erp enable row level security;
drop policy if exists clientes_erp_ler on public.clientes_erp;
create policy clientes_erp_ler on public.clientes_erp for select to authenticated
  using (public.papel_atual() in ('admin','diretoria'));
grant select on public.clientes_erp to authenticated;
grant all on public.clientes_erp to service_role;
