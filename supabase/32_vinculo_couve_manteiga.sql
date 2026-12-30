-- Vincula Couve Manteiga (cod 68, maço) ao preço do cod 58 (Couve Manteiga 250 GR): são o mesmo produto.
-- Sem preços. Rode UMA vez no SQL Editor do Supabase (pode rodar de novo).
insert into public.vinculos (cod, cod_base, kg, fator, obs) values
  (68, 58, null, 1, 'Couve Manteiga (68) usa o preço do 58')
on conflict (cod) do update set cod_base=excluded.cod_base, kg=excluded.kg, fator=excluded.fator, obs=excluded.obs;
