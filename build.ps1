# =====================================================================
# Trivaro Technologies - static site builder (Windows PowerShell 5.1+)
#
#   powershell -ExecutionPolicy Bypass -File build.ps1            -> site/    (production, clean URLs)
#   powershell -ExecutionPolicy Bypass -File build.ps1 -Preview   -> preview/ (relative links, for file/artifact preview)
#
# Inputs : src/site.config.json  (domain, contact, schema, tracking IDs)
#          src/pages.json        (one entry per page: URL, title, description, H1...)
#          src/pages/<key>.html  (page body)      src/partials/*.html (shared blocks)
#          src/static/**         (css, js, images, hosting config) -> copied to output
# Output : complete HTML per page + sitemap.xml + robots.txt, then link / SEO checks.
# =====================================================================
param([switch]$Preview)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $root 'src'
$out  = Join-Path $root ($(if ($Preview) { 'preview' } else { 'site' }))
$utf8 = New-Object System.Text.UTF8Encoding $false

function Read-Text($p) { [IO.File]::ReadAllText($p, $utf8) }
function Write-Text($p, $t) { $d = Split-Path -Parent $p; if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }; [IO.File]::WriteAllText($p, $t, $utf8) }
function Esc($s) { [System.Net.WebUtility]::HtmlEncode([string]$s) }
function Plain($html) { ([System.Net.WebUtility]::HtmlDecode(($html -replace '<[^>]+>', ' ')) -replace '\s+', ' ').Trim() }
function Has($v) { $null -ne $v -and "$v".Trim() -ne '' }
function To-Json($o) { ConvertTo-Json -InputObject $o -Depth 30 -Compress }

$cfg   = (Read-Text (Join-Path $src 'site.config.json')) | ConvertFrom-Json
$pages = (Read-Text (Join-Path $src 'pages.json')) | ConvertFrom-Json
$site  = $cfg.siteUrl.TrimEnd('/')
$isStaging = $cfg.environment -ne 'production'
$byKey = @{}; foreach ($p in $pages) { $byKey[$p.key] = $p }
function Abs($path) { $site + $path }

# ---------- 1. clean output, copy static files ----------
if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory $out | Out-Null
Copy-Item -Recurse -Force (Join-Path $src 'static\*') $out
Get-ChildItem -Force (Join-Path $src 'static') -Filter '.*' | ForEach-Object { Copy-Item -Force $_.FullName $out }

# minify CSS (comments + whitespace only; safe transforms)
$css = Read-Text (Join-Path $src 'static\css\style.css')
$css = [regex]::Replace($css, '/\*[\s\S]*?\*/', '')
$css = [regex]::Replace($css, '\s+', ' ')
$css = [regex]::Replace($css, '\s*([{};])\s*', '$1')
$css = $css.Replace(';}', '}').Trim()
Write-Text (Join-Path $out 'css\style.css') $css
function Get-ShortHash($path) { (Get-FileHash -Algorithm MD5 $path).Hash.Substring(0, 8).ToLower() }
$ver = @{ 'css/style.css' = (Get-ShortHash (Join-Path $out 'css\style.css')); 'js/main.js' = (Get-ShortHash (Join-Path $out 'js\main.js')) }

# ---------- 2. URL helpers ----------
function Get-Depth($path) {
  # number of folders between the site root and the page: '/'=0, '/404.html'=0, '/about/'=1, '/services/x/'=2
  if ($path -eq '/' -or $path -match '\.html$') { return ([regex]::Matches($path.Trim('/'), '/')).Count }
  return ($path.Trim('/').Split('/')).Count
}
function Link($targetPath, $fromPath) {
  if (-not $Preview) { return $targetPath }
  $prefix = '../' * (Get-Depth $fromPath); if ($prefix -eq '') { $prefix = './' }
  $t = $targetPath.TrimStart('/'); if ($t -eq '' -or $t.EndsWith('/')) { $t += 'index.html' }
  return $prefix + $t
}
function Asset($p, $fromPath) {
  $q = if ($ver.ContainsKey($p)) { '?v=' + $ver[$p] } else { '' }
  if (-not $Preview) { return '/' + $p + $q }
  $prefix = '../' * (Get-Depth $fromPath); if ($prefix -eq '') { $prefix = './' }
  return $prefix + $p + $q
}

