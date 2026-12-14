-- Perfis de acesso. Antes: crie os usuários em Supabase > Authentication > Users > Add user
-- (marque "Auto Confirm User"). Depois troque os e-mails abaixo e rode.
--   admin     = Administrador/Suporte (edita preços, vê a aba Suporte)
--   diretoria = Diretoria (vê tudo e define os percentuais)

insert into public.perfis (id, nome, papel)
select id, 'Administrador', 'admin' from auth.users where email = 'TROQUE@EMAIL-DO-ADMIN'
on conflict (id) do update set nome = excluded.nome, papel = excluded.papel;

insert into public.perfis (id, nome, papel)
select id, 'Diretoria', 'diretoria' from auth.users where email = 'TROQUE@EMAIL-DA-DIRETORIA'
on conflict (id) do update set nome = excluded.nome, papel = excluded.papel;
