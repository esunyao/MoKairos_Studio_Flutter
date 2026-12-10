[CmdletBinding()]
param(
    [ValidateSet('all', 'native', 'web')][string]$Mode = 'all',
    [string]$WebRoot = 'web'
)
$ErrorActionPreference = 'Stop'

# Run from the workspace root even when invoked by absolute path.
Push-Location (Join-Path $PSScriptRoot '..')
$previousFlags = $env:RUSTFLAGS
$previousEncodedFlags = $env:CARGO_ENCODED_RUSTFLAGS
$previousStrip = $env:CARGO_PROFILE_RELEASE_STRIP
try {
    if ($Mode -ne 'web') {
        & cargo build --locked -p mokairos-frb --lib
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
    if ($Mode -ne 'native') {
        & cargo metadata --locked --format-version 1 --filter-platform wasm32-unknown-unknown > $null
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        $crate = 'rust/crates/mokairos-frb'
        $output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($WebRoot)
        $pkg = Join-Path $output 'pkg'
        $env:CARGO_PROFILE_RELEASE_STRIP = 'none'
        $env:CARGO_ENCODED_RUSTFLAGS = $null
        $null = Get-Command wasm-pack -ErrorAction Stop
        $toolchains = & rustup toolchain list
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        if ($toolchains -match '^nightly-') {
            & flutter_rust_bridge_codegen build-web --release --rust-root $crate --output $output `
                '--wasm-pack-rustflags=-Ctarget-feature=-atomics' '--cargo-build-args=--locked'
        } else {
            # FRB 2.13.0 always adds -Z build-std. Stable uses its installed wasm std.
            $env:RUSTFLAGS = ''
            & wasm-pack build $crate --release --no-opt --target no-modules --no-typescript `
                --out-dir $pkg --out-name mokairos_frb -- --locked
        }
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        foreach ($name in 'mokairos_frb.js', 'mokairos_frb_bg.wasm') {
            if ((Get-Item -LiteralPath (Join-Path $pkg $name)).Length -eq 0) {
                throw "Empty Web artifact: $name"
            }
        }
    }
} finally {
    $env:CARGO_PROFILE_RELEASE_STRIP = $previousStrip
    $env:RUSTFLAGS = $previousFlags
    $env:CARGO_ENCODED_RUSTFLAGS = $previousEncodedFlags
    Pop-Location
}
