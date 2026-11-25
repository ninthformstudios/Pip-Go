param([Parameter(Mandatory)][string]$Zip)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path $Zip))
$base = 'pipboy-pi-main/images/svgs/vaultboy_body/'
function readEntry($name) {
    $reader = [IO.StreamReader]::new($archive.GetEntry($base + $name).Open())
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}
function paths($xml) {
    # Import only the vector outlines. Ignore scripts, links and external resources.
    ($xml.svg.g.path | ForEach-Object {
        if ($_.d -notmatch '^[MmLlQqTtCcSsHhVvAaZz0-9.,+ eE\s-]+$') { throw "Invalid outline" }
        "<path fill='white' fill-rule='evenodd' d='$($_.d)'/>"
    }) -join ''
}
try {
    $offsets = (readEntry 'legs1/positions.ini').Trim().Split(';')
    $head = paths ([xml](readEntry 'heads/normal.svg'))
    $index = 0
    foreach ($n in 1,3,4,5,6,7,8,9) {
        $body = paths ([xml](readEntry "legs1/$n.svg"))
        $dx,$dy = $offsets[$index].Split(',') | ForEach-Object { [double]$_ }
        $hx = 52 + $dx * 180
        $hy = 82 + $dy * 113
        $svg = "<svg xmlns='http://www.w3.org/2000/svg' width='160' height='248'><g transform='translate(71 117)'>$body</g><g transform='translate($hx $hy)'>$head</g></svg>"
        $web = Join-Path $root "Prototype/reference/walk/$index.png"
        $set = Join-Path $root "Apps/PipGoWatch/Assets.xcassets/Walk$index.imageset"
        [IO.Directory]::CreateDirectory((Split-Path $web)) | Out-Null
        [IO.Directory]::CreateDirectory($set) | Out-Null
        $svg | node -e "let s='';process.stdin.on('data',x=>s+=x);process.stdin.on('end',async()=>{await require('sharp')(Buffer.from(s.trim())).png().toFile(process.argv[1])})" $web
        if ($LASTEXITCODE) { throw 'SVG rasterization failed (requires sharp)' }
        Copy-Item -LiteralPath $web -Destination (Join-Path $set "$index.png")
        [IO.File]::WriteAllText((Join-Path $set 'Contents.json'),"{`"images`":[{`"filename`":`"$index.png`",`"idiom`":`"universal`"}],`"info`":{`"author`":`"xcode`",`"version`":1}}")
        $index++
    }
} finally { $archive.Dispose() }
