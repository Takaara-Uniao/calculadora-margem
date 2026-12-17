-- Vínculos novos (ERP -> código da tabela). Rode no SQL Editor do Supabase.
insert into public.vinculos (cod, cod_base, kg, fator, obs) values
  (152, 3,   20, 1, 'Tomate Italiano Médio usa o Tomate (3)'),
  (148, 39,  20, 1, 'Repolho Verde Limpo usa o Repolho Verde (39)'),
  (812, 186, 20, 1, 'Mini Tomate Especial KG usa o Tomate Cereja (186)'),
  (180, 179, 20, 1, 'Cenoura a Saco usa a 179'),
  (159, 23,  20, 1, 'Mandioquinha usa o 23'),
  (149, 40,  14, 1, 'Repolho Roxo Limpo usa o Repolho Roxo (40)'),
  (91,  90,  20, 1, 'Cenoura G Saco usa o 90')
on conflict (cod) do update set cod_base=excluded.cod_base, kg=excluded.kg, fator=excluded.fator, obs=excluded.obs;
