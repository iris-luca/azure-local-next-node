#region PART 6: REGISTER THE NODE WITH AZURE ARC =======================================================================
# Runs on   the new node
# Changes   registers this server in the subscription and the resource group of the plan
# Why       the Azure portal can deploy a cluster only on machines that are registered this way
# Needs     a person with the right to register machines in this subscription. The command shows a code. That person
#           types it on any PC at the web address that is shown, and signs in there. No password is typed here.

# Runs Microsoft's command with the values of the plan.
function Register-Node($Plan) {
    $new = $Plan.new
    $values = @{ TenantId = $new.tenant; SubscriptionID = $new.subscription; ResourceGroup = $new.group
        Region = $new.region; Cloud = 'AzureCloud' }
    if ("$($new.proxy)") {
        # What the node reaches without the proxy: itself, its own network and the domain.
        $bytes = "$($new.address)" -split '\.'
        $near = "$($bytes[0]).$($bytes[1]).*.*"
        if ([int]$Plan.network.prefix -ge 24) { $near = "$($bytes[0]).$($bytes[1]).$($bytes[2]).*" }
        $values.Proxy = "$($new.proxy)"
        $direct = 'localhost', '127.0.0.1', "*.$($Plan.old.domain)", $new.name, $new.address, $new.cluster, $near
        $values.ProxyBypass = @($direct | Where-Object { "$_" }) -join ','
    }
    # Microsoft's command shows its sign-in code as an ordinary message. It gets the usual settings of PowerShell while
    # it runs, because the strict setting of this script would stop it at its first small error.
    $strict = $global:ErrorActionPreference
    $global:ErrorActionPreference = 'Continue'; $ErrorActionPreference = 'Continue'
    try { Invoke-AzStackHciArcInitialization @values | Out-Host }
    finally { $global:ErrorActionPreference = $strict }
}

function Invoke-Part6 {
    $plan = Read-Plan
    Assert-Prepared $plan
    $new = $plan.new
    if ((Get-ArcState) -ne 'Connected') {
        if (-not (Get-Command -Name Invoke-AzStackHciArcInitialization @Quiet)) {
            throw 'the command of Microsoft for the registration is not there yet. Restart the server, wait ten minutes, and run part 6 again'
        }
        Write-Head 'This server will be registered with these values'
        Write-Say "Machine          $env:COMPUTERNAME"
        Write-Say "Subscription     $($new.subscription)"
        Write-Say "Resource group   $($new.group) (it is made when it does not exist)"
        Write-Say "Region           $($new.region)"
        Write-Say "Proxy            $(if ("$($new.proxy)") { $new.proxy } else { 'none' })"
        Write-Head 'What happens next'
        Write-Say '1. A web address and a code are shown. Open the address on any PC, type the code, and sign in.'
        Write-Say '2. The registration takes some minutes.'
        Write-Say '3. An update may come first: about 45 minutes and a restart. Then start part 6 again.'
        if (-not (Confirm-Change 'Register this server now? Its name and network cannot be changed afterwards.')) {
            Write-Say 'Nothing was registered.'
            return
        }
        Register-Node $plan
        foreach ($look in 1..10) { if ((Get-ArcState) -eq 'Connected') { break }; Start-Sleep -Seconds 15 }
    }
    if ((Get-ArcState) -ne 'Connected') {
        $state = Read-Try { (Get-ArcBootstrapStatus).Response.Status } 'no state'
        Write-Note "The server is not connected yet. The registration says: $state"
        Write-Say ('Wait ten minutes and run part 6 again. If it stays so, run Collect-ArcBootstrapSupportLogs, ' +
            "and send us its file and the folder $Folder.")
        return
    }
    Write-Ok "$env:COMPUTERNAME is registered with Azure Arc and connected."
    Write-Head 'The checks once more, for the result file'
    $open = Show-Checks $plan
    Write-Head 'Part 6 is done. The node is registered with Azure Arc.'
    if ($open -eq 0) { Write-Ok 'The node is ready for the deployment in the Azure portal.' }
    else { Write-Note "$open line(s) above need a look BEFORE the cluster is deployed. Please ask us when you cannot solve them." }
    Write-Say "Please send us these two files: $PortalFile and $ResultFile"
}
#endregion
