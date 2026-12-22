#region PART 1: READ THE CURRENT CLUSTER AND WRITE THE PLAN ===========================================================
# Runs on   a node of the current cluster
# Changes   nothing in the cluster: every command here is a read. It writes the plan and the portal values.
# Steps     1. read the network, the ports, the storage, the VMs and the Azure registration of this cluster
#           2. ask for the values of the new node, and check that its name and its address are free
#           3. write the plan and the values for the Azure portal

# The network intents of the cluster. An intent says which ports carry which traffic (management, VMs, storage). Its
# name matters: the virtual switch of the VMs is called ConvergedSwitch(<name of the intent>). When the new cluster gets
# the same names, the VMs find a switch of the same name there and can move without a change.
function Read-OldIntents {
    foreach ($intent in @(Get-NetIntent | Sort-Object IntentName)) {
        $types = @()
        if ($intent.IsManagementIntentSet) { $types += 'Management' }
        if ($intent.IsComputeIntentSet) { $types += 'Compute' }
        if ($intent.IsStorageIntentSet) { $types += 'Storage' }
        New-Row ([ordered]@{ name = "$($intent.IntentName)"; types = $types
            ports = @($intent.NetAdapterNamesAsList | ForEach-Object { "$_" })
            storageVlans = @($intent.StorageVLANs | Where-Object { "$_" } | ForEach-Object { "$_" })
            managementVlan = (ConvertTo-Whole $intent.ManagementVLAN) })
    }
}

# The VLAN tag of the management network, 0 when there is none. It is noted in the intent, or on the virtual network
# card of this server, or on the port itself.
function Read-OldVlan([int]$Index, $Intents) {
    foreach ($intent in @($Intents)) { if ([int]$intent.managementVlan -gt 0) { return [int]$intent.managementVlan } }
    $port = Get-NetAdapter -InterfaceIndex $Index
    $mac = "$($port.MacAddress)" -replace '[^0-9A-Fa-f]', ''
    $card = @(Get-VMNetworkAdapter -ManagementOS @Quiet | Where-Object { "$($_.MacAddress)" -eq $mac })[0]
    if ($card -and "$($card.IsolationSetting.IsolationMode)" -eq 'Vlan') {
        $vlan = ConvertTo-Whole $card.IsolationSetting.DefaultIsolationID
        if ($vlan -gt 0) { return $vlan }
    }
    if ($card -and "$($card.VlanSetting.OperationMode)" -eq 'Access') { return (ConvertTo-Whole $card.VlanSetting.AccessVlanId) }
    return (ConvertTo-Whole $port.VlanID)
}

# The management network: it is the one with the default gateway. The addresses of the cluster itself can lie on this
# node too; they are kept apart (shared), so that they are not taken for the address of the node.
function Read-OldNetwork($Intents) {
    $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' |
        Sort-Object { [int]$_.RouteMetric + [int]$_.InterfaceMetric } | Select-Object -First 1
    $shared = @(Get-ClusterResource | Where-Object { "$($_.ResourceType)" -eq 'IP Address' } |
            ForEach-Object { "$(($_ | Get-ClusterParameter -Name Address).Value)" })
    $own = @(Get-NetIPAddress -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4 |
            Where-Object { $shared -notcontains "$($_.IPAddress)" })[0]
    $nodes = foreach ($node in @(Get-ClusterNode | Sort-Object Name)) {
        $all = @(Get-ClusterNetworkInterface -Node "$($node.Name)" @Quiet | ForEach-Object { "$($_.Address)" } |
                Where-Object { Test-IpText $_ })
        $here = @($all | Where-Object { Test-SameNetwork $_ "$($own.IPAddress)" $own.PrefixLength })[0]
        New-Row ([ordered]@{ name = "$($node.Name)"; state = "$($node.State)"; address = "$here" })
    }
    $dns = @((Get-DnsClientServerAddress -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4).ServerAddresses |
            ForEach-Object { "$_" })
    return New-Row ([ordered]@{ address = "$($own.IPAddress)"; prefix = [int]$own.PrefixLength; gateway = "$($route.NextHop)"; dns = $dns
        vlan = (Read-OldVlan $route.InterfaceIndex $Intents); shared = $shared; nodes = @($nodes) })
}

