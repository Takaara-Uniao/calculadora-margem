-- Calculadora de Margem · Takaara/União · Etapa 1
-- Rode no Supabase: SQL Editor > New query > cole tudo > Run.
-- Pode rodar mais de uma vez sem estragar (usa "if not exists" / "or replace").

-- 1) Perfis de acesso (quem entra e com qual papel) ------------------------
create table if not exists public.perfis (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text,
  papel text not null check (papel in ('admin','diretoria')),
  criado_em timestamptz not null default now()
);

create or replace function public.papel_atual()
returns text language sql stable security definer set search_path = public as $$
  select papel from public.perfis where id = auth.uid()
$$;
revoke all on function public.papel_atual() from public, anon;
grant execute on function public.papel_atual() to authenticated;

-- 2) Tabelas de preço (Mercados e Ceasa/Pedra) ------------------------------
create table if not exists public.tabelas_preco (
  codigo text primary key,
  nome text not null,
  ordem int not null default 0
);
insert into public.tabelas_preco (codigo, nome, ordem) values
  ('MERCADOS','Mercados',1),
  ('CEASA_PEDRA','Ceasa e Pedra',2)
on conflict (codigo) do nothing;

create table if not exists public.precos (
  tabela text not null references public.tabelas_preco(codigo),
  cod int not null,
  produto text not null,
  preco numeric(12,2),
  kg_cx numeric(10,3),
  atualizado_em timestamptz not null default now(),
  atualizado_por uuid default auth.uid(),
  primary key (tabela, cod)
);

-- 3) Vínculos entre códigos do ERP e a tabela (ex.: repolho em KG usa a caixa) -
create table if not exists public.vinculos (
  cod int primary key,
  cod_base int not null,
  kg numeric(10,3),
  fator numeric(8,4) not null default 1,
  obs text
);

-- 4) Bandejas: custo = preço da caixa do produto-base ÷ bandejas por caixa + taxa
create table if not exists public.bandejas (
  cod int primary key,
  gramas int not null,
  kg_cx numeric(10,3) not null,
  cod_base int not null,
  obs text
);

-- 5) Configurações (percentuais da diretoria, taxa da bandeja) ---------------
create table if not exists public.config (
  chave text primary key,
  valor jsonb not null,
  atualizado_em timestamptz not null default now(),
  atualizado_por uuid default auth.uid()
);
insert into public.config (chave, valor) values
  ('percentuais','{"margem":10,"fixa":8,"variavel":5}'),
  ('taxa_bandeja','1')
on conflict (chave) do nothing;

-- 6) Vendas do ERP (carregadas pelo script do PC; a tela só lê) ---------------
create table if not exists public.vendas_itens (
  id bigserial primary key,
  data date not null,
  loja text,
  pedido text,
  cod int not null,
  descricao text,
  uni text,
  qtd numeric(14,3) not null,
  preco numeric(14,4) not null,
  carregado_em timestamptz not null default now()
);
create index if not exists vendas_itens_data_idx on public.vendas_itens (data);
create index if not exists vendas_itens_pedido_idx on public.vendas_itens (pedido);

-- 7) Segurança: ninguém lê nada sem login e sem perfil -----------------------
alter table public.perfis        enable row level security;
alter table public.tabelas_preco enable row level security;
alter table public.precos        enable row level security;
alter table public.vinculos      enable row level security;
alter table public.bandejas      enable row level security;
alter table public.config        enable row level security;
alter table public.vendas_itens  enable row level security;

-- cada um lê o próprio perfil
drop policy if exists perfis_ler on public.perfis;
create policy perfis_ler on public.perfis for select to authenticated using (id = auth.uid());

-- leitura: admin e diretoria
do $$
declare t text;
begin
  foreach t in array array['tabelas_preco','precos','vinculos','bandejas','config','vendas_itens'] loop
    execute format('drop policy if exists %I on public.%I', t||'_ler', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.papel_atual() in (''admin'',''diretoria''))', t||'_ler', t);
  end loop;
end $$;

-- escrita: só o administrador/suporte mexe em preços, vínculos e bandejas
do $$
declare t text;
begin
  foreach t in array array['precos','vinculos','bandejas'] loop
    execute format('drop policy if exists %I on public.%I', t||'_esc', t);
    execute format('create policy %I on public.%I for all to authenticated using (public.papel_atual() = ''admin'') with check (public.papel_atual() = ''admin'')', t||'_esc', t);
  end loop;
end $$;

-- configurações (percentuais): admin e diretoria alteram
drop policy if exists config_esc on public.config;
create policy config_esc on public.config for all to authenticated
  using (public.papel_atual() in ('admin','diretoria'))
  with check (public.papel_atual() in ('admin','diretoria'));

-- vendas_itens: sem política de escrita para usuários; só o script do PC
-- (chave secreta) grava, e a chave secreta ignora o RLS.

-- 8) Permissões da API (as tabelas novas não vêm abertas) ---------------------
grant usage on schema public to authenticated;
grant select on public.perfis, public.tabelas_preco, public.vendas_itens to authenticated;
grant select, insert, update, delete on public.precos, public.vinculos, public.bandejas, public.config to authenticated;
