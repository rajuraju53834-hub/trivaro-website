# Local preview server that behaves like the production host:
# clean URLs (/about/ -> about/index.html), /about -> /about/ 301, rules from _redirects,
# real 404 status with 404.html, gzip for text files, cache headers from _headers-style defaults.
#   powershell -ExecutionPolicy Bypass -File serve.ps1 [port]
param([int]$Port = 8080)
$root = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'site'
$types = @{ '.html'='text/html; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.js'='text/javascript; charset=utf-8'; '.svg'='image/svg+xml'; '.png'='image/png'; '.jpg'='image/jpeg'; '.webp'='image/webp'; '.avif'='image/avif'; '.xml'='application/xml; charset=utf-8'; '.txt'='text/plain; charset=utf-8'; '.json'='application/json'; '.webmanifest'='application/manifest+json'; '.ico'='image/x-icon' }
$redirects = @{}
$rf = Join-Path $root '_redirects'
if (Test-Path $rf) { foreach ($line in Get-Content $rf) { if ($line -match '^\s*(/\S*)\s+(/\S*)\s+(30[12])') { $redirects[$Matches[1]] = $Matches[2] } } }
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://localhost:$Port/")
$l.Start()
Write-Host "Serving $root at http://localhost:$Port/"
while ($l.IsListening) {
  $ctx = $l.GetContext(); $req = $ctx.Request; $res = $ctx.Response
  try {
    $path = [Uri]::UnescapeDataString($req.Url.AbsolutePath)
    if ($redirects.ContainsKey($path)) { $res.StatusCode = 301; $res.RedirectLocation = $redirects[$path]; $res.Close(); continue }
    $file = Join-Path $root ($path.TrimStart('/') -replace '/', '\')
    if (Test-Path $file -PathType Container) {
      if (-not $path.EndsWith('/')) { $res.StatusCode = 301; $res.RedirectLocation = $path + '/' + $req.Url.Query; $res.Close(); continue }
      $file = Join-Path $file 'index.html'
    }
    $leaf = Split-Path -Leaf $file
    if ($leaf.StartsWith('_') -or $leaf.StartsWith('.') -or -not (Test-Path $file -PathType Leaf)) { $file = Join-Path $root '404.html'; $res.StatusCode = 404 }
    $bytes = [IO.File]::ReadAllBytes($file)
    $ext = [IO.Path]::GetExtension($file).ToLower()
    $res.ContentType = if ($types[$ext]) { $types[$ext] } else { 'application/octet-stream' }
    $res.Headers.Add('Cache-Control', $(if ($ext -eq '.html') { 'no-cache' } elseif ($ext -in '.css', '.js') { 'public, max-age=31536000, immutable' } else { 'public, max-age=2592000' }))
    $res.Headers.Add('X-Content-Type-Options', 'nosniff')
    $textual = $ext -in '.html', '.css', '.js', '.svg', '.xml', '.txt', '.json', '.webmanifest'
    if ($textual -and "$($req.Headers['Accept-Encoding'])" -match 'gzip') {
      $ms = New-Object IO.MemoryStream
      $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionMode]::Compress)
      $gz.Write($bytes, 0, $bytes.Length); $gz.Close()
      $bytes = $ms.ToArray(); $res.Headers.Add('Content-Encoding', 'gzip')
    }
    $res.ContentLength64 = $bytes.Length
    $res.OutputStream.Write($bytes, 0, $bytes.Length)
  } catch { $res.StatusCode = 500 }
  $res.Close()
}
