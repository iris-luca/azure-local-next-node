# Runs all parts of AzLocal-NextNode.ps1 against a made-up server. Every command that could change this computer is replaced by a stand-in
# that changes only the made-up server ($Sim). A guard reads the syntax tree and stops when a changing command has no stand-in.
#   powershell -File standin.ps1                      all cases            -Only 3   the cases of part 3 (5 = parts 5 and 6)
#   powershell -File standin.ps1 -Samples <folder>    no test: writes the example screens of the guide into this folder
param([string]$Script = (Join-Path (Split-Path $PSScriptRoot) 'AzLocal-NextNode.ps1'), [string]$Work = '', [string]$Only = '', [string]$Samples = '', [switch]$Show)
if (-not $Work) { $Work = Join-Path $env:TEMP "standin-$PID" }
$null = New-Item -ItemType Directory -Path $Work -Force
$lines = @(Get-Content -LiteralPath $Script)
$cut = [array]::IndexOf($lines, @($lines | Where-Object { $_ -like '#region START*' })[0])
$body = @($lines[0..($cut - 1)] | Where-Object { $_ -notlike '#Requires*' }) -join "`n"
$startText = @($lines[$cut..($lines.Count - 1)]) -join "`n"
if ($Samples) {   # the examples show the real folder: these three stand-ins lead C:\AzLocal to the work folder
    . ([scriptblock]::Create($body)) -Folder 'C:\AzLocal'
    function Set-Content { param($LiteralPath, $Value, $Encoding) Microsoft.PowerShell.Management\Set-Content -LiteralPath $LiteralPath.Replace('C:\AzLocal', $Work) -Value $Value -Encoding UTF8 }
    function Get-Content { param($LiteralPath, [switch]$Raw) Microsoft.PowerShell.Management\Get-Content -LiteralPath $LiteralPath.Replace('C:\AzLocal', $Work) -Raw:$Raw }
}
else { . ([scriptblock]::Create($body)) -Folder $Work }

# ---------------------------------------------------------------- the made-up server
function New-Machine([string]$Kind) {
    $script:Sim = @{ Kind = $Kind; Log = @(); Answers = New-Object System.Collections.Queue; Screen = @(); Shown = @(); Cluster = 'OLDCL'; Used = @('10.20.30.1', '10.20.30.10'); DomainNames = @('NODE01', 'NODE02', 'NODE03', 'NODE05')
        Name = 'WIN-ABC'; Pending = 'WIN-ABC'; Serial = 'NEWTAG1'; Product = 'Azure Stack HCI'; Build = 26100; InDomain = $false; ClusDb = $false; ClusSvc = ''; Vms = 0
        Model = 'PowerEdge R650'; Memory = 512GB; Unread = 'NODE03'; Lock = 0; Zone = 'Pacific Standard Time'; TimeType = 'NTP'; NtpServer = 'time.windows.com,0x8'; Clock = 0.4; Arc = ''; ArcAfter = 'Connected'; ArcCommand = $true; Restarted = 0
        AddressState = 'Preferred'; Intents = 'yes'; VolumeState = 'Online'; DiskHealth = 'Healthy'; Sticky = @(); Tcp = $true; Session = 1; Proxy = ''; ArcPlace = @('22222222-2222-2222-2222-222222222222', 'rg-newcl', 'eastus'); NoKeyboard = $false; Asked = 0; SlowLink = $false; Freed = @()
        Ports = @(
            @{ Name = 'Ethernet 4'; Desc = 'Mellanox ConnectX-5 Adapter #2'; Pnp = 'PCI\VEN_15B3&DEV_1017&SUBSYS_1'; Seg = 0; Bus = 59; Dev = 0; Fn = 1; Status = 'Up'; Mac = '00-00-5E-00-53-04'; Vlan = 0; Index = 14; Maker = 'NVIDIA'; Dhcp = 'Enabled'; Ips = @() }
            @{ Name = 'Port2'; Desc = 'Broadcom NetXtreme'; Pnp = 'PCI\VEN_14E4&DEV_16D7&SUBSYS_1'; Seg = 0; Bus = 26; Dev = 0; Fn = 0; Status = 'Up'; Mac = '00-00-5E-00-53-01'; Vlan = 0; Index = 11; Maker = 'Broadcom Inc'; Dhcp = 'Enabled'; Ips = @('10.20.30.99/24 Dhcp') }
            @{ Name = 'Port1'; Desc = 'Broadcom NetXtreme #2'; Pnp = 'PCI\VEN_14E4&DEV_16D7&SUBSYS_1'; Seg = 0; Bus = 26; Dev = 0; Fn = 1; Status = 'Up'; Mac = '00-00-5E-00-53-02'; Vlan = 0; Index = 12; Maker = 'Broadcom Inc'; Dhcp = 'Enabled'; Ips = @() }
            @{ Name = 'Ethernet 3'; Desc = 'Mellanox ConnectX-5 Adapter'; Pnp = 'PCI\VEN_15B3&DEV_1017&SUBSYS_1'; Seg = 0; Bus = 59; Dev = 0; Fn = 0; Status = 'Disconnected'; Mac = '00-00-5E-00-53-03'; Vlan = 0; Index = 13; Maker = 'NVIDIA'; Dhcp = 'Enabled'; Ips = @() }
            @{ Name = 'Ethernet'; Desc = 'Remote NDIS Compatible Device'; Pnp = 'USB\VID_413C'; Seg = 0; Bus = 0; Dev = 0; Fn = 0; Status = 'Up'; Mac = '00-00-5E-00-53-09'; Vlan = 0; Index = 19; Maker = 'Microsoft'; Dhcp = 'Enabled'; Ips = @() })
        Routes = @(@{ If = 11; Hop = '10.20.30.1' }); Dns = @{ 11 = @('10.20.30.5') }
        Drives = @(
            @{ Id = '0'; Uid = 'U0'; Size = 446GB; Media = 'SSD'; Bus = 'SATA'; Model = 'DELLBOSS VD'; Boot = $true; Style = 'GPT'; Parts = 4; Pool = ''; CanPool = $false }
            @{ Id = '1'; Uid = 'U1'; Size = 1788GB; Media = 'SSD'; Bus = 'NVMe'; Model = 'NVMe A'; Boot = $false; Style = ''; Parts = 0; Pool = 'S2D on OLDCL'; CanPool = $false }
            @{ Id = '2'; Uid = 'U2'; Size = 1788GB; Media = 'SSD'; Bus = 'NVMe'; Model = 'NVMe A'; Boot = $false; Style = ''; Parts = 0; Pool = 'S2D on OLDCL'; CanPool = $false }
            @{ Id = '3'; Uid = 'U3'; Size = 1788GB; Media = 'SSD'; Bus = 'NVMe'; Model = 'NVMe A'; Boot = $false; Style = 'GPT'; Parts = 2; Pool = ''; CanPool = $false }
            @{ Id = '4'; Uid = 'U4'; Size = 1788GB; Media = 'SSD'; Bus = 'NVMe'; Model = 'NVMe A'; Boot = $false; Style = 'RAW'; Parts = 0; Pool = ''; CanPool = $true }
            @{ Id = '7'; Uid = 'U7'; Size = 32GB; Media = 'Unspecified'; Bus = 'USB'; Model = 'Backup stick'; Boot = $false; Style = 'MBR'; Parts = 1; Pool = ''; CanPool = $false }
            @{ Id = '8'; Uid = 'U8'; Size = 900GB; Media = 'Unspecified'; Bus = 'iSCSI'; Model = 'SAN LUN'; Boot = $false; Style = 'GPT'; Parts = 1; Pool = ''; CanPool = $false }
            @{ Id = ''; Uid = 'X1'; Size = 1788GB; Media = 'SSD'; Bus = 'NVMe'; Model = 'NVMe of another node'; Boot = $false; Style = ''; Parts = 0; Pool = 'S2D on OLDCL'; CanPool = $false })
        Discs = 0; Broken = @(); SecureBoot = $true; Tpm = $true }
    if ($Kind -eq 'old') {
        $Sim.Name = 'NODE01'; $Sim.Pending = 'NODE01'; $Sim.Serial = 'OLDTAG1'; $Sim.InDomain = $true; $Sim.ClusSvc = 'Running'; $Sim.Build = 25398; $Sim.Zone = 'Eastern Standard Time'; $Sim.Arc = 'Connected'
        $names = @{ 11 = 'pNIC01'; 12 = 'pNIC02'; 13 = 'SMB01'; 14 = 'SMB02' }
        foreach ($p in $Sim.Ports) { if ($names[$p.Index]) { $p.Name = $names[$p.Index]; $p.Status = 'Up'; $p.Dhcp = 'Disabled' } }
        $Sim.Routes = @(@{ If = 30; Hop = '10.20.30.1' }); $Sim.Dns = @{ 30 = @('10.20.30.5', '10.20.30.6') }
        $Sim.Virtual = @{ Name = 'vManagement(mgmt)'; Mac = '00-00-5E-00-53-30'; Index = 30; Vlan = 0; Ips = @('10.20.30.20/24 Manual', '10.20.30.11/24 Manual') }
        $Sim.Used += '10.20.30.11', '10.20.30.12', '10.20.30.13', '10.20.30.20', '10.20.30.47'
    }
}
function Add-Log([string]$t) { $script:Sim.Log += $t }
function Get-FakePort($If) { @($Sim.Ports | Where-Object { $_.Index -eq [int]$If })[0] }

