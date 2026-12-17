# Calcula a devolucao por cliente (devolvido / faturado) e envia para o Supabase.
# Usa o mesmo config.local.json do sync_precos.ps1. Campos opcionais no config:
#   "empresa": 503          (vendas; padrão 503)
#   "tipoOperacao": 1       (padrão 1 = PEDIDO DE VENDA)
#   "diasDevolucao": 90     (janela de calculo; padrão 90 dias)
#   "diasClientes": 180      (clientes com pedido nesse periodo vao para a calculadora; padrão 180)
#   "diasFrete": 120        (janela do frete esperado por cliente; padrão 120 dias)

$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $pasta 'sync.log'
function Log($m) { $l = '{0} [devolucao] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content -Path $logFile -Value $l -Encoding UTF8; Write-Host $l }

try {
  $cfg = Get-Content (Join-Path $pasta 'config.local.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  $base = $cfg.supabaseUrl.TrimEnd('/') + '/rest/v1'
  $chave = ([string]$cfg.supabaseSecretKey).Trim().Trim('.')
  $hdr = @{ 'apikey' = $chave }
  $emp = if ($cfg.empresa) { [int]$cfg.empresa } else { 503 }
  $tipo = if ($cfg.tipoOperacao) { [int]$cfg.tipoOperacao } else { 1 }
  $dias = if ($cfg.diasDevolucao) { [int]$cfg.diasDevolucao } else { 90 }
  $diasCli = if ($cfg.diasClientes) { [int]$cfg.diasClientes } else { 180 }
  $diasFrete = if ($cfg.diasFrete) { [int]$cfg.diasFrete } else { 120 }

  function Enviar($metodo, $url, $corpo, $extra) {
    $h = @{} + $hdr
    if ($extra) { foreach ($k in $extra.Keys) { $h[$k] = $extra[$k] } }
    $params = @{ Method = $metodo; Uri = $url; Headers = $h; UserAgent = 'calculadora-sync/1.0'; ContentType = 'application/json; charset=utf-8' }
    if ($null -ne $corpo) { $params['Body'] = [System.Text.Encoding]::UTF8.GetBytes($corpo) }
    Invoke-RestMethod @params | Out-Null
  }
  function Num($v) { if ($v -is [DBNull]) { return $null } else { return [double]$v } }
  function Txt($v) { if ($v -is [DBNull]) { return $null } else { return ([string]$v).Trim() } }

  $cs = 'Server={0};Database={1};User Id={2};Password={3};TrustServerCertificate=True;Connect Timeout=20;' -f $cfg.sqlServer, $cfg.database, $cfg.sqlUser, $cfg.sqlPassword
  $con = New-Object System.Data.SqlClient.SqlConnection($cs)
  $con.Open()
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 300
  $cmd.CommandText = @"
WITH v AS (
  SELECT CodEntidade, SUM(TotPedido) AS fat FROM Pedidos
  WHERE CodEmpresa = @emp AND CodTipoOperacao = @tipo AND DataCancelamento IS NULL
    AND DataEmissao >= DATEADD(day, -@dias, CAST(GETDATE() AS date))
  GROUP BY CodEntidade
), d AS (
  SELECT CodEntidade, SUM(ValorTotal) AS dev FROM Devolucoes
  WHERE CodEmpresa IN (1, 3) AND DataDevolucao >= DATEADD(day, -@dias, CAST(GETDATE() AS date))
  GROUP BY CodEntidade
)
SELECT v.CodEntidade, v.fat, ISNULL(d.dev, 0) AS dev
FROM v LEFT JOIN d ON d.CodEntidade = v.CodEntidade
WHERE v.fat > 0
"@
  [void]$cmd.Parameters.AddWithValue('@emp', $emp); [void]$cmd.Parameters.AddWithValue('@tipo', $tipo); [void]$cmd.Parameters.AddWithValue('@dias', $dias)
  $agora = (Get-Date).ToUniversalTime().ToString('o')
  $lista = New-Object System.Collections.ArrayList
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $fat = Num $r['fat']; $dev = Num $r['dev']
    $perc = [math]::Round([math]::Min(100, $dev / $fat * 100), 4)
    [void]$lista.Add([ordered]@{ cod_cliente = [int]$r['CodEntidade']; faturado = [math]::Round($fat, 2); devolvido = [math]::Round($dev, 2); perc = $perc; dias = $dias; atualizado_em = $agora })
  }
  $r.Close()
  # clientes (nome, CNPJ e desconto padrao do cadastro)
  $cmd2 = $con.CreateCommand(); $cmd2.CommandTimeout = 300
  $cmd2.CommandText = @"
SELECT p.CodEntidade, MAX(e.CgcCpf) AS cnpj, MAX(e.PercDescBoleto) AS descp,
       MAX(ISNULL(NULLIF(LTRIM(RTRIM(n.Fantasia)), ''), n.Razao)) AS nome
FROM Pedidos p
JOIN Entidades e ON e.CodEntidade = p.CodEntidade
JOIN (SELECT Pedido_Empresa_Codigo AS emp, Pedido_Codigo AS cod,
             MAX(Pedido_Entidade_Nome_Fantasia) AS Fantasia, MAX(Pedido_Entidade_Razao_Social) AS Razao
      FROM ListarPedidos WHERE Pedido_Empresa_Codigo = @emp AND Pedido_Data_Emissao >= DATEADD(day, -@dc, CAST(GETDATE() AS date))
      GROUP BY Pedido_Empresa_Codigo, Pedido_Codigo) n ON n.emp = p.CodEmpresa AND n.cod = p.CodPedido
WHERE p.CodEmpresa = @emp AND p.CodTipoOperacao = @tipo AND p.DataCancelamento IS NULL
  AND p.DataEmissao >= DATEADD(day, -@dc, CAST(GETDATE() AS date))
GROUP BY p.CodEntidade
"@
  [void]$cmd2.Parameters.AddWithValue('@emp', $emp); [void]$cmd2.Parameters.AddWithValue('@tipo', $tipo); [void]$cmd2.Parameters.AddWithValue('@dc', $diasCli)
  $clientes = New-Object System.Collections.ArrayList
  $r2 = $cmd2.ExecuteReader()
  while ($r2.Read()) {
    $dp = Num $r2['descp']; if ($null -eq $dp) { $dp = 0 }
    [void]$clientes.Add([ordered]@{ cod_cliente = [int]$r2['CodEntidade']; nome = (Txt $r2['nome']); cnpj = (Txt $r2['cnpj']); desc_padrao = [math]::Round($dp, 2); atualizado_em = $agora })
  }
  $r2.Close()
  # frete por cliente (view Frete_Entregas: custo do frete rateado pelo ERP em cada entrega / valor do pedido)
  $cmd3 = $con.CreateCommand(); $cmd3.CommandTimeout = 300
  $cmd3.CommandText = @"
SELECT CodEntidade, SUM(ValorPedido) AS valor, SUM(CustoFreteEntrega) AS frete
FROM dbo.Frete_Entregas
WHERE CodEmpresa = @emp AND DataCarga >= DATEADD(day, -@df, CAST(GETDATE() AS date))
GROUP BY CodEntidade
HAVING SUM(ValorPedido) > 0
"@
  [void]$cmd3.Parameters.AddWithValue('@emp', $emp); [void]$cmd3.Parameters.AddWithValue('@df', $diasFrete)
  $fretes = New-Object System.Collections.ArrayList
  $r3 = $cmd3.ExecuteReader()
  while ($r3.Read()) {
    $vl = Num $r3['valor']; $fr = Num $r3['frete']; if ($null -eq $fr) { $fr = 0 }
    $pf = [math]::Round([math]::Max(0, [math]::Min(100, $fr / $vl * 100)), 4)
    [void]$fretes.Add([ordered]@{ cod_cliente = [int]$r3['CodEntidade']; valor = [math]::Round($vl, 2); frete = [math]::Round($fr, 2); perc = $pf; dias = $diasFrete; atualizado_em = $agora })
  }
  $r3.Close(); $con.Close()
  if ($lista.Count -eq 0) { Log 'Nenhum cliente no periodo (nada enviado).'; exit 0 }
  $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $lista.Count; $i += 300) {
    $fim = [math]::Min($i + 299, $lista.Count - 1)
    Enviar 'POST' ($base + '/devolucao_cliente?on_conflict=cod_cliente') (ConvertTo-Json -InputObject @($lista[$i..$fim]) -Depth 4) $up
  }
  Enviar 'DELETE' ($base + '/devolucao_cliente?atualizado_em=lt.' + [uri]::EscapeDataString($agora)) $null @{ 'Prefer' = 'return=minimal' }
  $up2 = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $clientes.Count; $i += 300) {
    $fim = [math]::Min($i + 299, $clientes.Count - 1)
    Enviar 'POST' ($base + '/clientes_erp?on_conflict=cod_cliente') (ConvertTo-Json -InputObject @($clientes[$i..$fim]) -Depth 4) $up2
  }
  Enviar 'DELETE' ($base + '/clientes_erp?atualizado_em=lt.' + [uri]::EscapeDataString($agora)) $null @{ 'Prefer' = 'return=minimal' }
  if ($fretes.Count -gt 0) {
    for ($i = 0; $i -lt $fretes.Count; $i += 300) {
      $fim = [math]::Min($i + 299, $fretes.Count - 1)
      Enviar 'POST' ($base + '/frete_cliente?on_conflict=cod_cliente') (ConvertTo-Json -InputObject @($fretes[$i..$fim]) -Depth 4) $up2
    }
    Enviar 'DELETE' ($base + '/frete_cliente?atualizado_em=lt.' + [uri]::EscapeDataString($agora)) $null @{ 'Prefer' = 'return=minimal' }
  }
  Log ('OK frete: {0} clientes (janela de {1} dias).' -f $fretes.Count, $diasFrete)
  Log ('OK clientes: {0} (cadastro com nome, CNPJ e desconto padrao).' -f $clientes.Count)
  Log ('OK: {0} clientes (janela de {1} dias, empresa {2}).' -f $lista.Count, $dias, $emp)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
