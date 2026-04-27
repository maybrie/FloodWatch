param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

$ErrorActionPreference = 'Stop'

Set-Location $ProjectRoot

$sourceIcon = Join-Path $ProjectRoot 'assets\icons\app_icon.png'
if (-not (Test-Path $sourceIcon)) {
    throw "Missing launcher icon source: $sourceIcon"
}

$androidSource = Join-Path $ProjectRoot '.android'
$iosSource = Join-Path $ProjectRoot '.ios'
$androidTemp = Join-Path $ProjectRoot 'android'
$iosTemp = Join-Path $ProjectRoot 'ios'

foreach ($path in @($androidTemp, $iosTemp)) {
    if (Test-Path $path) {
        Remove-Item $path -Recurse -Force
    }
}

try {
    New-Item -ItemType Directory -Force (Join-Path $androidTemp 'app\src') | Out-Null
    Copy-Item (Join-Path $androidSource 'app\src\main') (Join-Path $androidTemp 'app\src\main') -Recurse -Force

    New-Item -ItemType Directory -Force $iosTemp | Out-Null
    Copy-Item (Join-Path $iosSource 'Runner') (Join-Path $iosTemp 'Runner') -Recurse -Force
    Copy-Item (Join-Path $iosSource 'Runner.xcodeproj') (Join-Path $iosTemp 'Runner.xcodeproj') -Recurse -Force

    flutter pub get
    dart run flutter_launcher_icons

    Copy-Item (Join-Path $androidTemp 'app\src\main\res\*') (Join-Path $androidSource 'app\src\main\res') -Recurse -Force
    Copy-Item (Join-Path $iosTemp 'Runner\Assets.xcassets\AppIcon.appiconset\*') (Join-Path $iosSource 'Runner\Assets.xcassets\AppIcon.appiconset') -Recurse -Force

    $launchImageSet = Join-Path $iosSource 'Runner\Assets.xcassets\LaunchImage.imageset'
    Copy-Item $sourceIcon (Join-Path $launchImageSet 'LaunchImage.png') -Force
    Copy-Item $sourceIcon (Join-Path $launchImageSet 'LaunchImage@2x.png') -Force
    Copy-Item $sourceIcon (Join-Path $launchImageSet 'LaunchImage@3x.png') -Force
}
finally {
    foreach ($path in @($androidTemp, $iosTemp)) {
        if (Test-Path $path) {
            Remove-Item $path -Recurse -Force
        }
    }
}