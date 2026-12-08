param(
  [Parameter(Mandatory, Position = 0)][ValidateSet('start', 'stop', 'status')][string]$Action,
  [string]$Path,
  [string]$Name,
  [string]$Ip,
  [int]$Port,
  [switch]$Replace
)
$ErrorActionPreference = 'Stop'
$serve = Join-Path $PSScriptRoot 'serve.ps1'
$dir = Join-Path $env:LOCALAPPDATA 'ask-pm\share'
$defaultPort = 8765

function Fail([string]$msg) { Write-Output "error=$msg"; exit 1 }

function Get-Listeners {
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -match 'ask-pm[\\/]scripts[\\/]serve\.ps1' -and $_.CommandLine -match '-Ip (\S+) -Port (\d+)' } |
    ForEach-Object {
      $null = $_.CommandLine -match '-Ip (\S+) -Port (\d+)'
      [pscustomobject]@{ Id = $_.ProcessId; Port = [int]$Matches[2]; Base = "http://$($Matches[1]):$($Matches[2])/" }
    }
}

function Get-Names {
  if (Test-Path -LiteralPath $dir) { @(Get-ChildItem -LiteralPath $dir -File | ForEach-Object { $_.Name }) } else { @() }
}

function Test-Listening([int]$p) {
  [bool](Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue)
}

function Stop-Listeners {
  foreach ($l in @(Get-Listeners)) {
    Stop-Process -Id $l.Id -Force
    foreach ($i in 1..10) { if (-not (Test-Listening $l.Port)) { break }; Start-Sleep -Milliseconds 300 }
    Write-Output "$(if (Test-Listening $l.Port) { 'still_listening' } else { 'stopped' })=$($l.Base)"
  }
}

switch ($Action) {
  'start' {
    $file = $null
    if ($Path) {
      if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { Fail 'file_not_readable_from_windows' }
      # Windows file names ignore case but URLs are matched exactly, so every shared name is lowercase.
      $file = [IO.Path]::GetFileName($Path).ToLowerInvariant()
    } elseif (@(Get-Names).Count -eq 0) {
      Fail 'nothing_to_share'
    }

    $listener = @(Get-Listeners) | Select-Object -First 1
    if ($listener) {
      $base = $listener.Base
      if (($Ip -and $base -notlike "http://${Ip}:*") -or ($Port -and $listener.Port -ne $Port)) { Fail "already_listening $base" }
    } else {
      if ($Ip) {
        if (-not (Get-NetIPAddress -IPAddress $Ip -ErrorAction SilentlyContinue)) { Fail "ip_not_on_this_machine $Ip" }
      } else {
        $ips = @(Get-NetIPConfiguration |
            Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } |
            ForEach-Object { $_.IPv4Address.IPAddress })
        if ($ips.Count -eq 0) { Fail 'no_lan_ip' }
        if ($ips.Count -gt 1) { Fail "several_lan_ips $($ips -join ' ')" }
        $Ip = $ips[0]
      }
      if (-not $Port) { $Port = $defaultPort }
      if (Test-Listening $Port) { Fail "port_busy $Port" }
      $base = "http://${Ip}:$Port/"
    }

    $added = $false
    if ($file) {
      $null = New-Item -ItemType Directory -Force -Path $dir
      $dest = Join-Path $dir $file
      if (Test-Path -LiteralPath $dest) {
        $same = (Get-FileHash -LiteralPath $dest).Hash -eq (Get-FileHash -LiteralPath $Path).Hash
        if (-not $same -and -not $Replace) { Fail "name_in_use $file" }
      } else {
        $added = $true
      }
      Copy-Item -LiteralPath $Path -Destination $dest -Force
    }

    $proc = $null
    if (-not $listener) {
      $proc = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$serve`" -Dir `"$dir`" -Ip $Ip -Port $Port"
      $up = $false
      foreach ($i in 1..20) {
        Start-Sleep -Milliseconds 300
        if ($proc.HasExited) { break }
        if (Get-NetTCPConnection -LocalAddress $Ip -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { $up = $true; break }
      }
      if (-not $up) {
        if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
        if ($added) { Remove-Item -LiteralPath $dest -Force }
        Fail 'listener_did_not_start'
      }
    }

    $check = if ($file) { $file } else { @(Get-Names)[0] }
    $got = -1
    try { $got = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 10 "$base$check").RawContentLength } catch {}
    if ($got -ne (Get-Item -LiteralPath (Join-Path $dir $check)).Length) {
      if ($proc) { Stop-Process -Id $proc.Id -Force }
      if ($added) { Remove-Item -LiteralPath $dest -Force }
      Fail 'local_check_failed'
    }

    foreach ($n in @(Get-Names)) {
      if ($n -ceq $file -or -not $file) { Write-Output "url=$base$n" } else { Write-Output "also_shared=$base$n" }
    }
    Write-Output 'local_check=ok'
    $bound = ([uri]$base).Host
    $alias = (Get-NetIPAddress -IPAddress $bound).InterfaceAlias
    $category = "$((Get-NetConnectionProfile -InterfaceAlias $alias -ErrorAction SilentlyContinue).NetworkCategory)"
    if ($category) {
      $profileName = if ($category -eq 'DomainAuthenticated') { 'Domain' } else { $category }
      $enabled = (Get-NetFirewallProfile -Name $profileName).Enabled
      Write-Output "firewall=$(if ("$enabled" -eq 'True') { 'on' } else { 'off' }) network=$category"
    } else {
      Write-Output 'firewall=unknown'
    }
  }
  'stop' {
    $names = @(Get-Names)
    if ($Name) {
      if ($names -notcontains $Name) { Fail "not_shared $Name" }
      Remove-Item -LiteralPath (Join-Path $dir $Name) -Force
      Write-Output "removed=$Name"
      if (@(Get-Names).Count -eq 0) { Stop-Listeners } else { foreach ($n in @(Get-Names)) { Write-Output "still_shared=$n" } }
    } else {
      if ($names.Count -eq 0 -and @(Get-Listeners).Count -eq 0) { Write-Output 'none'; exit 0 }
      foreach ($n in $names) {
        Remove-Item -LiteralPath (Join-Path $dir $n) -Force
        Write-Output "removed=$n"
      }
      Stop-Listeners
    }
  }
  'status' {
    $names = @(Get-Names)
    $listener = @(Get-Listeners) | Select-Object -First 1
    if ($names.Count -eq 0 -and -not $listener) { Write-Output 'none'; exit 0 }
    if ($listener -and $names.Count -eq 0) { Write-Output "listening_empty=$($listener.Base)" }
    foreach ($n in $names) {
      if ($listener) { Write-Output "url=$($listener.Base)$n" } else { Write-Output "not_listening=$n" }
    }
  }
}
