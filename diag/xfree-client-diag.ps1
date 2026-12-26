<#
.SYNOPSIS
  Клиентская диагностика сети для Windows (Fortnite / Discord Voice STUN / Epic API / конфликты / безопасная выжимка лога).
  Не требует установки Python, Go или сторонних .exe — работает на встроенном PowerShell 5.1+.
  Сохраняет отчёт в %USERPROFILE%\Desktop\xfree-client-diag.json (без токенов и паролей).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\xfree-client-diag.ps1
  powershell -ExecutionPolicy Bypass -File .\xfree-client-diag.ps1 -TargetIp 18.156.228.153 -TargetPort 9016
#>
param(
  [string]$OutFile = '',
  [string]$TargetIp = '',
  [int]$TargetPort = 0,
  [int]$StunCount = 5,
  [int]$TimeoutMs = 2000
)

$ErrorActionPreference = 'SilentlyContinue'
# Консольный вывод в UTF-8, чтобы кириллица не ломалась на русской и английской Windows (PowerShell 5.1)
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

function Get-DefaultOutFile {
  $desktop = ''
  try { $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory) } catch {}
  if (-not $desktop) {
    try { $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop) } catch {}
  }
  if (-not $desktop -and $env:USERPROFILE) {
    $candidate = Join-Path $env:USERPROFILE 'Desktop'
    if (Test-Path -LiteralPath $candidate) { $desktop = $candidate }
  }
  if (-not $desktop) {
    $desktop = $env:TEMP
  }
  return (Join-Path $desktop 'xfree-client-diag.json')
}

function Get-FortniteLogPath {
  $localApp = ''
  try { $localApp = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData) } catch {}
  if (-not $localApp) { $localApp = $env:LOCALAPPDATA }
  if (-not $localApp) { return '' }
  return (Join-Path $localApp 'FortniteGame\Saved\Logs\FortniteGame.log')
}

function Redact-LogLine {
  param([string]$Line)
  if (-not $Line) { return '' }
  $s = $Line
  $s = $s -replace '(?i)(-?AUTH_PASSWORD|-?AUTH_LOGIN|access_token|refresh_token|id_token|exchange_code|client_secret|authorization)\s*([=:])\s*[^\s"&,;]+', '$1$2[REDACTED]'
  $s = $s -replace 'eg1~[A-Za-z0-9._\-]+', 'eg1~[REDACTED]'
  $s = $s -replace 'eyJ[A-Za-z0-9._\-]+', 'eyJ[REDACTED]'
  $s = $s -replace '(?i)(AccountId|PUID|epic_account_id|UserId)\s*([=:])\s*[0-9a-f]{16,64}', '$1$2[REDACTED]'
  $s = $s -replace '(?i)(UniqueId\s*:\s*MCP:)[0-9a-f]{16,64}', '$1[REDACTED]'
  $s = $s -replace '(?i)\bMCP:[0-9a-f]{16,64}\b', 'MCP:[REDACTED]'
  $s = $s -replace '(?i)C:\\Users\\[^\\\/\s"]+', 'C:\Users\[USER]'
  return $s
}

