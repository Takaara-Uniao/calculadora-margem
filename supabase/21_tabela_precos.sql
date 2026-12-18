-- Tabela de Preços Takaara (abas Custo e Ceasa) · mesma base do Supabase da Calculadora.
-- Rode UMA vez no SQL Editor (pode rodar de novo sem estragar). Depois rode a carga local 03_carga_tabela.sql.
-- Quem usa a tabela fica em tp_perfis (separado da calculadora): 'editor' digita e libera, 'vendedor' só consulta o que foi liberado.
-- Quem é Administrador/Suporte na calculadora também edita a tabela e gerencia os usuários dela.

create table if not exists public.tp_perfis (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text not null,
  papel text not null check (papel in ('editor','vendedor')),
  ativo boolean not null default true,
  criado_em timestamptz not null default now()
);

-- papel do usuário logado na tabela: editor | vendedor | null (sem acesso)
create or replace function public.tp_papel()
returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    (select 'editor' from public.perfis where id = auth.uid() and ativo and papel = 'admin'),
    (select papel from public.tp_perfis where id = auth.uid() and ativo),
    (select 'vendedor' from public.perfis where id = auth.uid() and ativo and papel = 'diretoria')
  )
$$;
revoke all on function public.tp_papel() from public, anon;
grant execute on function public.tp_papel() to authenticated;


-- quem sou eu na tabela: papel (editor|vendedor), nome e se sou Administrador/Suporte
create or replace function public.tp_eu()
returns table (papel text, nome text, admin boolean)
language sql stable security definer set search_path = public as $$
  select public.tp_papel(),
         coalesce((select t.nome from public.tp_perfis t where t.id = auth.uid()), (select p.nome from public.perfis p where p.id = auth.uid())),
         exists (select 1 from public.perfis p where p.id = auth.uid() and p.papel = 'admin' and p.ativo)
$$;
revoke all on function public.tp_eu() from public, anon;
grant execute on function public.tp_eu() to authenticated;

create table if not exists public.tp_produtos (
  cod int primary key,
  nome text not null,
  un text not null default '',
  ordem int not null default 0
);

-- datas liberadas para os vendedores
create table if not exists public.tp_liberadas (
  data date primary key,
  liberada_em timestamptz not null default now(),
  liberada_por uuid default auth.uid(),
  liberada_nome text
);

-- preços digitados (rascunho e liberados ficam no mesmo lugar; a liberação é o registro em tp_liberadas)
create table if not exists public.tp_precos (
  data date not null,
  tipo text not null check (tipo in ('custo','ceasa')),
  cod int not null,
  preco numeric(12,2) not null check (preco >= 0),
  atualizado_em timestamptz not null default now(),
  atualizado_por uuid default auth.uid(),
  primary key (data, tipo, cod)
);

alter table public.tp_perfis enable row level security;
alter table public.tp_produtos enable row level security;
alter table public.tp_liberadas enable row level security;
alter table public.tp_precos enable row level security;

drop policy if exists tp_perfis_proprio on public.tp_perfis;
create policy tp_perfis_proprio on public.tp_perfis for select to authenticated using (id = auth.uid());

drop policy if exists tp_produtos_ler on public.tp_produtos;
create policy tp_produtos_ler on public.tp_produtos for select to authenticated using (public.tp_papel() is not null);
drop policy if exists tp_produtos_esc on public.tp_produtos;
create policy tp_produtos_esc on public.tp_produtos for all to authenticated
  using (public.tp_papel() = 'editor') with check (public.tp_papel() = 'editor');

drop policy if exists tp_liberadas_ler on public.tp_liberadas;
create policy tp_liberadas_ler on public.tp_liberadas for select to authenticated using (public.tp_papel() is not null);
drop policy if exists tp_liberadas_esc on public.tp_liberadas;
create policy tp_liberadas_esc on public.tp_liberadas for all to authenticated
  using (public.tp_papel() = 'editor') with check (public.tp_papel() = 'editor');

-- vendedor só enxerga preços de datas liberadas; editor enxerga tudo
drop policy if exists tp_precos_ler on public.tp_precos;
create policy tp_precos_ler on public.tp_precos for select to authenticated
  using (public.tp_papel() = 'editor'
         or (public.tp_papel() = 'vendedor' and exists (select 1 from public.tp_liberadas l where l.data = tp_precos.data)));
drop policy if exists tp_precos_esc on public.tp_precos;
create policy tp_precos_esc on public.tp_precos for all to authenticated
  using (public.tp_papel() = 'editor') with check (public.tp_papel() = 'editor');

