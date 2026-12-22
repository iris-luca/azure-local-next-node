#region PART 2: LOOK AT THE NEW NODE ===================================================================================
# Runs on   the new node
# Changes   nothing
# Steps     1. is this server one that may be prepared? If not, the script stops here (parts 3 to 6 ask the same)
#           2. which port of this server belongs to which port of the current node
#           3. what differs from the plan (part 3 sets it) and what is on the data drives (part 4 wipes them)

# Reads the plan, and stops when this server must not be prepared. Parts 2 to 6 begin with it. It protects the current
# cluster: a server that is a node, a member of a domain, or that holds VMs is refused, so it can never be wiped.
function Read-Plan {
    if (-not (Test-Path $PlanFile)) {
        throw "there is no plan in $Folder. Run part 1 on a node of the current cluster and copy the folder to this server"
    }
    $plan = Get-Content -LiteralPath $PlanFile -Raw | ConvertFrom-Json
    $windows = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $system = Get-CimInstance Win32_ComputerSystem
    $why = @()
    if ("$($windows.ProductName)" -notmatch 'Azure Stack HCI|Azure Local') {
        $why += "its system is $($windows.ProductName) and not Azure Local"
    }
    if ([int]$windows.CurrentBuildNumber -lt 26100) {
        $why += "its build is $($windows.CurrentBuildNumber), and a new cluster needs 26100 or newer"
    }
    if ($system.PartOfDomain) { $why += "it is a member of the domain $($system.Domain). Take it out first: the deployment joins it" }
    if (Test-Path "$env:windir\Cluster\CLUSDB") { $why += 'it holds the database of a cluster' }
    if ("$((Get-Service -Name ClusSvc @Quiet).Status)" -eq 'Running') { $why += 'its cluster service is running' }
    $vms = @(Read-Try { Get-VM } @())
    if ($vms.Count -gt 0) { $why += "it holds $($vms.Count) VM(s)" }
    $serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim()
    if ($serial -eq "$($plan.old.serial)") { $why += 'it is the server on which part 1 was run' }
    if ($why.Count -gt 0) {
        throw "this server is not the new node, or it is not ready to be prepared: $($why -join '; '). Nothing was changed"
    }
    return $plan
}

# Parts 4 and 6 cannot be undone. They run only on the server that part 3 has given its name and its address.
function Assert-Prepared($Plan) {
    $address = @(Get-NetIPAddress -IPAddress $Plan.new.address @Quiet).Count
    if ($env:COMPUTERNAME -eq $Plan.new.name -and $address -gt 0) { return }
    throw "this server is $env:COMPUTERNAME and not yet $($Plan.new.name) with the address $($Plan.new.address). Run part 3 first"
}

# The ports that can be matched: those of which the chip is known. A port that is switched off tells no place. Beside ports of
# the same chip that tell theirs, it would push them out of their order, so it is left out.
function Select-KnownPorts($Ports) {
    $told = @($Ports | Where-Object { "$($_.place)" -match '\d' } | ForEach-Object { "$($_.chip)" })
    return @($Ports | Where-Object { "$($_.chip)" -and ("$($_.place)" -match '\d' -or $told -notcontains "$($_.chip)") })
}

