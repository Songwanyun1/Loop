param([Parameter(Mandatory = $true)][string]$GodotPath)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$cases = @(
    @{Name='PlayerSmoke'; Args=@()},
    @{Name='WorldSmoke'; Args=@()},
    @{Name='InteractionSmoke'; Args=@()},
    @{Name='ItemsSmoke'; Args=@()},
    @{Name='ItemsCompleteSmoke'; Args=@()},
    @{Name='CraftingSmoke'; Args=@()},
    @{Name='LoopSmoke'; Args=@()},
    @{Name='LoopSmoke'; Args=@('--restart-read')},
    @{Name='FlashlightViewSmoke'; Args=@()},
    @{Name='LayoutSmoke'; Args=@()},
    @{Name='MonsterSmoke'; Args=@()},
    @{Name='MonsterSmoke'; Args=@('--restart-read')},
    @{Name='MonsterTraversalSmoke'; Args=@()},
    @{Name='LayoutMainlineSmoke'; Args=@('--with-monster')},
    @{Name='PresentationSmoke'; Args=@()},
    @{Name='PresentationSmoke'; Args=@('--verify-settings')},
    @{Name='RoomPreviewSmoke'; Args=@('--preview-room=room_405')},
    @{Name='LoopStartupSmoke'; Args=@('--write')},
    @{Name='LoopStartupSmoke'; Args=@()},
    @{Name='MainlineStartupSmoke'; Args=@('--write')},
    @{Name='MainlineStartupSmoke'; Args=@()},
    @{Name='MonsterStartupSmoke'; Args=@('--write')},
    @{Name='MonsterStartupSmoke'; Args=@()}
)
$index = 0
foreach ($case in $cases) {
    $index++
    $logPath = Join-Path $projectRoot ('.godot\check-{0}-{1}.log' -f $index, $case.Name)
    $taskArgs = @('--headless', '--path', ('"{0}"' -f $projectRoot), '--fixed-fps', '60', '--script', ('res://Debug/{0}.gd' -f $case.Name), '--log-file', ('"{0}"' -f $logPath))
    if ($case.Args.Count -gt 0) { $taskArgs += '--'; $taskArgs += $case.Args }
    $process = Start-Process -FilePath $enginePath -ArgumentList $taskArgs -WindowStyle Hidden -PassThru
    if (-not $process.WaitForExit(60000)) {
        Stop-Process -Id $process.Id
        throw "Timed out: $($case.Name); inspect $logPath"
    }
    $logText = Get-Content -LiteralPath $logPath -Raw -Encoding utf8
    if ($process.ExitCode -ne 0 -or $logText -match '(?m)^(SCRIPT ERROR|ERROR|FAIL:)') {
        throw "Failed: $($case.Name); inspect $logPath"
    }
    Write-Output ('PASS {0} {1}' -f $case.Name, ($case.Args -join ' '))
}
Write-Output 'All checks passed. Tests use their own save and settings files.'
