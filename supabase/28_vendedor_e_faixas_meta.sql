-- Perfil Vendedor (teste) + metas por faixa visiveis a todos (sem % de comissao).
-- Rode DEPOIS do 26_comissao.sql. Pode rodar mais de uma vez.

-- 1) marca quem e vendedor (continua com papel 'diretoria' para as permissoes de leitura)
alter table public.perfis add column if not exists vendedor boolean not null default false;

create or replace function public.admin_definir_vendedor(p_id uuid, p_vend boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode alterar usuários.'; end if;
  update public.perfis set vendedor = coalesce(p_vend,false) where id = p_id and papel = 'diretoria';
end $$;
revoke all on function public.admin_definir_vendedor(uuid, boolean) from public, anon;
grant execute on function public.admin_definir_vendedor(uuid, boolean) to authenticated;

drop function if exists public.admin_listar_usuarios();
create or replace function public.admin_listar_usuarios()
returns table (id uuid, email text, nome text, papel text, ativo boolean, ultimo_acesso timestamptz, vendedor boolean)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode ver os usuários.'; end if;
  return query select p.id, u.email::text, p.nome, p.papel, p.ativo, u.last_sign_in_at, p.vendedor
               from public.perfis p join auth.users u on u.id = p.id order by p.nome;
end $$;
revoke all on function public.admin_listar_usuarios() from public, anon;
grant execute on function public.admin_listar_usuarios() to authenticated;

-- 2) faixas de margem (meta) para qualquer usuario logado: so a margem minima e o nome, sem o % de comissao
create or replace function public.faixas_meta()
returns table (linha text, minimo numeric, faixa text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not exists (select 1 from public.perfis f where f.id = auth.uid() and f.ativo) then return; end if;
  return query select c.linha, c.minimo, c.faixa from public.comissao_faixas c order by c.linha, c.minimo desc;
end $$;
revoke all on function public.faixas_meta() from public, anon;
grant execute on function public.faixas_meta() to authenticated;

-- 3) % de comissao: so Administrador e Diretoria (vendedor nao le)
drop policy if exists comissao_ler on public.comissao_faixas;
create policy comissao_ler on public.comissao_faixas for select to authenticated
  using (exists (select 1 from public.perfis f where f.id = auth.uid() and f.ativo and f.papel in ('admin','diretoria') and not f.vendedor));
