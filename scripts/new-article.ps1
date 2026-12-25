# Create a new plain HTML article and add it to the blog index.
# No server, package manager, or build tool needed.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateNotNullOrEmpty()][string]$Title,
    [string]$Category = 'Networking',
    [string]$Summary = '',
    [string]$Image = '',
    [string]$Date = (Get-Date -Format 'yyyy-MM-dd'),
    [string]$Slug = '',
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Culture = [Globalization.CultureInfo]::InvariantCulture
function H([string]$Value) { return [Net.WebUtility]::HtmlEncode($Value) }
$Title = $Title.Trim(); $Category = $Category.Trim()
if (-not $Title -or -not $Category) { throw 'Title and category must not be empty.' }
if (-not $Summary.Trim()) { $Summary = $Title }
if (-not $Slug) {
    $Slug = ($Title.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLowerInvariant() -replace '[^a-z0-9]+','-'
    $Slug = $Slug.Trim('-')
}
if ($Slug -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') { throw 'Use an ASCII slug such as understanding-azure-networking.' }
if ($Slug -match '^(con|prn|aux|nul|com[1-9]|lpt[1-9])$') { throw 'This slug is a reserved Windows folder name. Specify a different -Slug.' }
$Dir = Join-Path $Root $Slug
if (Test-Path -LiteralPath $Dir) { throw "A folder already exists for '$Slug'. Use a different -Slug." }
$DateValue = [datetime]::ParseExact($Date,'yyyy-MM-dd',$Culture)
$Date = $DateValue.ToString('yyyy-MM-dd',$Culture)
$DisplayDate = $DateValue.ToString('MMMM d, yyyy',$Culture)
$Image = $Image.Replace('\','/').Trim()
if ($Image) {
    if (-not $Image.StartsWith('/')) { $Image = '/' + $Image }
    if ($Image -notmatch '^/(assets/images|wp-content/uploads)/' -or $Image -match '(^|/)\.\.(/|$)') { throw 'Use an image in assets/images/ or wp-content/uploads/.' }
    $ImagePath = Join-Path $Root $Image.TrimStart('/')
    if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) { throw "Image not found: $ImagePath" }
    $EncodedParts = @($Image.TrimStart('/') -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) })
    $Image = '/' + ($EncodedParts -join '/')
}
$Cover = if ($Image) { '<figure class="article-cover"><img src="' + (H $Image) + '" alt="" decoding="async"></figure>' } else { '' }
$Template = [IO.File]::ReadAllText((Join-Path $Root 'templates/article.html'))
$Values = @{TITLE=(H $Title); SUMMARY=(H $Summary); SLUG=(H $Slug); CATEGORY=(H $Category); DATE=$Date; DATE_DISPLAY=(H $DisplayDate); COVER_BLOCK=$Cover}
foreach ($Key in $Values.Keys) { $Template = $Template.Replace('{{' + $Key + '}}',[string]$Values[$Key]) }
$Catalog = Join-Path $Root 'articles.json'
$ParsedPosts = ConvertFrom-Json -InputObject (Get-Content -Raw -Encoding UTF8 $Catalog)
$Posts = @($ParsedPosts)
if ($Posts | Where-Object { $_.slug -eq $Slug }) { throw "The catalog already contains '$Slug'." }
$Entry = [PSCustomObject][ordered]@{ slug=$Slug; title=$Title; date=$Date; dateDisplay=$DisplayDate; category=$Category; author='Daniel'; summary=$Summary; cover=$Image; thumbnail=$Image; coverAlt='' }
$All = @($Posts + $Entry)
$NewJson = ConvertTo-Json -InputObject $All -Depth 6
[void](New-Item -ItemType Directory -Path $Dir)
$PagePath = Join-Path $Dir 'index.html'
[IO.File]::WriteAllText($PagePath,$Template,$Utf8)
[IO.File]::WriteAllText($Catalog,$NewJson + "`n",$Utf8)
& (Join-Path $PSScriptRoot 'update-index.ps1')
Write-Host "Created: $PagePath" -ForegroundColor Green
Write-Host 'Edit the HTML between ARTICLE CONTENT START and ARTICLE CONTENT END. Preview before committing.'
if (-not $NoOpen -and (Get-Command code -ErrorAction SilentlyContinue)) { & code $PagePath }
