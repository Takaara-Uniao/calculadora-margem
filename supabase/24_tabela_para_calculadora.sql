-- Liga a Tabela de Preços à Calculadora: a calculadora lê sozinha a tabela LIBERADA do dia.
-- Rode UMA vez no SQL Editor do Supabase (pode rodar de novo sem estragar).
-- p_tipo: 'custo' (Mercados) ou 'ceasa' (Ceasa e Pedra). Vale a data liberada mais recente ate p_dia,
-- por no maximo 1 dia depois (seg->seg-ter, qua->qua-qui, sex->sex-sab).
create or replace function public.tp_para_calculadora(p_tipo text, p_dia date)
returns table (data date, cod int, nome text, preco numeric)
language plpgsql stable security definer set search_path = public as $$
declare v_data date;
begin
  if not exists (select 1 from public.perfis f where f.id = auth.uid() and f.ativo) then
    return;
  end if;
  select max(l.data) into v_data from public.tp_liberadas l
   where l.data <= p_dia and l.data >= p_dia - 1
     and exists (select 1 from public.tp_precos x where x.data = l.data and x.tipo = p_tipo);
  if v_data is null then return; end if;
  return query
    select x.data, x.cod, p.nome, x.preco
      from public.tp_precos x join public.tp_produtos p on p.cod = x.cod
     where x.data = v_data and x.tipo = p_tipo and x.preco > 0
     order by p.nome;
end $$;
revoke all on function public.tp_para_calculadora(text, date) from public, anon;
grant execute on function public.tp_para_calculadora(text, date) to authenticated;
