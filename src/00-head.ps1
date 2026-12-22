#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
  AzLocal-NextNode.ps1                                                           version 1.0.0, 22 December 2026

  WHAT IT IS FOR
  You run an Azure Local cluster. Another server, with a fresh installation of Azure Local, becomes the first node of
  a NEW cluster. This script reads how a node of the current cluster is built and prepares the new node by it, up to
  its registration with Azure Arc. The new cluster itself is then deployed in the Azure portal. The VMs move later.

  HOW IT WORKS
  There are six parts. You start every part on its own. Each part first says what it does and what it changes, and it
  asks before it changes anything. You can start any part again: what is right already stays as it is.

      Part  Runs on                       What it does                                       Does it change something?
      ----  ----------------------------  -------------------------------------------------  -------------------------
      1     a node of the current cluster reads the cluster, asks for the name and the       no (it writes files)
                                          address of the new node, writes the plan
      2     the new node                  shows what differs from the plan                   no
      3     the new node                  sets names, address, VLAN, DNS, time               yes, and it restarts once
      4     the new node                  WIPES the data drives of the old cluster           yes, it cannot be undone
      5     the new node                  checks that the node is ready for Azure            no
      6     the new node                  registers the node with Azure Arc                  yes, in Azure

  HOW TO START A PART (in PowerShell as Administrator; the number at the end is the part)
      powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 1
  Without a number, the script shows the list of the parts and does nothing else.

  THE FILES, all in C:\AzLocal
      NextNode-Plan.json           the plan: part 1 writes it, parts 2 to 6 read it
      NextNode-Portal-Values.txt   what you enter in the Azure portal
      NextNode-Result.txt          what parts 5 and 6 found on the new node
      NextNode-<computer>.log      everything that was shown on the screen
  No file holds a password, and the script never asks for one.
#>
param(
    [ValidateRange(0, 6)][int]$Part = 0,      # the part that is started; 0 shows the list
    [string]$Folder = 'C:\AzLocal'            # where the plan and the log files lie
)

#region SETTINGS AND HELPERS ==========================================================================================
# Used by all parts. Nothing in this section changes the server.
# Cluster nodes often run with Application Control. PowerShell is then restricted: it takes Microsoft's commands and
# simple types only. This is why no .NET class such as [math] is used in this script, and why New-Row makes the objects.

$ErrorActionPreference = 'Stop'               # an error ends the part, so that nothing goes on half done
$Quiet = @{ ErrorAction = 'SilentlyContinue' } # for reads that may find nothing: Get-Something @Quiet
$PlanFile = Join-Path $Folder 'NextNode-Plan.json'
$PortalFile = Join-Path $Folder 'NextNode-Portal-Values.txt'
$ResultFile = Join-Path $Folder 'NextNode-Result.txt'
$ArcAgent = "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe"   # the program of Azure Arc

# An object with named values, in the order in which they are written.
function New-Row($Values) { return (New-Object -TypeName PSObject -Property $Values) }

# The six parts in words. Each part shows its lines before it starts.
$Parts = @(
    New-Row ([ordered]@{ No = 1; Title = 'Read the current cluster and write the plan'; Where = 'a node of the current cluster'
        Purpose = 'Picks up how a node of the current cluster is built: network ports, addresses, VLAN, storage, VMs, Azure. ' +
            'Asks for the name and the address of the new node. Writes all of it into the plan that the other parts use.'
        Changes = 'Nothing in the cluster. It only writes files into its own folder.'
        Back = 'Not needed.' })
    New-Row ([ordered]@{ No = 2; Title = 'Look at the new node'; Where = 'the new node'
        Purpose = 'Compares the new node with the plan: is it the right server, which network port is which, ' +
            'what will part 3 set, what is still on the drives.'
        Changes = 'Nothing.'
        Back = 'Not needed.' })
    New-Row ([ordered]@{ No = 3; Title = 'Set the names, the address and the basic settings'; Where = 'the new node'
        Purpose = 'Azure takes over the name and the network of the node as they are when it is registered, ' +
            'and they cannot be changed afterwards. So they are set first.'
        Changes = 'Computer name, names of the network ports, fixed address, VLAN, gateway, DNS, time. DHCP goes off. ' +
            'Windows Update no longer installs by itself. The node restarts once.'
        Back = 'Run part 1 again with other answers, copy the plan to the new node, and run part 3 again. This works until part 6.' })
    New-Row ([ordered]@{ No = 4; Title = 'Wipe the data drives and the old cluster configuration on them'; Where = 'the new node'
        Purpose = 'The data drives were part of a cluster and still carry its storage pool. A new cluster takes empty drives only.'
        Changes = 'ERASES every data drive of this node. The drive of the operating system is not touched.'
        Back = 'None. What was on these drives is gone.' })
    New-Row ([ordered]@{ No = 5; Title = 'Check that the node is ready for Azure'; Where = 'the new node'
        Purpose = 'Checks what Azure checks again at the deployment, so that a problem shows now and not in the portal.'
        Changes = 'Nothing.'
        Back = 'Not needed.' })
    New-Row ([ordered]@{ No = 6; Title = 'Register the node with Azure Arc'; Where = 'the new node'
        Purpose = 'Makes the node visible in your Azure subscription. The portal picks it from there when you deploy the cluster.'
        Changes = 'Registers this server in the resource group of the plan, with the command of Microsoft. ' +
            'That command may install an update first and restart the server.'
        Back = 'Only a new installation of the operating system undoes it.' })
)

