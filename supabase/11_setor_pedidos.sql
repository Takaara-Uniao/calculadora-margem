-- Setor do cliente (Entidades.CodSetorReg: 13 MERCADO, 14 CEASA, 15 PEDRA) gravado em cada pedido.
-- Define qual tabela de preço vale para o pedido. Pode rodar de novo.
alter table public.pedidos_erp add column if not exists cod_setor int;