function Test-StunServer {
  param(
    [string]$HostName,
    [int]$Port,
    [int]$Count,
    [int]$Timeout
  )
  $result = [ordered]@{
    host = $HostName
    port = $Port
    ip = ''
    sent = 0
    received = 0
    lossPct = 100
    minMs = $null
    avgMs = $null
    maxMs = $null
    status = 'FAIL'
    error = ''
  }
  try {
    $addrs = [System.Net.Dns]::GetHostAddresses($HostName) | Where-Object { $_.AddressFamily -eq 'InterNetwork' }
    if (-not $addrs -or $addrs.Count -eq 0) {
      $result.error = 'DNS_NO_IPV4'
      return $result
    }
    $ip = $addrs[0].IPAddressToString
    $result.ip = $ip
    $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Parse($ip), $Port)
    $udp = New-Object System.Net.Sockets.UdpClient
    $udp.Client.ReceiveTimeout = $Timeout
    $rtts = @()
    $rng = New-Object System.Random

    for ($i = 1; $i -le $Count; $i++) {
      $pkt = New-Object byte[] 20
      # RFC 5389 STUN Binding Request: type=0x0001, len=0x0000, magic=0x2112A442
      $pkt[0] = 0x00; $pkt[1] = 0x01; $pkt[2] = 0x00; $pkt[3] = 0x00
      $pkt[4] = 0x21; $pkt[5] = 0x12; $pkt[6] = 0xA4; $pkt[7] = 0x42
      $tx = New-Object byte[] 12
      $rng.NextBytes($tx)
      [Array]::Copy($tx, 0, $pkt, 8, 12)

      $result.sent++
      $sw = [System.Diagnostics.Stopwatch]::StartNew()
      try {
        [void]$udp.Send($pkt, $pkt.Length, $ep)
        $rem = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        $resp = $udp.Receive([ref]$rem)
        $sw.Stop()
        if ($resp -and $resp.Length -ge 20 -and $resp[0] -eq 0x01 -and $resp[1] -eq 0x01) {
          $result.received++
          $rtts += [int][Math]::Round($sw.Elapsed.TotalMilliseconds)
        }
      } catch {
        $sw.Stop()
        $result.error = 'TIMEOUT_OR_DROP'
      }
      Start-Sleep -Milliseconds 120
    }
    $udp.Close()

    if ($result.sent -gt 0) {
      $result.lossPct = [int][Math]::Round((($result.sent - $result.received) * 100.0) / $result.sent)
    }
    if ($rtts.Count -gt 0) {
      $measure = $rtts | Measure-Object -Minimum -Maximum -Average
      $result.minMs = [int]$measure.Minimum
      $result.maxMs = [int]$measure.Maximum
      $result.avgMs = [int][Math]::Round($measure.Average)
      if ($result.received -eq $result.sent) {
        $result.status = 'PASS'
        $result.error = ''
      } elseif ($result.received -gt 0) {
        $result.status = 'PARTIAL_LOSS'
      }
    }
  } catch {
    $result.error = $_.Exception.Message
  }
  return $result
}

function Test-HttpsTarget {
  param([string]$Url, [string]$Tag, [int]$Timeout = 4000)
  $out = [ordered]@{
    url = $Url
    tags = $Tag
    dnsIp = ''
    status = 'FAIL'
    httpCode = 0
    rttMs = 0
    error = ''
  }
  try {
    $uri = [Uri]$Url
    $addrs = [System.Net.Dns]::GetHostAddresses($uri.Host) | Where-Object { $_.AddressFamily -eq 'InterNetwork' }
    if ($addrs -and $addrs.Count -gt 0) {
      $out.dnsIp = $addrs[0].IPAddressToString
    } else {
      $out.error = 'DNS_FAIL'
      return $out
    }
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Method = 'GET'
    $req.Timeout = $Timeout
    $req.ReadWriteTimeout = $Timeout
    $req.AllowAutoRedirect = $false
    $req.UserAgent = 'Mozilla/5.0 xfree-client-diag'
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
      $resp = [System.Net.HttpWebResponse]$req.GetResponse()
      $sw.Stop()
      $out.httpCode = [int]$resp.StatusCode
      $out.rttMs = [int][Math]::Round($sw.Elapsed.TotalMilliseconds)
      $out.status = 'PASS'
      $resp.Close()
    } catch [System.Net.WebException] {
      $sw.Stop()
      $out.rttMs = [int][Math]::Round($sw.Elapsed.TotalMilliseconds)
      if ($_.Exception.Response) {
        $wr = [System.Net.HttpWebResponse]$_.Exception.Response
        $out.httpCode = [int]$wr.StatusCode
        $out.status = 'PASS'
        $wr.Close()
      } else {
        $out.error = $_.Exception.Status.ToString()
      }
    }
  } catch {
    $out.error = $_.Exception.Message
  }
  return $out
}