# The ports of this node: where each card sits, what it carries, its jumbo frames and its RDMA.
function Read-OldPorts($Intents) {
    foreach ($port in @(Get-PortList)) {
        $mine = @($Intents | Where-Object { @($_.ports) -contains $port.Name })
        $jumbo = "$(@(Get-NetAdapterAdvancedProperty -Name $port.Name -RegistryKeyword '*JumboPacket' @Quiet)[0].RegistryValue)"
        $rdma = [bool](Get-NetAdapterRdma -Name $port.Name @Quiet).Enabled
        $code = "$(@(Get-NetAdapterAdvancedProperty -Name $port.Name -RegistryKeyword '*NetworkDirectTechnology' @Quiet)[0].RegistryValue)"
        $rdmaKind = "$(@{ '1' = 'iWARP'; '3' = 'RoCE'; '4' = 'RoCEv2' }[$code])"
        New-Row ([ordered]@{ name = $port.Name; card = $port.Card; chip = $port.Chip; place = $port.Place; mac = $port.Mac
            link = $port.Link; speed = $port.Speed
            maker = $port.Maker; driver = $port.Driver; jumbo = $jumbo; rdma = $rdma; rdmaKind = $rdmaKind
            roles = @($mine | ForEach-Object { $_.types } | Where-Object { $_ }) })
    }
}

# The volumes and the drives. Part 4 looks at this before it erases a drive:
#   bad    a volume is not online: the cluster may still need the drives of the new node, so they are not erased
#   weak   a volume has lost a copy of its data: this is normal when a node was taken out, but it must be known
function Read-OldStorage {
    $volumes = foreach ($volume in @(Get-ClusterSharedVolume | Sort-Object Name)) {
        $room = @($volume.SharedVolumeInfo)[0].Partition
        New-Row ([ordered]@{ name = "$($volume.Name)"; state = "$($volume.State)"
            sizeGB = [long]($room.Size / 1GB); usedGB = [long]($room.UsedSpace / 1GB) })
    }
    $disks = @(Get-VirtualDisk)
    $bad = @($volumes | Where-Object { $_.state -ne 'Online' } | ForEach-Object { "the volume $($_.name) is $($_.state)" })
    $bad += @($disks | Where-Object { "$($_.HealthStatus)" -eq 'Unhealthy' } |
            ForEach-Object { "the virtual disk $($_.FriendlyName) is unhealthy" })
    if (@($volumes).Count -eq 0) { $bad += 'no volume of the cluster could be read' }
    $weak = @($disks | Where-Object { "$($_.HealthStatus)" -eq 'Warning' } | ForEach-Object { "$($_.FriendlyName)" })
    $pooled = @(Get-StoragePool -IsPrimordial $false | Get-PhysicalDisk | ForEach-Object { "$($_.UniqueId)" })
    # Windows lists this server twice as a storage node: once for itself and once in the cluster. Both are asked.
    $me = @(Get-StorageNode | Where-Object { ("$($_.Name)" -split '\.')[0] -eq $env:COMPUTERNAME })
    $own = @($me | ForEach-Object { Get-PhysicalDisk -StorageNode $_ -PhysicallyConnected @Quiet } |
            Where-Object { $pooled -contains "$($_.UniqueId)" } | Sort-Object UniqueId -Unique)
    $store = @($own | Where-Object { "$($_.Usage)" -ne 'Journal' })   # a drive that serves as cache holds no data of its own
    $drives = @($own | Group-Object { "$($_.MediaType) $([long]($_.Size / 1GB)) GB" } | ForEach-Object { "$($_.Count) x $($_.Name)" })
    return New-Row ([ordered]@{ volumes = @($volumes); bad = $bad; weak = $weak; drives = $drives
        media = @($own | ForEach-Object { "$($_.MediaType)" } | Sort-Object -Unique)
        rawGB = [long](($store | Measure-Object -Property Size -Sum).Sum / 1GB) })
}

