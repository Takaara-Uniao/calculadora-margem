-- Importar planilhas de preço (Custo / Ceasa) pelo app. Rode depois do 07. Pode rodar mais de uma vez.
-- As planilhas entram em tabelas_erp / precos_erp (mesmo lugar das tabelas do ERP), com origem 'planilha' e código a partir de 900000.
alter table public.tabelas_erp add column if not exists origem text not null default 'erp';

drop policy if exists tabelas_erp_esc on public.tabelas_erp;
create policy tabelas_erp_esc on public.tabelas_erp for all to authenticated
  using (public.papel_atual() = 'admin' and origem = 'planilha') with check (public.papel_atual() = 'admin' and origem = 'planilha');
drop policy if exists precos_erp_esc on public.precos_erp;
create policy precos_erp_esc on public.precos_erp for all to authenticated
  using (public.papel_atual() = 'admin' and cod_erp >= 900000) with check (public.papel_atual() = 'admin' and cod_erp >= 900000);

grant select, insert, update, delete on public.tabelas_erp, public.precos_erp to authenticated;
