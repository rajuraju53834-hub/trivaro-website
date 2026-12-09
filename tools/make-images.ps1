# Generates the PNG app icons and the 1200x630 social share image into src/static/assets.
# Run once (or after changing brand colours):  powershell -ExecutionPolicy Bypass -File tools\make-images.ps1
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$icons = Join-Path $root 'src\static\assets\icons'
$og = Join-Path $root 'src\static\assets\og'
New-Item -ItemType Directory -Force $icons, $og | Out-Null

function New-Brush($w, $h) {
  $b = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point 0, 0), (New-Object System.Drawing.Point $w, $h), [System.Drawing.Color]::FromArgb(37, 99, 235), [System.Drawing.Color]::FromArgb(6, 182, 212))
  $blend = New-Object System.Drawing.Drawing2D.ColorBlend 3
  $blend.Colors = @([System.Drawing.Color]::FromArgb(37, 99, 235), [System.Drawing.Color]::FromArgb(124, 58, 237), [System.Drawing.Color]::FromArgb(6, 182, 212))
  $blend.Positions = @(0.0, 0.5, 1.0); $b.InterpolationColors = $blend; return $b
}
function New-RoundRect($x, $y, $w, $h, $r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $p.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90); $p.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
  $p.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90); $p.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90); $p.CloseFigure(); return $p
}
# Draws the Trivaro mark (gradient tile + white T + amber dot) in a square of size $s at x,y
function Draw-Mark($g, $x, $y, $s, $rounded) {
  $u = $s / 40.0
  $brush = New-Brush $s $s
  $g.TranslateTransform($x, $y)
  if ($rounded) { $g.FillPath($brush, (New-RoundRect 0 0 $s $s (11 * $u))) } else { $g.FillRectangle($brush, 0, 0, $s, $s) }
  $white = [System.Drawing.Brushes]::White
  $g.FillPath($white, (New-RoundRect (9 * $u) (10 * $u) (22 * $u) (5 * $u) (2.5 * $u)))
  $g.FillPath($white, (New-RoundRect (17.5 * $u) (10 * $u) (5 * $u) (21 * $u) (2.5 * $u)))
  $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(252, 211, 77))), (26 * $u), (25 * $u), (6 * $u), (6 * $u))
  $g.ResetTransform()
}
function Save-Icon($size, $name, $rounded) {
  $bmp = New-Object System.Drawing.Bitmap $size, $size
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.Clear([System.Drawing.Color]::Transparent)
  Draw-Mark $g 0 0 $size $rounded
  $bmp.Save((Join-Path $icons $name), [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
}
Save-Icon 32 'favicon-32.png' $true
Save-Icon 180 'apple-touch-icon.png' $false   # iOS applies its own rounding
Save-Icon 192 'icon-192.png' $true
Save-Icon 512 'trivaro-logo-512.png' $true

# Social share image 1200x630
$W = 1200; $H = 630
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(11, 18, 32))
$glow = New-Object System.Drawing.Drawing2D.GraphicsPath; $glow.AddEllipse(700, -250, 700, 700)
$pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $glow; $pgb.CenterColor = [System.Drawing.Color]::FromArgb(150, 124, 58, 237); $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 11, 18, 32)); $g.FillPath($pgb, $glow)
$glow2 = New-Object System.Drawing.Drawing2D.GraphicsPath; $glow2.AddEllipse(-250, 300, 650, 650)
$pgb2 = New-Object System.Drawing.Drawing2D.PathGradientBrush $glow2; $pgb2.CenterColor = [System.Drawing.Color]::FromArgb(110, 6, 182, 212); $pgb2.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 11, 18, 32)); $g.FillPath($pgb2, $glow2)
Draw-Mark $g 89 89 96 $true
$fontFam = 'Segoe UI'
$fBrand = New-Object System.Drawing.Font($fontFam, 30, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fHead = New-Object System.Drawing.Font($fontFam, 64, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fSub = New-Object System.Drawing.Font($fontFam, 28, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$white = [System.Drawing.Brushes]::White
$muted = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(182, 194, 217))
$g.DrawString('Trivaro Technologies', $fBrand, $white, 205, 116)
$g.DrawString("Engineering digital experiences`nthat grow your business.", $fHead, $white, (New-Object System.Drawing.RectangleF 84, 250, 1050, 200))
$dot = '  ' + [char]0x00B7 + '  '; $g.DrawString(('Web apps', 'Android apps', 'Websites', 'UI/UX', 'SEO') -join $dot, $fSub, $muted, 89, 480)
$bar = New-Brush 1200 8; $g.FillRectangle($bar, 0, 622, 1200, 8)
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 82L
$bmp.Save((Join-Path $og 'trivaro-technologies-og.jpg'), $enc, $ep)
$g.Dispose(); $bmp.Dispose()
Get-ChildItem $icons, $og | Select-Object Name, Length | Format-Table -AutoSize
