[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

$modules = @(
    'src\Core\ConfigService.psm1',
    'src\Core\Logging.psm1',
    'src\Core\ProjectDiscovery.psm1',
    'src\Core\PBIRReader.psm1',
    'src\Core\BackupService.psm1',
    'src\Core\PBIRWriter.psm1',
    'src\Core\UndoService.psm1',
    'src\Services\ServiceRegistry.psm1',
    'src\Services\Alignment\Core\AlignmentAnalyzer.psm1',
    'src\Services\Alignment\Core\AlignmentLayoutEngine.psm1',
    'src\Services\Alignment\Core\AlignmentValidator.psm1',
    'src\Services\Alignment\Core\OverlapResolver.psm1',
    'src\Services\Alignment\AlignmentService.psm1',
    'src\Services\Analyse\Core\SemanticModelDiscovery.psm1',
    'src\Services\Analyse\Core\TmdlReader.psm1',
    'src\Services\Analyse\Core\SourceInspector.psm1',
    'src\Services\Analyse\Core\MarkdownWriter.psm1',
    'src\Services\Analyse\AnalyseService.psm1',
    'src\Services\Theme\ThemeService.psm1',
    'src\Services\Theme\ThemeView.psm1',
    'src\UI\PreviewCanvas.psm1',
    'src\UI\MainForm.psm1',
    'src\Services\Analyse\AnalyseView.psm1'
)

foreach ($module in $modules) {
    Import-Module (Join-Path $root $module) -Force -ErrorAction Stop
}

# Keep Show-PBIAutomateMainForm in its normal modal lifetime. Its WinForms event
# handlers intentionally reference function-local scriptblocks such as
# $loadProject. Returning the form with -BuildOnly and showing it later would
# end that scope and break PBIP/Refresh events.
#
# Analyse is attached after the main form enters its message loop, while the
# Show-PBIAutomateMainForm function is still alive. This preserves the proven
# Alignment/PBIP lifecycle and lets Analyse extend the same software shell.
$serviceAttachFinished = $false
$attachTimer = New-Object System.Windows.Forms.Timer
$attachTimer.Interval = 50

$attachTimer.Add_Tick({
    if ($serviceAttachFinished) { return }

    $mainForm = $null
    foreach ($openForm in [System.Windows.Forms.Application]::OpenForms) {
        if ([string]$openForm.Name -eq 'PBIAutomateMainForm') {
            $mainForm = $openForm
            break
        }
    }

    if ($null -eq $mainForm) { return }

    $serviceAttachFinished = $true
    $attachTimer.Stop()
    foreach ($service in @(
        [pscustomobject]@{ Name = 'Analyse'; Attach = { Add-PbiAnalyseUi -Form $mainForm -RootPath $root | Out-Null }.GetNewClosure() },
        [pscustomobject]@{ Name = 'Theme Creation'; Attach = { Add-PbiThemeUi -Form $mainForm | Out-Null }.GetNewClosure() }
    )) {
        try { & $service.Attach }
        catch {
            $message = $service.Name + ' could not load: ' + $_.Exception.Message
            $detail = [string]$_.ScriptStackTrace
            $console = @($mainForm.Controls.Find('ProcessingConsole',$true) | Select-Object -First 1)
            if ($console.Count -gt 0) { $console[0].AppendText(('> ' + $message + [Environment]::NewLine + $detail + [Environment]::NewLine)) }
            [void][System.Windows.Forms.MessageBox]::Show(
                $mainForm,$message,'PBI Automate',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
    }
}.GetNewClosure())

$attachTimer.Start()
try {
    Show-PBIAutomateMainForm -RootPath $root
}
finally {
    $attachTimer.Stop()
    $attachTimer.Dispose()
}
