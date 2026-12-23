-- Rode DEPOIS do 26 e do 28. Nao contem valores de comissao.
create or replace function public.admin_criar_vendedor(p_email text, p_senha text, p_nome text)
returns uuid language plpgsql security definer set search_path = public, auth, extensions as $$
declare v uuid;
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode criar usuarios.'; end if;
  v := public._criar_usuario(p_email, p_senha, p_nome, 'diretoria');
  update public.perfis set vendedor = true where id = v;
  return v;
end $$;
revoke all on function public.admin_criar_vendedor(text,text,text) from public, anon;
grant execute on function public.admin_criar_vendedor(text,text,text) to authenticated;

create or replace function public.admin_salvar_faixas(p_linha text, p_dados jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador altera as faixas.'; end if;
  if p_linha not in ('MERCADOS','CEASA_PEDRA') then raise exception 'Linha invalida.'; end if;
  if jsonb_typeof(p_dados) <> 'array' or jsonb_array_length(p_dados) = 0 then raise exception 'Dados invalidos.'; end if;
  delete from public.comissao_faixas where linha = p_linha;
  insert into public.comissao_faixas (linha, minimo, faixa, pct)
  select p_linha, (x->>'minimo')::numeric, x->>'faixa', (x->>'pct')::numeric from jsonb_array_elements(p_dados) x;
end $$;
revoke all on function public.admin_salvar_faixas(text,jsonb) from public, anon;
grant execute on function public.admin_salvar_faixas(text,jsonb) to authenticated;
