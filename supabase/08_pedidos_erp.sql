-- Pedidos de venda vindos do ERP (cabeçalho + itens). Rode depois do 01..03. Pode rodar de novo.
-- Quem grava é o script do PC (chave secreta). O app só lê (Administrador e Diretoria).

create table if not exists public.pedidos_erp (
  emp int not null,                 -- CodEmpresa
  cod int not null,                 -- CodPedido
  cod_cliente int,
  cliente text,
  cidade text,
  cod_vendedor int,
  vendedor text,
  emissao date,
  entrega date,
  tot_pedido numeric(14,2),         -- total do pedido (já com o desconto do pedido)
  tot_desconto numeric(14,2),
  perc_desc numeric(8,4),           -- % de desconto do pedido
  atualizado_em timestamptz not null default now(),
  primary key (emp, cod)
);
create index if not exists pedidos_erp_emissao_idx on public.pedidos_erp (emissao desc);

create table if not exists public.pedidos_itens_erp (
  emp int not null,
  cod int not null,
  seq int not null,
  cod_produto int not null,
  produto text,
  unidade text,
  quantidade numeric(14,4),
  valor_unit numeric(14,4),         -- ValorUnitario do item
  perc_desc_item numeric(8,4),
  total_item numeric(14,2),         -- quantidade x valor unitário (antes do desconto do pedido)
  primary key (emp, cod, seq),
  foreign key (emp, cod) references public.pedidos_erp (emp, cod) on delete cascade
);

alter table public.pedidos_erp enable row level security;
alter table public.pedidos_itens_erp enable row level security;
do $$
declare t text;
begin
  foreach t in array array['pedidos_erp','pedidos_itens_erp'] loop
    execute format('drop policy if exists %I on public.%I', t||'_ler', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.papel_atual() in (''admin'',''diretoria''))', t||'_ler', t);
  end loop;
end $$;
grant select on public.pedidos_erp, public.pedidos_itens_erp to authenticated;
grant all on public.pedidos_erp, public.pedidos_itens_erp to service_role;
