param(
  [Parameter(Mandatory)][string]$Dir,
  [Parameter(Mandatory)][string]$Ip,
  [Parameter(Mandatory)][int]$Port
)
$ErrorActionPreference = 'Stop'
$types = @{
  '.html' = 'text/html; charset=utf-8'
  '.htm'  = 'text/html; charset=utf-8'
  '.pdf'  = 'application/pdf'
  '.png'  = 'image/png'
  '.jpg'  = 'image/jpeg'
}
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Parse($Ip), $Port)
$listener.Start()
while ($true) {
  $client = $listener.AcceptTcpClient()
  try {
    $client.ReceiveTimeout = 3000
    $client.SendTimeout = 10000
    $stream = $client.GetStream()
    $buf = New-Object byte[] 8192
    $n = $stream.Read($buf, 0, $buf.Length)
    $first = ([Text.Encoding]::ASCII.GetString($buf, 0, $n) -split "`r`n")[0]
    $status = '404 Not Found'; $ctype = 'text/plain'; $body = [Text.Encoding]::ASCII.GetBytes('not found')
    if ($first -match '^GET /([A-Za-z0-9._-]+)(\?\S*)? HTTP') {
      $want = $Matches[1]
      # Only files that sit directly in $Dir, matched by exact name.
      $names = @([IO.Directory]::GetFiles($Dir) | ForEach-Object { [IO.Path]::GetFileName($_) })
      if ($names -ccontains $want) {
        $ctype = $types[[IO.Path]::GetExtension($want).ToLower()]
        if (-not $ctype) { $ctype = 'text/plain; charset=utf-8' }
        $body = [IO.File]::ReadAllBytes((Join-Path $Dir $want))
        $status = '200 OK'
      }
    }
    $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 $status`r`nContent-Type: $ctype`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n")
    $stream.Write($head, 0, $head.Length)
    $stream.Write($body, 0, $body.Length)
    $stream.Flush()
  } catch {
  } finally {
    $client.Close()
  }
}
