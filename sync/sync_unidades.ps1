# Envia para o Supabase as unidades dos produtos (principal e alternativas com fator) que o ERP usa.
# Sem preço nem custo. Usa o mesmo config.local.json dos outros scripts. Campos opcionais no config:
#   "empresa": 503        (padrão 503)
#   "diasUnid": 180       (produtos vendidos nos últimos N dias; padrão 180)

$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $pasta 'sync.log'
function Log($m) { $l = '{0} [unidades] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content -Path $logFile -Value $l -Encoding UTF8; Write-Host $l }

try {
  $cfg = Get-Content (Join-Path $pasta 'config.local.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  $base = $cfg.supabaseUrl.TrimEnd('/') + '/rest/v1'
  $chave = ([string]$cfg.supabaseSecretKey).Trim().Trim('.')
  $hdr = @{ 'apikey' = $chave }
  $emp = if ($cfg.empresa) { [int]$cfg.empresa } else { 503 }
  $dias = if ($cfg.diasUnid) { [int]$cfg.diasUnid } else { 180 }

  function Enviar($metodo, $url, $corpo, $extra) {
    $h = @{} + $hdr
    if ($extra) { foreach ($k in $extra.Keys) { $h[$k] = $extra[$k] } }
    $params = @{ Method = $metodo; Uri = $url; Headers = $h; UserAgent = 'calculadora-sync/1.0'; ContentType = 'application/json; charset=utf-8' }
    if ($null -ne $corpo) { $params['Body'] = [System.Text.Encoding]::UTF8.GetBytes($corpo) }
    Invoke-RestMethod @params | Out-Null
  }
  function Num($v) { if ($v -is [DBNull]) { return $null } else { return [double]$v } }
  function Txt($v) { if ($v -is [DBNull]) { return '' } else { return ([string]$v).Trim() } }

  $cs = 'Server={0};Database={1};User Id={2};Password={3};TrustServerCertificate=True;Connect Timeout=20;' -f $cfg.sqlServer, $cfg.database, $cfg.sqlUser, $cfg.sqlPassword
  $con = New-Object System.Data.SqlClient.SqlConnection($cs)
  $con.Open()

  # produtos vendidos na janela
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 300
  $cmd.CommandText = @"
SELECT p.CodProduto, p.Descricao, p.CodUnidade, p.PesoLiquido
FROM Produtos p
WHERE p.CodProduto IN (
  SELECT DISTINCT i.CodProduto FROM ItensPedido i
  JOIN Pedidos pe ON pe.CodEmpresa = i.CodEmpresa AND pe.CodPedido = i.CodPedido
  WHERE i.CodEmpresa = @emp AND pe.DataEmissao >= DATEADD(day, -@d, GETDATE()))
"@
  [void]$cmd.Parameters.AddWithValue('@emp', $emp); [void]$cmd.Parameters.AddWithValue('@d', $dias)
  $prod = @{}
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $pl = Num $r['PesoLiquido']; if ($null -eq $pl) { $pl = 0 }
    $prod[[int]$r['CodProduto']] = [ordered]@{ cod = [int]$r['CodProduto']; produto = (Txt $r['Descricao']); un = (Txt $r['CodUnidade']); peso = $pl; alts = [ordered]@{} }
  }
  $r.Close()

  # unidades alternativas (Fator = operador * ou /, FatorMult = valor)
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 300
  $cmd.CommandText = 'SELECT CodProduto, CodUnidade, Fator, FatorMult FROM UnidadesAlt'
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $c = [int]$r['CodProduto']
    if (-not $prod.ContainsKey($c)) { continue }
    $un = Txt $r['CodUnidade']; $op = Txt $r['Fator']; $f = Num $r['FatorMult']
    if ($un -eq '' -or ($op -ne '*' -and $op -ne '/') -or $null -eq $f -or $f -le 0) { continue }
    $prod[$c].alts[$un] = [ordered]@{ op = $op; f = $f }
  }
  $r.Close(); $con.Close()

  $agora = (Get-Date).ToUniversalTime().ToString('o')
  $lista = New-Object System.Collections.ArrayList
  foreach ($k in ($prod.Keys | Sort-Object)) { $x = $prod[$k]; $x['atualizado_em'] = $agora; [void]$lista.Add($x) }
  if ($lista.Count -eq 0) { Log 'Nenhum produto vendido no periodo (nada enviado).'; exit 0 }
  $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $lista.Count; $i += 200) {
    $fim = [math]::Min($i + 199, $lista.Count - 1)
    Enviar 'POST' ($base + '/produtos_unidades?on_conflict=cod') (ConvertTo-Json -InputObject @($lista[$i..$fim]) -Depth 6) $up
  }
  Log ('OK: {0} produtos com unidades (vendidos nos ultimos {1} dias, empresa {2}).' -f $lista.Count, $dias, $emp)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
