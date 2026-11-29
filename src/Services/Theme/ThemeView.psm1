Set-StrictMode -Version 2.0
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Find-PbiThemeControl {
    param($Parent,[string]$Name)
    foreach ($control in $Parent.Controls) {
        if ($control.Name -eq $Name) { return $control }
        $found = Find-PbiThemeControl $control $Name
        if ($null -ne $found) { return $found }
    }
    return $null
}

function Add-PbiThemeUi {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][System.Windows.Forms.Form]$Form)
    $optionsHost = Find-PbiThemeControl $Form 'ServiceOptionsHost'
    $contentHost = Find-PbiThemeControl $Form 'ServiceContentHost'
    $themeButton = Find-PbiThemeControl $Form 'Service_theme'
    if ($null -eq $optionsHost -or $null -eq $contentHost -or $null -eq $themeButton) { throw 'Theme Creation cannot attach to the application.' }

    $options = New-Object System.Windows.Forms.FlowLayoutPanel
    $options.Name = 'ThemeOptionsPanel'
    $options.Dock = 'Fill'
    $options.AutoScroll = $true
    $options.Visible = $false
    $optionsHost.Controls.Add($options)
    $title = New-Object System.Windows.Forms.Label
    $title.Text = 'Theme Creation'
    $title.Font = New-Object System.Drawing.Font('Segoe UI',13,[System.Drawing.FontStyle]::Bold)
    $title.AutoSize = $true
    $title.Margin = New-Object System.Windows.Forms.Padding(0,7,22,0)
    $options.Controls.Add($title)
    $nameLabel = New-Object System.Windows.Forms.Label
    $nameLabel.Text = 'Theme name'
    $nameLabel.AutoSize = $true
    $nameLabel.Margin = New-Object System.Windows.Forms.Padding(0,11,4,0)
    $options.Controls.Add($nameLabel)
    $nameBox = New-Object System.Windows.Forms.TextBox
    $nameBox.Name = 'ThemeName'
    $nameBox.Text = 'My Power BI Theme'
    $nameBox.Width = 190
    $nameBox.Margin = New-Object System.Windows.Forms.Padding(0,7,12,0)
    $options.Controls.Add($nameBox)
    $shadesButton = New-Object System.Windows.Forms.Button
    $shadesButton.Name = 'ThemeGenerateShades'
    $shadesButton.Text = 'Generate shades from Color 1'
    $shadesButton.AutoSize = $true
    $shadesButton.Height = 34
    $options.Controls.Add($shadesButton)
    $exportButton = New-Object System.Windows.Forms.Button
    $exportButton.Name = 'ThemeExport'
    $exportButton.Text = 'Export theme JSON...'
    $exportButton.AutoSize = $true
    $exportButton.Height = 34
    $exportButton.BackColor = [System.Drawing.Color]::FromArgb(51,65,85)
    $exportButton.ForeColor = [System.Drawing.Color]::White
    $options.Controls.Add($exportButton)

    $content = New-Object System.Windows.Forms.Panel
    $content.Name = 'ThemeContent'
    $content.Dock = 'Fill'
    $content.AutoScroll = $true
    $content.BackColor = [System.Drawing.Color]::White
    $content.Visible = $false
    $contentHost.Controls.Add($content)
    $flow = New-Object System.Windows.Forms.FlowLayoutPanel
    $flow.Dock = 'Top'
    $flow.AutoSize = $true
    $flow.FlowDirection = 'TopDown'
    $flow.WrapContents = $false
    $flow.Padding = New-Object System.Windows.Forms.Padding(18,10,18,18)
    $content.Controls.Add($flow)

    $intro = New-Object System.Windows.Forms.Label
    $intro.AutoSize = $true
    $intro.MaximumSize = New-Object System.Drawing.Size(880,0)
    $intro.Text = 'Choose each color below. Data colors are used in palette order; named colors control report defaults and status/gradient colors.'
    $flow.Controls.Add($intro)
    $colorRows = New-Object System.Windows.Forms.FlowLayoutPanel
    $colorRows.AutoSize = $true
    $colorRows.FlowDirection = 'TopDown'
    $colorRows.WrapContents = $false
    $colorRows.Margin = New-Object System.Windows.Forms.Padding(0,12,0,4)
    $flow.Controls.Add($colorRows)
    $palette = @('#118DFF','#12239E','#E66C37','#6B007B','#E044A7','#744EC2','#D9B300','#D64550')
    $definitions = @(
        @('background','Background','#FFFFFF'), @('foreground','Text / foreground','#252423'),
        @('tableAccent','Table accent','#118DFF'), @('good','Good / positive','#1AAB40'),
        @('neutral','Neutral','#D9B300'), @('bad','Bad / negative','#D64550'),
        @('minimum','Gradient minimum','#DEEFFF'), @('center','Gradient center','#D9B300'),
        @('maximum','Gradient maximum','#118DFF'), @('null','Gradient blank','#AAAAAA')
    )
    $state = [pscustomobject]@{ Palette = @($palette); Colors = [ordered]@{}; Buttons = @{} }
    $makeRow = {
        param([string]$Key,[string]$Caption,[string]$Value)
        $row = New-Object System.Windows.Forms.FlowLayoutPanel
        $row.AutoSize = $true
        $row.WrapContents = $false
        $row.Margin = New-Object System.Windows.Forms.Padding(0,1,0,1)
        $label = New-Object System.Windows.Forms.Label
        $label.Name = 'ThemeLabel_' + $Key
        $label.Text = $Caption
        $label.Width = 180
        $label.Height = 28
        $label.TextAlign = 'MiddleLeft'
        $row.Controls.Add($label)
        $button = New-Object System.Windows.Forms.Button
        $button.Name = 'ThemeColor_' + $Key
        $button.Tag = $Key
        $button.Width = 135
        $button.Height = 28
        $button.Text = $Value
        $button.BackColor = [System.Drawing.ColorTranslator]::FromHtml($Value)
        $button.ForeColor = if ($button.BackColor.GetBrightness() -lt 0.52) { [System.Drawing.Color]::White } else { [System.Drawing.Color]::Black }
        $button.UseVisualStyleBackColor = $false
        $row.Controls.Add($button)
        $state.Buttons[$Key] = $button
        $colorRows.Controls.Add($row)
        $button.Add_Click({
            param($sender,$eventArgs)
            $dialog = New-Object System.Windows.Forms.ColorDialog
            try {
                $dialog.FullOpen = $true
                $dialog.Color = $sender.BackColor
                if ($dialog.ShowDialog($Form) -eq [System.Windows.Forms.DialogResult]::OK) {
                    $hex = '#{0:X2}{1:X2}{2:X2}' -f $dialog.Color.R,$dialog.Color.G,$dialog.Color.B
                    $key = [string]$sender.Tag
                    if ($key -match '^data(\d+)$') { $state.Palette[[int]$Matches[1]] = $hex } else { $state.Colors[$key] = $hex }
                    $sender.Text = $hex
                    $sender.BackColor = $dialog.Color
                    $sender.ForeColor = if ($dialog.Color.GetBrightness() -lt 0.52) { [System.Drawing.Color]::White } else { [System.Drawing.Color]::Black }
                }
            } finally { $dialog.Dispose() }
        }.GetNewClosure())
    }.GetNewClosure()
    for ($i=0; $i -lt $palette.Count; $i++) { & $makeRow ('data' + $i) ('Data color ' + ($i+1)) $palette[$i] }
    foreach ($def in $definitions) { $state.Colors[$def[0]] = $def[2]; & $makeRow $def[0] $def[1] $def[2] }
    $note = New-Object System.Windows.Forms.Label
    $note.AutoSize = $true
    $note.MaximumSize = New-Object System.Drawing.Size(880,0)
    $note.Margin = New-Object System.Windows.Forms.Padding(0,12,0,0)
    $note.Text = 'Import in Power BI: View > Themes > Browse for themes. Category and rank-based colors require conditional formatting in Power BI. Existing custom visual colors can override theme defaults.'
    $flow.Controls.Add($note)

    $shadesButton.Add_Click({
        $shades = @(Get-PbiThemeShades -BaseColor $state.Palette[0] -Count $state.Palette.Count)
        for ($i=0; $i -lt $shades.Count; $i++) {
            $state.Palette[$i] = $shades[$i]
            $button = $state.Buttons['data' + $i]
            $button.Text = $shades[$i]
            $button.BackColor = [System.Drawing.ColorTranslator]::FromHtml($shades[$i])
            $button.ForeColor = if ($button.BackColor.GetBrightness() -lt 0.52) { [System.Drawing.Color]::White } else { [System.Drawing.Color]::Black }
        }
    }.GetNewClosure())
    $exportButton.Add_Click({
        $dialog = $null
        try {
            $json = New-PbiThemeJson -Name $nameBox.Text -DataColors $state.Palette -Colors $state.Colors
            $dialog = New-Object System.Windows.Forms.SaveFileDialog
            $dialog.Filter = 'Power BI theme (*.json)|*.json'
            $dialog.DefaultExt = 'json'
            $dialog.AddExtension = $true
            $dialog.OverwritePrompt = $true
            $dialog.FileName = 'PowerBI-Theme.json'
            if ($dialog.ShowDialog($Form) -eq [System.Windows.Forms.DialogResult]::OK) {
                Export-PbiTheme -Path $dialog.FileName -Json $json
                [void][System.Windows.Forms.MessageBox]::Show($Form,'Theme exported. In Power BI, select View > Themes > Browse for themes.','Theme Creation',[System.Windows.Forms.MessageBoxButtons]::OK,[System.Windows.Forms.MessageBoxIcon]::Information)
            }
        } catch { [void][System.Windows.Forms.MessageBox]::Show($Form,$_.Exception.Message,'Theme Creation',[System.Windows.Forms.MessageBoxButtons]::OK,[System.Windows.Forms.MessageBoxIcon]::Error) }
        finally { if ($null -ne $dialog) { $dialog.Dispose() } }
    }.GetNewClosure())
    foreach ($id in @('alignment','analyse','formatting','visual-copy-paste')) {
        $button = Find-PbiThemeControl $Form ('Service_' + $id)
        if ($null -ne $button) { $button.Add_Click({ $options.Visible = $false; $content.Visible = $false }.GetNewClosure()) }
    }
    $otherPanels = @()
    foreach ($name in @('AlignmentOptionsPanel','AlignmentPreviewArea','ComingSoonOptionsPanel','ComingSoonContent','AnalyseOptionsPanel','AnalyseContent')) {
        $panel = Find-PbiThemeControl $Form $name
        if ($null -ne $panel) { $otherPanels += $panel }
    }
    $themeButton.Add_Click({
        foreach ($panel in $otherPanels) { $panel.Visible = $false }
        $options.Visible = $true
        $content.Visible = $true
        $options.BringToFront()
        $content.BringToFront()
    }.GetNewClosure())
    return $content
}
Export-ModuleMember -Function Add-PbiThemeUi