# ---------- 3. partials ----------
$partials = @{}
Get-ChildItem (Join-Path $src 'partials') -Filter *.html | ForEach-Object { $partials[$_.BaseName] = Read-Text $_.FullName }
# footer social links from config (only real profiles)
$socialDefs = @(@('linkedin','LinkedIn','linkedin'), @('github','GitHub','github'), @('x','X (Twitter)','xsocial'), @('instagram','Instagram','instagram'))
$socialItems = foreach ($s in $socialDefs) { $u = $cfg.social.($s[0]); if (Has $u) { "<li><a href=""$(Esc $u)"" aria-label=""Trivaro Technologies on $($s[1])"" rel=""noopener me"">{{i:$($s[2])}}</a></li>" } }
$partials['social-links'] = if ($socialItems) { '<ul class="socials" aria-label="Social media">' + ($socialItems -join '') + '</ul>' } else { '' }
$sameAs = @(foreach ($s in $socialDefs) { $u = $cfg.social.($s[0]); if (Has $u) { $u } })

# ---------- 4. schema building blocks (shared @id graph) ----------
$orgId = "$site/#organization"; $webId = "$site/#website"
function Get-OrgNode {
  $o = [ordered]@{ '@type' = 'Organization'; '@id' = $orgId; 'name' = $cfg.siteName; 'url' = "$site/"
    'logo' = [ordered]@{ '@type' = 'ImageObject'; '@id' = "$site/#logo"; 'url' = (Abs $cfg.logo); 'width' = 512; 'height' = 512; 'caption' = $cfg.siteName }
    'image' = @{ '@id' = "$site/#logo" }; 'description' = $cfg.description }
  if ($sameAs.Count -gt 0) { $o['sameAs'] = $sameAs }
  if (Has $cfg.foundingDate) { $o['foundingDate'] = $cfg.foundingDate }
  if ($cfg.contact.verified) {
    $o['email'] = $cfg.contact.email; $o['telephone'] = $cfg.contact.telephone
    $o['contactPoint'] = @([ordered]@{ '@type' = 'ContactPoint'; 'contactType' = $cfg.contact.contactType; 'email' = $cfg.contact.email; 'telephone' = $cfg.contact.telephone; 'areaServed' = @($cfg.contact.areaServed); 'availableLanguage' = @($cfg.contact.availableLanguage) })
  }
  return $o
}
function Get-LocalBusinessNode {
  $lb = $cfg.localBusiness
  if (-not $lb.enabled -or -not (Has $lb.streetAddress)) { return $null }
  $n = [ordered]@{ '@type' = 'ProfessionalService'; '@id' = "$site/#localbusiness"; 'name' = $cfg.siteName; 'url' = "$site/"; 'image' = (Abs $cfg.logo); 'parentOrganization' = @{ '@id' = $orgId }
    'address' = [ordered]@{ '@type' = 'PostalAddress'; 'streetAddress' = $lb.streetAddress; 'addressLocality' = $lb.addressLocality; 'addressRegion' = $lb.addressRegion; 'postalCode' = $lb.postalCode; 'addressCountry' = $lb.addressCountry } }
  if ($cfg.contact.verified) { $n['telephone'] = $cfg.contact.telephone; $n['email'] = $cfg.contact.email }
  if ((Has $lb.latitude) -and (Has $lb.longitude)) { $n['geo'] = [ordered]@{ '@type' = 'GeoCoordinates'; 'latitude' = [double]$lb.latitude; 'longitude' = [double]$lb.longitude } }
  if ($lb.openingHours) { $n['openingHoursSpecification'] = @(foreach ($h in $lb.openingHours) { [ordered]@{ '@type' = 'OpeningHoursSpecification'; 'dayOfWeek' = @($h.days); 'opens' = $h.opens; 'closes' = $h.closes } }) }
  if (Has $lb.priceRange) { $n['priceRange'] = $lb.priceRange }
  return $n
}
function Get-Crumbs($p) {
  $chain = @(); $c = $p
  while ($c) { $chain = ,$c + $chain; $c = if (Has $c.parent) { $byKey[$c.parent] } else { $null } }
  if ($p.key -ne 'home') { $chain = ,$byKey['home'] + $chain }
  return $chain
}

