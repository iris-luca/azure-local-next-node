#region PART 5: CHECK THAT THE NODE IS READY FOR AZURE =================================================================
# Runs on   the new node
# Changes   nothing. It writes the result into C:\AzLocal\NextNode-Result.txt
# Why       the portal checks the node again at the deployment. A problem that shows here is solved in minutes

# One line of the check. $Good: is it right; $Found: what was read; $Do: what to do when it is not right.
function New-CheckLine([string]$What, $Good, [string]$Found, [string]$Do) {
    return New-Row ([ordered]@{ Good = [bool]$Good; What = $What; Found = $Found; Do = $Do })
}

# The names in a list as one text; $Empty when the list is empty.
function Join-Names($Names, [string]$Empty) { if (@($Names).Count -gt 0) { return (@($Names) -join ', ') } else { return $Empty } }

# The network, the names and the way to Azure.
function Get-NetworkChecks($Plan, $Ports) {
    $new = $Plan.new
    $good = $env:COMPUTERNAME -eq $new.name -and @(Get-NetIPAddress -IPAddress $new.address @Quiet).Count -gt 0
    New-CheckLine 'Name and address as planned' $good "$env:COMPUTERNAME" "Run part 3. Planned are $($new.name) and $($new.address)."

    $hops = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' @Quiet | ForEach-Object { $_.NextHop })
    New-CheckLine 'One default gateway' ($hops.Count -eq 1) (Join-Names $hops 'none') `
        'Only the management port may have a gateway. Before part 6, run part 3 again. After it, solve the line on DHCP first, or ask us.'

    $with = @(Get-DhcpPorts $Ports)
    New-CheckLine 'No port with DHCP' ($with.Count -eq 0) (Join-Names $with 'none') `
        "Before part 6, run part 3 again. After it, enter: Set-NetIPInterface '$($with -join "', '")' -Dhcp Disabled"

    $inbox = @($Ports | Where-Object { $_.Maker -match '^Microsoft' } | ForEach-Object { $_.Name })
    New-CheckLine 'Network drivers of the maker' ($inbox.Count -eq 0) (Join-Names $inbox 'all ports') `
        'These ports run with the driver that came with the system. Azure refuses it. Install the driver of the maker.'

    $found = @(Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$($Plan.old.domain)" -Type SRV @Quiet).Count
    New-CheckLine 'The domain is found' ($found -gt 0) "$($Plan.old.domain)" 'The DNS servers of the plan must know the domain.'

    $clock = Get-ClockOffset @($Plan.time.servers)[0]
    $good = $null -ne $clock -and $clock -lt 60 -and $clock -gt -60
    $shown = 'the time server does not answer'
    if ($null -ne $clock) { $shown = "$('{0:N1}' -f $clock) seconds off" }
    New-CheckLine 'Clock' $good $shown 'The node must reach its time server (port UDP 123).'

    # With a proxy, the node reaches Azure only through it, so the way to the proxy is what counts.
    $places = @('login.microsoftonline.com:443', 'management.azure.com:443', 'gbl.his.arc.azure.com:443')
    $do = 'The firewall must let this server out to Azure.'
    if ("$($new.proxy)" -match '^https?://([^/:]+)(:(\d+))?') {
        $places = @("$($Matches[1]):$(if ($Matches[3]) { $Matches[3] } else { 80 })")
        $do = 'This server must reach the proxy of the plan. If the proxy is wrong, run part 1 again and copy the plan here.'
    }
    foreach ($place in $places) {
        $to = $place -split ':'
        $open = Read-Try { Test-NetConnection -ComputerName $to[0] -Port ([int]$to[1]) -InformationLevel Quiet 3>$null } $false
        New-CheckLine "Way to $($to[0])" $open "port $($to[1])" $do
    }
}

# The memory, the drives, the devices and the firmware settings.
function Get-HardwareChecks {
    $memory = [long]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    New-CheckLine 'Memory of 32 GB or more' ($memory -ge 31) "$memory GB" `
        'Azure Local needs 32 GB for itself. The memory of the VMs comes on top.'

    # Windows counts in units of 1024: a drive that is sold as 200 GB shows as 186 GB, and one of 500 GB as 465 GB.
    $start = @(Get-Disk | Where-Object { $_.IsBoot })[0]
    $size = [long]($start.Size / 1GB)
    New-CheckLine 'System drive of 200 GB or more' ($size -ge 186) "$size GB" 'Azure Local needs a system drive of at least 200 GB.'
    $mirror = "$($start.FriendlyName)" -match 'BOSS|RAID|Mirror|NS204|M\.2'
    New-CheckLine 'System drive is a mirror' $mirror "$($start.FriendlyName)" `
        'Its name does not tell. Make sure that the system lies on two mirrored drives. If it does, go on.'

    $drives = @(Get-DataDrives)
    $free = @($drives | Where-Object { $_.Free -and $_.Content -eq 'empty' }).Count
    New-CheckLine 'Data drives are empty' ($drives.Count -ge 2 -and $free -eq $drives.Count) "$free of $($drives.Count)" `
        'Run part 4. At least two empty data drives are needed.'
    $small = @($drives | Where-Object { [int]("$($_.Size)" -replace '\D', '') -lt 465 } | ForEach-Object { $_.Disk })
    $shown = 'all'
    if ($small.Count -gt 0) { $shown = "too small: disk $($small -join ', ')" }
    New-CheckLine 'Data drives of 500 GB or more' ($small.Count -eq 0) $shown `
        'Azure Local takes data drives of at least 500 GB. Please ask us before you go on.'
    # A cluster of one node takes one type of drive: all NVMe, or all SSD. Hard disks are not taken, and drives behind a RAID
    # controller neither.
    $types = @($drives | ForEach-Object { "$($_.Media) $($_.Bus)" } | Sort-Object -Unique)
    New-CheckLine 'One type of flash drive' ($types.Count -eq 1 -and $types[0] -match '^SSD (NVMe|SAS|SATA)$') (Join-Names $types 'none') `
        ('A cluster of one node takes one type of drive only, SSD or NVMe, no hard disks, and no drives behind a RAID controller. ' +
            'Please ask us before you go on.')

    $broken = @(Get-PnpDevice -Status Error @Quiet | Select-Object -First 3 | ForEach-Object { "$($_.FriendlyName)" })
    New-CheckLine 'All devices have a driver' ($broken.Count -eq 0) (Join-Names $broken 'yes') `
        'Install the driver package of the maker of the server.'
    New-CheckLine 'Secure Boot is on' (Read-Try { Confirm-SecureBootUEFI } $false) '' 'Switch it on in the BIOS.'
    New-CheckLine 'TPM 2.0 is ready' (Read-Try { (Get-Tpm).TpmReady } $false) '' 'Switch the TPM on in the BIOS.'

    $disc = @(Get-CimInstance Win32_CDROMDrive @Quiet | Where-Object { $_.MediaLoaded } | ForEach-Object { 'one is in the drive' })
    New-CheckLine 'No installation disc left' ($disc.Count -eq 0) (Join-Names $disc 'none') 'Disconnect the ISO file in the iDRAC.'
    New-CheckLine 'Command for Azure Arc is there' (Get-Command -Name Invoke-AzStackHciArcInitialization @Quiet) '' `
        ('It comes with the system and appears some minutes after the first start. ' +
            'Restart once, wait ten minutes, run part 5 again.')
}