# What the VMs will need on the new cluster: memory, virtual switches and VLANs. The names of the VMs are not kept.
function Read-OldVms($Nodes) {
    $count = 0; $memory = [double]0; $vlans = @(); $switches = @(); $unread = @()
    foreach ($node in @($Nodes | Where-Object { $_.state -eq 'Up' })) {
        Write-Say "Reading the VMs of $($node.name) ..."
        try { if ($node.name -eq $env:COMPUTERNAME) { $vms = @(Get-VM) } else { $vms = @(Get-VM -ComputerName $node.name) } }
        catch { $unread += $node.name; continue }
        foreach ($vm in $vms) {
            $count++
            if ($vm.MemoryAssigned -gt $vm.MemoryStartup) { $memory += $vm.MemoryAssigned } else { $memory += $vm.MemoryStartup }
            foreach ($card in @($vm.NetworkAdapters)) {
                if ("$($card.SwitchName)") { $switches += "$($card.SwitchName)" }
                if ("$($card.VlanSetting.OperationMode)" -eq 'Access') { $vlans += (ConvertTo-Whole $card.VlanSetting.AccessVlanId) }
                if ("$($card.IsolationSetting.IsolationMode)" -eq 'Vlan') {
                    $vlans += (ConvertTo-Whole $card.IsolationSetting.DefaultIsolationID)
                }
            }
        }
    }
    return New-Row ([ordered]@{ count = $count; memoryGB = [long]($memory / 1GB); switches = @($switches | Sort-Object -Unique)
        vlans = @($vlans | Where-Object { $_ -gt 0 } | Sort-Object -Unique); unread = $unread })
}

# Where this cluster is registered in Azure, and the proxy through which this node reaches Azure (empty = none).
function Read-OldAzure {
    $ErrorActionPreference = 'Continue'
    $agent = Get-ArcAgent
    $proxy = "$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' @Quiet).HTTPS_PROXY)"
    if (-not $proxy -and (Test-Path $ArcAgent)) { $proxy = "$(Read-Try { & $ArcAgent config get proxy.url 2>$null })".Trim() }
    if ($proxy -notmatch '^https?://') { $proxy = '' }
    return New-Row ([ordered]@{ tenant = "$($agent.tenantId)"; subscription = "$($agent.subscriptionId)"; group = "$($agent.resourceGroup)"
        region = "$($agent.location)"; proxy = $proxy })
}

# Is there a computer account of this name in the domain? yes, no, or unknown when the domain could not be asked.
function Get-DomainAccount([string]$Name) {
    try {
        $found = ([adsisearcher]"(&(objectCategory=computer)(sAMAccountName=$Name`$))").FindOne()
        if ($null -ne $found) { return 'yes' } else { return 'no' }
    }
    catch { return 'unknown' }
}

# The next free name in the row of the nodes: NODE05 after NODE01 to NODE04. Nothing when the names form no row.
function Get-NameProposal([string[]]$Names) {
    $rows = foreach ($name in $Names) {
        if ($name -match '^(.*?)(\d+)(\D*)$') { New-Row ([ordered]@{ a = $Matches[1]; n = $Matches[2]; z = $Matches[3] }) }
    }
    $rows = @($rows)
    if ($rows.Count -ne $Names.Count -or @($rows | Group-Object { "$($_.a)|$($_.z)" }).Count -ne 1) { return '' }
    $last = [long](@($rows | ForEach-Object { [long]$_.n } | Measure-Object -Maximum).Maximum)
    foreach ($step in 1..20) {
        $name = $rows[0].a + ("$($last + $step)").PadLeft($rows[0].n.Length, '0') + $rows[0].z
        if ($name.Length -le 15 -and (Get-DomainAccount $name) -ne 'yes') { return $name }
    }
    return ''
}