function Test-UdpBurst {
  param([string]$Ip, [int]$Port, [int]$Count = 30, [int]$Timeout = 500)
  $res = [ordered]@{
    ip = $Ip
    port = $Port
    sent = 0
    received = 0
    lastReplyIdx = 0
    status = 'NO_ECHO_UNVERIFIED'
    rttsMs = @()
    note = 'Если порт не отвечает на общий пакет, это не обязательно блокировка — для Fortnite нужен реальный трафик клиента или ICMP/tcpdump на роутере.'
  }
  try {
    $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Parse($Ip), $Port)
    $udp = New-Object System.Net.Sockets.UdpClient
    $udp.Client.ReceiveTimeout = $Timeout
    $payload = [System.Text.Encoding]::ASCII.GetBytes('xfree-udp-probe')
    for ($i = 1; $i -le $Count; $i++) {
      $res.sent++
      $sw = [System.Diagnostics.Stopwatch]::StartNew()
      try {
        [void]$udp.Send($payload, $payload.Length, $ep)
        $rem = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        $rx = $udp.Receive([ref]$rem)
        $sw.Stop()
        if ($rx -and $rx.Length -gt 0) {
          $res.received++
          $res.lastReplyIdx = $i
          $res.rttsMs += [int][Math]::Round($sw.Elapsed.TotalMilliseconds)
        }
      } catch {
        $sw.Stop()
      }
      Start-Sleep -Milliseconds 50
    }
    $udp.Close()
    if ($res.received -eq $res.sent) {
      $res.status = 'PASS'
    } elseif ($res.received -gt 0 -and $res.lastReplyIdx -le ($res.sent - 5)) {
      $res.status = 'FREEZE_DETECTED'
    } elseif ($res.received -gt 0) {
      $res.status = 'PARTIAL_LOSS'
    }
  } catch {
    $res.status = 'ERROR'
    $res.note = $_.Exception.Message
  }
  return $res
}

Write-Host '=== xfree-client-diag (Windows) ===' -ForegroundColor Cyan

# 1. Конфликтующие процессы на ПК
$conflictNames = @('winws', 'winws2', 'goodbyedpi', 'fnport', 'matchroute', 'warp-svc', 'Cloudflare WARP', 'AmneziaVPN', 'wireguard', 'openvpn')
$runningConflicts = @()
foreach ($n in $conflictNames) {
  $p = Get-Process -Name $n -ErrorAction SilentlyContinue
  if ($p) { $runningConflicts += $n }
}

# 2. Активный DNS на сетевых адаптерах
$dnsInfo = @()
$cfgs = Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.ServerAddresses.Count -gt 0 }
foreach ($c in $cfgs) {
  $dnsInfo += [ordered]@{
    iface = $c.InterfaceAlias
    servers = @($c.ServerAddresses)
  }
}

# 3. Реальные UDP STUN-пробы (голос / Discord / WebRTC)
Write-Host '[1/4] Проверка UDP STUN (голос)...'
$stunTests = @(
  (Test-StunServer -HostName 'stun.l.google.com' -Port 19302 -Count $StunCount -Timeout $TimeoutMs),
  (Test-StunServer -HostName 'stun.cloudflare.com' -Port 3478 -Count $StunCount -Timeout $TimeoutMs)
)

# 4. HTTPS/DNS проверки Epic / Fortnite (включая домены творческих карт)
Write-Host '[2/4] Проверка DNS/HTTPS Epic Games и творческих карт...'
$httpTests = @(
  (Test-HttpsTarget -Url 'https://api.epicgames.dev/' -Tag 'tcp,tls,api,fortnite'),
  (Test-HttpsTarget -Url 'https://www.fortnite.com/' -Tag 'tcp,tls,web,fortnite'),
  (Test-HttpsTarget -Url 'https://fortnite-storage-live.s3.amazonaws.com/' -Tag 'tcp,tls,cdn,fortnite'),
  (Test-HttpsTarget -Url 'https://data-asset-directory-public-service-prod.ol.epicgames.com/' -Tag 'tcp,tls,api,fortnite'),
  (Test-HttpsTarget -Url 'https://discord.com/api/v9/gateway' -Tag 'tcp,tls,messaging,discord')
)

# 5. Безопасная выжимка FortniteGame.log
Write-Host '[3/4] Поиск и безопасная выжимка FortniteGame.log...'
$logPath = Get-FortniteLogPath
$logFound = ($logPath -ne '') -and (Test-Path -LiteralPath $logPath)
$logErrors = @()
$gameEndpoints = @()
$epSeen = @{}