# The result file: the checks, the ports and the drives of the new node, for the people who do the deployment.
function Write-ResultFile($Plan, $Lines, $Ports) {
    $place = Get-ArcPlace
    $arc = 'not registered'
    if ($place) { $arc = "$($place.State), resource group $($place.Group), $($place.Region), subscription $($place.Subscription)" }
    $text = @("NEW NODE $env:COMPUTERNAME, $(Get-Stamp)"
        "Service tag   $("$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim())"
        "Address       $($Plan.new.address)/$($Plan.network.prefix), VLAN $($Plan.new.vlan)"
        "Azure Arc     $arc"
        '')
    $text += @($Lines | ForEach-Object { '{0,-6} {1,-32} {2}' -f $(if ($_.Good) { 'OK' } else { 'CHECK' }), $_.What, $_.Found })
    $tables = "$($Ports | Format-Table Name, Link, Speed, Mac, Vlan, Maker, Driver, Card -AutoSize | Out-String -Width 220)"
    $tables += "$(Get-DataDrives | Format-Table Disk, Size, Media, Bus, Model, Content, Free -AutoSize | Out-String -Width 220)"
    $text += @(($tables -replace '(\r?\n){3,}', "`n`n") -split '\r?\n')
    Set-Content -LiteralPath $ResultFile -Value @($text | ForEach-Object { "$_".TrimEnd() }) -Encoding UTF8
}

# Reads everything, shows it, and writes the result file. It gives back the number of lines that need a look.
function Show-Checks($Plan) {
    $ports = @(Get-PortList)
    Write-Say 'Reading. This takes about a minute ...'
    $lines = @(Get-NetworkChecks $Plan $ports) + @(Get-HardwareChecks)
    foreach ($line in $lines) {
        if ($line.Good) { Write-Host ('  OK     {0,-32} {1}' -f $line.What, $line.Found) -ForegroundColor Green; continue }
        Write-Host ('  CHECK  {0,-32} {1}' -f $line.What, $line.Found) -ForegroundColor Yellow
        Write-Marked '       -> ' $line.Do Yellow
    }
    Write-ResultFile $Plan $lines $ports
    return @($lines | Where-Object { -not $_.Good }).Count
}

function Invoke-Part5 {
    $plan = Read-Plan
    Write-Head 'The checks'
    $open = Show-Checks $plan
    Write-Head 'Part 5 is done. Nothing was changed.'
    Write-Ok "The result is in $ResultFile"
    if ($open -eq 0) { Write-Say 'NEXT  part 6 registers the node with Azure Arc.' }
    else { Write-Note "$open line(s) need a look. Solve them and run part 5 again, or ask us. Then start part 6." }
}
#endregion