# Asks for a computer name until it is one that Azure Local takes and that is free. With -Open, Enter leaves it open.
function Read-NewName([string]$Question, [string]$Proposal, [string[]]$Known, [switch]$Open) {
    while ($true) {
        $name = Read-Text $Question $Proposal
        if (-not $name -and $Open) { return '' }
        if ($name -notmatch '^[A-Za-z0-9]([A-Za-z0-9-]{0,13}[A-Za-z0-9])?$' -or $name -match '^\d+$') {
            Write-Note 'A name has 1 to 15 characters: letters, digits and the hyphen. No underscore, and not digits alone.'
            continue
        }
        if ($Known -contains $name) { Write-Note "$name is in use in the current cluster. Please take another name."; continue }
        $there = Get-DomainAccount $name
        if ($there -eq 'no') { return $name }
        if ($there -eq 'unknown') {
            Write-Note "The domain could not be asked. Please make sure yourself that $name is free."
            return $name
        }
        Write-Note "The domain already has a computer account $name. The deployment joins the node to the domain and fails on it."
        if (Confirm-Change "Take $name anyway, and delete that account before the deployment?") { return $name }
    }
}

# Asks for the first of $Count free addresses in a row, until all of them are in the management network and free.
function Read-NewAddress([string]$Question, [string]$Proposal, $Network, [string[]]$Taken, [int]$Count = 1, [switch]$Open) {
    while ($true) {
        $first = Read-Text $Question $Proposal
        if (-not $first -and $Open) { return '' }
        if (-not (Test-IpText $first)) { Write-Note 'Please type an address such as 10.0.0.15.'; continue }
        $all = @(0..($Count - 1) | ForEach-Object { ConvertFrom-IpNumber ((ConvertTo-IpNumber $first) + $_) })
        $out = @($all | Where-Object { -not (Test-SameNetwork $_ $Network.address $Network.prefix) })
        if ($out.Count -gt 0) {
            Write-Note "$($out -join ', ') is not in the management network of $($Network.address)/$($Network.prefix)."
            continue
        }
        $held = @($all | Where-Object { $Taken -contains $_ })
        if ($held.Count -gt 0) {
            Write-Note "$($held -join ', ') belongs to the current cluster, the gateway, a DNS server or the new node."
            continue
        }
        Write-Say "Looking whether $first $(if ($Count -gt 1) { "to $($all[-1]) are" } else { 'is' }) free ..."
        $used = @($all | Where-Object { Test-AddressUsed $_ })
        if ($used.Count -eq 0) { return $first }
        Write-Note "A computer answers at $($used -join ', ')."
        if ($Count -eq 1 -and (Confirm-Change 'Is that the new node itself?')) { return $first }
    }
}

# Asks for a value until it has the right form.
function Read-Value([string]$Question, [string]$Proposal, [string]$Pattern) {
    while ($true) {
        $value = Read-Text $Question $Proposal
        if ($value -match $Pattern) { return $value }
        Write-Note 'This does not look right. Please type it again.'
    }
}

