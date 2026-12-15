-- Tabelas de preço vindas do ERP (uma por período de validade). Rode depois do 01..03 e 06. Pode rodar de novo.
-- O script do PC (chave secreta, nunca no GitHub) grava em tabelas_erp / precos_erp. O app só lê.

create table if not exists public.tabelas_erp (
  cod_erp int primary key,                                   -- CodTabelaEnt do ERP
  linha text not null references public.tabelas_preco(codigo), -- MERCADOS ou CEASA_PEDRA
  descricao text,
  valido_ini date not null,
  valido_fim date not null,
  atualizado_em timestamptz not null default now()
);
create index if not exists tabelas_erp_linha_idx on public.tabelas_erp (linha, valido_ini, valido_fim);

create table if not exists public.precos_erp (
  cod_erp int not null references public.tabelas_erp(cod_erp) on delete cascade,
  cod int not null,                 -- CodProduto
  produto text not null,
  unidade text,                     -- CodUnidade
  preco numeric(14,4),              -- PrVenda
  primary key (cod_erp, cod)
);

-- kg por caixa: é do produto (não muda com a tabela). O administrador edita no app.
create table if not exists public.produtos_kg (
  cod int primary key,
  kg_cx numeric(10,3) not null check (kg_cx > 0),
  atualizado_em timestamptz not null default now()
);
insert into public.produtos_kg (cod, kg_cx)
  select distinct on (cod) cod, kg_cx from public.precos where kg_cx > 0 order by cod, atualizado_em desc
on conflict (cod) do nothing;

alter table public.tabelas_erp enable row level security;
alter table public.precos_erp  enable row level security;
alter table public.produtos_kg enable row level security;

do $$
declare t text;
begin
  foreach t in array array['tabelas_erp','precos_erp','produtos_kg'] loop
    execute format('drop policy if exists %I on public.%I', t||'_ler', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.papel_atual() in (''admin'',''diretoria''))', t||'_ler', t);
  end loop;
end $$;
drop policy if exists produtos_kg_esc on public.produtos_kg;
create policy produtos_kg_esc on public.produtos_kg for all to authenticated
  using (public.papel_atual() = 'admin') with check (public.papel_atual() = 'admin');

grant select on public.tabelas_erp, public.precos_erp to authenticated;
grant select, insert, update, delete on public.produtos_kg to authenticated;
-- o script do PC usa a chave secreta (papel service_role)
grant all on public.tabelas_erp, public.precos_erp, public.produtos_kg to service_role;
