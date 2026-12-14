-- Usuários criados dentro do app (aba "Usuários"), igual ao app de visitas.
-- Rode UMA vez, depois do 01 e do 02. Só o Administrador/Suporte cria, troca senha, desativa e exclui.

alter table public.perfis add column if not exists ativo boolean not null default true;

-- usuário desativado perde todo o acesso
create or replace function public.papel_atual()
returns text language sql stable security definer set search_path = public as $$
  select papel from public.perfis where id = auth.uid() and ativo
$$;

-- o admin enxerga todos os perfis (a tela de usuários)
drop policy if exists perfis_admin_ler on public.perfis;
create policy perfis_admin_ler on public.perfis for select to authenticated using (public.papel_atual() = 'admin');

-- função interna: cria o usuário no login do Supabase + o perfil
create or replace function public._criar_usuario(p_email text, p_senha text, p_nome text, p_papel text)
returns uuid language plpgsql security definer set search_path = public, auth, extensions as $$
declare v_id uuid := gen_random_uuid(); v_email text := lower(trim(p_email)); v_nome text := trim(p_nome);
begin
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'E-mail inválido.'; end if;
  if coalesce(length(p_senha),0) < 8 then raise exception 'A senha precisa ter pelo menos 8 caracteres.'; end if;
  if v_nome = '' then raise exception 'Informe o nome.'; end if;
  if p_papel not in ('admin','diretoria') then raise exception 'Perfil inválido.'; end if;
  if exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'Já existe um usuário com este e-mail.'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
          crypt(p_senha, gen_salt('bf')), now(),
          '{"provider":"email","providers":["email"]}', jsonb_build_object('nome', v_nome), now(), now(),
          '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text,
          jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
          'email', now(), now(), now());
  insert into public.perfis (id, nome, papel) values (v_id, v_nome, p_papel);
  return v_id;
end $$;
revoke all on function public._criar_usuario(text,text,text,text) from public, anon, authenticated;

create or replace function public.admin_criar_usuario(p_email text, p_senha text, p_nome text, p_papel text default 'diretoria')
returns uuid language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode criar usuários.'; end if;
  return public._criar_usuario(p_email, p_senha, p_nome, p_papel);
end $$;

create or replace function public.admin_listar_usuarios()
returns table (id uuid, email text, nome text, papel text, ativo boolean, ultimo_acesso timestamptz)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode ver os usuários.'; end if;
  return query select p.id, u.email::text, p.nome, p.papel, p.ativo, u.last_sign_in_at
               from public.perfis p join auth.users u on u.id = p.id order by p.nome;
end $$;

create or replace function public.admin_alterar_usuario(p_id uuid, p_nome text, p_papel text, p_ativo boolean)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode alterar usuários.'; end if;
  if p_papel not in ('admin','diretoria') then raise exception 'Perfil inválido.'; end if;
  if p_id = auth.uid() and (p_papel <> 'admin' or not p_ativo) then raise exception 'Você não pode tirar o seu próprio acesso de administrador.'; end if;
  update public.perfis set nome = trim(p_nome), papel = p_papel, ativo = p_ativo where id = p_id;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $$;

create or replace function public.admin_trocar_senha(p_id uuid, p_senha text)
returns void language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode trocar senhas.'; end if;
  if coalesce(length(p_senha),0) < 8 then raise exception 'A senha precisa ter pelo menos 8 caracteres.'; end if;
  update auth.users set encrypted_password = crypt(p_senha, gen_salt('bf')), updated_at = now() where id = p_id;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $$;

create or replace function public.admin_excluir_usuario(p_id uuid)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if public.papel_atual() is distinct from 'admin' then raise exception 'Apenas o administrador pode excluir usuários.'; end if;
  if p_id = auth.uid() then raise exception 'Você não pode excluir o seu próprio usuário.'; end if;
  delete from auth.users where id = p_id;
end $$;

revoke all on function public.admin_criar_usuario(text,text,text,text) from public, anon;
revoke all on function public.admin_listar_usuarios() from public, anon;
revoke all on function public.admin_alterar_usuario(uuid,text,text,boolean) from public, anon;
revoke all on function public.admin_trocar_senha(uuid,text) from public, anon;
revoke all on function public.admin_excluir_usuario(uuid) from public, anon;
grant execute on function public.admin_criar_usuario(text,text,text,text) to authenticated;
grant execute on function public.admin_listar_usuarios() to authenticated;
grant execute on function public.admin_alterar_usuario(uuid,text,text,boolean) to authenticated;
grant execute on function public.admin_trocar_senha(uuid,text) to authenticated;
grant execute on function public.admin_excluir_usuario(uuid) to authenticated;