# One text on the screen, behind its mark. A long text goes on several lines and is cut between two words. A text that
# begins with a space is a command to copy: it always stays on one line.
function Write-Marked([string]$Mark, [string]$Text, [string]$Color) {
    $look = @{}
    if ($Color) { $look.ForegroundColor = $Color }
    while ($Text.Length -gt 104 -and $Text -match '^\S') {
        $cut = $Text.LastIndexOf(' ', 104)
        if ($cut -lt 1) { break }
        Write-Host "  $Mark$($Text.Substring(0, $cut))" @look
        $Text = $Text.Substring($cut + 1)
        $Mark = ' ' * $Mark.Length
    }
    Write-Host "  $Mark$Text" @look
}

# The kinds of lines: a heading, a plain line, a good result, a point to look at, a text with a label before it.
function Write-Head([string]$Text) { Write-Host ''; Write-Host "== $Text" -ForegroundColor Cyan }
function Write-Say([string]$Text) { Write-Marked '' $Text }
function Write-Ok([string]$Text) { Write-Marked 'OK    ' $Text Green }
function Write-Note([string]$Text) { Write-Marked 'NOTE  ' $Text Yellow }
function Write-Long([string]$Label, [string]$Text) { Write-Marked ('{0,-10}' -f $Label) $Text }

# Objects as a table.
function Write-Rows($Rows) {
    $text = @($Rows) | Format-Table -AutoSize -Wrap | Out-String -Width 116
    foreach ($line in ($text -split "`r?`n")) { if ($line.Trim()) { Write-Host "  $line" } }
}

# What a part is for and what it changes. Every part begins with it.
function Show-Part([int]$No) {
    $one = @($Parts | Where-Object { $_.No -eq $No })[0]
    Write-Head "PART $No of 6: $($one.Title)"
    Write-Long 'Runs on' $one.Where
    Write-Long 'Purpose' $one.Purpose
    Write-Long 'Changes' $one.Changes
    Write-Long 'Way back' $one.Back
}

# One question. Enter takes the value in [ ]. Keys that were pressed before the question was shown do not answer it.
function Read-Text([string]$Question, [string]$Proposal = '') {
    try { $Host.UI.RawUI.FlushInputBuffer() } catch { $null = $_ }
    $shown = ''
    if ($Proposal) { $shown = " [$Proposal]" }
    $typed = Read-Host "  ? $Question$shown"
    # Enter gives an empty text. A window without a keyboard gives nothing at all, and asking again would never end.
    if ($null -eq $typed) {
        throw ('this window passes no keys on to the script, as in a PowerShell session over the network. ' +
            'Sign in at the console of the server or with Remote Desktop, and start the part there')
    }
    if ("$typed".Trim()) { return "$typed".Trim() }
    return $Proposal
}

# A change is made only after the word yes.
function Confirm-Change([string]$Question) { return ((Read-Text "$Question Type yes to go on") -eq 'yes') }

# A read that may fail: then the value of $Else.
function Read-Try([scriptblock]$Read, $Else = $null) { try { & $Read } catch { $Else } }

# The time now in UTC, written the same way in every language of Windows.
function Get-Stamp { return ([datetime]::UtcNow.ToString('yyyy-MM-dd HH:mm', [cultureinfo]::InvariantCulture) + ' UTC') }

# A number out of any text, 0 when there is none.
function ConvertTo-Whole($Value) { return [int]("$Value" -as [int]) }

# Arithmetic with addresses: an address is a number of 32 bits, and so the next address is that number plus 1.
function Test-IpText([string]$Ip) {
    if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    return (@($Ip -split '\.' | Where-Object { [int]$_ -gt 255 }).Count -eq 0)
}
function ConvertTo-IpNumber([string]$Ip) {
    $sum = [long]0
    foreach ($byte in ($Ip -split '\.')) { $sum = $sum * 256 + [long]$byte }
    return $sum
}
function ConvertFrom-IpNumber([long]$Number) { return (@(24, 16, 8, 0 | ForEach-Object { ($Number -shr $_) -band 255 }) -join '.') }
function Get-NetworkSize([int]$Prefix) { return ([long]1 -shl (32 - $Prefix)) }
function ConvertTo-Mask([int]$Prefix) { return (ConvertFrom-IpNumber ([long]4294967296 - (Get-NetworkSize $Prefix))) }

