#region PART 4: WIPE THE DATA DRIVES OF THE OLD CLUSTER ================================================================
# Runs on   the new node
# Changes   ERASES every data drive of this server. There is no way back
# Why       the drives were part of the storage pool of the old cluster. Each still carries a piece of that pool and its
#           configuration. The deployment takes only drives that are empty
# Safety    it never touches the drive of the operating system, a boot card, a USB drive, or a disk of a SAN over iSCSI
#           or Fibre Channel. It refuses when the old cluster is not healthy, when the plan is older than a day, when a
#           disk may belong to a storage system outside of this server, or when the wrong service tag is typed. It
#           clears the drives for a new use. It is no certified erasure for drives that you give away.

# The data drives of this server and what is on them. A data drive is a drive inside the server (SAS, SATA, NVMe) that
# does not hold the operating system.
function Get-DataDrives {
    $system = @(Get-Disk | Where-Object { $_.IsBoot -or $_.IsSystem } | ForEach-Object { "$($_.Number)" })
    $pool = @{}   # which drive is in which old storage pool
    foreach ($p in @(Get-StoragePool @Quiet | Where-Object { -not $_.IsPrimordial })) {
        foreach ($d in @($p | Get-PhysicalDisk)) { $pool["$($d.UniqueId)"] = "$($p.FriendlyName)" }
    }
    # A drive with a number is in this server. The drives of the old pool without a number are in the other old nodes.
    foreach ($drive in @(Get-PhysicalDisk | Where-Object { "$($_.DeviceId)" -match '^\d+$' } | Sort-Object { [int]$_.DeviceId })) {
        if ($system -contains "$($drive.DeviceId)") { continue }
        if ("$($drive.BusType)" -notin 'SAS', 'SATA', 'NVMe', 'SCM', 'RAID') { continue }
        if ("$($drive.FriendlyName)" -match 'BOSS') { continue }
        $disk = Get-Disk -Number ([int]$drive.DeviceId) @Quiet
        $old = "$($pool["$($drive.UniqueId)"])"
        # Empty is a drive that a new pool can take. Windows names the reason when it cannot, also for a drive without partitions.
        $content = 'empty'
        if (-not $drive.CanPool) { $content = "not free: $(@($drive.CannotPoolReason) -join ', ')" }
        if ($disk -and "$($disk.PartitionStyle)" -ne 'RAW') {
            $content = "$($disk.PartitionStyle), $($disk.NumberOfPartitions) partition(s)"
        }
        if ($old) { $content = "in the old pool $old" }
        New-Row ([ordered]@{ Disk = [int]$drive.DeviceId; Size = "$([long]($drive.Size / 1GB)) GB"
            Media = "$($drive.MediaType)"; Bus = "$($drive.BusType)"; Model = "$($drive.FriendlyName)"; Content = $content
            Free = [bool]$drive.CanPool; Id = "$($drive.UniqueId)"; InPool = [bool]$old })
    }
}

# Clears these drives, in the order of Microsoft's page on Storage Spaces Direct:
#   1. the old pool: make it writable, remove its virtual disks, remove the pool. Only a pool of which every drive in
#      this server is named; most of its drives are elsewhere, so some of these steps may fail, and that is fine
#   2. reset each drive: this takes the mark of the old pool from it
#   3. clear each drive: this removes every partition and all data
function Clear-Drives($Named) {
    $Ids = @($Named | ForEach-Object { $_.Id }); $places = @($Named | ForEach-Object { "$($_.Disk)" })
    $here = @(Get-PhysicalDisk | Where-Object { "$($_.DeviceId)" -match '^\d+$' } | ForEach-Object { "$($_.UniqueId)" })
    foreach ($p in @(Get-StoragePool @Quiet | Where-Object { -not $_.IsPrimordial })) {
        $held = @($p | Get-PhysicalDisk @Quiet | ForEach-Object { "$($_.UniqueId)" })
        $mine = @($here | Where-Object { $held -contains $_ })
        if ($mine.Count -eq 0 -or @($mine | Where-Object { $Ids -notcontains $_ }).Count -gt 0) { continue }
        $p | Set-StoragePool -IsReadOnly:$false @Quiet
        $p | Get-VirtualDisk @Quiet | Remove-VirtualDisk -Confirm:$false @Quiet
        $p | Remove-StoragePool -Confirm:$false @Quiet
    }
    Update-StorageProviderCache -DiscoveryLevel Full @Quiet
    $drives = @(Get-PhysicalDisk | Where-Object { $Ids -contains "$($_.UniqueId)" -and $places -contains "$($_.DeviceId)" })
    foreach ($drive in @($drives | Where-Object { -not $_.CanPool })) { $drive | Reset-PhysicalDisk @Quiet }
    Update-StorageProviderCache -DiscoveryLevel Full @Quiet
    $numbers = @($drives | ForEach-Object { "$($_.DeviceId)" })
    foreach ($disk in @(Get-Disk | Where-Object { $numbers -contains "$($_.Number)" -and -not $_.IsBoot -and -not $_.IsSystem })) {
        try {
            if ($disk.IsOffline) { Set-Disk -Number $disk.Number -IsOffline $false }
            if ($disk.IsReadOnly) { Set-Disk -Number $disk.Number -IsReadOnly $false }
            if ("$($disk.PartitionStyle)" -ne 'RAW') { Clear-Disk -Number $disk.Number -RemoveData -RemoveOEM -Confirm:$false }
        }
        catch { Write-Note "Disk $($disk.Number): $($_.Exception.Message)" }
    }
    Update-StorageProviderCache -DiscoveryLevel Full @Quiet
}

