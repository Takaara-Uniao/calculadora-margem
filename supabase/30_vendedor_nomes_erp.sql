-- Vendedor com um ou mais nomes no ERP. Rode DEPOIS do 28 e do 29.
alter table public.perfis add column if not exists vendedor_erp text[] not null default '{}';

create or replace function public.admin_definir_nomes_erp(p_id uuid, p_nomes text[])
returns void language plpgsql security definer set search_path = public as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode alterar usuarios.'; end if;
  update public.perfis set vendedor_erp = coalesce(
    (select array_agg(distinct trim(x)) from unnest(p_nomes) x where trim(x) <> ''), '{}')
  where id = p_id;
end $$;
revoke all on function public.admin_definir_nomes_erp(uuid, text[]) from public, anon;
grant execute on function public.admin_definir_nomes_erp(uuid, text[]) to authenticated;

drop function if exists public.admin_listar_usuarios();
create or replace function public.admin_listar_usuarios()
returns table (id uuid, email text, nome text, papel text, ativo boolean, ultimo_acesso timestamptz, vendedor boolean, vendedor_erp text[])
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode ver os usuarios.'; end if;
  return query select p.id, u.email::text, p.nome, p.papel, p.ativo, u.last_sign_in_at, p.vendedor, p.vendedor_erp
               from public.perfis p join auth.users u on u.id = p.id order by p.nome;
end $$;
revoke all on function public.admin_listar_usuarios() from public, anon;
grant execute on function public.admin_listar_usuarios() to authenticated;