# True when $Ip is an address that a computer can have in the network that $Other is in.
function Test-SameNetwork([string]$Ip, [string]$Other, [int]$Prefix) {
    $size = Get-NetworkSize $Prefix
    $base = ConvertTo-IpNumber $Other
    $first = $base - ($base % $size)
    $number = ConvertTo-IpNumber $Ip
    return ($number -gt $first -and $number -lt ($first + $size - 1))
}

# True when some computer has this address. It is asked with a ping. A computer that refuses pings still answers with
# its hardware address, and Windows notes that address in its neighbour table.
function Test-AddressUsed([string]$Ip) {
    if (@(ping.exe -n 1 -w 1000 $Ip) -match 'TTL=') { return $true }
    foreach ($look in 1..12) {
        $seen = @(Get-NetNeighbor -IPAddress $Ip @Quiet | Where-Object { "$($_.LinkLayerAddress)" -replace '[-:0]', '' })
        if (@($seen | Where-Object { "$($_.State)" -in 'Reachable', 'Permanent' }).Count -gt 0) { return $true }
        if (@($seen | Where-Object { "$($_.State)" -in 'Stale', 'Delay', 'Probe' }).Count -eq 0) { return $false }
        Start-Sleep -Seconds 1
    }
    return $true
}

# How many seconds the clock of this server differs from the clock of $Source; nothing when $Source does not answer.
function Get-ClockOffset([string]$Source) {
    $chart = "$(w32tm.exe /stripchart "/computer:$Source" /samples:1 /dataonly | Out-String)"
    if ($chart -match '([+-]\d+)[.,](\d+)s') { return [double]"$($Matches[1]).$($Matches[2])" }
}

# The network ports of this server, without the USB port of the iDRAC. Place says where the card sits (PCI segment, bus,
# device, function), and Chip what it is. Both are equal in two servers of the same build: this is how the script
# finds the port of the new node that belongs to a port of the current node, whatever the two are called.
function Get-PortList {
    $place = @{}   # the name of a port -> its place. Windows versions name these four fields in two ways
    $fields = @('SegmentNumber', 'Segment'), @('BusNumber', 'Bus'), @('DeviceNumber', 'Device'), @('FunctionNumber', 'Function')
    foreach ($card in @(Get-NetAdapterHardwareInfo @Quiet)) {
        $spot = foreach ($names in $fields) {
            "$(@($names | Where-Object { $card.PSObject.Properties[$_] } | ForEach-Object { $card.$_ })[0])"
        }
        $place["$($card.Name)"] = $spot -join ':'
    }
    foreach ($port in @(Get-NetAdapter -Physical | Sort-Object Name)) {
        if ("$($port.PnPDeviceID)" -like 'USB\*' -or "$($port.InterfaceDescription)" -match 'Remote NDIS|USB') { continue }
        $chip = ''   # most cards name it as VEN_15B3&DEV_1017, those of QLogic and Marvell as PCI_80701077
        if ("$($port.PnPDeviceID)" -match 'VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}|PCI_[0-9A-F]{8}') { $chip = $Matches[0] }
        New-Row ([ordered]@{ Name = "$($port.Name)"; Card = ("$($port.InterfaceDescription)" -replace '\s*#\d+$', '').Trim(); Chip = $chip
            Place = "$($place["$($port.Name)"])"; Link = ("$($port.Status)" -eq 'Up'); Speed = "$($port.LinkSpeed)"
            Mac = "$($port.MacAddress)"; Vlan = (ConvertTo-Whole $port.VlanID); Index = [int]$port.ifIndex
            Maker = "$($port.DriverProvider)"; Driver = "$($port.DriverVersion)" })
    }
}

# The names of the ports that have a link and still ask for an address by DHCP. Ports without a link do not count:
# Windows takes no setting for them.
function Get-DhcpPorts($Ports) {
    $dhcp = @(Get-NetIPInterface -AddressFamily IPv4 -Dhcp Enabled @Quiet | ForEach-Object { [int]$_.InterfaceIndex })
    return @($Ports | Where-Object { $_.Link -and $dhcp -contains $_.Index } | ForEach-Object { $_.Name })
}

# What the agent of Azure Arc on this server says about itself; nothing when there is no agent.
function Get-ArcAgent {
    $ErrorActionPreference = 'Continue'
    if (Test-Path $ArcAgent) { return (Read-Try { & $ArcAgent show -j 2>$null | Out-String | ConvertFrom-Json }) }
}

# Where this server is registered in Azure, and the state of its agent, such as Connected; nothing when it is not registered.
function Get-ArcPlace {
    $agent = Get-ArcAgent
    if (-not "$($agent.subscriptionId)") { return }
    return New-Row ([ordered]@{ State = "$($agent.status)"; Subscription = "$($agent.subscriptionId)"; Group = "$($agent.resourceGroup)"
        Region = "$($agent.location)" })
}
#endregion
