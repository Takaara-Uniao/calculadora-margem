-- Cria o PRIMEIRO administrador (os demais você cria dentro do app, aba "Usuários").
-- 1) troque o e-mail e a senha abaixo (mínimo 8 caracteres)  2) rode  3) NÃO salve a senha neste arquivo no GitHub.
do $$
declare
  v_email text := 'TROQUE@EMAIL';
  v_senha text := 'TROQUE-A-SENHA';
begin
  if exists (select 1 from public.perfis where papel = 'admin') then
    raise notice 'Já existe administrador. Nada foi feito.'; return;
  end if;
  if v_email like 'TROQUE%' or v_senha like 'TROQUE%' then
    raise exception 'Troque o e-mail e a senha antes de rodar.';
  end if;
  perform public._criar_usuario(v_email, v_senha, 'Administrador', 'admin');
  raise notice 'Administrador criado: %', v_email;
end $$;