if ($logFound) {
  $lines = Get-Content -LiteralPath $logPath -Tail 4000 -Encoding UTF8 -ErrorAction SilentlyContinue
  foreach ($ln in $lines) {
    # Пропускаем шум видеоплеера лобби без реальных сетевых отказов
    if ($ln -match 'LogElectraPlayer:' -and $ln -notmatch '(Http4xx|Http5xx|ConnFailures)=[1-9]|Timeouts=[1-9]') {
      continue
    }
    if ($ln -match '(\b[0-9]{1,3}(?:\.[0-9]{1,3}){3}):(9[0-9]{3}|15[0-9]{3}|5222|5795|6250)\b') {
      $epKey = $Matches[1] + ':' + $Matches[2]
      if (-not $epSeen.ContainsKey($epKey)) {
        $epSeen[$epKey] = $true
        $gameEndpoints += [ordered]@{ ip = $Matches[1]; port = [int]$Matches[2]; raw = $epKey }
      }
    }
    if ($ln -match 'NetConnection|UNetConnection|Connect failed|MatchmakingError|flow_failed|Timeout|Error.*Match|qosping|ds\.on\.epicgames\.com|qstv\.on\.epicgames\.com|cosmo\.fdeb|fortnite-storage-live|LogEpicMediaMetadataResolver: Error') {
      $logErrors += (Redact-LogLine -Line $ln)
    }
  }
  if ($logErrors.Count -gt 120) {
    $logErrors = $logErrors[($logErrors.Count - 120)..($logErrors.Count - 1)]
  }
}

# 6. Опциональный 30-пакетный UDP-тест на заданный игровой IP:порт
$udpBurst = $null
if ($TargetIp -and $TargetPort -gt 0) {
  Write-Host "[4/4] UDP burst (30 пакетов) к ${TargetIp}:${TargetPort}..."
  $udpBurst = Test-UdpBurst -Ip $TargetIp -Port $TargetPort -Count 30 -Timeout 500
} else {
  Write-Host '[4/4] UDP burst пропущен (передайте -TargetIp и -TargetPort для точечной пробы).'
}

$report = [ordered]@{
  generatedAt = (Get-Date).ToString('o')
  computer = $env:COMPUTERNAME
  conflicts = $runningConflicts
  dns = $dnsInfo
  stun = $stunTests
  https = $httpTests
  fortniteLogFound = $logFound
  gameEndpoints = $gameEndpoints
  logExcerpts = $logErrors
  udpBurst = $udpBurst
}

if (-not $OutFile) {
  $OutFile = Get-DefaultOutFile
}

$json = $report | ConvertTo-Json -Depth 6
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
  $outDir = Split-Path -Parent $OutFile
  if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force -ErrorAction Stop | Out-Null
  }
  [System.IO.File]::WriteAllText($OutFile, $json, $utf8NoBom)
} catch {
  Write-Host ("ОШИБКА сохранения отчёта в '{0}': {1}" -f $OutFile, $_.Exception.Message) -ForegroundColor Red
  Write-Host 'Попробуйте указать путь явно: -OutFile "$env:TEMP\xfree-client-diag.json"' -ForegroundColor Yellow
  exit 1
}

Write-Host ''
Write-Host "Готово! Отчёт сохранён: $OutFile" -ForegroundColor Green
Write-Host ('Конфликты на ПК: ' + ($(if ($runningConflicts.Count) { $runningConflicts -join ', ' } else { 'нет' })))
foreach ($s in $stunTests) {
  Write-Host ("STUN {0}:{1} -> {2} (rx {3}/{4}, avg {5} ms)" -f $s.host, $s.port, $s.status, $s.received, $s.sent, $s.avgMs)
}
foreach ($h in $httpTests) {
  Write-Host ("HTTPS {0} -> {1} code={2} {3} ms {4}" -f $h.url, $h.status, $h.httpCode, $h.rttMs, $h.error)
}
if ($logFound) {
  Write-Host ("FortniteGame.log: найдено игровых IP:порт = {0}, строк ошибок/сети = {1}" -f $gameEndpoints.Count, $logErrors.Count)
} else {
  Write-Host 'FortniteGame.log не найден.'
}