grant select, insert, update, delete on public.tp_produtos, public.tp_liberadas, public.tp_precos to authenticated;
grant select on public.tp_perfis to authenticated;
grant all on public.tp_perfis, public.tp_produtos, public.tp_liberadas, public.tp_precos to service_role;

-- usuários da tabela (só Administrador/Suporte) ---------------------------------
create or replace function public.tp_criar_usuario(p_email text, p_senha text, p_nome text, p_papel text)
returns uuid language plpgsql security definer set search_path = public, auth, extensions as $$
declare v_id uuid; v_email text := lower(trim(p_email)); v_nome text := trim(p_nome);
begin
  if public.tp_papel() is distinct from 'editor' or not exists (select 1 from public.perfis where id = auth.uid() and papel = 'admin' and ativo)
    then raise exception 'Apenas o administrador pode criar usuários.'; end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'E-mail inválido.'; end if;
  if v_nome = '' then raise exception 'Informe o nome.'; end if;
  if p_papel not in ('editor','vendedor') then raise exception 'Perfil inválido.'; end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is null then
    if coalesce(length(p_senha),0) < 8 then raise exception 'A senha precisa ter pelo menos 8 caracteres.'; end if;
    v_id := gen_random_uuid();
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
  end if;
  if exists (select 1 from public.tp_perfis where id = v_id) then raise exception 'Este e-mail já tem acesso à tabela.'; end if;
  insert into public.tp_perfis (id, nome, papel) values (v_id, v_nome, p_papel);
  return v_id;
end $$;

create or replace function public.tp_listar_usuarios()
returns table (id uuid, email text, nome text, papel text, ativo boolean, ultimo_acesso timestamptz)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.perfis f where f.id = auth.uid() and f.papel = 'admin' and f.ativo)
    then raise exception 'Apenas o administrador pode ver os usuários.'; end if;
  return query select p.id, u.email::text, p.nome, p.papel, p.ativo, u.last_sign_in_at
               from public.tp_perfis p join auth.users u on u.id = p.id order by p.nome;
end $$;

create or replace function public.tp_alterar_usuario(p_id uuid, p_nome text, p_papel text, p_ativo boolean)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.perfis where id = auth.uid() and papel = 'admin' and ativo)
    then raise exception 'Apenas o administrador pode alterar usuários.'; end if;
  if p_papel not in ('editor','vendedor') then raise exception 'Perfil inválido.'; end if;
  update public.tp_perfis set nome = trim(p_nome), papel = p_papel, ativo = p_ativo where id = p_id;
  if not found then raise exception 'Usuário não encontrado.'; end if;
end $$;

create or replace function public.tp_trocar_senha(p_id uuid, p_senha text)
returns void language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if not exists (select 1 from public.perfis where id = auth.uid() and papel = 'admin' and ativo)
    then raise exception 'Apenas o administrador pode trocar senhas.'; end if;
  if not exists (select 1 from public.tp_perfis where id = p_id) then raise exception 'Usuário não encontrado.'; end if;
  if coalesce(length(p_senha),0) < 8 then raise exception 'A senha precisa ter pelo menos 8 caracteres.'; end if;
  update auth.users set encrypted_password = crypt(p_senha, gen_salt('bf')), updated_at = now() where id = p_id;
end $$;

-- remove só o acesso à tabela (a conta de login continua, caso ela use a calculadora)
create or replace function public.tp_remover_usuario(p_id uuid)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.perfis where id = auth.uid() and papel = 'admin' and ativo)
    then raise exception 'Apenas o administrador pode remover usuários.'; end if;
  delete from public.tp_perfis where id = p_id;
  if not exists (select 1 from public.perfis where id = p_id) then delete from auth.users where id = p_id; end if;
end $$;

revoke all on function public.tp_criar_usuario(text,text,text,text) from public, anon;
revoke all on function public.tp_listar_usuarios() from public, anon;
revoke all on function public.tp_alterar_usuario(uuid,text,text,boolean) from public, anon;
revoke all on function public.tp_trocar_senha(uuid,text) from public, anon;
revoke all on function public.tp_remover_usuario(uuid) from public, anon;
grant execute on function public.tp_criar_usuario(text,text,text,text) to authenticated;
grant execute on function public.tp_listar_usuarios() to authenticated;
grant execute on function public.tp_alterar_usuario(uuid,text,text,boolean) to authenticated;
grant execute on function public.tp_trocar_senha(uuid,text) to authenticated;
grant execute on function public.tp_remover_usuario(uuid) to authenticated;
