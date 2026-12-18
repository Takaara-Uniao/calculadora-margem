-- Tabela de Precos: grupos de produtos (Principais, Produtos Novos, Bandejas). Rode no SQL Editor do Supabase.
alter table public.tp_produtos add column if not exists grupo text not null default 'principais';
alter table public.tp_produtos drop constraint if exists tp_produtos_grupo_check;
alter table public.tp_produtos add constraint tp_produtos_grupo_check check (grupo in ('principais','novos','bandejas'));
