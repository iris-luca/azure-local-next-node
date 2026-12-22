#region PART 3: SET THE NAMES, THE ADDRESS AND THE BASIC SETTINGS =======================================================
# Runs on   the new node, at its console (iDRAC or another remote console): its address changes
# Changes   only what part 2 showed as different from the plan. The node restarts once at the end
# Steps     1. show the ports, ask which one gets the address, show what will be set, ask for the word yes
#           2. basic settings, names of the ports, VLAN and address, time, computer name
#           3. restart, because Windows takes a new computer name only then

# Gives the ports the names of the plan. Two ports may have to swap their names, and Windows does not allow the same
# name twice. So every port gets a name of its own first and the planned name after that.
function Rename-Ports($Ports, $Map) {
    $todo = @($Map | Where-Object { $_.Port.Name -ne $_.Planned })
    $matched = @($Map | ForEach-Object { $_.Port.Index })
    $wanted = @($todo | ForEach-Object { $_.Planned })
    foreach ($port in @($Ports | Where-Object { $matched -notcontains $_.Index -and $wanted -contains $_.Name })) {
        Rename-NetAdapter -Name $port.Name -NewName "$($port.Name) (other)"
    }
    foreach ($m in $todo) { Rename-NetAdapter -Name $m.Port.Name -NewName "wait $($m.Port.Mac)" }
    foreach ($m in $todo) { Rename-NetAdapter -Name "wait $($m.Port.Mac)" -NewName $m.Planned; $m.Port.Name = $m.Planned }
}

# Sets the VLAN tag on the management ports, takes DHCP and old addresses from every port, and gives the main port the
# fixed address. Azure Local wants exactly one port with an address and one default gateway before the deployment.
function Set-NodeAddress($Plan, $Ports, $Map, $Main) {
    $new = $Plan.new; $net = $Plan.network
    foreach ($port in @(Get-VlanPorts $Map $Main | Where-Object { $_.Vlan -ne [int]$new.vlan })) {
        Set-NetAdapter -Name $port.Name -VlanID ([int]$new.vlan) -Confirm:$false
    }
    foreach ($look in 1..15) { if ("$((Get-NetAdapter -InterfaceIndex $Main.Index).Status)" -eq 'Up') { break }; Start-Sleep -Seconds 2 }
    foreach ($port in @($Ports)) {
        Set-NetIPInterface -InterfaceIndex $port.Index -AddressFamily IPv4 -Dhcp Disabled @Quiet
    }
    Start-Sleep -Seconds 4   # Windows takes the DHCP addresses away by itself; what is left is removed here
    foreach ($port in @($Ports)) {
        Get-NetRoute -InterfaceIndex $port.Index -DestinationPrefix '0.0.0.0/0' @Quiet | Remove-NetRoute -Confirm:$false @Quiet
        Get-NetIPAddress -InterfaceIndex $port.Index -AddressFamily IPv4 @Quiet | Remove-NetIPAddress -Confirm:$false @Quiet
    }
    $values = @{ IPAddress = $new.address; PrefixLength = [int]$net.prefix; DefaultGateway = $net.gateway }
    $null = New-NetIPAddress -InterfaceIndex $Main.Index @values
    Set-DnsClientServerAddress -InterfaceIndex $Main.Index -ServerAddresses @($net.dns)
    # Windows first asks the network whether another computer has this address. Only then is it Preferred.
    foreach ($look in 1..30) {
        $state = "$(@(Get-NetIPAddress -InterfaceIndex $Main.Index -IPAddress $new.address @Quiet)[0].AddressState)"
        if ($state -eq 'Preferred') { return }
        if ($state -eq 'Duplicate') {
            throw "another computer uses $($new.address). Run part 1 again, choose another address, and copy the plan here"
        }
        Start-Sleep -Seconds 2
    }
    throw ("the address $($new.address) is set but not in use. Does the port $($Main.Name) have a link, and is its VLAN " +
        'right? Then run part 3 again')
}