# All questions about the new node. $Before holds the answers of an earlier run. All of them are proposed again: whoever runs
# part 1 a second time and only presses Enter gets the same plan. One word more is needed when the new node already answers at
# its address: yes, it is the new node.
function Read-NewAnswers($Network, [string]$Cluster, $Azure, $Before) {
    $earlier = { param($name, $else) if ($Before) { "$($Before.$name)" } else { "$else" } }
    Write-Head 'The new node. Enter takes the value in [ ].'
    if ($Before) { Write-Say 'There is a plan already. The values in [ ] are the answers that you gave then.' }
    Write-Note ('Take no address from the range that was reserved for the current cluster when it was deployed. ' +
        'Some of those addresses do not answer, so they only look free.')
    $names = @($Network.nodes | ForEach-Object { $_.name }) + $Cluster
    $taken = @(@($Network.nodes | ForEach-Object { $_.address }) + @($Network.shared) + $Network.gateway + @($Network.dns) |
            Where-Object { $_ })
    $idea = "$($Before.name)"
    if (-not $idea) { $idea = Get-NameProposal @($Network.nodes | ForEach-Object { $_.name }) }
    $name = Read-NewName 'Computer name of the new node' $idea $names
    $address = Read-NewAddress 'Fixed address of the new node' "$($Before.address)" $Network $taken
    do { $vlan = Read-Text 'VLAN tag of the management network (0 = none)' (& $earlier 'vlan' $Network.vlan) }
    until ($vlan -match '^\d{1,4}$' -and [int]$vlan -le 4094)
    $new = Read-NewName 'Name of the new cluster (Enter = decide later)' "$($Before.cluster)" ($names + $name) -Open
    $ask = 'First of 6 free addresses in a row for the new cluster (Enter = decide later)'
    $start = Read-NewAddress $ask "$($Before.rangeStart)" $Network ($taken + $address) 6 -Open
    $end = ''
    if ($start) { $end = ConvertFrom-IpNumber ((ConvertTo-IpNumber $start) + 5) }
    $id = '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$'
    $tenant = Read-Value 'Azure tenant ID' (& $earlier 'tenant' $Azure.tenant) $id
    $subscription = Read-Value 'Azure subscription ID' (& $earlier 'subscription' $Azure.subscription) $id
    $region = (Read-Value 'Azure region' (& $earlier 'region' $Azure.region) '^[A-Za-z0-9 ]{4,30}$').ToLower() -replace '\s', ''
    $group = "$($Before.group)"
    if (-not $group) { $group = "rg-$(if ($new) { $new } else { $name })".ToLower() }
    $current = "$($Azure.group)"
    if (-not $current) { $current = 'a group that could not be read' }
    $group = Read-Value "Resource group for the NEW cluster (the current cluster is in $current)" $group '^[\w().-]{0,89}[\w()-]$'
    $shown = & $earlier 'proxy' $Azure.proxy
    if (-not $shown) { $shown = 'none' }
    $proxy = Read-Value 'Proxy to the internet, such as http://proxy:8080, or none' $shown '^(none|https?://\S+)$'
    if ($proxy -eq 'none') { $proxy = '' }
    if ($proxy -and -not $new) {
        Write-Note ('With a proxy, part 6 needs the name of the new cluster. When you have decided it, run part 1 again and ' +
            'copy the plan to the new node.')
    }
    return New-Row ([ordered]@{ name = $name; address = $address; vlan = [int]$vlan; cluster = $new; rangeStart = $start; rangeEnd = $end
        tenant = $tenant; subscription = $subscription; region = $region; group = $group; proxy = $proxy })
}

