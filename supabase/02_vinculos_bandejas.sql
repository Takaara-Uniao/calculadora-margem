-- Vínculos e bandejas (sem preços). Rode depois do 01_estrutura.sql.

insert into public.vinculos (cod, cod_base, kg, fator, obs) values
  (138, 39, 20, 1,   'Repolho Verde Kilo usa a caixa do Repolho Verde (39)'),
  (122, 40, 13, 1,   'Repolho Roxo Kilo usa a caixa do Repolho Roxo (40)'),
  (142, 30, null, 1, 'Pimenta Vermelha usa a Pimenta Ardida (30)'),
  (13,  46, 18, 0.9, 'Tomate 18kg = 90% do preço do 46 (caixa de 18 kg)'),
  (48,  42, 18, 0.9, 'Tomate Longa Vida 18kg = 90% do preço do 42 (caixa de 18 kg)')
on conflict (cod) do update set cod_base=excluded.cod_base, kg=excluded.kg, fator=excluded.fator, obs=excluded.obs;

-- bandeja: cod da bandeja, gramas, kg da caixa, cod da caixa na tabela de preços
insert into public.bandejas (cod, gramas, kg_cx, cod_base) values
  (108,800,20,7),(123,500,20,159),(87,600,12,11),(116,600,20,57),(109,500,20,179),
  (61,500,20,15),(26,250,14,19),(184,250,20,20),(112,400,14,21),(160,500,20,159),
  (28,500,20,27),(171,300,10,32),(125,200,10,31),(126,200,10,30),(134,400,10,35),
  (132,400,10,36),(99,400,13,38),(43,700,20,46),(73,180,20,186),(33,180,20,186),
  (107,400,12,47),(92,500,20,4),(51,600,20,9)
on conflict (cod) do update set gramas=excluded.gramas, kg_cx=excluded.kg_cx, cod_base=excluded.cod_base;
