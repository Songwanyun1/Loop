param(
    [Parameter(Mandatory = $true)][string]$GodotPath
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$outputDir = Join-Path $projectRoot 'Builds\Windows-Preview'
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
Set-Content -LiteralPath (Join-Path $projectRoot 'Builds\.gdignore') -Value '' -Encoding ascii
$packPath = Join-Path $outputDir 'Loop.pck'
$logPath = Join-Path $outputDir 'export.log'
$taskArgs = @('--headless', '--path', ('"{0}"' -f $projectRoot), '--export-pack', '"Windows Desktop"', ('"{0}"' -f $packPath), '--log-file', ('"{0}"' -f $logPath))
$exportTask = Start-Process -FilePath $enginePath -ArgumentList $taskArgs -WindowStyle Hidden -Wait -PassThru
if ($exportTask.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $packPath)) {
    throw "Export failed; inspect $logPath"
}
$runtimeDir = Join-Path $outputDir 'Runtime'
New-Item -ItemType Directory -Path $runtimeDir -Force | Out-Null
Copy-Item -LiteralPath $enginePath -Destination (Join-Path $runtimeDir 'Godot.exe') -Force
$sharpDir = Join-Path (Split-Path -Parent $enginePath) 'GodotSharp'
if (Test-Path -LiteralPath $sharpDir) {
    Copy-Item -LiteralPath $sharpDir -Destination $runtimeDir -Recurse -Force
}
$launcher = @'
@echo off
cd /d "%~dp0"
start "" "%~dp0Runtime\Godot.exe" --main-pack "%~dp0Loop.pck"
'@
Set-Content -LiteralPath (Join-Path $outputDir 'Play.bat') -Value $launcher -Encoding ascii
$readme = @'
LOOP Windows 便携试玩包

双击 Play.bat。Runtime、GodotSharp与Loop.pck请保留在一起。
这是附带现有Godot运行时的试玩包，未使用Windows发布模板导出，体积较大。
不依赖源码目录。初次启动先选“开始新游戏”；已有存档可选“继续存档”。
Esc打开暂停菜单，可调三类音量，设置自动保存在用户数据目录。
后续编辑源工程后，需重新运行Tools/BuildWindowsPreview.ps1更新试玩包。
正式发行请安装与引擎匹配的Windows导出模板，使用Windows Desktop预设导出。
'@
Set-Content -LiteralPath (Join-Path $outputDir 'Readme.txt') -Value $readme -Encoding utf8
$noticeArgs = @('--headless', '--path', ('"{0}"' -f $projectRoot), '--script', 'res://Tools/WriteRuntimeNotices.gd', '--log-file', ('"{0}"' -f (Join-Path $outputDir 'notices.log')))
$noticeTask = Start-Process -FilePath $enginePath -ArgumentList $noticeArgs -WindowStyle Hidden -Wait -PassThru
if ($noticeTask.ExitCode -ne 0) { throw 'Could not write runtime license notices.' }
Write-Output $outputDir
