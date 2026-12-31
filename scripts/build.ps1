param(
  [ValidateSet('debug','release')][string]$Mode='debug',
  [string]$Studio='C:\Program Files\Huawei\DevEco Studio',
  [switch]$Clean
)
$ErrorActionPreference='Stop'
$oldPath=$env:Path
$oldJava=$env:JAVA_HOME
$oldSdk=$env:DEVECO_SDK_HOME
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
  $env:JAVA_HOME=Join-Path $Studio 'jbr'
  $env:DEVECO_SDK_HOME=Join-Path $Studio 'sdk'
  $env:Path="$Studio\tools\node;$env:JAVA_HOME\bin;$Studio\tools\ohpm\bin;$oldPath"
  $hvigor=Join-Path $Studio 'tools\hvigor\bin\hvigorw.bat'
  if (!(Test-Path -LiteralPath $hvigor -PathType Leaf)) {
    throw "DevEco Studio's Hvigor was not found at '$hvigor'. Pass -Studio with the actual installation directory."
  }
  New-Item -ItemType Directory -Force -Path 'dist' | Out-Null
  $log=Join-Path (Get-Location) "dist\build-$Mode.log"
  Set-Content -LiteralPath $log -Value "MangaShelf build started $(Get-Date -Format o)"
  function Invoke-MangaShelfHvigor {
    param([string[]]$Arguments)
    $line='"' + $hvigor + '" ' + ($Arguments -join ' ')
    Write-Host $line
    Add-Content -LiteralPath $log -Value $line
    & $hvigor @Arguments 2>&1 | ForEach-Object {
      $line=([string]$_) -replace '\x1b\[[0-9;]*[A-Za-z]', ''
      Add-Content -LiteralPath $log -Value $line
      Write-Host $line
    }
    $code=$LASTEXITCODE
    Add-Content -LiteralPath $log -Value "Exit code: $code"
    if ($code -ne 0) { throw "Hvigor failed ($code). See $log" }
  }
  if ($Clean) {
    Invoke-MangaShelfHvigor -Arguments @('clean','--no-daemon')
  }
  Invoke-MangaShelfHvigor -Arguments @('--mode','module','-p','module=entry@default','-p','product=default','-p',"buildMode=$Mode",'assembleHap','--no-daemon')
  $out='entry\build\default\outputs\default'
  $hap=Get-ChildItem -LiteralPath $out -Filter 'entry-default-*.hap' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (!$hap) { throw 'HAP missing' }
  # Inspect the actual package, including incremental mode switches, before exporting.
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip=[System.IO.Compression.ZipFile]::OpenRead($hap.FullName)
  try {
    function Read-HapEntry([string]$name) {
      $reader=[IO.StreamReader]::new($zip.GetEntry($name).Open(), [Text.Encoding]::UTF8)
      try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    }
    $manifest=Read-HapEntry 'module.json' | ConvertFrom-Json
    if ($manifest.app.buildMode -ne $Mode) { throw "HAP build mode mismatch: expected $Mode" }
    $abc=Read-HapEntry 'ets/modules.abc'
    foreach ($marker in @('debugProxy','127.0.0.1','applyProxyOverride','removeProxyOverride','insertProxyRule')) {
      if ($abc.Contains($marker) -ne ($Mode -eq 'debug')) {
        throw "Unexpected network policy in $Mode HAP: $marker"
      }
    }
    Write-Host "Verified $Mode HAP network policy."
  } finally { $zip.Dispose() }
  $kind=if ($hap.Name.EndsWith('-signed.hap')) { 'signed' } else { 'unsigned' }
  Copy-Item -LiteralPath $hap.FullName -Destination "dist\MangaShelf-$Mode-$kind.hap" -Force
  Copy-Item -LiteralPath $hap.FullName -Destination "dist\MangaTide-$Mode-$kind.hap" -Force
  Get-FileHash -LiteralPath "dist\MangaTide-$Mode-$kind.hap" | Format-List Path,Hash | Out-String | Tee-Object -FilePath $log -Append
} finally {
  Pop-Location
  $env:Path=$oldPath
  $env:JAVA_HOME=$oldJava
  $env:DEVECO_SDK_HOME=$oldSdk
}
