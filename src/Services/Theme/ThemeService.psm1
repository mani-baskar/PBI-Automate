Set-StrictMode -Version 2.0

function ConvertTo-PbiThemeColor {
    param([Parameter(Mandatory=$true)][string]$Color)
    if ($Color -notmatch '^#[0-9a-fA-F]{6}$') { throw "Invalid color '$Color'. Use #RRGGBB." }
    return $Color.ToUpperInvariant()
}

function Get-PbiThemeShades {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][string]$BaseColor,[ValidateRange(2,16)][int]$Count = 8)
    $hex = ConvertTo-PbiThemeColor $BaseColor
    $rgb = @(1,3,5 | ForEach-Object { [Convert]::ToInt32($hex.Substring($_,2),16) })
    for ($i = 0; $i -lt $Count; $i++) {
        $amount = 0.75 * $i / ($Count - 1)
        $r = [int][Math]::Round($rgb[0] + (255 - $rgb[0]) * $amount)
        $g = [int][Math]::Round($rgb[1] + (255 - $rgb[1]) * $amount)
        $b = [int][Math]::Round($rgb[2] + (255 - $rgb[2]) * $amount)
        '#{0:X2}{1:X2}{2:X2}' -f $r,$g,$b
    }
}

function New-PbiThemeJson {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][string]$Name,[Parameter(Mandatory=$true)][string[]]$DataColors,
        [Parameter(Mandatory=$true)][System.Collections.IDictionary]$Colors)
    if ([string]::IsNullOrWhiteSpace($Name)) { throw 'Enter a theme name.' }
    if ($DataColors.Count -lt 1) { throw 'At least one data color is required.' }
    $theme = [ordered]@{ name = $Name.Trim(); dataColors = @($DataColors | ForEach-Object { ConvertTo-PbiThemeColor $_ }) }
    foreach ($key in @('background','foreground','tableAccent','good','neutral','bad','minimum','center','maximum','null')) {
        if (-not $Colors.Contains($key)) { throw "Missing theme color: $key." }
        $theme[$key] = ConvertTo-PbiThemeColor ([string]$Colors[$key])
    }
    return ($theme | ConvertTo-Json -Depth 10)
}

function Export-PbiTheme {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][string]$Path,[Parameter(Mandatory=$true)][string]$Json)
    $parsed = $Json | ConvertFrom-Json -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace([string]$parsed.name) -or @($parsed.dataColors).Count -eq 0) { throw 'Theme JSON is incomplete.' }
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    if ([System.IO.Path]::GetExtension($fullPath) -ine '.json') { throw 'Choose a .json file.' }
    $parent = [System.IO.Path]::GetDirectoryName($fullPath)
    if (-not [System.IO.Directory]::Exists($parent)) { throw 'The selected folder does not exist.' }
    $temp = Join-Path $parent ('.pbiautomate-theme-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [System.IO.File]::WriteAllText($temp,$Json,(New-Object System.Text.UTF8Encoding($false)))
        $check = [System.IO.File]::ReadAllText($temp) | ConvertFrom-Json -ErrorAction Stop
        if ([string]$check.name -cne [string]$parsed.name -or @($check.dataColors).Count -ne @($parsed.dataColors).Count) { throw 'Theme verification failed.' }
        if ([System.IO.File]::Exists($fullPath)) { [System.IO.File]::Replace($temp,$fullPath,$null) }
        else { [System.IO.File]::Move($temp,$fullPath) }
    }
    finally { if ([System.IO.File]::Exists($temp)) { [System.IO.File]::Delete($temp) } }
}

Export-ModuleMember -Function ConvertTo-PbiThemeColor,Get-PbiThemeShades,New-PbiThemeJson,Export-PbiTheme