# ---------------------------------------------------------------- stand-ins: the screen and the keyboard
function Write-Host { param([Parameter(Position = 0)]$Object = '', $ForegroundColor) $script:Sim.Screen += "$Object"; $script:Sim.Shown += [pscustomobject]@{ color = "$ForegroundColor"; text = "$Object"; typed = $null }; if ($Show) { [Console]::WriteLine("$Object") } }
function Read-Host { param($Prompt) $Sim.Asked++; if ($Sim.NoKeyboard) { if ($Sim.Asked -gt 50) { throw 'ENDLESS' }; return $null }; if ($Sim.Answers.Count -eq 0) { throw "NO ANSWER LEFT FOR: $Prompt" }; $a = $Sim.Answers.Dequeue(); $script:Sim.Screen += "$Prompt : $a"; $script:Sim.Shown += [pscustomobject]@{ color = ''; text = "${Prompt}: "; typed = "$a" }; if ($Show) { [Console]::WriteLine("$Prompt : $a") }; return $a }
function Start-Sleep { param($Seconds, $Milliseconds) }
function Start-Transcript { param($Path, [switch]$Append) }
function Stop-Transcript { }

# ---------------------------------------------------------------- stand-ins: reads
function Get-Item { param($LiteralPath, [switch]$Force) }
function Test-Path { param([Parameter(Position = 0)]$Path, $LiteralPath) $p = "$Path$LiteralPath"; if ($p -like '*CLUSDB') { return $Sim.ClusDb }; if ($p -like '*azcmagent.exe') { return [bool]$Sim.Arc }; if ($p -like 'HKLM:*') { return [bool]$Sim.Lock }; return (Microsoft.PowerShell.Management\Test-Path -LiteralPath $p.Replace('C:\AzLocal', $Work)) }
function Get-ItemProperty { [CmdletBinding()] param([Parameter(Position = 0)]$Path)
    switch -Wildcard ($Path) {
        '*Windows NT\CurrentVersion' { return [pscustomobject]@{ ProductName = $Sim.Product; CurrentBuildNumber = "$($Sim.Build)"; DisplayVersion = $(if ($Sim.Build -lt 26100) { '23H2' } else { '24H2' }); UBR = 1 } }
        '*W32Time\Parameters' { return [pscustomobject]@{ Type = $Sim.TimeType; NtpServer = $Sim.NtpServer } }
        '*WindowsUpdate\AU' { if ($Sim.Lock) { return [pscustomobject]@{ NoAutoUpdate = 1 } }; return }
        '*ComputerName\ComputerName' { return [pscustomobject]@{ ComputerName = $Sim.Pending } }
        '*Session Manager\Environment' { return [pscustomobject]@{ HTTPS_PROXY = $Sim.Proxy } }
        default { throw "no stand-in for the registry key $Path" }
    } }
function Get-CimInstance { [CmdletBinding()] param([Parameter(Position = 0)]$ClassName) switch ($ClassName) {
        'Win32_ComputerSystem' { return [pscustomobject]@{ PartOfDomain = $Sim.InDomain; Domain = $(if ($Sim.InDomain) { 'corp.example' } else { 'WORKGROUP' }); Model = $Sim.Model; TotalPhysicalMemory = $Sim.Memory } }
        'Win32_BIOS' { return [pscustomobject]@{ SerialNumber = $Sim.Serial } }
        'Win32_CDROMDrive' { return @(1..2 | Where-Object { $_ -le $Sim.Discs } | ForEach-Object { [pscustomobject]@{ MediaLoaded = $true } }) }
        default { throw "no stand-in for the class $ClassName" } } }
function Get-Service { [CmdletBinding()] param($Name) if ($Sim.ClusSvc) { [pscustomobject]@{ Status = $Sim.ClusSvc } } }
function Get-Process { param($Id) [pscustomobject]@{ ProcessName = 'powershell'; SessionId = $Sim.Session } }
function Get-TimeZone { [pscustomobject]@{ Id = $Sim.Zone } }
function Get-NetAdapterHardwareInfo { [CmdletBinding()] param() foreach ($p in $Sim.Ports) { if ($p.NoPlace) { continue }; [pscustomobject]@{ Name = $p.Name; SegmentNumber = $p.Seg; BusNumber = $p.Bus; DeviceNumber = $p.Dev; FunctionNumber = $p.Fn } } }
function Get-NetAdapter { [CmdletBinding()] param([switch]$Physical, $InterfaceIndex, $Name)
    $all = @($Sim.Ports); if ($Sim.Virtual -and -not $Physical) { $all += $Sim.Virtual }
    foreach ($p in $all) { if ($InterfaceIndex -and $p.Index -ne $InterfaceIndex) { continue }
        $status = "$($p.Status)"; if ($InterfaceIndex -and $p.Down) { $p.Down--; $status = 'Disconnected' }   # a port whose VLAN was changed comes up again after some looks at it
        [pscustomobject]@{ Name = $p.Name; InterfaceDescription = "$($p.Desc)"; PnPDeviceID = "$($p.Pnp)"; Status = $status; LinkSpeed = '25 Gbps'; MacAddress = $p.Mac; VlanID = $p.Vlan; ifIndex = $p.Index; DriverProvider = "$($p.Maker)"; DriverVersion = '1.0' } } }
function Get-NetAdapterAdvancedProperty { [CmdletBinding()] param($Name, $RegistryKeyword) if ($RegistryKeyword -eq '*JumboPacket') { [pscustomobject]@{ RegistryValue = @('9014') } } elseif ($Name -like 'SMB*') { [pscustomobject]@{ RegistryValue = @('4') } } }
function Get-NetAdapterRdma { [CmdletBinding()] param($Name) [pscustomobject]@{ Enabled = ($Name -like 'SMB*') } }
function Get-NetIPAddress { [CmdletBinding()] param($InterfaceIndex, $IPAddress, $AddressFamily)
    $all = @($Sim.Ports); if ($Sim.Virtual) { $all += $Sim.Virtual }
    $out = foreach ($p in $all) { foreach ($i in $p.Ips) { $x = $i -split '[/ ]'; if ($InterfaceIndex -and $p.Index -ne $InterfaceIndex) { continue }; if ($IPAddress -and $x[0] -ne $IPAddress) { continue }
            [pscustomobject]@{ IPAddress = $x[0]; PrefixLength = [int]$x[1]; PrefixOrigin = $x[2]; InterfaceIndex = $p.Index; AddressState = $Sim.AddressState } } }
    if (-not $out -and $IPAddress) { Write-Error 'No matching MSFT_NetIPAddress objects found' }
    return $out }
function Get-NetRoute { [CmdletBinding()] param($DestinationPrefix, $InterfaceIndex) foreach ($r in $Sim.Routes) { if ($InterfaceIndex -and $r.If -ne $InterfaceIndex) { continue }; [pscustomobject]@{ InterfaceIndex = $r.If; NextHop = $r.Hop; RouteMetric = 1; InterfaceMetric = 10 } } }
function Get-NetIPInterface { [CmdletBinding()] param($AddressFamily, $Dhcp) foreach ($p in $Sim.Ports) { if ($p.Dhcp -eq $Dhcp) { [pscustomobject]@{ InterfaceIndex = $p.Index } } } }
function Get-DnsClientServerAddress { [CmdletBinding()] param($InterfaceIndex, $AddressFamily) [pscustomobject]@{ ServerAddresses = @($Sim.Dns[[int]$InterfaceIndex]) } }
function Get-NetNeighbor { [CmdletBinding()] param($IPAddress) }
function ping.exe { $ip = $args[-1]; if ($Sim.Used -contains $ip) { "Reply from ${ip}: bytes=32 time<1ms TTL=128" } else { 'Request timed out.' } }
function w32tm.exe { $a = $args -join ' '; if ($a -like '/stripchart*') { if ($null -eq $Sim.Clock) { 'error: 0x800705B4' } else { "10:00:00, $($Sim.Clock.ToString('+00.0000000;-00.0000000', [cultureinfo]::InvariantCulture))s" }; return }
    Add-Log "w32tm $a"; if ($a -match '/manualpeerlist:(.*) /syncfromflags') { $Sim.NtpServer = $Matches[1]; $Sim.TimeType = 'NTP' } }
function Resolve-DnsName { [CmdletBinding()] param($Name, $Type) [pscustomobject]@{ Name = $Name } }
function Test-NetConnection { [CmdletBinding()] param($ComputerName, $Port, $InformationLevel) Add-Log "tcp ${ComputerName}:$Port"; return $Sim.Tcp }
function Get-PnpDevice { [CmdletBinding()] param($Status) $Sim.Broken | ForEach-Object { [pscustomobject]@{ FriendlyName = $_ } } }
function Confirm-SecureBootUEFI { $Sim.SecureBoot }
function Get-Tpm { [pscustomobject]@{ TpmReady = $Sim.Tpm } }
function Get-VM { [CmdletBinding()] param($ComputerName) if ($Sim.Kind -eq 'old') { if ($ComputerName -and $ComputerName -eq $Sim.Unread) { throw 'access denied' }
        1..3 | ForEach-Object { [pscustomobject]@{ MemoryAssigned = 0; MemoryStartup = 8GB; NetworkAdapters = @([pscustomobject]@{ SwitchName = 'ConvergedSwitch(mgmt)'; VlanSetting = [pscustomobject]@{ OperationMode = 'Access'; AccessVlanId = 100 + $_ }; IsolationSetting = [pscustomobject]@{ IsolationMode = 'None' } }) } } }
    elseif ($Sim.Vms) { 1..$Sim.Vms } }