# Which port of this server belongs to which port of the current node: the one with the same chip in the same place. When the
# places are numbered in another way here, or a card does not tell its place, the ports are matched in their order (chip,
# place, hardware address); By says which of the two it was. When the cards differ, there is no match at all, and the
# ports of this server keep their names.
function Get-PortMap($Plan, $Ports) {
    $old = @(Select-KnownPorts $Plan.ports); $new = @(Select-KnownPorts $Ports)
    if ($old.Count -eq 0 -or $new.Count -eq 0) { return @() }
    $map = foreach ($port in $old) {
        $same = @($new | Where-Object { $_.Chip -eq $port.chip -and $_.Place -match '\d' -and $_.Place -eq $port.place })[0]
        if ($same) { New-Row ([ordered]@{ Planned = "$($port.name)"; Roles = @($port.roles); Port = $same; By = 'place' }) }
    }
    # each port of the new node belongs to one planned name only
    $found = @($map | Where-Object { $_ } | ForEach-Object { $_.Port.Index } | Sort-Object -Unique).Count
    if ($found -eq $old.Count) { return @($map) }
    $order = {
        $one = $_
        $place = ("$($one.place)" -split ':' | ForEach-Object { ([string](ConvertTo-Whole $_)).PadLeft(6, '0') }) -join ':'
        "$($one.chip) $place $($one.mac)"
    }
    $old = @($old | Sort-Object $order); $new = @($new | Sort-Object $order)
    if ((@($old | ForEach-Object { $_.chip }) -join ',') -ne (@($new | ForEach-Object { $_.Chip }) -join ',')) { return @() }
    return @(foreach ($i in 0..($old.Count - 1)) {
            New-Row ([ordered]@{ Planned = "$($old[$i].name)"; Roles = @($old[$i].roles); Port = $new[$i]; By = 'order' })
        })
}

# The port that should get the address of the node: the one that has it already; else a management port with a link,
# first the one through which this server reaches its gateway now; else the first port with a link.
function Get-MainPort($Plan, $Ports, $Map) {
    $holder = @(Get-NetIPAddress -IPAddress $Plan.new.address @Quiet)[0]
    if ($holder) { $has = @($Ports | Where-Object { $_.Index -eq $holder.InterfaceIndex })[0]; if ($has) { return $has } }
    $may = @($Map | Where-Object { @($_.Roles) -contains 'Management' -and $_.Port.Link } | ForEach-Object { $_.Port })
    if ($may.Count -eq 0) { $may = @($Ports | Where-Object { $_.Link }) }
    $route = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' @Quiet | ForEach-Object { $_.InterfaceIndex })
    $first = @($may | Where-Object { $route -contains $_.Index })[0]
    if ($first) { return $first }
    return $may[0]
}

# The VLAN tag that a port should have: the one of the management network on the port of the address and on every other
# management port, and none on all the others.
function Get-PlannedVlan($Plan, $Map, $Main, $Port) {
    $tagged = @($Map | Where-Object { @($_.Roles) -contains 'Management' } | ForEach-Object { $_.Port.Index }) + $Main.Index
    if ($tagged -contains $Port.Index) { return [int]$Plan.new.vlan }
    return 0
}

# Everything that is not yet as planned: what it is, how it is now, how it is planned. Part 3 sets exactly these.
# Group says which step of part 3 sets it.
function Get-Gaps($Plan, $Ports, $Map, $Main) {
    $new = $Plan.new; $net = $Plan.network
    $row = { param($group, $what, $now, $then)
        if ("$now" -ne "$then") { New-Row ([ordered]@{ Group = $group; Setting = $what; Now = "$now"; Planned = "$then" }) }
    }
    & $row 'name' 'Computer name' $env:COMPUTERNAME $new.name
    foreach ($m in @($Map)) { & $row 'ports' "Name of port $($m.Port.Mac)" $m.Port.Name $m.Planned }
    foreach ($port in @($Ports)) { & $row 'network' "VLAN of $($port.Name)" $port.Vlan (Get-PlannedVlan $Plan $Map $Main $port) }
    $ips = @(Get-NetIPAddress -InterfaceIndex $Main.Index -AddressFamily IPv4 @Quiet |
            ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength) $("$($_.PrefixOrigin)".ToLower())" })
    & $row 'network' "Address of $($Main.Name)" ($ips -join ', ') "$($new.address)/$($net.prefix) manual"
    $hops = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' @Quiet | ForEach-Object { "$($_.NextHop)" })
    & $row 'network' 'Gateway' ($hops -join ', ') $net.gateway
    $dns = @((Get-DnsClientServerAddress -InterfaceIndex $Main.Index -AddressFamily IPv4 @Quiet).ServerAddresses)
    & $row 'network' 'DNS servers' ($dns -join ', ') (@($net.dns) -join ', ')
    & $row 'network' 'Ports with DHCP' (@(Get-DhcpPorts $Ports) -join ', ') ''
    & $row 'time' 'Time zone' (Get-TimeZone).Id $Plan.time.zone
    $time = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters' @Quiet
    & $row 'time' 'Time servers' "$($time.Type) $($time.NtpServer)" "NTP $(@($Plan.time.servers | ForEach-Object { "$_,0x8" }) -join ' ')"
    $lock = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' @Quiet).NoAutoUpdate
    & $row 'updates' 'Updates install by themselves' $(if ($lock -eq 1) { 'no' } else { 'yes' }) 'no'
}

