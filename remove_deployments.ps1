$deployments = @(
    'https://thunderbet-ctplj4tzv-nel-developers.vercel.app',
    'https://thunderbet-rmfn1joym-nel-developers.vercel.app',
    'https://thunderbet-kq6qqvqo0-nel-developers.vercel.app',
    'https://thunderbet-m7uxaha1c-nel-developers.vercel.app',
    'https://thunderbet-um34r914o-nel-developers.vercel.app',
    'https://thunderbet-qy0he3gbr-nel-developers.vercel.app',
    'https://thunderbet-6gu6wcyl2-nel-developers.vercel.app',
    'https://thunderbet-ld7wc3kct-nel-developers.vercel.app',
    'https://thunderbet-rex1bd4qg-nel-developers.vercel.app',
    'https://thunderbet-8s52fkcj5-nel-developers.vercel.app',
    'https://thunderbet-84v4a5kyx-nel-developers.vercel.app',
    'https://thunderbet-5kc1ego59-nel-developers.vercel.app',
    'https://thunderbet-ey1t2q6p8-nel-developers.vercel.app',
    'https://thunderbet-r2kej1c0w-nel-developers.vercel.app',
    'https://thunderbet-j4ts5k0uu-nel-developers.vercel.app',
    'https://thunderbet-on008dxwp-nel-developers.vercel.app',
    'https://thunderbet-oj64glcwo-nel-developers.vercel.app'
)

$success = 0
$failed = 0
$results = @()

foreach ($url in $deployments) {
    Write-Host "Processing: $url"
    $output = echo 'y' | vercel remove $url --safe=false 2>&1
    if ($LASTEXITCODE -eq 0) {
        $success++
        $results += " DELETED: $url"
    } else {
        $failed++
        $results += " FAILED: $url - $($output | Select-String -Pattern 'Could not find|error' | Select-Object -First 1)"
    }
}

Write-Host "
=== SUMMARY ===" -ForegroundColor Cyan
Write-Host "Total Processed: $($deployments.Count)"
Write-Host "Successful Deletions: $success" -ForegroundColor Green
Write-Host "Failed: $failed" -ForegroundColor Red
Write-Host "
=== DETAILED RESULTS ===" -ForegroundColor Cyan
$results | ForEach-Object { Write-Host $_ }