# The values for the Azure portal, in the order of the pages there.
function Write-PortalValues($Plan) {
    $new = $Plan.new; $net = $Plan.network; $open = '(still to be decided)'
    $cluster = $new.cluster; $start = $new.rangeStart; $end = $new.rangeEnd
    if (-not $cluster) { $cluster = $open }
    if (-not $start) { $start = $open; $end = $open }
    $lines = @("VALUES FOR THE AZURE PORTAL (Azure Local: deploy a cluster), written $($Plan.written)"
        ''
        'PAGE BASICS'
        "  Subscription          $($new.subscription)"
        "  Resource group        $($new.group)"
        "  Instance name         $cluster"
        "  Region                $($new.region)"
        '  Cluster options       Standard, with Storage Spaces Direct'
        "  Machine               $($new.name)"
        ''
        'PAGE CONFIGURATION'
        "  Domain                $($Plan.old.domain)"
        '  OU and account        an OU of its own and a deployment account, made before with New-HciAdObjectsPreCreation'
        ''
        'PAGE NETWORKING'
        '  Take the same groups of traffic and the same intent names as in the current cluster. The virtual switch of'
        '  the VMs then has the same name, and the VMs can move without a change.')
    foreach ($intent in @($Plan.intents)) {
        $ports = @($Plan.ports | Where-Object { @($intent.ports) -contains $_.name })
        $rdma = @($ports | ForEach-Object { if ($_.rdma) { "on $($_.rdmaKind)".Trim() } else { 'off' } } | Sort-Object -Unique) -join ', '
        $jumbo = @($ports | ForEach-Object { $_.jumbo } | Where-Object { $_ } | Sort-Object -Unique) -join ', '
        $lines += "  Intent                $($intent.name): $(@($intent.types) -join ' + ') on $(@($intent.ports) -join ', ')"
        $vlans = ''
        if (@($intent.storageVlans).Count -gt 0) { $vlans = ", storage VLANs $(@($intent.storageVlans) -join ', ')" }
        $lines += "                        jumbo frames $jumbo, RDMA $rdma$vlans"
    }
    $lines += @('  IP allocation         Manual'
        "  Starting IP           $start"
        "  Ending IP             $end"
        "  Subnet mask           $(ConvertTo-Mask $net.prefix)"
        "  Default gateway       $($net.gateway)"
        "  DNS servers           $(@($net.dns) -join ', ')"
        ''
        'THE NEW NODE'
        "  Name and address      $($new.name), $($new.address)/$($net.prefix), VLAN $($new.vlan)"
        ''
        'FOR MOVING THE VMS LATER'
        "  Virtual switches      $(@($Plan.vms.switches) -join ', ')"
        "  VLANs of the VMs      $(@($Plan.vms.vlans) -join ', ')   (the switch ports of the new node must carry them)"
        "  VMs now               $($Plan.vms.count), with $($Plan.vms.memoryGB) GB of memory together"
        "  Data in the volumes   $((@($Plan.storage.volumes) | Measure-Object -Property usedGB -Sum).Sum) GB"
        "  A current node has    $($Plan.old.memoryGB) GB of memory and $(@($Plan.storage.drives) -join ', ')"
        "  Room in the new one   about $([long]($Plan.storage.rawGB / 2)) GB when it is built the same (each piece of data is kept twice)")
    Set-Content -LiteralPath $PortalFile -Value $lines -Encoding UTF8
}

# What was read, on the screen, with the points that need a decision.
function Show-OldCluster($Plan) {
    $net = $Plan.network
    Write-Head "Cluster $($Plan.old.cluster), Azure Local $($Plan.old.build), $($Plan.old.model)"
    Write-Rows @($net.nodes | Select-Object @{ n = 'Node'; e = { $_.name } }, @{ n = 'State'; e = { $_.state } },
        @{ n = 'Address'; e = { $_.address } })
    Write-Rows @($Plan.ports | Select-Object @{ n = 'Port'; e = { $_.name } }, @{ n = 'Carries'; e = { @($_.roles) -join ', ' } },
        @{ n = 'Link'; e = { if ($_.link) { $_.speed } else { 'no link' } } }, @{ n = 'Card'; e = { $_.card } })
    Write-Say "Network       $($net.address)/$($net.prefix), gateway $($net.gateway), DNS $(@($net.dns) -join ', '), VLAN $($net.vlan)"
    Write-Say "Virtual switch of the VMs  $(@($Plan.vms.switches) -join ', ')"
    Write-Say "VMs           $($Plan.vms.count) with $($Plan.vms.memoryGB) GB of memory; this node has $($Plan.old.memoryGB) GB"
    Write-Say "Data drives   $(@($Plan.storage.drives) -join ', ') in this node"
    foreach ($node in @($net.nodes | Where-Object { $_.state -ne 'Up' })) { Write-Note "$($node.name) is $($node.state) in this cluster." }
    foreach ($node in @($Plan.vms.unread)) { Write-Note "The VMs of $node could not be read." }
    foreach ($why in @($Plan.storage.bad)) { Write-Note "$why. Part 4 erases no drive until this is repaired and part 1 has run again." }
    if (@($Plan.storage.weak).Count -gt 0) {
        Write-Note ("One copy of the data is missing in: $(@($Plan.storage.weak) -join ', '). This is normal after a node was " +
            'taken out. Make a backup of the VMs before part 4.')
    }
    if (@($Plan.storage.media) -contains 'HDD') {
        Write-Note ('This node has hard disks. A cluster of one node takes no hard disks, only SSD or NVMe drives. ' +
            'Please tell us if the new node has hard disks too.')
    }
}

