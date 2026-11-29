[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Import-Module (Join-Path $root 'src\Services\Theme\ThemeService.psm1') -Force
Import-Module (Join-Path $root 'src\Services\Theme\ThemeView.psm1') -Force
$temp = Join-Path $env:TEMP ('PBI-Theme-Test-' + [Guid]::NewGuid().ToString('N'))
function Assert-Theme([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message }; Write-Host ('PASS ' + $Message) }
try {
    $form = New-Object System.Windows.Forms.Form
    try {
        foreach ($name in @('ServiceOptionsHost','ServiceContentHost')) {
            $hostPanel = New-Object System.Windows.Forms.Panel
            $hostPanel.Name = $name
            $form.Controls.Add($hostPanel)
        }
        $navButton = New-Object System.Windows.Forms.Button
        $navButton.Name = 'Service_theme'
        $form.Controls.Add($navButton)
        Add-PbiThemeUi -Form $form | Out-Null
        Assert-Theme ($form.Controls.Find('ThemeOptionsPanel',$true).Count -eq 1 -and
            $form.Controls.Find('ThemeContent',$true).Count -eq 1) 'Theme editor attaches to the desktop shell'
        Assert-Theme ($form.Controls.Find('ThemeColor_data0',$true).Count -eq 1 -and
            $form.Controls.Find('ThemeExport',$true).Count -eq 1) 'Color picker and export controls are built'
        Assert-Theme ($form.Controls.Find('ThemeLabel_data0',$true)[0].Text -eq 'Data color 1') 'Color row caption is retained'
    }
    finally { $form.Dispose() }
    [void][System.IO.Directory]::CreateDirectory($temp)
    $colors = [ordered]@{ background='#FFFFFF'; foreground='#111111'; tableAccent='#123456'; good='#00AA00'; neutral='#AAAA00'; bad='#AA0000'; minimum='#EEEEEE'; center='#999999'; maximum='#222222'; null='#CCCCCC' }
    $shades = @(Get-PbiThemeShades -BaseColor '#123456' -Count 8)
    Assert-Theme ($shades.Count -eq 8 -and $shades[0] -eq '#123456' -and $shades[7] -eq '#C4CCD5') 'Shades preserve base and lighten toward white'
    $json = New-PbiThemeJson -Name 'Test "Theme"' -DataColors $shades -Colors $colors
    $parsed = $json | ConvertFrom-Json
    Assert-Theme ($parsed.name -eq 'Test "Theme"' -and $parsed.dataColors.Count -eq 8 -and $parsed.good -eq '#00AA00') 'Theme JSON preserves name and selected colors'
    $path = Join-Path $temp 'theme.json'
    Export-PbiTheme -Path $path -Json $json
    $saved = [System.IO.File]::ReadAllText($path) | ConvertFrom-Json
    Assert-Theme ($saved.name -eq $parsed.name -and $saved.dataColors[0] -eq '#123456') 'Export can be re-read as JSON'
    $replacement = New-PbiThemeJson -Name 'Revised' -DataColors $shades -Colors $colors
    Export-PbiTheme -Path $path -Json $replacement
    Assert-Theme (([System.IO.File]::ReadAllText($path) | ConvertFrom-Json).name -eq 'Revised') 'Existing export is replaced'
    Assert-Theme (@(Get-ChildItem -LiteralPath $temp -Filter '*.tmp' -Force).Count -eq 0) 'No temporary files remain'
    $rejected = $false
    try { [void](New-PbiThemeJson -Name 'Invalid' -DataColors @('oops') -Colors $colors) } catch { $rejected = $true }
    Assert-Theme $rejected 'Invalid color is rejected'
} finally {
    if ([System.IO.Directory]::Exists($temp)) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
