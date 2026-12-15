# Envia as tabelas de preço do ERP (SQL Server) para o Supabase.
# Roda no PC do David, a cada 30 minutos (ver instalar_tarefa.bat).
# Usa o arquivo config.local.json (ao lado deste script) — ele tem senhas e NUNCA vai para o GitHub.

$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $pasta 'sync.log'
function Log($m) { $l = '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content -Path $logFile -Value $l -Encoding UTF8; Write-Host $l }

try {
  $cfg = Get-Content (Join-Path $pasta 'config.local.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  $base = $cfg.supabaseUrl.TrimEnd('/') + '/rest/v1'
  $chave = ([string]$cfg.supabaseSecretKey).Trim().Trim('.')
  Log ('Chave secreta: {0} caracteres, comeca com sb_secret_: {1}' -f $chave.Length, $chave.StartsWith('sb_secret_'))
  $hdr = @{ 'apikey' = $chave }

  # pré-teste da chave e das tabelas
  function Status($h, $caminho) {
    try { $x = Invoke-WebRequest -UseBasicParsing -UserAgent 'calculadora-sync/1.0' -Method Get -Uri ($base + $caminho) -Headers $h; return [string][int]$x.StatusCode }
    catch {
      $c = ''; if ($_.Exception.Response) { $c = [string][int]$_.Exception.Response.StatusCode } else { $c = $_.Exception.Message }
      $d = ''; if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $d = ' ' + $_.ErrorDetails.Message }
      return ($c + $d)
    }
  }
  Log ('Teste 1 - chave (raiz da API): ' + (Status $hdr '/'))
  Log ('Teste 2 - tabela tabelas_erp: ' + (Status $hdr '/tabelas_erp?select=cod_erp&limit=1'))
  Log ('Teste 3 - tabela produtos_kg: ' + (Status $hdr '/produtos_kg?select=cod&limit=1'))

  function Enviar($metodo, $url, $corpo, $extra) {
    $h = @{} + $hdr
    if ($extra) { foreach ($k in $extra.Keys) { $h[$k] = $extra[$k] } }
    $params = @{ Method = $metodo; Uri = $url; Headers = $h; UserAgent = 'calculadora-sync/1.0'; ContentType = 'application/json; charset=utf-8' }
    if ($null -ne $corpo) { $params['Body'] = [System.Text.Encoding]::UTF8.GetBytes($corpo) }
    Invoke-RestMethod @params | Out-Null
  }

  # --- lê do ERP -------------------------------------------------------------
  $cs = 'Server={0};Database={1};User Id={2};Password={3};TrustServerCertificate=True;Connect Timeout=20' -f $cfg.sqlServer, $cfg.database, $cfg.sqlUser, $cfg.sqlPassword
  $con = New-Object System.Data.SqlClient.SqlConnection($cs)
  $con.Open()

  # tabelas ativas, à vista (V), não encerradas, com validade de ontem em diante (hoje, amanhã e as já cadastradas)
  $sqlTab = @"
SELECT CodTabelaEnt, Descricao,
       CONVERT(varchar(10), DataValidadeIni, 23) AS Ini,
       CONVERT(varchar(10), DataValidadeFim, 23) AS Fim
FROM TabelaPrEntidade
WHERE Inativo = 'N' AND DataEncerramento IS NULL AND TipoPreco = 'V'
  AND DataValidadeFim >= DATEADD(day, -@dias, CAST(GETDATE() AS date))
  AND (Descricao LIKE 'TABELA DE CUSTO%' OR Descricao LIKE 'TABELA CEASA%')
ORDER BY CodTabelaEnt
"@
  $cmd = $con.CreateCommand(); $cmd.CommandText = $sqlTab
  $dias = if ($cfg.diasAtras) { [int]$cfg.diasAtras } else { 1 }   # opcional no config: quantos dias para trás enviar
  [void]$cmd.Parameters.AddWithValue('@dias', $dias)
  $tabs = @()
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $desc = [string]$r['Descricao']
    $linha = if ($desc -like 'TABELA CEASA*') { 'CEASA_PEDRA' } else { 'MERCADOS' }
    $tabs += [pscustomobject]@{ cod_erp = [int]$r['CodTabelaEnt']; linha = $linha; descricao = $desc; valido_ini = [string]$r['Ini']; valido_fim = [string]$r['Fim'] }
  }
  $r.Close()
  if ($tabs.Count -eq 0) { Log 'Nenhuma tabela ativa encontrada (nada enviado). Cadastre a tabela do dia no ERP ou aumente diasAtras no config.local.json.'; $con.Close(); exit 0 }

  $totalItens = 0
  foreach ($t in $tabs) {
    $cmd = $con.CreateCommand()
    $cmd.CommandText = @"
SELECT i.CodProduto, ISNULL(p.Descricao, '') AS Produto, i.CodUnidade, i.PrVenda
FROM TabelaPrEntidadeItens i
LEFT JOIN Produtos p ON p.CodProduto = i.CodProduto
WHERE i.CodTabelaEnt = @cod
"@
    [void]$cmd.Parameters.AddWithValue('@cod', $t.cod_erp)
    $itens = New-Object System.Collections.ArrayList
    $r = $cmd.ExecuteReader()
    while ($r.Read()) {
      $preco = if ($r['PrVenda'] -is [DBNull]) { $null } else { [math]::Round([decimal]$r['PrVenda'], 4) }
      [void]$itens.Add([ordered]@{
        cod_erp = $t.cod_erp; cod = [int]$r['CodProduto']; produto = ([string]$r['Produto']).Trim()
        unidade = ([string]$r['CodUnidade']).Trim(); preco = $preco })
    }
    $r.Close()
    if ($itens.Count -eq 0) { Log ("Tabela {0} ({1}) sem itens - ignorada." -f $t.cod_erp, $t.descricao); continue }

    # --- envia para o Supabase -----------------------------------------------
    $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
    $corpoTab = ConvertTo-Json -InputObject @([ordered]@{ cod_erp = $t.cod_erp; linha = $t.linha; descricao = $t.descricao; valido_ini = $t.valido_ini; valido_fim = $t.valido_fim; atualizado_em = (Get-Date).ToUniversalTime().ToString('o') }) -Depth 4
    Enviar 'POST' ($base + '/tabelas_erp?on_conflict=cod_erp') $corpoTab $up

    for ($i = 0; $i -lt $itens.Count; $i += 400) {
      $fim = [math]::Min($i + 399, $itens.Count - 1)
      $lote = ConvertTo-Json -InputObject @($itens[$i..$fim]) -Depth 4
      Enviar 'POST' ($base + '/precos_erp?on_conflict=cod_erp,cod') $lote $up
    }
    # remove produtos que saíram da tabela no ERP
    $codigos = ($itens | ForEach-Object { $_.cod }) -join ','
    Enviar 'DELETE' ($base + '/precos_erp?cod_erp=eq.' + $t.cod_erp + '&cod=not.in.(' + $codigos + ')') $null @{ 'Prefer' = 'return=minimal' }

    $totalItens += $itens.Count
    Log ("OK tabela {0} [{1}] {2} a {3}: {4} itens" -f $t.cod_erp, $t.linha, $t.valido_ini, $t.valido_fim, $itens.Count)
  }
  $con.Close()
  Log ("Fim: {0} tabelas, {1} itens." -f $tabs.Count, $totalItens)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  try { if ($_.Exception.Response) { $sr = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream()); $det = ' | ' + $sr.ReadToEnd() } } catch {}
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