# What the administrator does next, with the real values, for the console of the new node.
function Show-NextStep($Plan) {
    $net = $Plan.network; $new = $Plan.new
    Write-Head 'NEXT: at the console of the NEW node, in PowerShell (SConfig: number 15), one line after the other'
    Write-Say 'Only when the new node has no network yet. The first line shows the names of its ports:'
    Write-Say '    Get-NetAdapter -Physical'
    if ([int]$new.vlan -gt 0) { Write-Say "    Set-NetAdapter -Name '<its management port>' -VlanID $($new.vlan) -Confirm:`$false" }
    $values = "-IPAddress $($new.address) -PrefixLength $($net.prefix) -DefaultGateway $($net.gateway)"
    Write-Say "    New-NetIPAddress -InterfaceAlias '<its management port>' $values"
    Write-Say 'Then get the folder with the plan from this server, and start part 2:'
    Write-Say "    net use '\\$($net.address)\c`$' * /user:$($Plan.old.domain)\<your administrator>"
    Write-Say "    robocopy '\\$($net.address)\c`$\$(($Folder -split '\\', 2)[1])' $Folder"
    Write-Say "    powershell -ExecutionPolicy Bypass -File $Folder\AzLocal-NextNode.ps1 -Part 2"
}

function Invoke-Part1 {
    if ("$((Get-Service -Name ClusSvc @Quiet).Status)" -ne 'Running') {
        throw 'this server is no node of a running cluster. Part 1 runs on a node of the current cluster'
    }
    $before = $null
    if (Test-Path $PlanFile) { $before = (Read-Try { Get-Content -LiteralPath $PlanFile -Raw | ConvertFrom-Json }).new }
    $windows = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $system = Get-CimInstance Win32_ComputerSystem
    Write-Say 'Reading the cluster ...'
    $intents = @(Read-Try { Read-OldIntents } @())
    if ($intents.Count -eq 0) { Write-Note 'No network intent could be read. What each port carries is not in the plan then.' }
    $network = Read-OldNetwork $intents
    $plan = New-Row ([ordered]@{ about = 'The plan for the new node. AzLocal-NextNode.ps1, part 1, wrote it. It holds no password.'
        written = Get-Stamp
        old = New-Row ([ordered]@{ cluster = "$((Get-Cluster).Name)"; node = $env:COMPUTERNAME; domain = "$($system.Domain)"
            model = "$($system.Model)"
            serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim(); memoryGB = [long]($system.TotalPhysicalMemory / 1GB)
            build = "$($windows.DisplayVersion) ($($windows.CurrentBuildNumber).$($windows.UBR))" })
        network = $network; intents = $intents; ports = @(Read-OldPorts $intents); storage = (Read-OldStorage)
        vms = (Read-OldVms $network.nodes)
        time = $null; new = $null })
    # The new node is in no domain yet, so it needs a time server: the DNS servers of a domain usually are one.
    $clocks = @(@($network.dns) | Where-Object { $null -ne (Get-ClockOffset $_) })
    if ($clocks.Count -eq 0) {
        $clocks = @($network.dns)
        Write-Note 'No DNS server answers as a time server. Part 5 checks the clock of the new node.'
    }
    $plan.time = New-Row ([ordered]@{ zone = "$((Get-TimeZone).Id)"; servers = $clocks })
    Show-OldCluster $plan
    $plan.new = Read-NewAnswers $network $plan.old.cluster (Read-OldAzure) $before
    Set-Content -LiteralPath $PlanFile -Value (ConvertTo-Json -InputObject $plan -Depth 8) -Encoding UTF8
    Write-PortalValues $plan
    Write-Head 'Part 1 is done. Nothing was changed in the cluster.'
    Write-Ok "The plan                     $PlanFile"
    Write-Ok "The values for the portal    $PortalFile"
    Show-NextStep $plan
}
#endregion
