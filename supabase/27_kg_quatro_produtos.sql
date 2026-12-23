-- Alinha o kg por caixa de 4 produtos ao cadastro do ERP (so a tela; o calculo ja usava o ERP).
insert into public.produtos_kg (cod, kg_cx, atualizado_em) values
  (113, 18,   now()),  -- Manga Tomy: tela 20, ERP 18
  (189, 10,   now()),  -- Pimenta de Cheiro: tela 1, ERP 10
  (127, 10,   now()),  -- Pimenta Malagueta KG: tela 1, ERP 10
  (33,  0.18, now())   -- Tomate Cereja 180g Bandeja: tela 1, ERP 0,18
on conflict (cod) do update set kg_cx = excluded.kg_cx, atualizado_em = excluded.atualizado_em;
