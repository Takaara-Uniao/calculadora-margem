# Calcula o frete por cliente (frete / valor entregue) e envia para o Supabase (tabela frete_cliente).
# Usa o mesmo config.local.json dos outros scripts. Campos opcionais no config:
#   "empresa": 503        (padrão 503)
#   "diasFrete": 120      (janela de cálculo; padrão 120 dias)

$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $pasta 'sync.log'
function Log($m) { $l = '{0} [frete] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content -Path $logFile -Value $l -Encoding UTF8; Write-Host $l }

try {
  $cfg = Get-Content (Join-Path $pasta 'config.local.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  $base = $cfg.supabaseUrl.TrimEnd('/') + '/rest/v1'
  $chave = ([string]$cfg.supabaseSecretKey).Trim().Trim('.')
  $hdr = @{ 'apikey' = $chave }
  $emp = if ($cfg.empresa) { [int]$cfg.empresa } else { 503 }
  $diasFrete = if ($cfg.diasFrete) { [int]$cfg.diasFrete } else { 120 }

  function Enviar($metodo, $url, $corpo, $extra) {
    $h = @{} + $hdr
    if ($extra) { foreach ($k in $extra.Keys) { $h[$k] = $extra[$k] } }
    $params = @{ Method = $metodo; Uri = $url; Headers = $h; UserAgent = 'calculadora-sync/1.0'; ContentType = 'application/json; charset=utf-8' }
    if ($null -ne $corpo) { $params['Body'] = [System.Text.Encoding]::UTF8.GetBytes($corpo) }
    Invoke-RestMethod @params | Out-Null
  }
  function Num($v) { if ($v -is [DBNull]) { return $null } else { return [double]$v } }

  $cs = 'Server={0};Database={1};User Id={2};Password={3};TrustServerCertificate=True;Connect Timeout=20;' -f $cfg.sqlServer, $cfg.database, $cfg.sqlUser, $cfg.sqlPassword
  $con = New-Object System.Data.SqlClient.SqlConnection($cs)
  $con.Open()
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 300
  $cmd.CommandText = @"
SELECT CodEntidade, SUM(ValorPedido) AS valor, SUM(CustoFreteEntrega) AS frete
FROM dbo.Frete_Entregas
WHERE CodEmpresa = @emp AND DataCarga >= DATEADD(day, -@df, CAST(GETDATE() AS date))
GROUP BY CodEntidade
HAVING SUM(ValorPedido) > 0
"@
  [void]$cmd.Parameters.AddWithValue('@emp', $emp); [void]$cmd.Parameters.AddWithValue('@df', $diasFrete)
  $agora = (Get-Date).ToUniversalTime().ToString('o')
  $lista = New-Object System.Collections.ArrayList
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $vl = Num $r['valor']; $fr = Num $r['frete']; if ($null -eq $fr) { $fr = 0 }
    $pf = [math]::Round([math]::Max(0, [math]::Min(100, $fr / $vl * 100)), 4)
    [void]$lista.Add([ordered]@{ cod_cliente = [int]$r['CodEntidade']; valor = [math]::Round($vl, 2); frete = [math]::Round($fr, 2); perc = $pf; dias = $diasFrete; atualizado_em = $agora })
  }
  $r.Close(); $con.Close()
  if ($lista.Count -eq 0) { Log 'Nenhum cliente com frete no periodo (nada enviado).'; exit 0 }
  $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $lista.Count; $i += 300) {
    $fim = [math]::Min($i + 299, $lista.Count - 1)
    Enviar 'POST' ($base + '/frete_cliente?on_conflict=cod_cliente') (ConvertTo-Json -InputObject @($lista[$i..$fim]) -Depth 4) $up
  }
  Enviar 'DELETE' ($base + '/frete_cliente?atualizado_em=lt.' + [uri]::EscapeDataString($agora)) $null @{ 'Prefer' = 'return=minimal' }
  Log ('OK: {0} clientes com frete (janela de {1} dias, empresa {2}).' -f $lista.Count, $diasFrete, $emp)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
