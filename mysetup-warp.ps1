# Run ONCE in PowerShell as Administrator
$endpoint = "162.159.193.8:2408"

# 1. Ensure the Cloudflare WARP service starts automatically with Windows
Set-Service -Name CloudflareWARP -StartupType Automatic
Start-Service -Name CloudflareWARP -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

# 2. Apply persistent settings with pinned endpoint
$warp = "C:\Program Files\Cloudflare\Cloudflare WARP\warp-cli.exe"
if (-not (Test-Path $warp)) {
    Write-Host "Cloudflare WARP not found at $warp. Install it first." -ForegroundColor Red
    exit 1
}

& $warp disconnect | Out-Null
& $warp tunnel protocol set WireGuard
& $warp tunnel mtu set 1280
& $warp tunnel endpoint set $endpoint
& $warp mode warp+doh
& $warp connect

# 3. Wait for connection (exact word match so "Disconnected" doesn't trigger early exit)
for ($i = 1; $i -le 5; $i++) {
    Start-Sleep -Seconds 4
    $status = & $warp status
    if ($status -match "\bConnected\b") { break }
    Write-Host "Still connecting (Attempt $i/5)... retrying..."
    & $warp connect | Out-Null
}

# 4. Verify status, settings, and exit PoP (colo)
Write-Host "`n--- Status ---" -ForegroundColor Cyan
& $warp status

Write-Host "`n--- Key Settings ---" -ForegroundColor Cyan
& $warp settings | Select-String -Pattern "Always On|Mode:|protocol:|Tunnel MTU:|endpoint" -CaseSensitive:$false

Write-Host "`n--- Trace ---" -ForegroundColor Cyan
try {
    (Invoke-WebRequest -Uri "https://www.cloudflare.com/cdn-cgi/trace" -UseBasicParsing -TimeoutSec 5).Content -split "`n" |
        Select-String "ip=|colo=|loc=|warp="
} catch {
    Write-Host "Trace check failed: could not reach Cloudflare." -ForegroundColor Yellow
}
