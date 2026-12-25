# Rebuild only listing cards, sitemap, and RSS from articles.json.
# Existing article HTML is never regenerated. Windows PowerShell 5.1 compatible.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Culture = [Globalization.CultureInfo]::InvariantCulture
$Domain = 'https://danielawele.link'
function Escape-Html([string]$Value) { return [Net.WebUtility]::HtmlEncode($Value) }
function Write-Utf8([string]$RelativePath, [string]$Content) {
    [IO.File]::WriteAllText((Join-Path $Root $RelativePath), $Content, $Utf8)
}
$ParsedPosts = ConvertFrom-Json -InputObject (Get-Content -Raw -Encoding UTF8 (Join-Path $Root 'articles.json'))
$Posts = @($ParsedPosts)
$Posts = @($Posts | Sort-Object -Property @{Expression={$_.date};Descending=$true}, @{Expression={$_.slug};Descending=$true})
$Seen = @{}
foreach ($Post in $Posts) {
    if ($Post.slug -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') { throw "Invalid article slug: $($Post.slug)" }
    if ($Seen.ContainsKey($Post.slug)) { throw "Duplicate article slug: $($Post.slug)" }
    $Seen[$Post.slug] = $true
    if (-not (Test-Path -LiteralPath (Join-Path $Root ($Post.slug + '/index.html')) -PathType Leaf)) { throw "Missing article page: $($Post.slug)" }
    if ([string]::IsNullOrWhiteSpace($Post.title) -or [string]::IsNullOrWhiteSpace($Post.category)) { throw "Missing title or category for $($Post.slug)" }
    [void][datetime]::ParseExact([string]$Post.date, 'yyyy-MM-dd', $Culture)
}
function Get-Card($Post) {
    $Slug = Escape-Html $Post.slug; $Title = Escape-Html $Post.title
    $Summary = Escape-Html $Post.summary; $Category = Escape-Html $Post.category
    $Date = Escape-Html $Post.date; $DateDisplay = Escape-Html $Post.dateDisplay
    if ($Post.cover) {
        $Src = if ($Post.thumbnail) { Escape-Html $Post.thumbnail } else { Escape-Html $Post.cover }
        $Image = "<img src=`"$Src`" alt=`"`" loading=`"lazy`" decoding=`"async`">"
    } else { $Image = '<span class="no-cover" aria-hidden="true">DevDan.</span>' }
    return @"
<article class="post-card" data-category="$Category"><a class="card-image" href="/$Slug/" tabindex="-1" aria-hidden="true">$Image</a><div class="card-content"><div class="card-meta"><span class="tag">$Category</span><time datetime="$Date">$DateDisplay</time></div><h2><a href="/$Slug/">$Title</a></h2><p>$Summary</p><a class="read-link" href="/$Slug/">Read article &#8594;</a></div></article>
"@
}
function Set-Listing([string]$RelativePath, [object[]]$Entries) {
    $Path = Join-Path $Root $RelativePath
    $Content = [IO.File]::ReadAllText($Path)
    $StartMark = '<!-- POSTS START -->'; $EndMark = '<!-- POSTS END -->'
    $Start = $Content.IndexOf($StartMark); $End = $Content.IndexOf($EndMark)
    if ($Start -lt 0 -or $End -lt $Start) { throw "Article listing markers missing from $RelativePath" }
    $Cards = @($Entries | ForEach-Object { Get-Card $_ }) -join "`n"
    $NewContent = $Content.Substring(0,$Start) + $StartMark + "`n" + $Cards + "`n" + $Content.Substring($End)
    Write-Utf8 $RelativePath $NewContent
}
Set-Listing 'index.html' @($Posts | Select-Object -First 3)
Set-Listing 'blog/index.html' $Posts
Set-Listing 'category/ccna-preparation/index.html' @($Posts | Where-Object { $_.category -eq 'CCNA Prep' })
Set-Listing 'category/beginning-in-networking/index.html' @($Posts | Where-Object { $_.category -eq 'Beginning in Networking' })
Set-Listing 'category/study-materials-for-cisco-certified-network-administrator/index.html' @($Posts | Where-Object { $_.category -eq 'CCNA Prep' })
# Use the original URL of each article in the sitemap and feed.
$Paths = @('/', '/about/', '/blog/', '/category/ccna-preparation/', '/category/beginning-in-networking/', '/category/study-materials-for-cisco-certified-network-administrator/')
$SitemapRows = @($Paths | ForEach-Object { '<url><loc>' + $Domain + $_ + '</loc></url>' })
$RssRows = @()
foreach ($Post in $Posts) {
    $Url = $Domain + '/' + $Post.slug + '/'
    $Date = [datetime]::ParseExact([string]$Post.date, 'yyyy-MM-dd', $Culture)
    $RssDate = $Date.ToString("ddd, dd MMM yyyy 00:00:00 'GMT'", $Culture)
    $SitemapRows += '<url><loc>' + $Url + '</loc><lastmod>' + $Date.ToString('yyyy-MM-dd',$Culture) + '</lastmod></url>'
    $RssRows += '<item><title>' + (Escape-Html $Post.title) + '</title><link>' + $Url + '</link><guid>' + $Url + '</guid><pubDate>' + $RssDate + '</pubDate><description>' + (Escape-Html $Post.summary) + '</description></item>'
}
$Sitemap = '<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' + "`n" + ($SitemapRows -join "`n") + "`n</urlset>`n"
$Rss = '<?xml version="1.0" encoding="UTF-8"?>' + "`n" + '<rss version="2.0"><channel><title>DevDan</title><link>' + $Domain + '/</link><description>Technical notes on networking and infrastructure.</description><language>en</language>' + "`n" + ($RssRows -join "`n") + "`n</channel></rss>`n"
Write-Utf8 'sitemap.xml' $Sitemap
Write-Utf8 'wp-sitemap.xml' $Sitemap
Write-Utf8 'feed.xml' $Rss
Write-Utf8 'feed/index.html' $Rss
Write-Host "Updated article listings, sitemap and feed ($($Posts.Count) articles)." -ForegroundColor Green