# Why none of these drives may be erased now, as a text; nothing when it may be done.
function Get-WipeDoubt($Plan, $Drives) {
    if (@($Plan.storage.bad).Count -gt 0) {
        return "in the current cluster $(@($Plan.storage.bad) -join '; '). Its data may still need these drives. " +
            'Repair it first, then run part 1 again and copy the plan here'
    }
    $age = [datetime]::UtcNow - [datetime]("$($Plan.written)" -replace ' UTC$', '')
    if ($age.TotalHours -gt 24) {
        return 'the plan is older than a day. Run part 1 again on the current cluster, so that its volumes are read now, ' +
            'and copy the plan here'
    }
    if ($age.TotalMinutes -lt -10) {
        return "the clock of this server is behind: by it, the plan was written in the future ($($Plan.written)). Nobody can tell then " +
            'how old the plan is. Set the clock right (w32tm /resync /force), and run part 4 again'
    }
    # A disk of a storage system outside of this server looks like a drive of its own when it is connected by a SAS cable. For
    # most of them, Windows does not know whether they are an SSD or a hard disk.
    $strange = @($Drives | Where-Object { -not $_.InPool -and $_.Media -notin 'SSD', 'HDD', 'SCM' } |
            ForEach-Object { "disk $($_.Disk) ($($_.Model))" })
    if ($strange.Count -gt 0) {
        return "Windows does not know what kind of drive this is: $($strange -join ', '). It may belong to a storage system " +
            'outside of this server. If so, disconnect that system and run part 4 again. If not, please ask us'
    }
    # The drives are cleared by their unique number. Two disks with the same number could be mixed up, so all disks are asked.
    $all = @(Get-PhysicalDisk | Where-Object { "$($_.DeviceId)" } | ForEach-Object { "$($_.UniqueId)" })
    foreach ($drive in $Drives) {
        if (-not $drive.Id -or @($all | Where-Object { $_ -eq $drive.Id }).Count -ne 1) {
            return "Windows gives disk $($drive.Disk) no unique number of its own. Please tell us before you go on"
        }
    }
}

function Invoke-Part4 {
    $plan = Read-Plan
    Assert-Prepared $plan
    $drives = @(Get-DataDrives)
    Write-Head 'The data drives of this server'
    if ($drives.Count -eq 0) { throw 'no data drive was found. Check the storage controller' }
    Write-Rows @($drives | Select-Object Disk, Size, Media, Bus, Model, Content)
    $full = @($drives | Where-Object { $_.Content -ne 'empty' })
    if ($full.Count -eq 0) {
        Write-Ok "All $($drives.Count) data drives are empty. Nothing was changed."
        Write-Say 'NEXT  part 5 checks the node.'
        return
    }
    $doubt = Get-WipeDoubt $plan $full
    if ($doubt) { throw "no drive was erased: $doubt" }

    Write-Head "ALL DATA on these $($full.Count) drive(s) will be erased for good: disk $(@($full | ForEach-Object { $_.Disk }) -join ', ')"
    Write-Say "The volumes of the current cluster were online at $($plan.written)."
    if (@($plan.storage.weak).Count -gt 0) {
        Write-Note ("The current cluster has only one copy left of: $(@($plan.storage.weak) -join ', '). " +
            'After the wipe, no other copy exists.')
        if (-not (Confirm-Change 'Do you have a backup of its VMs?')) { Write-Say 'Nothing was erased.'; return }
    }
    # Typing the tag from the label makes sure that this console belongs to the server that is meant.
    $serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim()
    if (-not $serial) {
        throw ('no drive was erased: this server knows no service tag of its own, so nobody can prove that it is the right one. ' +
            'The maker of the server can write the tag back into it')
    }
    if ((Read-Text 'To erase them, type the service tag of the NEW node (see its label, its iDRAC or part 2)') -ne $serial) {
        Write-Note 'This server has another service tag. Nothing was erased.'
        return
    }
    Clear-Drives $full
    $after = @(Get-DataDrives)
    Write-Head 'After the wipe'
    Write-Rows @($after | Select-Object Disk, Size, Media, Bus, Model, Content)
    $left = @($after | Where-Object { $_.Content -ne 'empty' -or -not $_.Free })
    if ($left.Count -gt 0) {
        Write-Note ("Disk $(@($left | ForEach-Object { $_.Disk }) -join ', ') is not free yet. Restart the server and run part 4 again. " +
            'If it stays so, please ask us: the column Content says why.')
        return
    }
    Write-Ok "All $($after.Count) data drives are empty."
    Write-Head 'Part 4 is done.'
    Write-Say 'NEXT  part 5 checks the node.'
}
#endregion
