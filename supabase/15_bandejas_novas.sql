-- Bandejas novas (planilha Bandejas_completar) e correcao do 108 para 500 g. Pode rodar de novo.
insert into public.bandejas (cod, gramas, kg_cx, cod_base) values
  (17,200,8,18),
  (45,700,20,42),
  (60,500,10,35),
  (118,340,20,24),
  (167,400,10,194),
  (172,500,20,25),
  (176,800,20,1),
  (177,800,20,2),
  (181,400,20,12),
  (203,500,20,20),
  (204,300,16,21),
  (205,300,13,38),
  (206,300,12,47),
  (398,300,10,30),
  (864,500,14,40),
  (1476,300,20,186),
  (108,500,20,7)
on conflict (cod) do update set gramas=excluded.gramas, kg_cx=excluded.kg_cx, cod_base=excluded.cod_base;
