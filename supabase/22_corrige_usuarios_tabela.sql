-- Correcao: botao Usuarios da Tabela de Precos (erro "column reference id is ambiguous")
create or replace function public.tp_listar_usuarios()
returns table (id uuid, email text, nome text, papel text, ativo boolean, ultimo_acesso timestamptz)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.perfis f where f.id = auth.uid() and f.papel = 'admin' and f.ativo)
    then raise exception 'Apenas o administrador pode ver os usuários.'; end if;
  return query select p.id, u.email::text, p.nome, p.papel, p.ativo, u.last_sign_in_at
               from public.tp_perfis p join auth.users u on u.id = p.id order by p.nome;
end $$;
revoke all on function public.tp_listar_usuarios() from public, anon;
grant execute on function public.tp_listar_usuarios() to authenticated;