function Get-VMNetworkAdapter { [CmdletBinding()] param([switch]$ManagementOS) if ($Sim.Virtual) { [pscustomobject]@{ MacAddress = ($Sim.Virtual.Mac -replace '-', ''); IsolationSetting = [pscustomobject]@{ IsolationMode = 'None' }; VlanSetting = [pscustomobject]@{ OperationMode = 'Untagged' } } } }
function Get-NetIntent { if ($Sim.Intents -ne 'yes') { throw 'no intents' }
    [pscustomobject]@{ IntentName = 'mgmt'; IsManagementIntentSet = $true; IsComputeIntentSet = $true; IsStorageIntentSet = $false; NetAdapterNamesAsList = @('pNIC01', 'pNIC02'); StorageVLANs = @(); ManagementVLAN = $(if ($Sim.MgmtVlan) { $Sim.MgmtVlan }) }
    [pscustomobject]@{ IntentName = 'storage'; IsManagementIntentSet = $false; IsComputeIntentSet = $false; IsStorageIntentSet = $true; NetAdapterNamesAsList = @('SMB01', 'SMB02'); StorageVLANs = @(711, 712); ManagementVLAN = $null } }
function Get-Cluster { [pscustomobject]@{ Name = $Sim.Cluster } }
function Get-ClusterNode { 'NODE01', 'NODE02', 'NODE03' | ForEach-Object { [pscustomobject]@{ Name = $_; State = 'Up' } } }
function Get-ClusterResource { [pscustomobject]@{ ResourceType = 'IP Address' }; [pscustomobject]@{ ResourceType = 'Network Name' } }
function Get-ClusterParameter { param([Parameter(ValueFromPipeline)]$In, $Name) process { [pscustomobject]@{ Value = '10.20.30.20' } } }
function Get-ClusterNetworkInterface { [CmdletBinding()] param($Node) [pscustomobject]@{ Address = '10.71.1.1' }; [pscustomobject]@{ Address = "10.20.30.1$([int]"$Node".Substring(5))" } }
function Get-ClusterSharedVolume { 'V1', 'V2' | ForEach-Object { [pscustomobject]@{ Name = $_; State = $(if ($_ -eq 'V2') { $Sim.VolumeState } else { 'Online' }); SharedVolumeInfo = @([pscustomobject]@{ Partition = [pscustomobject]@{ Size = 2000GB; UsedSpace = 700GB } }) } } }
function Get-VirtualDisk { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In) process { if ($Sim.Kind -eq 'old') { [pscustomobject]@{ FriendlyName = 'V1'; HealthStatus = $Sim.DiskHealth } } } }
function Get-StorageNode { [pscustomobject]@{ Name = 'NODE01.corp.example' }; [pscustomobject]@{ Name = 'NODE02.corp.example' } }
function Get-StoragePool { [CmdletBinding()] param($IsPrimordial) @($Sim.Drives | ForEach-Object { $_.Pool } | Where-Object { $_ } | Sort-Object -Unique) | ForEach-Object { [pscustomobject]@{ FriendlyName = $_; IsPrimordial = $false; IsPool = $true } } }
function Get-PhysicalDisk { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, $StorageNode, [switch]$PhysicallyConnected) process {
        foreach ($d in $Sim.Drives) { if ($In -and $d.Pool -ne $In.FriendlyName) { continue }; if ($PhysicallyConnected -and -not $d.Id) { continue }
            [pscustomobject]@{ DeviceId = $d.Id; UniqueId = $d.Uid; Size = [double]$d.Size; MediaType = $d.Media; BusType = $d.Bus; FriendlyName = $d.Model; CanPool = $d.CanPool; CannotPoolReason = $(if (-not $d.CanPool) { if ($d.Why) { $d.Why } else { 'In a Pool' } }); Usage = 'Auto-Select' } } } }
function Get-Disk { [CmdletBinding()] param($Number) foreach ($d in $Sim.Drives) { if (-not $d.Id -or $d.Pool) { continue }; if ($null -ne $Number -and [int]$d.Id -ne $Number) { continue }
        [pscustomobject]@{ Number = [int]$d.Id; Size = [double]$d.Size; FriendlyName = $d.Model; PartitionStyle = $d.Style; NumberOfPartitions = $d.Parts; IsBoot = $d.Boot; IsSystem = $d.Boot; IsOffline = $true; IsReadOnly = $true } } }
function Get-Command { [CmdletBinding()] param($Name) if ($Name -eq 'Invoke-AzStackHciArcInitialization') { if ($Sim.ArcCommand) { [pscustomobject]@{ Name = $Name } }; return }; Microsoft.PowerShell.Core\Get-Command @PSBoundParameters }
function Get-ArcBootstrapStatus { [pscustomobject]@{ Response = [pscustomobject]@{ Status = 'InProgress' } } }
# these two functions of the script start a program or ask the domain: here they answer from the made-up server
function Get-ArcAgent { if ($Sim.Arc) { [pscustomobject]@{ status = $Sim.Arc; subscriptionId = $Sim.ArcPlace[0]; resourceGroup = $Sim.ArcPlace[1]; location = $Sim.ArcPlace[2] } } }
function Get-DomainAccount([string]$Name) { if ($Sim.DomainNames -eq 'none') { return 'unknown' }; if ($Sim.DomainNames -contains $Name) { 'yes' } else { 'no' } }
function Read-OldAzure { [pscustomobject]@{ tenant = '11111111-1111-1111-1111-111111111111'; subscription = '22222222-2222-2222-2222-222222222222'; group = 'rg-oldcl'; region = 'eastus'; proxy = $Sim.Proxy } }

# ---------------------------------------------------------------- stand-ins: changes
function Rename-NetAdapter { param($Name, $NewName) $p = @($Sim.Ports | Where-Object { $_.Name -eq $Name })[0]; if (-not $p) { throw "no port $Name" }; if (@($Sim.Ports | Where-Object { $_.Name -eq $NewName }).Count) { throw "the name $NewName is taken" }; $p.Name = $NewName; Add-Log "port $Name -> $NewName" }
function Set-NetAdapter { param($Name, $VlanID, [switch]$Confirm) $p = @($Sim.Ports | Where-Object { $_.Name -eq $Name })[0]; if (-not $p) { throw "no port $Name" }; $p.Vlan = $VlanID; if ($Sim.SlowLink) { $p.Down = 3 }; Add-Log "vlan $Name $VlanID" }
function Set-NetIPInterface { [CmdletBinding()] param($InterfaceIndex, $AddressFamily, $Dhcp) $p = Get-FakePort $InterfaceIndex; if ($p.Down) { return }; $p.Dhcp = $Dhcp; Add-Log "dhcp $InterfaceIndex $Dhcp" }
function Remove-NetRoute { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, [switch]$Confirm) process { $script:Sim.Routes = @($Sim.Routes | Where-Object { $_.If -ne $In.InterfaceIndex }); Add-Log "route off $($In.InterfaceIndex)" } }
function Remove-NetIPAddress { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, [switch]$Confirm) process { $p = Get-FakePort $In.InterfaceIndex; $p.Ips = @($p.Ips | Where-Object { $_ -notlike "$($In.IPAddress)/*" }); Add-Log "address off $($In.IPAddress)" } }
function New-NetIPAddress { param($InterfaceIndex, $IPAddress, $PrefixLength, $DefaultGateway) if (@($Sim.Routes | Where-Object { $_.If -eq $InterfaceIndex }).Count) { throw 'Instance DefaultGateway already exists' }; (Get-FakePort $InterfaceIndex).Ips += "$IPAddress/$PrefixLength Manual"; $script:Sim.Routes += @{ If = $InterfaceIndex; Hop = $DefaultGateway }; Add-Log "address $IPAddress on $InterfaceIndex" }
function Set-DnsClientServerAddress { param($InterfaceIndex, $ServerAddresses) $Sim.Dns[[int]$InterfaceIndex] = @($ServerAddresses); Add-Log "dns $InterfaceIndex" }
function Set-TimeZone { param($Id) $Sim.Zone = $Id; Add-Log "zone $Id" }
function Set-Service { param($Name, $StartupType) Add-Log "service $Name $StartupType" }
function Start-Service { param($Name) Add-Log "service start $Name" }
function New-Item { [CmdletBinding()] param($Path, [switch]$Force, $ItemType) if ($Path -notlike 'HKLM:*') { throw "New-Item on $Path" }; Add-Log "key" }
function Set-ItemProperty { param($Path, $Name, $Value, $Type) if ($Name -ne 'NoAutoUpdate') { throw "unexpected registry value $Name" }; $Sim.Lock = 1; Add-Log 'update lock' }
function Enable-PSRemoting { [CmdletBinding()] param([switch]$Force, [switch]$SkipNetworkProfileCheck) Add-Log 'remoting' }
function Rename-Computer { [CmdletBinding()] param($NewName, [switch]$Force) $Sim.Pending = $NewName; Add-Log "rename $NewName" }
function Restart-Computer { param([switch]$Force) $Sim.Name = $Sim.Pending; $Sim.Restarted++; Add-Log 'restart' }
function Set-StoragePool { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, [switch]$IsReadOnly) process { Add-Log "pool writable $($In.FriendlyName)" } }
function Remove-VirtualDisk { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, [switch]$Confirm) process { Add-Log 'virtual disk off' } }
function Remove-StoragePool { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In, [switch]$Confirm) process { Add-Log "pool off $($In.FriendlyName)"; foreach ($d in $Sim.Drives) { if ($d.Pool -eq $In.FriendlyName -and $d.Id) { $d.Pool = ''; $d.Style = 'GPT'; $d.Parts = 1 } } } }
function Reset-PhysicalDisk { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$In) process { Add-Log "reset $($In.UniqueId)"; foreach ($d in $Sim.Drives) { if ($d.Uid -eq $In.UniqueId -and $Sim.Freed -contains $d.Id) { $d.CanPool = $true } } } }
function Set-Disk { param($Number, $IsOffline, $IsReadOnly) }
function Clear-Disk { param($Number, [switch]$RemoveData, [switch]$RemoveOEM, [switch]$Confirm) $d = @($Sim.Drives | Where-Object { $_.Id -eq "$Number" })[0]; if ($d.Boot) { throw 'THE SYSTEM DRIVE' }; Add-Log "clear $Number"; if ($Sim.Sticky -notcontains "$Number") { $d.Style = 'RAW'; $d.Parts = 0; $d.CanPool = $true } }
function Update-StorageProviderCache { [CmdletBinding()] param($DiscoveryLevel) }
function Invoke-AzStackHciArcInitialization { param($TenantId, $SubscriptionID, $ResourceGroup, $Region, $Cloud, $Proxy, $ProxyBypass) Add-Log "arc $TenantId $SubscriptionID $ResourceGroup $Region $Cloud proxy=$Proxy bypass=$ProxyBypass"; Add-Log "strict=$global:ErrorActionPreference/$ErrorActionPreference"; Write-Host 'To sign in, use a web browser to open the page https://microsoft.com/devicelogin and enter the code ABCD12345 to authenticate.'; $Sim.Arc = $Sim.ArcAfter; $Sim.ArcPlace = @($SubscriptionID, $ResourceGroup, $Region) }