# ---------- 5. head ----------
function Get-Head($p, $graphJson) {
  $canonical = Abs $p.path
  $robots = if ($isStaging) { 'noindex, nofollow' } elseif ($p.noindex) { 'noindex, follow' } else { 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1' }
  $img = Abs $cfg.defaultShareImage
  $t = Esc $p.title; $d = Esc $p.description
  $h = New-Object System.Collections.Generic.List[string]
  $h.Add('<!DOCTYPE html>')
  $h.Add("<html lang=""$($cfg.language)"">")
  $h.Add('<head>')
  $h.Add('<meta charset="utf-8">')
  $h.Add('<meta name="viewport" content="width=device-width, initial-scale=1">')
  $h.Add("<title>$t</title>")
  if ($Preview) { $h.Add('<meta name="claude:search" content="Corporate website for Trivaro Technologies, a web and Android app development agency. Visitors browse services, the eight-step delivery process, portfolio, pricing, founders and testimonials, and send a project enquiry. Bright blue, violet and cyan tech theme. Also an agency site, software company website, IT services landing page.">') }
  $h.Add("<meta name=""description"" content=""$d"">")
  $h.Add("<meta name=""robots"" content=""$robots"">")
  if (-not $p.noindex) { $h.Add("<link rel=""canonical"" href=""$canonical"">") }
  $h.Add('<script>document.documentElement.className="js"</script>')
  # fonts: async, non-render-blocking; only 4 weights; display=swap
  $font = 'https://api.fontshare.com/v2/css?f%5B%5D=switzer@400,500,600,700&amp;display=swap'
  $h.Add('<link rel="preconnect" href="https://api.fontshare.com" crossorigin>')
  $h.Add('<link rel="preconnect" href="https://cdn.fontshare.com" crossorigin>')
  $h.Add("<link rel=""preload"" as=""style"" href=""$font"" onload=""this.onload=null;this.rel='stylesheet'"">")
  $h.Add("<noscript><link rel=""stylesheet"" href=""$font""></noscript>")
  $h.Add("<link rel=""stylesheet"" href=""$(Asset 'css/style.css' $p.path)"">")
  $h.Add("<meta name=""theme-color"" content=""$($cfg.themeColor)"">")
  $h.Add("<link rel=""icon"" href=""$(Asset 'assets/icons/favicon.svg' $p.path)"" type=""image/svg+xml"">")
  $h.Add("<link rel=""icon"" href=""$(Asset 'assets/icons/favicon-32.png' $p.path)"" sizes=""32x32"" type=""image/png"">")
  $h.Add("<link rel=""apple-touch-icon"" href=""$(Asset 'assets/icons/apple-touch-icon.png' $p.path)"">")
  $h.Add("<link rel=""manifest"" href=""$(Asset 'site.webmanifest' $p.path)"">")
  # Open Graph + Twitter
  $h.Add('<meta property="og:type" content="website">')
  $h.Add("<meta property=""og:site_name"" content=""$(Esc $cfg.siteName)"">")
  $h.Add("<meta property=""og:locale"" content=""$($cfg.locale)"">")
  $h.Add("<meta property=""og:title"" content=""$t"">")
  $h.Add("<meta property=""og:description"" content=""$d"">")
  $h.Add("<meta property=""og:url"" content=""$canonical"">")
  $h.Add("<meta property=""og:image"" content=""$img"">")
  $h.Add("<meta property=""og:image:width"" content=""$($cfg.shareImageWidth)"">")
  $h.Add("<meta property=""og:image:height"" content=""$($cfg.shareImageHeight)"">")
  $h.Add('<meta property="og:image:alt" content="Trivaro Technologies: web, Android and SEO services">')
  $h.Add('<meta name="twitter:card" content="summary_large_image">')
  if (Has $cfg.twitterHandle) { $h.Add("<meta name=""twitter:site"" content=""$(Esc $cfg.twitterHandle)"">") }
  $h.Add("<meta name=""twitter:title"" content=""$t"">")
  $h.Add("<meta name=""twitter:description"" content=""$d"">")
  $h.Add("<meta name=""twitter:image"" content=""$img"">")
  $h.Add('<meta name="twitter:image:alt" content="Trivaro Technologies: web, Android and SEO services">')
  # search engine verification (only when configured)
  if (Has $cfg.verification.google) { $h.Add("<meta name=""google-site-verification"" content=""$(Esc $cfg.verification.google)"">") }
  if (Has $cfg.verification.bing)   { $h.Add("<meta name=""msvalidate.01"" content=""$(Esc $cfg.verification.bing)"">") }
  # runtime config for analytics + form (only when something is configured)
  $a = $cfg.analytics
  if (-not $Preview -and ((Has $a.ga4MeasurementId) -or (Has $a.gtmContainerId) -or (Has $cfg.formEndpoint))) {
    $rt = [ordered]@{ ga4 = "$($a.ga4MeasurementId)"; gtm = "$($a.gtmContainerId)"; requireConsent = [bool]$a.requireConsent; privacyUrl = (Link $byKey['privacy'].path $p.path); formEndpoint = "$($cfg.formEndpoint)" }
    $h.Add("<script>window.TRIVARO=$(To-Json $rt)</script>")
  }
  $h.Add("<script type=""application/ld+json"">$graphJson</script>")
  $h.Add("<script src=""$(Asset 'js/main.js' $p.path)"" defer></script>")
  $h.Add('</head>')
  return ($h -join "`n") + "`n"
}

# ---------- 6. build pages ----------
$report = New-Object System.Collections.Generic.List[object]
foreach ($p in $pages) {
  $srcFile = Join-Path $src "pages\$($p.key).html"
  if (-not (Test-Path $srcFile)) { Write-Warning "missing source for $($p.key)"; continue }
  $body = Read-Text $srcFile
  $crumbs = Get-Crumbs $p

  # page hero with visible breadcrumb
  $hero = ''
  if ($p.hero -ne $false) {
    $items = for ($i = 0; $i -lt $crumbs.Count; $i++) {
      $c = $crumbs[$i]
      if ($i -eq $crumbs.Count - 1) { "<li><span aria-current=""page"">$(Esc $c.breadcrumb)</span></li>" } else { "<li><a href=""{{u:$($c.key)}}"">$(Esc $c.breadcrumb)</a></li>" }
    }
    $hero = @"
<section class="page-hero" aria-labelledby="page-title">
  <div class="blob blob-1" aria-hidden="true"></div><div class="blob blob-2" aria-hidden="true"></div>
  <div class="container">
    <nav aria-label="Breadcrumb"><ol class="breadcrumb">$($items -join '')</ol></nav>
    <p class="eyebrow">$(Esc $p.eyebrow)</p>
    <h1 id="page-title">$(Esc $p.h1)</h1>
    <p class="lead">$(Esc $p.intro)</p>
  </div>
</section>

"@
  }

  $html = $partials['header'] + $hero + $body
  if (-not $p.noCta) { $html += $partials['cta'] }
  $html += $partials['footer']
  for ($k = 0; $k -lt 3; $k++) {
    $html = [regex]::Replace($html, '<!--@([\w-]+)-->', { param($m) $n = $m.Groups[1].Value; if ($partials.ContainsKey($n)) { $partials[$n] } else { throw "Missing partial: $n" } })
  }

  # tokens
  $cur = $p
  $html = [regex]::Replace($html, '\{\{u:([\w-]+)\}\}', { param($m) $t = $byKey[$m.Groups[1].Value]; if (-not $t) { throw "Unknown page key in link: $($m.Groups[1].Value)" }; Link $t.path $cur.path })
  $html = [regex]::Replace($html, '\{\{asset:([^}]+)\}\}', { param($m) Asset $m.Groups[1].Value $cur.path })
  $html = [regex]::Replace($html, '\{\{a:([\w-]+)\}\}', { param($m) $k2 = $m.Groups[1].Value; if ($k2 -eq $cur.key -or $k2 -eq $cur.parent) { ' aria-current="page"' } else { '' } })
  $html = [regex]::Replace($html, '\{\{i:([\w-]+)(?::([\w -]+))?\}\}', { param($m)
    $cls = 'icon'; if ($m.Groups[2].Success) { $cls += ' ' + $m.Groups[2].Value }
    '<svg class="' + $cls + '" aria-hidden="true"><use href="#i-' + $m.Groups[1].Value + '"/></svg>' })
  if ($html -match '\{\{') { Write-Warning "$($p.key): unreplaced token(s)" }

  # ----- structured data graph -----
  $url = Abs $p.path; $pageId = "$url#webpage"
  $graph = New-Object System.Collections.Generic.List[object]
  $graph.Add((Get-OrgNode))
  $lbNode = Get-LocalBusinessNode; if ($lbNode) { $graph.Add($lbNode) }
  $graph.Add([ordered]@{ '@type' = 'WebSite'; '@id' = $webId; 'url' = "$site/"; 'name' = $cfg.siteName; 'description' = $cfg.description; 'publisher' = @{ '@id' = $orgId }; 'inLanguage' = $cfg.language })
  $wp = [ordered]@{ '@type' = $p.pageType; '@id' = $pageId; 'url' = $url; 'name' = $p.title; 'description' = $p.description; 'isPartOf' = @{ '@id' = $webId }; 'publisher' = @{ '@id' = $orgId }; 'inLanguage' = $cfg.language
    'primaryImageOfPage' = [ordered]@{ '@type' = 'ImageObject'; 'url' = (Abs $cfg.defaultShareImage); 'width' = $cfg.shareImageWidth; 'height' = $cfg.shareImageHeight } }
  if ($p.key -eq 'home') { $wp['about'] = @{ '@id' = $orgId } }
  if ($crumbs.Count -gt 1) {
    $wp['breadcrumb'] = @{ '@id' = "$url#breadcrumb" }
    $list = @(); for ($i = 0; $i -lt $crumbs.Count; $i++) { $list += [ordered]@{ '@type' = 'ListItem'; 'position' = $i + 1; 'name' = $crumbs[$i].breadcrumb; 'item' = (Abs $crumbs[$i].path) } }
    $graph.Add([ordered]@{ '@type' = 'BreadcrumbList'; '@id' = "$url#breadcrumb"; 'itemListElement' = $list })
  }
  if ($p.service) {
    $wp['mainEntity'] = @{ '@id' = "$url#service" }
    $graph.Add([ordered]@{ '@type' = 'Service'; '@id' = "$url#service"; 'name' = $p.service.name; 'serviceType' = $p.service.serviceType; 'description' = $p.description; 'url' = $url; 'provider' = @{ '@id' = $orgId }; 'mainEntityOfPage' = @{ '@id' = $pageId } })
  }
  if ($p.article) {
    $ar = $p.article
    $graph.Add([ordered]@{ '@type' = 'Article'; '@id' = "$url#article"; 'headline' = $ar.headline; 'description' = $p.description; 'image' = @((Abs $ar.image)); 'datePublished' = $ar.datePublished; 'dateModified' = $ar.dateModified
      'author' = @([ordered]@{ '@type' = 'Person'; 'name' = $ar.author; 'url' = (Abs $ar.authorUrl) }); 'publisher' = @{ '@id' = $orgId }; 'mainEntityOfPage' = @{ '@id' = $pageId }; 'isPartOf' = @{ '@id' = $pageId } })
  }
  # FAQPage generated from the VISIBLE FAQ markup (only blocks marked data-faq-schema)
  $qs = @()
  foreach ($blk in [regex]::Matches($html, 'data-faq-schema[^>]*>((?:\s*<details>[\s\S]*?</details>)+)\s*</div>')) {
    foreach ($qa in [regex]::Matches($blk.Groups[1].Value, '<details><summary>([\s\S]*?)<span class="plus"[^>]*></span></summary>\s*<div class="answer">([\s\S]*?)</div>\s*</details>')) {
      $qs += [ordered]@{ '@type' = 'Question'; 'name' = (Plain $qa.Groups[1].Value); 'acceptedAnswer' = [ordered]@{ '@type' = 'Answer'; 'text' = (Plain $qa.Groups[2].Value) } }
    }
  }
  if ($qs.Count -gt 0) { $graph.Add([ordered]@{ '@type' = 'FAQPage'; '@id' = "$url#faq"; 'url' = $url; 'isPartOf' = @{ '@id' = $pageId }; 'mainEntity' = $qs }) }
  # put WebPage right after WebSite for readability
  $graphOut = @(); foreach ($n in $graph) { $graphOut += $n; if ($n['@type'] -eq 'WebSite') { $graphOut += $wp } }
  $json = To-Json ([ordered]@{ '@context' = 'https://schema.org'; '@graph' = $graphOut })

  $full = (Get-Head $p $json) + $html
  $target = if ($p.path -eq '/') { 'index.html' } elseif ($p.path -match '\.html$') { $p.path.TrimStart('/') } else { $p.path.Trim('/') + '/index.html' }
  Write-Text (Join-Path $out ($target -replace '/', '\')) $full
  $report.Add([pscustomobject]@{ key = $p.key; file = $target; faqs = $qs.Count })
}

# ---------- 7. sitemap.xml, robots.txt, manifest ----------
$sm = New-Object System.Collections.Generic.List[string]
$sm.Add('<?xml version="1.0" encoding="UTF-8"?>')
$sm.Add('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">')
foreach ($p in $pages) {
  if ($p.noindex -or $p.path -match '\.html$') { continue }
  $lm = (Get-Item (Join-Path $src "pages\$($p.key).html")).LastWriteTime.ToString('yyyy-MM-dd')
  $sm.Add("  <url><loc>$(Abs $p.path)</loc><lastmod>$lm</lastmod></url>")
}
$sm.Add('</urlset>')
Write-Text (Join-Path $out 'sitemap.xml') (($sm -join "`n") + "`n")
$robots = if ($isStaging) { "# STAGING - do not index`nUser-agent: *`nDisallow: /`n" } else { "User-agent: *`nAllow: /`n`nSitemap: $site/sitemap.xml`n" }
Write-Text (Join-Path $out 'robots.txt') $robots
$manifest = [ordered]@{ name = $cfg.siteName; short_name = 'Trivaro'; start_url = '/'; display = 'standalone'; background_color = '#FFFFFF'; theme_color = $cfg.themeColor
  icons = @([ordered]@{ src = '/assets/icons/icon-192.png'; sizes = '192x192'; type = 'image/png' }, [ordered]@{ src = '/assets/icons/trivaro-logo-512.png'; sizes = '512x512'; type = 'image/png' }) }
Write-Text (Join-Path $out 'site.webmanifest') (ConvertTo-Json -InputObject $manifest -Depth 5)

Write-Host ("Built {0} pages into {1}" -f $report.Count, $out)

# ---------- 8. checks: links, headings, metadata, schema ----------
$problems = New-Object System.Collections.Generic.List[string]
$notes = New-Object System.Collections.Generic.List[string]
$files = Get-ChildItem $out -Recurse -Filter *.html
$titles = @{}; $descs = @{}
$generic = @('learn more', 'click here', 'read more', 'here', 'more', 'link', 'this page', 'go')
foreach ($f in $files) {
  $h = [regex]::Replace((Read-Text $f.FullName), '<!--[\s\S]*?-->', "")
  $rel = $f.FullName.Substring($out.Length + 1) -replace '\\', '/'
  # links
  foreach ($m in [regex]::Matches($h, '(?:href|src)="([^"]+)"')) {
    $v = [System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value)
    if ($v -match '^(https?:|mailto:|tel:|data:|javascript:|//)' ) { continue }
    $frag = ''; if ($v.Contains('#')) { $frag = $v.Substring($v.IndexOf('#') + 1); $v = $v.Substring(0, $v.IndexOf('#')) }
    $v = ($v -split '\?')[0]
    if ($v -eq '') { $targetFile = $f.FullName }
    else {
      $base = if ($v.StartsWith('/')) { $out } else { $f.DirectoryName }
      $targetFile = [IO.Path]::GetFullPath((Join-Path $base ($v.TrimStart('/') -replace '/', '\')))
      if ($v.EndsWith('/') -or (Test-Path $targetFile -PathType Container)) { $targetFile = Join-Path $targetFile 'index.html' }
    }
    if (-not (Test-Path $targetFile -PathType Leaf)) { $problems.Add("$rel -> broken link: $($m.Groups[1].Value)"); continue }
    if ($frag -and $frag -notmatch '^i-' -and $targetFile -like '*.html') {
      $th = Read-Text $targetFile
      if ($th -notmatch ('id="' + [regex]::Escape($frag) + '"')) { $problems.Add("$rel -> missing anchor #$frag in $($m.Groups[1].Value)") }
    }
  }
  # one H1, no skipped heading levels
  $levels = @([regex]::Matches($h, '<h([1-6])[\s>]') | ForEach-Object { [int]$_.Groups[1].Value })
  $h1 = @($levels | Where-Object { $_ -eq 1 }).Count
  if ($h1 -ne 1) { $problems.Add("$rel -> $h1 <h1> elements (expected 1)") }
  $prev = 0; foreach ($l in $levels) { if ($prev -gt 0 -and $l -gt $prev + 1) { $problems.Add("$rel -> heading jumps from h$prev to h$l") }; $prev = $l }
  # title + description
  $t = if ($h -match '<title>(.*?)</title>') { [System.Net.WebUtility]::HtmlDecode($Matches[1]) } else { '' }
  $d = if ($h -match '<meta name="description" content="([^"]*)"') { [System.Net.WebUtility]::HtmlDecode($Matches[1]) } else { '' }
  if ($t.Length -lt 30 -or $t.Length -gt 60) { $notes.Add("$rel -> title length $($t.Length) (target 50-60)") }
  if ($d.Length -lt 120 -or $d.Length -gt 160) { $notes.Add("$rel -> description length $($d.Length) (target 140-160)") }
  if ($titles.ContainsKey($t)) { $problems.Add("duplicate title: $rel and $($titles[$t])") } else { $titles[$t] = $rel }
  if ($descs.ContainsKey($d)) { $problems.Add("duplicate description: $rel and $($descs[$d])") } else { $descs[$d] = $rel }
  # images need alt
  foreach ($m in [regex]::Matches($h, '<img\b[^>]*>')) { if ($m.Value -notmatch '\balt=') { $problems.Add("$rel -> <img> without alt") } }
  # generic anchor text
  foreach ($m in [regex]::Matches($h, '<a\b[^>]*>([\s\S]*?)</a>')) {
    if ($m.Value -match 'aria-label=') { continue }
    $txt = (Plain $m.Groups[1].Value).ToLower()
    if ($generic -contains $txt) { $problems.Add("$rel -> generic link text '$txt'") }
  }
  # JSON-LD: parses + every @id reference resolves inside the graph
  foreach ($m in [regex]::Matches($h, '<script type="application/ld\+json">([\s\S]*?)</script>')) {
    try { $g = $m.Groups[1].Value | ConvertFrom-Json } catch { $problems.Add("$rel -> invalid JSON-LD"); continue }
    $defined = @{}; $refs = New-Object System.Collections.Generic.List[string]
    function Walk($o) {
      if ($o -is [System.Array]) { foreach ($x in $o) { Walk $x }; return }
      if ($o -isnot [System.Management.Automation.PSCustomObject]) { return }
      $props = @($o.PSObject.Properties.Name)
      if ($props -contains '@id') { if ($props.Count -eq 1) { $refs.Add($o.'@id') } else { $defined[$o.'@id'] = 1 } }
      foreach ($pn in $props) { Walk $o.$pn }
    }
    Walk $g
    foreach ($r in $refs) { if (-not $defined.ContainsKey($r)) { $problems.Add("$rel -> JSON-LD reference not defined: $r") } }
  }
}
$reportDir = Join-Path $root 'reports'; if (-not (Test-Path $reportDir)) { New-Item -ItemType Directory $reportDir | Out-Null }
$lines = @("Trivaro build check - $(Get-Date -Format 'yyyy-MM-dd HH:mm') - $out", "Pages: $($report.Count)", '')
$lines += $report | ForEach-Object { "  {0,-16} {1,-50} FAQ schema questions: {2}" -f $_.key, $_.file, $_.faqs }
$lines += '', "PROBLEMS ($($problems.Count)):"; $lines += $problems | ForEach-Object { "  - $_" }
$lines += '', "NOTES ($($notes.Count)):"; $lines += $notes | ForEach-Object { "  - $_" }
Write-Text (Join-Path $reportDir $(if ($Preview) { 'build-check-preview.txt' } else { 'build-check.txt' })) ($lines -join "`n")
$lines | ForEach-Object { Write-Host $_ }
if ($site -match 'trivaro\.tech' -and -not $Preview) { Write-Host "`nREMINDER: siteUrl is $site - confirm this is your real production domain before launch." -ForegroundColor Yellow }
