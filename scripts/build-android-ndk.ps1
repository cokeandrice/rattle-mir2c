param(
    [Parameter(Mandatory = $true)]
    [string[]]$Sources,

    [Parameter(Mandatory = $true)]
    [string]$IncludeDir,

    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')]
    [string]$ModuleName = "rattle_kernel",
    [string]$OutDir = "build\android-jniLibs",
    [string]$NdkPath = $env:ANDROID_NDK_HOME,
    [int]$ApiLevel = 24,
    [ValidateSet("arm64-v8a", "x86_64")]
    [string[]]$Abis = @("arm64-v8a", "x86_64")
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($NdkPath)) {
    $candidates = @(
        "C:\Program Files (x86)\Android\AndroidNDK",
        "$env:LOCALAPPDATA\Android\Sdk\ndk"
    )
    foreach ($root in $candidates) {
        if (Test-Path $root) {
            $latest = Get-ChildItem $root -Directory | Sort-Object Name -Descending | Select-Object -First 1
            if ($latest) {
                $NdkPath = $latest.FullName
                break
            }
        }
    }
}

if ([string]::IsNullOrWhiteSpace($NdkPath) -or -not (Test-Path $NdkPath)) {
    throw "Android NDK not found. Pass -NdkPath or set ANDROID_NDK_HOME."
}

$clangBin = Join-Path $NdkPath "toolchains\llvm\prebuilt\windows-x86_64\bin"
if (-not (Test-Path $clangBin)) {
    throw "NDK LLVM toolchain not found at: $clangBin"
}

$abiTargets = @{
    "arm64-v8a" = "aarch64-linux-android$ApiLevel"
    "x86_64"    = "x86_64-linux-android$ApiLevel"
}

$compiler = Join-Path $clangBin "clang.exe"
$readelf = Join-Path $clangBin "llvm-readelf.exe"
foreach ($abi in $Abis) {
    $abiOut = Join-Path $OutDir $abi
    New-Item -ItemType Directory -Force -Path $abiOut | Out-Null
    $outLib = Join-Path $abiOut "lib$ModuleName.so"

    Write-Host "Building $outLib ($abi)..."
    & $compiler "--target=$($abiTargets[$abi])" -std=c11 -O2 -Wall -Wextra -Werror -fPIC -shared `
        "-Wl,-z,max-page-size=16384" "-Wl,-z,common-page-size=16384" "-Wl,--no-undefined" "-Wl,-soname,lib$ModuleName.so" `
        @Sources -I $IncludeDir -o $outLib
    if ($LASTEXITCODE -ne 0) {
        throw "NDK clang failed for ABI $abi (exit $LASTEXITCODE)"
    }
    $dynamic = & $readelf -dW $outLib
    if ($LASTEXITCODE -ne 0 -or -not ($dynamic -match "\(SONAME\).*\[lib$ModuleName\.so\]")) {
        throw "Expected SONAME lib$ModuleName.so in $outLib"
    }
    $segments = @(& $readelf -lW $outLib | Where-Object { $_ -match '^\s*LOAD\s' })
    if ($LASTEXITCODE -ne 0 -or $segments.Count -eq 0) {
        throw "Cannot inspect ELF segments in $outLib"
    }
    foreach ($segment in $segments) {
        $align = ($segment.Trim() -split '\s+')[-1]
        if ([Convert]::ToUInt64($align, 16) -lt 16384) {
            throw "ELF segment alignment below 16 KiB in $outLib"
        }
    }
}

Get-ChildItem $OutDir -Recurse -File | Select-Object FullName, Length
