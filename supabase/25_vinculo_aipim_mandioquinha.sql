-- Aipim (23) e Mandioquinha (159) têm o mesmo preço. Na Tabela de Preços fica só a Mandioquinha (159).
-- Então o Aipim passa a usar o preço da 159 (antes era ao contrário).
insert into public.vinculos (cod, cod_base, kg, fator, obs) values
  (23, 159, 20, 1, 'Aipim usa o preco da Mandioquinha (159)')
on conflict (cod) do update set cod_base=excluded.cod_base, kg=excluded.kg, fator=excluded.fator, obs=excluded.obs;
delete from public.vinculos where cod = 159;
