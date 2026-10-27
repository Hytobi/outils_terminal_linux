
# gitctx : bascule d'identité git (script bash partagé avec Git Bash)
function gitctx {
    $gitHome = if ($env:HOME) { $env:HOME } else { $HOME }
    & 'C:\Program Files\Git\bin\bash.exe' (Join-Path $gitHome '.gitctx/gitctx').Replace('\', '/') @args
}
