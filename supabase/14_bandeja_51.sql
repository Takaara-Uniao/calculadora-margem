-- Bandeja 51 (Batata Doce 600g) usa o preco da caixa do codigo 9 (Batata Doce Roxa cx 20kg). Pode rodar de novo.
insert into public.bandejas (cod, gramas, kg_cx, cod_base) values (51, 600, 20, 9)
on conflict (cod) do update set gramas=excluded.gramas, kg_cx=excluded.kg_cx, cod_base=excluded.cod_base;
