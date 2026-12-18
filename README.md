# Calculadora de Margem · Takaara / União (503)

Calculadora para vendedores e diretoria saberem se o pedido está dentro da meta de margem.
A meta vale para o **pedido inteiro** (margem + despesa fixa + despesa variável), não por produto.

## Etapa 1 (esta)
- Acesso: Administrador/Suporte e Diretoria, com e-mail e senha (Supabase Auth).
- Duas tabelas de preço: **Mercados** e **Ceasa e Pedra** (seletor no topo).
- Preços, vínculos, bandejas e percentuais vêm do banco; nada de preço fica neste repositório.
- Vendas do ERP: carregadas no banco por um script no PC (próximo passo, depende das views).

## Como está montado
- `index.html`: a tela inteira (um arquivo só), publicada no GitHub Pages.
- `supabase/01_estrutura.sql`: tabelas e regras de segurança (RLS).
- `supabase/02_vinculos_bandejas.sql`: vínculos de produtos e bandejas (sem preços).
- `supabase/03_usuarios_no_app.sql`: funções para criar/trocar senha/desativar/excluir usuários dentro do app (aba "Usuários").
- `supabase/06_data_tabela.sql`: data da tabela de preço (automática ao gravar preços; o administrador pode corrigir).
- `supabase/07_tabelas_erp.sql`: tabelas de preço do ERP por período de validade (Mercados e Ceasa/Pedra) + kg por caixa.
- `supabase/04_primeiro_administrador.sql`: cria só o primeiro administrador (troque e-mail/senha antes; não suba a senha ao GitHub).
- `supabase/03_carga_*.sql`: carga de preços, **fica só no seu PC** (está no `.gitignore`).

## Segurança
O repositório é público. A chave que está no `index.html` é a *publicável*, feita para ficar no
navegador: sem login e sem perfil, as regras do banco não deixam ler nada.
Nunca coloque aqui a chave secreta (`sb_secret_…`), a senha do banco ou arquivos com preços.

## Regras de cálculo
- Custo do item = preço da caixa na tabela (× fator do vínculo) ou, em KG, preço ÷ kg por caixa.
- Bandeja = preço da caixa ÷ bandejas por caixa + taxa fixa (R$ 1,00).
- Margem do pedido = (Σ venda − Σ custo) ÷ Σ venda; precisa ser ≥ soma dos percentuais da diretoria.

## Envio automático dos preços do ERP (`sync/`)
`sync/sync_precos.ps1` lê as tabelas de preço do ERP (TABELA DE CUSTO → Mercados; TABELA CEASA → Ceasa e Pedra; só à vista, ativas, não encerradas) e grava no Supabase. Roda no PC, a cada 30 min, pela tarefa criada por `instalar_tarefa.bat`.
Copie `config.exemplo.json` para `config.local.json` e preencha (esse arquivo nunca vai para o GitHub).

## Tabela de Preços (pasta `tabela/`)
Tela de preços do dia (abas Custo e Ceasa) em `https://takaara-uniao.github.io/calculadora-margem/tabela/`.
Mesmo Supabase da calculadora; usuários próprios (`tp_perfis`): **editor** digita e libera, **vendedor** só vê o liberado.
SQL: `supabase/21_tabela_precos.sql`. Produtos e preços ficam só no banco (a carga fica no PC, `03_carga_*.sql`, fora do GitHub).
