#region START ==========================================================================================================
# Starts the part that was asked for. Everything that is shown on the screen also goes into the log file.

if ($Part -eq 0) {
    Write-Head 'AzLocal-NextNode: the six parts'
    Write-Rows @($Parts | Select-Object @{ n = 'Part'; e = { $_.No } }, @{ n = 'What it does'; e = { $_.Title } },
        @{ n = 'Runs on'; e = { $_.Where } })
    Write-Say "Start a part with:  powershell -ExecutionPolicy Bypass -File $Folder\AzLocal-NextNode.ps1 -Part 1"
    return
}

if (-not (Test-Path $Folder)) { $null = New-Item -ItemType Directory -Path $Folder }
# The script lies next to the plan, so that both are copied to the new node together.
$own = Join-Path $Folder 'AzLocal-NextNode.ps1'
if ($PSCommandPath -and $PSCommandPath -ne $own) { Copy-Item -LiteralPath $PSCommandPath -Destination $own -Force }
try { $null = Start-Transcript -Path (Join-Path $Folder "NextNode-$env:COMPUTERNAME.log") -Append } catch { $null = $_ }
$failed = $false
try {
    Show-Part $Part
    switch ($Part) {
        1 { Invoke-Part1 }
        2 { Invoke-Part2 }
        3 { Invoke-Part3 }
        4 { Invoke-Part4 }
        5 { Invoke-Part5 }
        6 { Invoke-Part6 }
    }
}
catch {
    $failed = $true
    Write-Host ''
    Write-Marked 'STOP  ' "$($_.Exception.Message)." Red
    $where = "(Part $Part, line $($_.InvocationInfo.ScriptLineNumber) of the script.)"
    Write-Marked '      ' "$where If you cannot solve it, please send us the folder $Folder." Red
}
finally { try { $null = Stop-Transcript } catch { $null = $_ } }
if ($failed) { exit 1 }
#endregion