# ---------------------------------------------------------------- the guard: every command of the script that can change something has a stand-in here
$ast = [System.Management.Automation.Language.Parser]::ParseInput($body, [ref]$null, [ref]$null)
$own = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
$called = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ } | Sort-Object -Unique)
$plain = 'ForEach-Object', 'Where-Object', 'Select-Object', 'Sort-Object', 'Group-Object', 'Measure-Object', 'Format-Table', 'Out-String', 'Out-Host', 'Join-Path', 'ConvertTo-Json', 'ConvertFrom-Json', 'Get-Content', 'Set-Content', 'New-Object'
$bare = @($called | Where-Object { $own -notcontains $_ -and $plain -notcontains $_ -and "$((Microsoft.PowerShell.Core\Get-Command $_ -ErrorAction SilentlyContinue).CommandType)" -ne 'Function' -or ($own -notcontains $_ -and $plain -notcontains $_ -and (Microsoft.PowerShell.Core\Get-Command $_ -ErrorAction SilentlyContinue).Source) })
if ($bare.Count) { "GUARD: no stand-in for $($bare -join ', ')"; exit 2 }

# ---------------------------------------------------------------- running a part, and the cases
$script:Bad = 0; $script:Good = 0; $script:Wide = @()
function Test-That([string]$What, $Is) { if ($Is) { $script:Good++ } else { $script:Bad++; [Console]::WriteLine("  FAILED: $What"); if (-not $Show) { [Console]::WriteLine((@($Sim.Screen | Microsoft.PowerShell.Utility\Select-Object -Last 14) -join "`n")); [Console]::WriteLine("  log: $($Sim.Log -join ' | ')") } } }
# runs one part with these answers; what it refuses comes back as text
function Invoke-Case([int]$No, [string[]]$Answers = @()) {
    $Sim.Answers.Clear(); foreach ($a in $Answers) { $Sim.Answers.Enqueue($a) }
    $Sim.Screen = @(); $Sim.Shown = @(); $Sim.Log = @(); $Sim.Asked = 0
    $env:COMPUTERNAME = $Sim.Name
    try { Show-Part $No; & "Invoke-Part$No"; return '' } catch { return "$($_.Exception.Message)" }
    finally { $script:Wide += @($Sim.Screen | Where-Object { $_.Length -gt 119 -and $_ -notmatch '^ {4,}|\? ' }) }
}
# is this on the screen: in one line, or in a text that goes on over several lines
function Test-Screen([string]$Pattern) {
    if (@($Sim.Screen | Where-Object { $_ -match $Pattern }).Count) { return $true }
    return ((@($Sim.Screen) -join ' ') -replace '\s+', ' ') -match $Pattern
}
$realName = $env:COMPUTERNAME
$goodAnswers = @('', '10.20.30.14', '', 'NEWCL', '10.20.30.40', '', '', '', '', '')

function New-Plan([string[]]$Answers = $goodAnswers, [scriptblock]$Change = {}) {
    if (Microsoft.PowerShell.Management\Test-Path $PlanFile) { Microsoft.PowerShell.Management\Remove-Item $PlanFile }
    New-Machine 'old'; & $Change
    $said = Invoke-Case 1 $Answers
    if ($said) { throw "part 1 refused: $said" }
    return (Get-Content $PlanFile -Raw | ConvertFrom-Json)
}

# ---------------------------------------------------------------- the example screens of the guide: a small cluster with made-up names
if ($Samples) {
    $null = [System.IO.Directory]::CreateDirectory($Samples)
    function Save-Sample([string]$Name) {
        $rows = @($Sim.Shown | ForEach-Object { [pscustomobject]@{ color = $_.color; text = $_.text.TrimEnd(' ') + $(if ($null -ne $_.typed) { ' ' }); typed = $_.typed } })
        [System.IO.File]::WriteAllText((Join-Path $Samples "$Name.json"), (ConvertTo-Json -InputObject $rows -Depth 3))
        "$Name | $($rows.Count) lines"
    }
    $look = { $Sim.Cluster = 'HCI-CL01'; $Sim.Unread = ''; $Sim.Model = 'PowerEdge R650'; $Sim.DomainNames = 'NODE01', 'NODE02', 'NODE03', 'NODE04'; $Sim.Used = @('10.20.30.1')
        foreach ($d in $Sim.Drives) { if ($d.Uid -match '^U[1-4]$') { $d.Pool = "S2D on $($Sim.Cluster)"; $d.Style = ''; $d.CanPool = $false; $d.Model = 'Dell NVMe PM1733' } }
        if ($Sim.Kind -eq 'new') { $n = 0; foreach ($p in @($Sim.Ports | Sort-Object { $_.Mac })) { $n++; $p.Status = 'Up'; $p.Name = "Ethernet $n" } } }
    $null = [System.IO.Directory]::CreateDirectory($Work); if ([System.IO.File]::Exists("$Work\NextNode-Plan.json")) { [System.IO.File]::Delete("$Work\NextNode-Plan.json") }
    New-Machine 'old'; & $look; $null = Invoke-Case 1 @('', '10.20.30.15', '', 'HCI-CL02', '10.20.30.40', '', '', '', '', ''); Save-Sample 'part1'
    New-Machine 'new'; & $look; $Sim.Serial = '7ABC123'
    $null = Invoke-Case 2; Save-Sample 'part2'
    $null = Invoke-Case 3 @('', 'yes', ''); Save-Sample 'part3'
    $null = Invoke-Case 4 @('7ABC123'); Save-Sample 'part4'
    $null = Invoke-Case 5; Save-Sample 'part5'
    $null = Invoke-Case 6 @('yes'); Save-Sample 'part6'
    foreach ($file in $PortalFile, $ResultFile) { [System.IO.File]::WriteAllLines((Join-Path $Samples (Split-Path $file -Leaf)), [string[]]@(Get-Content -LiteralPath $file)) }
    return
}