# The ports of this server, each with the port of the current node that it belongs to.
function Show-Ports($Plan, $Ports, $Map) {
    $number = 0
    Write-Rows @($Ports | ForEach-Object {
            $number++; $port = $_
            $m = @($Map | Where-Object { $_.Port.Index -eq $port.Index })[0]
            New-Row ([ordered]@{ No = $number; 'Port now' = $port.Name; 'Planned name' = "$($m.Planned)"; Carries = (@($m.Roles) -join ', ')
                Link = $(if ($port.Link) { $port.Speed } else { 'no link' }); Hardware = $port.Mac; Card = $port.Card })
        })
    $lost = @($Plan.ports | ForEach-Object { "$($_.name)" } | Where-Object { @($Map | ForEach-Object { $_.Planned }) -notcontains $_ })
    if (@($Map).Count -eq 0) {
        Write-Note 'The network cards of this server are not the same as in the current node. The ports keep their names.'
    }
    elseif ($lost.Count -gt 0) {
        Write-Note "No port of this server was found for $($lost -join ', '). The ports without a planned name keep their names."
    }
    if (@($Map | Where-Object { $_.By -eq 'order' }).Count -gt 0) {
        Write-Note ('The cards sit in other places here, so the ports were matched in their order. ' +
            'Please compare this table with the cables.')
    }
}

function Invoke-Part2 {
    $plan = Read-Plan
    $windows = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $system = Get-CimInstance Win32_ComputerSystem
    Write-Head "This server (the plan was written at $($plan.written))"
    Write-Say "Name now        $env:COMPUTERNAME, planned $($plan.new.name)"
    $serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim()
    Write-Say "Service tag     $serial   (the serial number of the server; part 4 asks for it)"
    Write-Say "Model           $($system.Model), $([long]($system.TotalPhysicalMemory / 1GB)) GB of memory"
    Write-Say "System          Azure Local $($windows.DisplayVersion) ($($windows.CurrentBuildNumber).$($windows.UBR))"
    if ("$($system.Model)" -ne "$($plan.old.model)") { Write-Note "The current node is another model: $($plan.old.model)." }
    $ports = @(Get-PortList)
    $map = @(Get-PortMap $plan $ports)
    $main = Get-MainPort $plan $ports $map
    Write-Head 'Its network ports'
    Show-Ports $plan $ports $map
    if (-not $main) { throw 'no network port of this server has a link. Check the cables and the switch ports' }
    $gaps = @(Get-Gaps $plan $ports $map $main)
    Write-Head 'What differs from the plan'
    if ($gaps.Count -eq 0) { Write-Ok 'Nothing. Part 3 has nothing to do.' }
    else { Write-Rows @($gaps | Select-Object Setting, Now, Planned) }
    Write-Head 'Its data drives'
    $drives = @(Get-DataDrives)
    if ($drives.Count -eq 0) { Write-Note 'No data drive was found. Check the storage controller.' }
    else { Write-Rows @($drives | Select-Object Disk, Size, Media, Bus, Model, Content) }
    $full = @($drives | Where-Object { $_.Content -ne 'empty' }).Count
    Write-Head 'Part 2 is done. Nothing was changed.'
    if ($gaps.Count -gt 0) { Write-Say 'NEXT  part 3 sets what differs.' }
    elseif ($full -gt 0) { Write-Say "NEXT  part 4 wipes the $full data drive(s) that are not empty." }
    else { Write-Say 'NEXT  part 5 checks the node.' }
}
#endregion
