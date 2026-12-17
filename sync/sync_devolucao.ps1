# Calcula a devolucao por cliente (devolvido / faturado) e envia para o Supabase.
# Usa o mesmo config.local.json do sync_precos.ps1. Campos opcionais no config:
#   "empresa": 503          (vendas; padrão 503)
#   "tipoOperacao": 1       (padrão 1 = PEDIDO DE VENDA)
#   "diasDevolucao": 90     (janela de calculo; padrão 90 dias)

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
  $r.Close(); $con.Close()
  if ($lista.Count -eq 0) { Log 'Nenhum cliente no periodo (nada enviado).'; exit 0 }
  $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $lista.Count; $i += 300) {
    $fim = [math]::Min($i + 299, $lista.Count - 1)
    Enviar 'POST' ($base + '/devolucao_cliente?on_conflict=cod_cliente') (ConvertTo-Json -InputObject @($lista[$i..$fim]) -Depth 4) $up
  }
  Enviar 'DELETE' ($base + '/devolucao_cliente?atualizado_em=lt.' + [uri]::EscapeDataString($agora)) $null @{ 'Prefer' = 'return=minimal' }
  Log ('OK: {0} clientes (janela de {1} dias, empresa {2}).' -f $lista.Count, $dias, $emp)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