if (-not $Only -or $Only -eq '1') {
    'part 1'
    $plan = New-Plan
    Test-That 'the next free name of the row is proposed (NODE04 is free)' ($plan.new.name -eq 'NODE04')
    Test-That 'address, VLAN, cluster, range' ($plan.new.address -eq '10.20.30.14' -and $plan.new.vlan -eq 0 -and $plan.new.cluster -eq 'NEWCL' -and $plan.new.rangeStart -eq '10.20.30.40' -and $plan.new.rangeEnd -eq '10.20.30.45')
    Test-That 'Azure values' ($plan.new.tenant -like '1111*' -and $plan.new.subscription -like '2222*' -and $plan.new.region -eq 'eastus' -and $plan.new.group -eq 'rg-newcl' -and $plan.new.proxy -eq '')
    Test-That 'the address of the node is not the one of the cluster' ($plan.network.address -eq '10.20.30.11' -and $plan.network.shared -contains '10.20.30.20')
    Test-That 'node addresses' ((@($plan.network.nodes | ForEach-Object { $_.address }) -join ',') -eq '10.20.30.11,10.20.30.12,10.20.30.13')
    Test-That 'four ports, no USB port' (@($plan.ports).Count -eq 4 -and @($plan.ports | Where-Object { $_.name -eq 'Ethernet' }).Count -eq 0)
    Test-That 'roles' ((@($plan.ports | Where-Object { $_.name -eq 'pNIC01' })[0].roles -join ',') -eq 'Management,Compute')
    Test-That 'the VMs: 6 of two nodes, one node unread' ($plan.vms.count -eq 6 -and $plan.vms.memoryGB -eq 48 -and $plan.vms.unread -contains 'NODE03' -and (Test-Screen 'VMs of NODE03 could not be read'))
    Test-That 'nothing was changed' ($Sim.Log.Count -eq 0)
    $text = Get-Content $PortalFile -Raw
    Test-That 'portal values' ($text -match 'mgmt: Management \+ Compute on pNIC01, pNIC02' -and $text -match 'storage VLANs 711, 712' -and $text -match '255\.255\.255\.0' -and $text -match '10\.20\.30\.45' -and $text -match 'RDMA on RoCEv2' -and $text -match 'Instance name +NEWCL')
    Test-That 'next step shows real values' ((Test-Screen "net use '\\\\10\.20\.30\.11\\c\`$'") -and (Test-Screen '-IPAddress 10\.20\.30\.14 -PrefixLength 24 -DefaultGateway 10\.20\.30\.1') -and -not (Test-Screen 'Set-NetAdapter'))
    $said = Invoke-Case 1 @('', '', '', '', '', '', '', '', '', '')
    $plan2 = Get-Content $PlanFile -Raw | ConvertFrom-Json
    Test-That "a second run proposes the answers of the first ($said)" ("$said" -eq '' -and $plan2.new.name -eq 'NODE04' -and $plan2.new.address -eq '10.20.30.14' -and $plan2.new.rangeStart -eq '10.20.30.40' -and $plan2.new.group -eq 'rg-newcl')
    $plan = New-Plan @('', '10.20.30.14', '44', 'NEWCL', '10.20.30.40', '33333333-1111-1111-1111-111111111111', '44444444-1111-1111-1111-111111111111', 'westeurope', 'rg-own', 'http://proxy.corp.example:8080')
    $said = Invoke-Case 1 @('', '', '', '', '', '', '', '', '', ''); $plan2 = Get-Content $PlanFile -Raw | ConvertFrom-Json
    Test-That "a second run with Enter alone gives the same plan: VLAN, tenant, subscription, region and proxy too ($said)" ("$said" -eq '' -and $plan2.new.vlan -eq 44 -and $plan2.new.proxy -like 'http*' -and (ConvertTo-Json $plan2.new) -eq (ConvertTo-Json $plan.new) -and (Test-Screen 'answers that you gave then'))
    $plan = New-Plan (@($goodAnswers[0..8]) + 'none') { $Sim.Proxy = 'http://proxy.corp.example:8080' }
    $null = Invoke-Case 1 @('', '', '', '', '', '', '', '', '', ''); $plan2 = Get-Content $PlanFile -Raw | ConvertFrom-Json
    Test-That 'the answer that there is no proxy is kept too' ($plan.new.proxy -eq '' -and $plan2.new.proxy -eq '')
    New-Machine 'old'; $Sim.NoKeyboard = $true; $said = Invoke-Case 1
    Test-That "a window without a keyboard ends the part at its first question ($said)" ($said -match 'passes no keys on' -and $Sim.Asked -eq 1)
    $culture = [System.Threading.Thread]::CurrentThread.CurrentCulture
    foreach ($language in 'th-TH', 'fi-FI', 'fa-IR') {
        [System.Threading.Thread]::CurrentThread.CurrentCulture = $language; $plan = New-Plan; [System.Threading.Thread]::CurrentThread.CurrentCulture = $culture
        $age = [datetime]::UtcNow - [datetime]::ParseExact($plan.written, "yyyy-MM-dd HH:mm 'UTC'", [cultureinfo]::InvariantCulture)
        Test-That "the date of the plan is right with the regional format $language ($($plan.written))" ([math]::Abs($age.TotalMinutes) -lt 3)
    }
    $plan = New-Plan (@($goodAnswers[0..2]) + '' + $goodAnswers[4..8] + 'http://proxy.corp.example:8080')
    Test-That 'a proxy without a name for the cluster is said at once' ($plan.new.cluster -eq '' -and (Test-Screen 'part 6 needs the name of the new cluster'))
    $plan = New-Plan @('BAD_NAME', '12345', 'NODE02', 'THIS-NAME-IS-TOO-LONG', 'NODE05', 'no', 'NODE09', '300.1.1.1', '10.20.31.4', '10.20.30.12', '10.20.30.47', 'no', '10.20.30.5', '10.20.30.255', '10.20.30.14', '5000', '44', '', '10.20.30.44', '10.20.30.250', '10.20.30.60', 'x', '33333333-1111-1111-1111-111111111111', '', 'East US', 'bad/group', 'rg-x', 'proxy', 'http://proxy.corp.example:8080')
    Test-That 'wrong answers are asked again' ($plan.new.name -eq 'NODE09' -and $plan.new.address -eq '10.20.30.14' -and $plan.new.vlan -eq 44 -and $plan.new.cluster -eq '' -and $plan.new.rangeStart -eq '10.20.30.60' -and $plan.new.region -eq 'eastus' -and $plan.new.group -eq 'rg-x' -and $plan.new.proxy -eq 'http://proxy.corp.example:8080')
    Test-That 'all answers were used' ($Sim.Answers.Count -eq 0)
    Test-That 'with a VLAN the next step shows how to set it' (Test-Screen 'Set-NetAdapter .* -VlanID 44')
    Test-That 'the portal file says what is open' ((Get-Content $PortalFile -Raw) -match 'Instance name +\(still to be decided\)')
    $plan = New-Plan @('NODE05', 'yes', '10.20.30.47', 'yes', '', '', '', '', '', '', '', '')
    Test-That 'a name with an account can be taken after yes; an address of the new node itself too' ($plan.new.name -eq 'NODE05' -and $plan.new.address -eq '10.20.30.47')
    $plan = New-Plan $goodAnswers { $Sim.VolumeState = 'Offline'; $Sim.DiskHealth = 'Warning' }
    Test-That 'an offline volume and a missing copy are noted' (@($plan.storage.bad).Count -eq 1 -and @($plan.storage.weak).Count -eq 1 -and (Test-Screen 'V2 is Offline') -and (Test-Screen 'One copy of the data is missing in: V1'))
    $plan = New-Plan (@('NODE07') + $goodAnswers[1..9]) { $Sim.DomainNames = 'none' }
    Test-That 'a domain that cannot be asked is said' (Test-Screen 'domain could not be asked')
    $plan = New-Plan $goodAnswers { $Sim.Intents = 'no'; $Sim.Clock = $null }
    Test-That 'without intents and without a time server the plan is still written' (@($plan.intents).Count -eq 0 -and (Test-Screen 'No network intent') -and (Test-Screen 'No DNS server answers') -and $plan.time.servers.Count -eq 2)
    $plan = New-Plan $goodAnswers { $Sim.MgmtVlan = 77 }
    Test-That 'the VLAN of the management intent is proposed' ($plan.network.vlan -eq 77 -and $plan.new.vlan -eq 77)
    New-Machine 'new'
    Test-That 'part 1 refuses a server without a cluster' ((Invoke-Case 1) -match 'no node of a running cluster')
}
if (-not $Only -or $Only -eq '2') {
    'the lines on the screen'
    New-Machine 'new'
    Write-Note ('one two three four five six seven eight nine ten ' * 6).Trim(); $wrapped = @($Sim.Screen)
    Test-That 'a long text is cut between two words, and every line fits the window' ($wrapped.Count -eq 3 -and @($wrapped | Where-Object { $_.Length -gt 118 -or $_ -match '\s$' }).Count -eq 0 -and (($wrapped -join ' ') -replace '\s+', ' ') -eq (' NOTE ' + ('one two three four five six seven eight nine ten ' * 6).Trim()))
    Test-That 'the second line stands under the text of the first' ($wrapped[1] -match '^ {8}\S')
    $Sim.Screen = @(); Write-Say ('    Copy-This ' + ('-Value 1 ' * 20)); Test-That 'a command stays on one line, however long it is' ($Sim.Screen.Count -eq 1)
    $Sim.Screen = @(); Write-Say ('x' * 300); Test-That 'a text without a blank does not hang' ($Sim.Screen.Count -eq 1)
    $Sim.Screen = @(); Write-Say "Network       10.0.0.1/24  $('word ' * 30)"; Test-That 'the blanks inside a line stay' ($Sim.Screen[0] -like '  Network       10.0.0.1/24  word*')
    'part 2'
    $null = New-Plan
    New-Machine 'new'
    $said = Invoke-Case 2
    Test-That "part 2 runs without a question ($said)" ("$said" -eq '' -and $Sim.Log.Count -eq 0)
    Test-That 'it shows the planned port names, the gaps and the drives' ((Test-Screen 'pNIC01') -and (Test-Screen 'Computer name +WIN-ABC +NODE04') -and (Test-Screen 'in the old pool S2D on OLDCL') -and (Test-Screen 'NEXT  part 3'))
    Test-That 'the USB drive, the SAN disk and the system drive are not listed' (-not (Test-Screen 'Backup stick|SAN LUN|DELLBOSS|another node'))
    $cases = @(@({ $Sim.InDomain = $true }, 'member of the domain'), @({ $Sim.ClusDb = $true }, 'database of a cluster'), @({ $Sim.ClusSvc = 'Running' }, 'cluster service is running'), @({ $Sim.Vms = 2 }, 'holds 2 VM'),
        @({ $Sim.Serial = 'OLDTAG1' }, 'server on which part 1 was run'), @({ $Sim.Product = 'Windows Server 2025 Datacenter' }, 'not Azure Local'), @({ $Sim.Build = 25398 }, 'needs 26100'))
    foreach ($case in $cases) { foreach ($no in 2..6) { New-Machine 'new'; & $case[0]; $said = Invoke-Case $no; Test-That "part $no refuses: $($case[1]) (said: $said)" ($said -match $case[1] -and $Sim.Log.Count -eq 0) } }
    Microsoft.PowerShell.Management\Remove-Item $PlanFile
    New-Machine 'new'; Test-That 'without a plan it says what to do' ((Invoke-Case 2) -match 'Run part 1')
    $null = New-Plan; New-Machine 'new'; foreach ($p in $Sim.Ports) { $p.Bus += 3 }
    $said = Invoke-Case 2; Test-That "other places: matched in their order ($said)" ((Test-Screen 'matched in their order') -and (Test-Screen 'pNIC01 +Management'))
    New-Machine 'new'; $Sim.Ports[0].Pnp = 'PCI\VEN_8086&DEV_1572'
    $said = Invoke-Case 2; Test-That "other cards: no names are planned ($said)" ((Test-Screen 'not the same as in the current node') -and -not (Test-Screen 'pNIC01'))
    # cards of QLogic: another form of the hardware ID, NDIS in the name, and no place in the server
    $qlogic = { foreach ($p in $Sim.Ports) { if ($p.Desc -like 'Broadcom*') { $p.Desc = 'QLogic BCM57810 10 Gigabit Ethernet (NDIS VBD Client)'; $p.Pnp = 'EBDRV\L2ND&PCI_168E14E4&SUBSYS_10061028&REV_10\5&2'; $p.NoPlace = $true }
            elseif ($p.Desc -like 'Mellanox*') { $p.Desc = 'QLogic FastLinQ QL41262-DE 25GbE Adapter (VBD Client)'; $p.Pnp = 'QEBDRV\L2ND&PCI_80701077&SUBSYS_0001&REV_02\5&3'; $p.NoPlace = $true } } }
    $plan = New-Plan $goodAnswers $qlogic; New-Machine 'new'; & $qlogic; $said = Invoke-Case 2
    Test-That "QLogic cards are found and matched in the order of their hardware addresses ($said)" (@($plan.ports).Count -eq 4 -and (Test-Screen 'Port2 +pNIC01 +Management') -and (Test-Screen 'Port1 +pNIC02 +Management') -and (Test-Screen 'Ethernet 3 +SMB01 +Storage') -and (Test-Screen 'matched in their order'))
    # one card with four ports; the current node has the two unused ones switched off, and they tell no place
    $oneCard = { $fn = 0; foreach ($p in @($Sim.Ports | Where-Object { $_.Pnp -like 'PCI*' } | Sort-Object { $_.Mac })) { $p.Desc = 'Intel X710'; $p.Pnp = 'PCI\VEN_8086&DEV_1572'; $p.Bus = 26; $p.Fn = $fn++ } }
    $null = New-Plan $goodAnswers { & $oneCard; foreach ($p in $Sim.Ports) { if ($p.Index -in 13, 14) { $p.Name = "NIC$($p.Index)"; $p.Status = 'Disabled'; $p.NoPlace = $true } } }
    New-Machine 'new'; & $oneCard; $said = Invoke-Case 2
    Test-That "ports that are switched off on the current node push no name onto another port ($said)" ((Test-Screen 'Port2 +pNIC01 +Management') -and (Test-Screen 'Port1 +pNIC02 +Management') -and -not (Test-Screen 'Ethernet \d +(pNIC|NIC)') -and (Test-Screen 'was found for NIC13, NIC14'))
    $null = New-Plan $goodAnswers { $Sim.Ports[3].Pnp = 'ROOT\UNKNOWN' }; New-Machine 'new'; $Sim.Ports[3].Pnp = 'ROOT\UNKNOWN'; $null = Invoke-Case 2
    Test-That 'a port of the current node without a partner here is named' (Test-Screen 'No port of this server was found for SMB01\.')
    $null = New-Plan
    New-Machine 'new'; $Sim.Model = 'PowerEdge R750'; $null = Invoke-Case 2; Test-That 'another model is said' (Test-Screen 'another model')
    New-Machine 'new'; foreach ($p in $Sim.Ports) { $p.Status = 'Disconnected' }; Test-That 'no link at all is said' ((Invoke-Case 2) -match 'no network port .* has a link')
}
if (-not $Only -or $Only -eq '3') {
    'part 3'
    $null = New-Plan (@('', '10.20.30.14', '44') + $goodAnswers[3..9])
    New-Machine 'new'
    $said = Invoke-Case 3 @('', 'yes', '')
    Test-That "part 3 runs ($said)" ("$said" -eq '' -and $Sim.Restarted -eq 1 -and $Sim.Name -eq 'NODE04')
    $byMac = @{}; foreach ($p in $Sim.Ports) { $byMac[$p.Mac] = $p }
    Test-That 'the ports have the names of today by their place, also when two swap' ($byMac['00-00-5E-00-53-01'].Name -eq 'pNIC01' -and $byMac['00-00-5E-00-53-02'].Name -eq 'pNIC02' -and $byMac['00-00-5E-00-53-03'].Name -eq 'SMB01' -and $byMac['00-00-5E-00-53-04'].Name -eq 'SMB02')
    Test-That 'one address, one gateway, VLAN on both management ports' (($Sim.Ports | ForEach-Object { $_.Ips }) -join ',' -eq '10.20.30.14/24 Manual' -and @($Sim.Routes).Count -eq 1 -and $Sim.Routes[0].Hop -eq '10.20.30.1' -and $byMac['00-00-5E-00-53-01'].Vlan -eq 44 -and $byMac['00-00-5E-00-53-02'].Vlan -eq 44 -and $byMac['00-00-5E-00-53-03'].Vlan -eq 0)
    Test-That 'no DHCP on a port of the server; the iDRAC port is untouched' (@($Sim.Ports | Where-Object { $_.Dhcp -eq 'Enabled' }).Count -eq 1 -and $byMac['00-00-5E-00-53-09'].Dhcp -eq 'Enabled')
    Test-That 'DNS, time, update lock' (($Sim.Dns[11] -join ',') -eq '10.20.30.5,10.20.30.6' -and $Sim.Zone -eq 'Eastern Standard Time' -and $Sim.NtpServer -eq '10.20.30.5,0x8 10.20.30.6,0x8' -and $Sim.Lock -eq 1)
    $said = Invoke-Case 3 @('')
    Test-That "a second run has nothing to do ($said)" ((Test-Screen 'Everything is as planned') -and $Sim.Log.Count -eq 0)
    $Sim.Name = 'WIN-ABC'
    $said = Invoke-Case 3 @('', 'yes', '')
    Test-That "with the name noted already it is not renamed again ($said)" (-not ($Sim.Log -match '^rename') -and -not ($Sim.Log -match '^address') -and $Sim.Restarted -eq 2)
    New-Machine 'new'; $said = Invoke-Case 3 @('', 'no'); Test-That 'without yes nothing is changed' ("$said" -eq '' -and $Sim.Log.Count -eq 0 -and (Test-Screen 'Nothing was changed'))
    New-Machine 'new'; $Sim.Used += '10.20.30.14'; Test-That 'an address in use stops it before any change' ((Invoke-Case 3 @('', 'yes')) -match 'another computer answers' -and $Sim.Log.Count -eq 0)
    New-Machine 'new'; $Sim.AddressState = 'Duplicate'; Test-That 'a duplicate address is said' ((Invoke-Case 3 @('', 'yes', '')) -match 'another computer uses' -and $Sim.Restarted -eq 0)
    New-Machine 'new'; $Sim.AddressState = 'Tentative'; Test-That 'an address without a link is said' ((Invoke-Case 3 @('', 'yes', '')) -match 'set but not in use' -and $Sim.Restarted -eq 0)
    New-Machine 'new'; $Sim.Session = 0; Test-That 'a session over the network is refused before the first question' ((Invoke-Case 3 @('', 'yes', '')) -match 'over the network' -and $Sim.Log.Count -eq 0 -and $Sim.Asked -eq 0)
    New-Machine 'new'; $said = Invoke-Case 3 @('9', 'x', '3', 'yes', ''); $byIndex = @{}; foreach ($p in $Sim.Ports) { $byIndex[$p.Index] = $p }
    Test-That "another port can be chosen for the address ($said)" ((Test-Screen 'number from 1 to 4') -and @($Sim.Ports | Where-Object { $_.Ips.Count -gt 0 }).Count -eq 1)
    $byName = { $h = @{}; foreach ($p in $Sim.Ports) { $h[$p.Name] = $p }; $h }
    New-Machine 'new'; $said = Invoke-Case 3 @('2', 'yes', ''); $at = & $byName
    Test-That "a storage port that is chosen for the address gets the VLAN tag too ($said)" ($at.SMB02.Vlan -eq 44 -and $at.SMB02.Ips[0] -eq '10.20.30.14/24 Manual' -and $at.pNIC01.Vlan -eq 44 -and $at.SMB01.Vlan -eq 0)
    $said = Invoke-Case 3 @('1', 'yes'); $at = & $byName
    Test-That "the right port in a second run: the wrong one gives up the address and the tag ($said)" ("$said" -eq '' -and $at.SMB02.Vlan -eq 0 -and $at.SMB02.Ips.Count -eq 0 -and $at.pNIC01.Vlan -eq 44 -and $at.pNIC01.Ips[0] -eq '10.20.30.14/24 Manual')
    New-Machine 'new'; $Sim.SlowLink = $true; $said = Invoke-Case 3 @('', 'yes', '')
    Test-That "it waits until both management ports have their link again, and DHCP goes off on both ($said)" (@($Sim.Ports | Where-Object { $_.Dhcp -eq 'Enabled' }).Count -eq 1)
    New-Machine 'new'; foreach ($p in $Sim.Ports[0..3]) { $p.Name = "wait $($p.Mac)" }; $said = Invoke-Case 3 @('', 'yes', ''); $at = & $byName
    Test-That "names that an earlier run left half way are finished ($said)" ("$said" -eq '' -and $at.pNIC01.Index -eq 11 -and $at.pNIC02.Index -eq 12 -and $at.SMB01.Index -eq 13 -and $at.SMB02.Index -eq 14)
    New-Machine 'new'; $Sim.Arc = 'Connected'; $said = Invoke-Case 3 @('', 'yes', '')
    Test-That "a registered server keeps its name and its network ($said)" ($said -match "registered with Azure Arc already.*Computer name is 'WIN-ABC', planned 'NODE04'.*Nothing was changed" -and $Sim.Log.Count -eq 0)
    New-Machine 'new'; $Sim.Arc = 'Disconnected'; $Sim.ArcPlace = @('', '', ''); $said = Invoke-Case 3 @('', 'yes', ''); Test-That "an agent that is there but not registered does not stop part 3 ($said)" ("$said" -eq '' -and $Sim.Restarted -eq 1)
    $Sim.Arc = 'Connected'; $Sim.ArcPlace = @('s', 'g', 'r'); $Sim.Zone = 'UTC'; $said = Invoke-Case 3 @('', 'yes'); Test-That "the time of a registered server can still be set ($said)" ("$said" -eq '' -and $Sim.Zone -eq 'Eastern Standard Time' -and -not ($Sim.Log -match '^(address|port|rename|vlan)'))
    $null = New-Plan $goodAnswers { foreach ($p in $Sim.Ports) { if ($p.Name -eq 'Ethernet') { $p.Name = 'iDRAC' } elseif ($p.Name -eq 'pNIC01') { $p.Name = 'Ethernet' } }; $Sim.Intents = 'no' }
    New-Machine 'new'; $said = Invoke-Case 3 @('', 'yes', ''); $at = & $byName
    Test-That "the USB port of the iDRAC gives up a planned name ($said)" ("$said" -eq '' -and $at.Ethernet.Index -eq 11 -and $at['Ethernet (other)'].Index -eq 19)
    $null = New-Plan (@('', '10.20.30.14', '44') + $goodAnswers[3..9])
    New-Machine 'new'; $Sim.Clock = $null; $said = Invoke-Case 3 @('', 'yes', ''); Test-That 'a time server without an answer is a note' ("$said" -eq '' -and (Test-Screen 'does not answer') -and $Sim.Restarted -eq 1)
    New-Machine 'new'; $Sim.Ports[0].Pnp = 'PCI\VEN_8086&DEV_1572'; $said = Invoke-Case 3 @('', 'yes', ''); Test-That "other cards: the address is set, the names stay ($said)" ("$said" -eq '' -and @($Sim.Ports | Where-Object { $_.Name -eq 'Port2' }).Count -eq 1 -and @($Sim.Ports | Where-Object { $_.Name -eq 'Port2' })[0].Ips[0] -eq '10.20.30.14/24 Manual' -and @($Sim.Ports | Where-Object { $_.Name -eq 'Port2' })[0].Vlan -eq 44)
    Test-That 'part 4 and part 6 refuse a server that is not prepared' (& { New-Machine 'new'; ((Invoke-Case 4) -match 'Run part 3 first') -and ((Invoke-Case 6) -match 'Run part 3 first') -and $Sim.Log.Count -eq 0 })
}
# a new node that part 3 has prepared
function New-Prepared([scriptblock]$Change = {}) { New-Machine 'new'; $said = Invoke-Case 3 @('', 'yes', ''); if ($said) { throw "part 3 refused: $said" }; & $Change }
if (-not $Only -or $Only -eq '4') {
    'part 4'
    $null = New-Plan
    New-Prepared; $said = Invoke-Case 4 @('NEWTAG1')
    Test-That "the wipe ($said)" ("$said" -eq '' -and (Test-Screen 'All 4 data drives are empty') -and @($Sim.Drives | Where-Object { $_.Id -in '1', '2', '3', '4' -and ($_.Pool -or $_.Style -ne 'RAW') }).Count -eq 0)
    Test-That 'the system drive, the USB drive, the SAN disk and the empty drive were not touched' (@($Sim.Log | Where-Object { $_ -match '^(clear|reset) (0|4|7|8|U0|U4|U7|U8)$' }).Count -eq 0 -and $Sim.Drives[0].Style -eq 'GPT' -and $Sim.Drives[5].Style -eq 'MBR' -and $Sim.Drives[6].Style -eq 'GPT')
    $said = Invoke-Case 4; Test-That "a second run has nothing to do ($said)" ("$said" -eq '' -and (Test-Screen 'are empty. Nothing was changed') -and $Sim.Log.Count -eq 0)
    New-Prepared; $said = Invoke-Case 4 @('OTHERTAG'); Test-That 'the wrong service tag erases nothing' ("$said" -eq '' -and (Test-Screen 'another service tag') -and $Sim.Log.Count -eq 0)
    New-Prepared; $said = Invoke-Case 4 @(''); Test-That 'no answer erases nothing' ($Sim.Log.Count -eq 0)
    New-Prepared { $Sim.Sticky = @('3') }; $said = Invoke-Case 4 @('NEWTAG1'); Test-That 'a drive that stays full is said' (Test-Screen 'Disk 3 is not free yet')
    New-Prepared { $Sim.Drives[2].Uid = 'U1' }; Test-That 'two drives with one number are refused' ((Invoke-Case 4 @('NEWTAG1')) -match 'no unique number' -and $Sim.Log.Count -eq 0)
    New-Prepared { $Sim.Drives[5].Uid = 'U3' }; Test-That 'a USB drive with the number of a data drive is refused too' ((Invoke-Case 4 @('NEWTAG1')) -match 'disk 3 no unique number' -and $Sim.Log.Count -eq 0)
    New-Prepared { $Sim.Drives += @{ Id = '9'; Uid = 'U9'; Size = 4000GB; Media = 'Unspecified'; Bus = 'SAS'; Model = 'Array LUN'; Boot = $false; Style = 'GPT'; Parts = 1; Pool = ''; CanPool = $false } }
    $said = Invoke-Case 4 @('NEWTAG1'); Test-That "a disk that may belong to an array on a SAS cable is refused ($said)" ($said -match 'no drive was erased.*disk 9 \(Array LUN\).*outside of this server' -and $Sim.Log.Count -eq 0)
    New-Prepared { $Sim.Serial = '' }; $said = Invoke-Case 4 @(''); Test-That "a server without a service tag is never wiped by Enter alone ($said)" ($said -match 'knows no service tag' -and $Sim.Log.Count -eq 0)
    New-Prepared { $Sim.Drives[4].CanPool = $false; $Sim.Drives[4].Why = 'Not Healthy' }; $said = Invoke-Case 4 @('NEWTAG1')
    Test-That "a drive without partitions that cannot be used is named with the reason ($said)" ((Test-Screen 'not free: Not Healthy') -and (Test-Screen 'Disk 4 is not free yet') -and -not (Test-Screen 'data drives are empty'))
    New-Prepared { $Sim.Drives[4].CanPool = $false; $Sim.Freed = @('4') }; $said = Invoke-Case 4 @('NEWTAG1'); Test-That "a drive that only needs the reset is reset ($said)" (($Sim.Log -contains 'reset U4') -and (Test-Screen 'All 4 data drives are empty'))
    New-Prepared { $Sim.Drives = @($Sim.Drives[0]) }; Test-That 'no data drive is said' ((Invoke-Case 4) -match 'no data drive was found')
    New-Prepared { $Sim.InDomain = $true }; Test-That 'a member of a domain is never wiped' ((Invoke-Case 4 @('NEWTAG1')) -match 'member of the domain' -and $Sim.Log.Count -eq 0)
    $plan = Get-Content $PlanFile -Raw | ConvertFrom-Json; $plan.written = [datetime]::UtcNow.AddHours(-25).ToString('yyyy-MM-dd HH:mm') + ' UTC'; Set-Content $PlanFile (ConvertTo-Json $plan -Depth 8)
    New-Prepared; Test-That 'a plan older than a day is refused' ((Invoke-Case 4 @('NEWTAG1')) -match 'older than a day' -and $Sim.Log.Count -eq 0)
    $plan.written = [datetime]::UtcNow.AddMinutes(30).ToString('yyyy-MM-dd HH:mm') + ' UTC'; Set-Content $PlanFile (ConvertTo-Json $plan -Depth 8)
    New-Prepared; Test-That 'a clock that is behind does not hide the age of the plan' ((Invoke-Case 4 @('NEWTAG1')) -match 'clock of this server is behind' -and $Sim.Log.Count -eq 0)
    $null = New-Plan $goodAnswers { $Sim.VolumeState = 'Offline' }
    New-Prepared; Test-That 'an offline volume in the old cluster is refused' ((Invoke-Case 4 @('NEWTAG1')) -match 'V2 is Offline' -and $Sim.Log.Count -eq 0)
    $null = New-Plan $goodAnswers { $Sim.DiskHealth = 'Warning' }
    New-Prepared; $said = Invoke-Case 4 @('no'); Test-That 'a missing copy: without a backup nothing is erased' ("$said" -eq '' -and $Sim.Log.Count -eq 0 -and (Test-Screen 'only one copy left'))
    New-Prepared; $said = Invoke-Case 4 @('yes', 'NEWTAG1'); Test-That "a missing copy: with a backup it goes on ($said)" (Test-Screen 'All 4 data drives are empty')
}
if (-not $Only -or $Only -eq '5') {
    'parts 5 and 6'
    $null = New-Plan
    New-Prepared; $null = Invoke-Case 4 @('NEWTAG1'); $said = Invoke-Case 5
    Test-That "a good node: every line is OK ($said)" ("$said" -eq '' -and -not (Test-Screen '^  CHECK') -and (Test-Screen 'NEXT  part 6') -and @($Sim.Log | Where-Object { $_ -notlike 'tcp *' }).Count -eq 0)
    $text = Get-Content $ResultFile -Raw; Test-That 'the result file' ($text -match 'NEW NODE NODE04' -and $text -match 'Service tag   NEWTAG1' -and $text -match 'pNIC01' -and $text -match 'NVMe A' -and $text -match 'not registered')
    Test-That 'no line of the result file ends with blanks' (@(Get-Content $ResultFile | Where-Object { $_ -match '\s$' }).Count -eq 0)
    Test-That 'no line of parts 3, 4 and 5 is wider than the window' (@($script:Wide).Count -eq 0)
    foreach ($case in @({ $Sim.Clock = 200 }, 'Clock'), @({ $Sim.Clock = $null }, 'time server does not answer'), @({ $Sim.Tcp = $false }, 'Way to login'), @({ $Sim.Broken = @('Unknown device') }, 'Unknown device'), @({ $Sim.SecureBoot = $false }, 'Secure Boot'), @({ $Sim.Tpm = $false }, 'TPM'),
        @({ $Sim.Discs = 1 }, 'one is in the drive'), @({ $Sim.ArcCommand = $false }, 'Command for Azure Arc'), @({ $Sim.Ports[0].Maker = 'Microsoft' }, 'Network drivers'), @({ $Sim.Drives[1].Media = 'HDD' }, 'One type of flash drive'), @({ $Sim.Drives[1].Bus = 'SAS' }, 'One type of flash drive'), @({ foreach ($d in $Sim.Drives) { $d.Bus = 'RAID' } }, 'One type of flash drive +SSD RAID'), @({ $Sim.Drives[1].Size = 373GB }, 'too small: disk 1'), @({ $Sim.Drives[0].Size = 120GB }, '120 GB'), @({ $Sim.Memory = 16GB }, '16 GB'), @({ $Sim.Drives[1].Pool = 'X' }, '3 of 4'), @({ $Sim.Ports[2].Dhcp = 'Enabled' }, 'No port with DHCP'), @({ $Sim.Name = 'OTHER' }, 'Name and address')) {
        New-Prepared; $null = Invoke-Case 4 @('NEWTAG1'); & $case[0]; $said = Invoke-Case 5; Test-That "the check finds: $($case[1]) ($said)" ((@($Sim.Screen | Where-Object { $_ -match '^  CHECK' }) -join "`n") -match $case[1] -and (Test-Screen 'line\(s\) need a look')) }
    New-Prepared; $said = Invoke-Case 6 @('yes')
    Test-That "the registration ($said)" ("$said" -eq '' -and ($Sim.Log -join '|') -match 'arc 11111111-1111-1111-1111-111111111111 22222222-2222-2222-2222-222222222222 rg-newcl eastus AzureCloud proxy= bypass=' -and (Test-Screen 'registered with Azure Arc and connected') -and (Test-Screen 'Please send us these two files') -and (Test-Screen '3 of 4|need a look BEFORE') -and -not (Test-Screen 'is ready for the deployment'))
    Test-That 'Microsoft''s command runs with the usual settings, and the strict ones come back' (($Sim.Log -join '|') -match 'strict=Continue/Continue')
    $text = Get-Content $ResultFile -Raw; Test-That 'the screen and the result file name the place in Azure' ((Test-Screen 'It is in the resource group rg-newcl, eastus, subscription 2222') -and $text -match 'Azure Arc     Connected, resource group rg-newcl, eastus, subscription 2222')
    $said = Invoke-Case 6; Test-That "a second run does not register again ($said)" (-not ($Sim.Log -match '^arc') -and (Test-Screen 'registered with Azure Arc and connected'))
    New-Prepared; $null = Invoke-Case 4 @('NEWTAG1'); $said = Invoke-Case 6 @('yes')
    Test-That "with every check right it says that the node is ready ($said)" ((Test-Screen 'ready for the deployment in the Azure portal') -and -not (Test-Screen 'need a look'))
    New-Prepared; $said = Invoke-Case 6 @('no'); Test-That 'without yes nothing is registered' (-not ($Sim.Log -match '^arc') -and (Test-Screen 'Nothing was registered'))
    New-Prepared { $Sim.Arc = 'Connected'; $Sim.ArcPlace = @('22222222-2222-2222-2222-222222222222', 'rg-other', 'eastus') }; $said = Invoke-Case 6 @('yes')
    Test-That "a server that is registered in another place is not called ready ($said)" ($said -match 'another place than planned: in the resource group rg-other.*The plan says rg-newcl' -and -not ($Sim.Log -match '^arc') -and -not (Test-Screen 'Part 6 is done'))
    New-Prepared { $Sim.Arc = 'Disconnected' }; $said = Invoke-Case 6 @('yes'); Test-That "a registered server without a connection is not registered again ($said)" (-not ($Sim.Log -match '^arc') -and (Test-Screen 'not connected yet'))
    New-Prepared { $Sim.Arc = 'Disconnected'; $Sim.ArcPlace = @('', '', '') }; $said = Invoke-Case 6 @('yes'); Test-That "an agent that is there but not registered: the server is registered ($said)" (($Sim.Log -match '^arc').Count -eq 1 -and (Test-Screen 'registered with Azure Arc and connected'))
    New-Prepared { $Sim.Arc = 'Connected'; $p = Get-FakePort 13; $p.Status = 'Up'; $p.Dhcp = 'Enabled' }; $null = Invoke-Case 6
    Test-That 'DHCP on a port of a registered server: the command that ends it is shown' ((Test-Screen 'CHECK +No port with DHCP +SMB01') -and (Test-Screen "After it, enter: Set-NetIPInterface 'SMB01' -Dhcp Disabled"))
    New-Prepared { $Sim.ArcCommand = $false }; Test-That 'without the command it says what to do' ((Invoke-Case 6 @('yes')) -match 'not there yet')
    New-Prepared { $Sim.ArcAfter = 'Disconnected' }; $said = Invoke-Case 6 @('yes'); Test-That 'not connected is said' ((Test-Screen 'not connected yet') -and (Test-Screen 'InProgress') -and -not (Test-Screen 'send us these two files'))
    $null = New-Plan $goodAnswers { $Sim.Proxy = 'http://proxy.corp.example:8080' }
    New-Prepared; $null = Invoke-Case 5; Test-That 'with a proxy the proxy is tested' (($Sim.Log -join '|') -match 'tcp proxy.corp.example:8080' -and -not (($Sim.Log -join '|') -match 'tcp login'))
    New-Prepared { $Sim.Tcp = $false }; $null = Invoke-Case 5; Test-That 'a proxy that does not answer is named, not the way to Azure' ((Test-Screen 'CHECK +Way to proxy.corp.example') -and (Test-Screen 'must reach the proxy of the plan') -and -not (Test-Screen 'out to Azure'))
    New-Prepared
    $said = Invoke-Case 6 @('yes'); Test-That "the proxy and its exceptions go to Microsoft's command ($said)" (($Sim.Log -join '|') -match 'proxy=http://proxy.corp.example:8080 bypass=localhost,127.0.0.1,\*.corp.example,NODE04,10.20.30.14,NEWCL,10.20.30.\*')
    Test-That 'the exceptions are shown before the yes' (Test-Screen 'Proxy +http://proxy.corp.example:8080, but not for localhost,127.0.0.1,\*.corp.example,NODE04,10.20.30.14,NEWCL,10.20.30.\* .*Register this server now')
    $null = New-Plan (@($goodAnswers[0..2]) + '' + $goodAnswers[4..9]) { $Sim.Proxy = 'http://proxy.corp.example:8080' }
    New-Prepared; $said = Invoke-Case 6 @('yes'); Test-That "with a proxy and without a name for the cluster nothing is registered ($said)" ($said -match 'a proxy but no name for the new cluster' -and -not ($Sim.Log -match '^arc'))
}
$env:COMPUTERNAME = $realName
"$script:Good checks passed, $script:Bad failed"
if ($script:Bad) { exit 1 }
