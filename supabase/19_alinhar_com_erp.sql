-- Alinha o kg por caixa e a gramatura das bandejas ao cadastro do ERP (confira antes de rodar).
-- Só rode se o ERP estiver certo. Produto 193 (Pimenta Biquinho): no ERP o fator KG está 1, mas a caixa é de 10 kg.
insert into public.produtos_kg (cod, kg_cx, atualizado_em) values
  (11, 13, now()),   -- Berinjela: calculadora 12, ERP 13
  (19, 14, now()),   -- Gengibre: calculadora 15, ERP 14
  (21, 16, now()),   -- Jilo: calculadora 13, ERP 16
  (38, 13, now()),   -- Quiabo: calculadora 12, ERP 13
  (47, 13, now()),   -- Vagem: calculadora 12, ERP 13
  (40, 14, now()),   -- Repolho Roxo Caixa: calculadora 13, ERP 14
  (193, 10, now())   -- Pimenta Biquinho: ERP com fator 1 (erro de cadastro)
on conflict (cod) do update set kg_cx=excluded.kg_cx, atualizado_em=excluded.atualizado_em;

-- Abóbora Itália 500G: o ERP diz 500 g, a calculadora estava com 800 g
update public.bandejas set gramas = 500 where cod = 108;
-- Repolho Roxo Kilo: a caixa passa a ser a do ERP (14 kg)
update public.vinculos set kg = 14 where cod = 122;
