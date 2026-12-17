# Envia os pedidos de venda do ERP (cabeçalho + itens) para o Supabase.
# Usa o mesmo config.local.json do sync_precos.ps1. Campos opcionais no config:
#   "empresa": 503        (padrão 503)
#   "tipoOperacao": 1     (padrão 1 = PEDIDO DE VENDA)
#   "diasPedidos": 3      (padrão 3 dias para trás; use 90 na primeira carga)
# Sempre entram também os pedidos com entrega de hoje em diante.

$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $pasta 'sync.log'
function Log($m) { $l = '{0} [vendas] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content -Path $logFile -Value $l -Encoding UTF8; Write-Host $l }

try {
  $cfg = Get-Content (Join-Path $pasta 'config.local.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  $base = $cfg.supabaseUrl.TrimEnd('/') + '/rest/v1'
  $chave = ([string]$cfg.supabaseSecretKey).Trim().Trim('.')
  $hdr = @{ 'apikey' = $chave }
  $emp = if ($cfg.empresa) { [int]$cfg.empresa } else { 503 }
  $tipo = if ($cfg.tipoOperacao) { [int]$cfg.tipoOperacao } else { 1 }
  $dias = if ($cfg.diasPedidos) { [int]$cfg.diasPedidos } else { 3 }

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

  $filtro = "p.CodEmpresa = @emp AND p.CodTipoOperacao = @tipo AND p.DataCancelamento IS NULL AND (p.DataEmissao >= DATEADD(day, -@dias, CAST(GETDATE() AS date)) OR p.DataEntrega >= CAST(GETDATE() AS date))"

  # --- cabeçalhos ---
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 120
  $cmd.CommandText = @"
SELECT p.CodEmpresa, p.CodPedido, p.CodEntidade, p.CodVendedor,
       CONVERT(varchar(10), p.DataEmissao, 23) AS Emissao, CONVERT(varchar(10), p.DataEntrega, 23) AS Entrega,
       p.TotPedido, p.TotDesconto, p.PercDesconto,
       n.Fantasia, n.Razao, n.Cidade, n.Vendedor, e.CodSetorReg
FROM Pedidos p
LEFT JOIN Entidades e ON e.CodEntidade = p.CodEntidade
LEFT JOIN (
  SELECT Pedido_Empresa_Codigo AS emp, Pedido_Codigo AS cod,
         MAX(Pedido_Entidade_Nome_Fantasia) AS Fantasia, MAX(Pedido_Entidade_Razao_Social) AS Razao,
         MAX(Pedido_Entidade_Cidade) AS Cidade, MAX(Pedido_Vendedor_Nome) AS Vendedor
  FROM ListarPedidos
  WHERE Pedido_Empresa_Codigo = @emp AND (Pedido_Data_Emissao >= DATEADD(day, -@dias, CAST(GETDATE() AS date)) OR Pedido_Data_Entrega >= CAST(GETDATE() AS date))
  GROUP BY Pedido_Empresa_Codigo, Pedido_Codigo
) n ON n.emp = p.CodEmpresa AND n.cod = p.CodPedido
WHERE $filtro
"@
  [void]$cmd.Parameters.AddWithValue('@emp', $emp); [void]$cmd.Parameters.AddWithValue('@tipo', $tipo); [void]$cmd.Parameters.AddWithValue('@dias', $dias)
  $peds = New-Object System.Collections.ArrayList
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    $nome = Txt $r['Fantasia']; if (-not $nome) { $nome = Txt $r['Razao'] }
    [void]$peds.Add([ordered]@{
      emp = [int]$r['CodEmpresa']; cod = [int]$r['CodPedido']; cod_cliente = [int]$r['CodEntidade']; cliente = $nome
      cidade = (Txt $r['Cidade']); cod_vendedor = [int]$r['CodVendedor']; vendedor = (Txt $r['Vendedor'])
      emissao = (Txt $r['Emissao']); entrega = (Txt $r['Entrega'])
      tot_pedido = (Num $r['TotPedido']); tot_desconto = (Num $r['TotDesconto']); perc_desc = (Num $r['PercDesconto'])
      cod_setor = $(if ($r['CodSetorReg'] -is [DBNull]) { $null } else { [int]$r['CodSetorReg'] })
      atualizado_em = (Get-Date).ToUniversalTime().ToString('o') })
  }
  $r.Close()
  if ($peds.Count -eq 0) { Log 'Nenhum pedido no periodo (nada enviado).'; $con.Close(); exit 0 }

  # --- itens ---
  $cmd = $con.CreateCommand(); $cmd.CommandTimeout = 300
  $cmd.CommandText = @"
SELECT i.CodEmpresa, i.CodPedido, i.Sequencia, i.CodProduto, i.Produto, i.CodUnidade,
       i.Quantidade, i.ValorUnitario, i.PerDesconto, i.TotalItem
FROM ItensPedido i
JOIN Pedidos p ON p.CodEmpresa = i.CodEmpresa AND p.CodPedido = i.CodPedido
WHERE $filtro
"@
  [void]$cmd.Parameters.AddWithValue('@emp', $emp); [void]$cmd.Parameters.AddWithValue('@tipo', $tipo); [void]$cmd.Parameters.AddWithValue('@dias', $dias)
  $itens = New-Object System.Collections.ArrayList
  $r = $cmd.ExecuteReader()
  while ($r.Read()) {
    [void]$itens.Add([ordered]@{
      emp = [int]$r['CodEmpresa']; cod = [int]$r['CodPedido']; seq = [int]$r['Sequencia']; cod_produto = [int]$r['CodProduto']
      produto = (Txt $r['Produto']); unidade = (Txt $r['CodUnidade'])
      quantidade = (Num $r['Quantidade']); valor_unit = (Num $r['ValorUnitario']); perc_desc_item = (Num $r['PerDesconto']); total_item = (Num $r['TotalItem']) })
  }
  $r.Close(); $con.Close()

  # --- envia: cabeçalhos, depois itens (apaga os itens antigos dos pedidos e regrava) ---
  $up = @{ 'Prefer' = 'resolution=merge-duplicates,return=minimal' }
  for ($i = 0; $i -lt $peds.Count; $i += 300) {
    $fim = [math]::Min($i + 299, $peds.Count - 1)
    Enviar 'POST' ($base + '/pedidos_erp?on_conflict=emp,cod') (ConvertTo-Json -InputObject @($peds[$i..$fim]) -Depth 4) $up
  }
  for ($i = 0; $i -lt $peds.Count; $i += 100) {
    $fim = [math]::Min($i + 99, $peds.Count - 1)
    $ids = ($peds[$i..$fim] | ForEach-Object { $_.cod }) -join ','
    Enviar 'DELETE' ($base + '/pedidos_itens_erp?emp=eq.' + $emp + '&cod=in.(' + $ids + ')') $null @{ 'Prefer' = 'return=minimal' }
  }
  for ($i = 0; $i -lt $itens.Count; $i += 500) {
    $fim = [math]::Min($i + 499, $itens.Count - 1)
    Enviar 'POST' ($base + '/pedidos_itens_erp?on_conflict=emp,cod,seq') (ConvertTo-Json -InputObject @($itens[$i..$fim]) -Depth 4) $up
  }
  Log ('OK: {0} pedidos, {1} itens (empresa {2}, operacao {3}, {4} dias).' -f $peds.Count, $itens.Count, $emp, $tipo, $dias)
}
catch {
  $det = ''
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $det = ' | ' + $_.ErrorDetails.Message }
  Log ('ERRO: ' + $_.Exception.Message + $det)
  exit 1
}
