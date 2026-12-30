-- Bandejas na Tabela de Preços: devolve o vínculo bandeja -> caixa (gramas, kg da caixa) e a taxa fixa.
-- Rode no SQL Editor do Supabase. Sem preços aqui; só o cadastro técnico das bandejas.
create or replace function public.tp_bandejas()
returns table (cod int, gramas int, kg_cx numeric, cod_base int, taxa numeric)
language sql stable security definer set search_path = public as $$
  select b.cod, b.gramas, b.kg_cx, b.cod_base,
         coalesce((select (c.valor #>> '{}')::numeric from public.config c where c.chave = 'taxa_bandeja'), 1)
  from public.bandejas b
  where public.tp_papel() = 'editor'
$$;
revoke all on function public.tp_bandejas() from public, anon;
grant execute on function public.tp_bandejas() to authenticated;