# The time zone and the time servers of the plan. Azure refuses a sign-in when the clock is wrong by some minutes.
function Set-NodeTime($Plan) {
    Set-TimeZone -Id $Plan.time.zone
    Set-Service -Name W32Time -StartupType Automatic
    Start-Service -Name W32Time
    $servers = @($Plan.time.servers | ForEach-Object { "$_,0x8" }) -join ' '
    $null = w32tm.exe /config "/manualpeerlist:$servers" /syncfromflags:manual /update
    $null = w32tm.exe /resync /force
    $clock = Get-ClockOffset @($Plan.time.servers)[0]
    if ($null -eq $clock) {
        Write-Note "The time server $(@($Plan.time.servers)[0]) does not answer. Is the cable in the right port, and is the VLAN right?"
    }
    else { Write-Ok "The time server answers. The clock differs by $('{0:N1}' -f $clock) seconds." }
}

# Azure Local gets its updates through Azure only. This stops Windows Update from installing updates by itself.
function Set-UpdateLock {
    $key = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
    if (-not (Test-Path $key)) { $null = New-Item -Path $key -Force }
    Set-ItemProperty -Path $key -Name NoAutoUpdate -Value 1 -Type DWord
}

# Asks which port gets the address. The proposal is the port that the script found, by its number in the table.
function Read-MainPort($Ports, $Found) {
    $number = 0
    $proposal = @($Ports | ForEach-Object { $number++; if ($Found -and $_.Index -eq $Found.Index) { $number } })[0]
    while ($true) {
        $typed = Read-Text 'Number of the port that gets the address (it is cabled to the management network)' "$proposal"
        if ($typed -match '^\d{1,2}$' -and [int]$typed -ge 1 -and [int]$typed -le @($Ports).Count) { return @($Ports)[[int]$typed - 1] }
        Write-Note "Please type a number from 1 to $(@($Ports).Count)."
    }
}

function Invoke-Part3 {
    $plan = Read-Plan
    # wsmprovhost is the program behind a PowerShell session over the network. The new address would cut it off half way.
    if ((Get-Process -Id $PID).ProcessName -eq 'wsmprovhost') {
        throw 'this is a PowerShell session over the network. Start part 3 at the console of the server (iDRAC)'
    }
    $ports = @(Get-PortList)
    $map = @(Get-PortMap $plan $ports)
    Write-Head 'The network ports of this server'
    Show-Ports $ports $map
    $main = Read-MainPort $ports (Get-MainPort $plan $ports $map)
    $gaps = @(Get-Gaps $plan $ports $map $main)
    if ($gaps.Count -eq 0) {
        Write-Ok 'Everything is as planned. Nothing was changed.'
        Write-Say 'NEXT  part 4 wipes the data drives.'
        return
    }
    Write-Head 'This will be set'
    Write-Rows @($gaps | Select-Object Setting, Now, Planned)
    $held = @(Get-NetIPAddress -IPAddress $plan.new.address @Quiet).Count -gt 0
    if (-not $held -and (Test-AddressUsed $plan.new.address)) {
        throw "another computer answers at $($plan.new.address). Run part 1 again and choose another address. Nothing was changed"
    }
    if (-not (Confirm-Change 'Set this now? The server may restart at the end.')) { Write-Say 'Nothing was changed.'; return }

    $groups = @($gaps | ForEach-Object { $_.Group } | Sort-Object -Unique)
    if ($groups -contains 'updates') { Set-UpdateLock; Write-Ok 'Windows Update no longer installs by itself.' }
    $null = Enable-PSRemoting -Force -SkipNetworkProfileCheck 3>$null
    if ($groups -contains 'ports') { Rename-Ports $ports $map; Write-Ok 'The network ports have their planned names.' }
    if ($groups -contains 'network') {
        Set-NodeAddress $plan $ports $map $main
        Write-Ok "$($main.Name) has the address $($plan.new.address). No other port has one."
    }
    if ($groups -contains 'time' -or $groups -contains 'network') { Set-NodeTime $plan }
    if ($groups -notcontains 'name') {
        Write-Head 'Part 3 is done. No restart is needed.'
        Write-Say 'NEXT  part 4 wipes the data drives.'
        return
    }

    # A second run before the restart must not rename again: the new name is noted already and only waits.
    $waits = "$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName').ComputerName)"
    if ($waits -ne $plan.new.name) { Rename-Computer -NewName $plan.new.name -Force 3>$null }
    Write-Ok "The name $($plan.new.name) is set. It is valid after the restart."
    Write-Head 'Part 3 is done after the restart.'
    Write-Say 'NEXT  sign in again after the restart, and start part 4.'
    $null = Read-Text 'Press Enter to restart this server now'
    Restart-Computer -Force
}
#endregion
