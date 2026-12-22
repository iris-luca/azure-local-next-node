<!-- Built by build.py from src/guide.md. Change it there. -->
# Azure Local: prepare the next node

You run an Azure Local cluster. Another server, with a fresh installation of Azure Local, becomes the first node of a **new** cluster. This script reads how a node of your current cluster is built, and prepares the new node by it: computer name, names of the network ports, address, VLAN, DNS, time, empty data drives, and the registration with Azure Arc. After that, you deploy the new cluster in the Azure portal as a cluster of one node. Your VMs move later.

**Download** [the script, AzLocal-NextNode.ps1](https://github.com/iris-luca/azure-local-next-node/releases/latest/download/AzLocal-NextNode.ps1), and [this guide as one web page](https://github.com/iris-luca/azure-local-next-node/releases/latest/download/Azure-Local-Next-Node.html) for reading it offline.

## The six parts

| Part | What it does | Where you run it | What it changes | Takes about |
|---|---|---|---|---|
| [1](#part-1-read-the-current-cluster-and-write-the-plan) | Reads the current cluster and writes the plan | One node of the current cluster | Nothing. It writes files | 5 minutes |
| [2](#part-2-look-at-the-new-node) | Looks at the new node | The new node | Nothing | 1 minute |
| [3](#part-3-set-the-names-the-address-and-the-basic-settings) | Sets the names, the address, VLAN, DNS and time | The new node, at its console | The new node. It restarts once | 10 minutes |
| [4](#part-4-wipe-the-data-drives-and-the-old-cluster-configuration-on-them) | Wipes the data drives | The new node | **Erases the data drives for good** | 5 minutes |
| [5](#part-5-check-that-the-node-is-ready-for-azure) | Checks that the node is ready for Azure | The new node | Nothing | 1 minute |
| [6](#part-6-register-the-node-with-azure-arc) | Registers the node with Azure Arc | The new node | Registers the node in Azure | 15 minutes, or an hour when an update comes first |

No part changes your current cluster, and its VMs keep running.

You start every part on its own. Each part first says what it is for and what it changes, and it asks before it changes anything. You can stop after any part and go on later. You can also start any part again: what is right already stays as it is.

## Before you start

- **The current cluster is healthy.** All its volumes are online, and you have a backup of its VMs.
- **The new node is out of the current cluster.** If this server was one of its nodes, remove it from the cluster first. Then install Azure Local fresh on it (24H2 or newer, build 26100 or newer), with the drivers and the firmware of the maker of the server.
- **Its data drives fit a cluster of one node.** It has at least two data drives, all of one type, SSD or NVMe, each of 500 GB or more. A cluster of one node takes no hard disks and no mix of types ([Microsoft's requirements](https://learn.microsoft.com/en-us/azure/azure-local/concepts/system-requirements-23h2?view=azloc-2611)). If your node has other drives, please ask us before you start.
- **You can sign in** to a node of the current cluster as a domain administrator, and to the new node as its local Administrator. The local password needs 14 or more characters, with capital letters, small letters, digits and signs, because the deployment asks for it.
- **You can see the console of the new node** (iDRAC, iLO, or a screen and keyboard). Part 3 changes its address, and that cuts off a remote session.
- **You have a free computer name and free addresses** in the management network: one for the new node, and six in a row for the new cluster. Take none from the range that was reserved for your current cluster when it was deployed: some of those addresses do not answer, so they only look free. Do not use the old name of this server again: your domain and Azure still know it.
- **Somebody can sign in to Azure for part 6:** an Owner of the resource group, or a person who has the roles *Azure Connected Machine Onboarding* and *Azure Connected Machine Resource Administrator* on it ([Microsoft's page on the rights](https://learn.microsoft.com/en-us/azure/azure-local/deploy/deployment-arc-register-server-permissions?view=azloc-2611)).
- **The new node can reach Azure** on the ports 443 and 80, directly or through a proxy ([Microsoft's list of addresses](https://learn.microsoft.com/en-us/azure/azure-local/concepts/firewall-requirements?view=azloc-2611)).

The script never asks for a password, and no file that it writes holds one. It sends nothing to us. It talks to your own servers. Part 5 also tests whether the new node can reach Azure, and part 6 registers it there.

## Bring the script to the current cluster

1. On any PC, download [AzLocal-NextNode.ps1](https://github.com/iris-luca/azure-local-next-node/releases/latest/download/AzLocal-NextNode.ps1).
2. On one node of the current cluster, make the folder `C:\AzLocal` and copy the file into it. From your PC, Explorer opens the disk of the node under `\\NODE01\c$`, with the name of your node instead of NODE01.
3. Sign in to this node at its console or with Remote Desktop, and open PowerShell as Administrator. If the menu SConfig opens, choose 15. A PowerShell session over the network (`Enter-PSSession`) does not work: it passes no keys on to the script.

You do not have to bring the script to the new node yourself. At its end, part 1 shows the lines that do it.

Every part starts with the same line. Only the number at the end changes. Without a number, the script shows the list of its parts and does nothing else. The words `-ExecutionPolicy Bypass` hold for this one start only and change no setting of the server.

## Part 1: Read the current cluster and write the plan

| | |
|---|---|
| **Purpose** | What the new node needs to know is already set up in your current cluster: network, VLAN, port names, DNS, time, virtual switch, Azure. Part 1 reads it, so that nobody has to copy it by hand. It asks for the few values that are new. The result is the plan, and all other parts work with it. |
| **Run it on** | One node of the current cluster, signed in as a domain administrator |
| **What it changes** | Nothing in the cluster. It writes three files into `C:\AzLocal`: the plan, the values for the Azure portal, and a log |
| **Way back** | Not needed |

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 1
```

It asks these questions. Enter takes the value in the brackets. When you run part 1 again, the brackets hold the answers that you gave the last time.

| Question | What to answer |
|---|---|
| Computer name of the new node | A free name of up to 15 letters, digits and hyphens. The script proposes the next one in your row, and asks the domain whether it is free |
| Fixed address of the new node | A free address in the management network. The script looks whether a computer answers there. When that is the new node itself, because it has this address already, type yes |
| VLAN tag of the management network | Enter, unless the switch ports of the new node are set up in another way |
| Name of the new cluster | The name that you will use in the portal. Enter leaves it open. If the new node uses a proxy, part 6 needs this name |
| First of 6 free addresses in a row | The new cluster needs six addresses of its own, and none from the range of the current cluster. Keep them free for it. Enter leaves it open |
| Azure tenant, subscription and region | The first time, the brackets hold those of the current cluster |
| Resource group for the NEW cluster | A group of its own keeps the new cluster and the current one apart in Azure. The registration makes it when it does not exist. If the person of part 6 has rights on this one group only, make the group in the portal first |
| Proxy to the internet | Enter, unless the new node goes out another way |

<details>
<summary>What you will see in part 1 (example)</summary>

```text
== PART 1 of 6: Read the current cluster and write the plan
  Runs on   a node of the current cluster
  Purpose   Picks up how a node of the current cluster is built: network ports, addresses, VLAN, storage, VMs,
            Azure. Asks for the name and the address of the new node. Writes all of it into the plan that the other
            parts use.
  Changes   Nothing in the cluster. It only writes files into its own folder.
  Way back  Not needed.
  Reading the cluster ...
  Reading the VMs of NODE01 ...
  Reading the VMs of NODE02 ...
  Reading the VMs of NODE03 ...

== Cluster HCI-CL01, Azure Local 23H2 (25398.1), PowerEdge R650
  Node   State Address
  ----   ----- -------
  NODE01 Up    10.20.30.11
  NODE02 Up    10.20.30.12
  NODE03 Up    10.20.30.13
  Port   Carries             Link    Card
  ----   -------             ----    ----
  pNIC01 Management, Compute 25 Gbps Broadcom NetXtreme
  pNIC02 Management, Compute 25 Gbps Broadcom NetXtreme
  SMB01  Storage             25 Gbps Mellanox ConnectX-5 Adapter
  SMB02  Storage             25 Gbps Mellanox ConnectX-5 Adapter
  Network       10.20.30.11/24, gateway 10.20.30.1, DNS 10.20.30.5, 10.20.30.6, VLAN 0
  Virtual switch of the VMs  ConvergedSwitch(mgmt)
  VMs           9 with 72 GB of memory; this node has 512 GB
  Data drives   4 x SSD 1788 GB in this node

== The new node. Enter takes the value in [ ].
  NOTE  Take no address from the range that was reserved for the current cluster when it was deployed. Some of
        those addresses do not answer, so they only look free.
  ? Computer name of the new node [NODE05]: <Enter>
  ? Fixed address of the new node: 10.20.30.15
  Looking whether 10.20.30.15 is free ...
  ? VLAN tag of the management network (0 = none) [0]: <Enter>
  ? Name of the new cluster (Enter = decide later): HCI-CL02
  ? First of 6 free addresses in a row for the new cluster (Enter = decide later): 10.20.30.40
  Looking whether 10.20.30.40 to 10.20.30.45 are free ...
  ? Azure tenant ID [11111111-1111-1111-1111-111111111111]: <Enter>
  ? Azure subscription ID [22222222-2222-2222-2222-222222222222]: <Enter>
  ? Azure region [eastus]: <Enter>
  ? Resource group for the NEW cluster (the current cluster is in rg-oldcl) [rg-hci-cl02]: <Enter>
  ? Proxy to the internet, such as http://proxy:8080, or none [none]: <Enter>

== Part 1 is done. Nothing was changed in the cluster.
  OK    The plan                     C:\AzLocal\NextNode-Plan.json
  OK    The values for the portal    C:\AzLocal\NextNode-Portal-Values.txt

== NEXT: at the console of the NEW node, in PowerShell (SConfig: number 15), one line after the other
  Only when the new node has no network yet. The first line shows the names of its ports:
      Get-NetAdapter -Physical
      New-NetIPAddress -InterfaceAlias '<its management port>' -IPAddress 10.20.30.15 -PrefixLength 24 -DefaultGateway 10.20.30.1
  Then get the folder with the plan from this server, and start part 2:
      net use '\\10.20.30.11\c$' * /user:corp.example\<your administrator>
      robocopy '\\10.20.30.11\c$\AzLocal' C:\AzLocal
      powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 2
```

</details>

**Read the yellow NOTE lines.** They name what needs your decision, such as a volume that is not online.

**Go on when** it says "Part 1 is done". Then go to the console of the new node and enter the lines that stand under NEXT, one after the other. They give the new node its first network and bring the folder over:

1. `Get-NetAdapter -Physical` shows the network ports. Take the one that is cabled to your management network. Its status is Up.
2. `Set-NetAdapter` sets the VLAN tag. The line is only shown when your network has one.
3. `New-NetIPAddress` gives this port the planned address. If the new node reaches the current cluster already, leave out these first three lines.
4. `net use` opens the disk of the current node. Windows asks for the password of your administrator.
5. `robocopy` copies the folder with the script and the plan.

The code of this part, with its comments: [src/01-part1.ps1](src/01-part1.ps1)

## Part 2: Look at the new node

| | |
|---|---|
| **Purpose** | Before anything is changed, you see whether this is the right server, which of its network ports belongs to which port of a current node, what part 3 will set, and what is still on the drives. The script finds the matching port by the card and its place in the server, whatever its name is. |
| **Run it on** | The new node |
| **What it changes** | Nothing |
| **Way back** | Not needed |

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 2
```

<details>
<summary>What you will see in part 2 (example)</summary>

```text
== PART 2 of 6: Look at the new node
  Runs on   the new node
  Purpose   Compares the new node with the plan: is it the right server, which network port is which, what will part
            3 set, what is still on the drives.
  Changes   Nothing.
  Way back  Not needed.

== This server (the plan was written at 2026-12-22 15:52 UTC)
  Name now        WIN-ABC, planned NODE05
  Service tag     7ABC123   (the serial number of the server; part 4 asks for it)
  Model           PowerEdge R650, 512 GB of memory
  System          Azure Local 24H2 (26100.1)

== Its network ports
  No Port now   Planned name Carries             Link    Hardware          Card
  -- --------   ------------ -------             ----    --------          ----
   1 Ethernet 1 pNIC01       Management, Compute 25 Gbps 00-00-5E-00-53-01 Broadcom NetXtreme
   2 Ethernet 2 pNIC02       Management, Compute 25 Gbps 00-00-5E-00-53-02 Broadcom NetXtreme
   3 Ethernet 3 SMB01        Storage             25 Gbps 00-00-5E-00-53-03 Mellanox ConnectX-5 Adapter
   4 Ethernet 4 SMB02        Storage             25 Gbps 00-00-5E-00-53-04 Mellanox ConnectX-5 Adapter

== What differs from the plan
  Setting                        Now                                            Planned
  -------                        ---                                            -------
  Computer name                  WIN-ABC                                        NODE05
  Name of port 00-00-5E-00-53-01 Ethernet 1                                     pNIC01
  Name of port 00-00-5E-00-53-02 Ethernet 2                                     pNIC02
  Name of port 00-00-5E-00-53-03 Ethernet 3                                     SMB01
  Name of port 00-00-5E-00-53-04 Ethernet 4                                     SMB02
  Address of Ethernet 1          10.20.30.99/24 dhcp                            10.20.30.15/24 manual
  DNS servers                    10.20.30.5                                     10.20.30.5, 10.20.30.6
  Ports with DHCP                Ethernet 1, Ethernet 2, Ethernet 3, Ethernet 4
  Time zone                      Pacific Standard Time                          Eastern Standard Time
  Time servers                   NTP time.windows.com,0x8                       NTP 10.20.30.5,0x8 10.20.30.6,0x8
  Updates install by themselves  yes                                            no

== Its data drives
  Disk Size    Media Bus  Model            Content
  ---- ----    ----- ---  -----            -------
     1 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     2 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     3 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     4 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01

== Part 2 is done. Nothing was changed.
  NEXT  part 3 sets what differs.
```

</details>

**Check three things yourself:**

1. **Is this the right server?** Compare the service tag with the label on the server or with its iDRAC.
2. **Do the ports fit your cables?** Each line shows a port, its planned name, what it will carry, its speed and its hardware address.
3. **Are these the drives that you expect?** Part 4 erases them.

**Stop when** it says that this server is not the new node. This is a safety lock: a server that belongs to a domain or a cluster, or that holds VMs, is refused by all parts from 2 to 6.

**Go on when** all three are right.

The code of this part, with its comments: [src/02-part2.ps1](src/02-part2.ps1)

## Part 3: Set the names, the address and the basic settings

| | |
|---|---|
| **Purpose** | Azure takes over the name and the network of the node as they are when it is registered, and they cannot be changed afterwards. So they are set first. The network ports get the same names as in your current nodes, so that both clusters are built alike. |
| **Run it on** | The new node, at its console. In a PowerShell session over the network the script refuses to run, because the new address would cut it off half way |
| **What it changes** | Computer name, names of the network ports, VLAN, fixed address, gateway, DNS servers, time zone and time servers. DHCP goes off, and PowerShell remoting goes on. Windows Update no longer installs by itself, because Azure Local gets its updates through Azure. The node restarts once |
| **Way back** | Run part 1 again with other answers, copy the folder to the new node again, and run part 3 again. This works until part 6 |

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 3
```

It asks three times:

1. **The number of the port that gets the address.** Enter takes the port that the script has found.
2. **The word yes**, after it has shown every setting as it is now and as it will be. Any other answer changes nothing.
3. **Enter** for the restart.

<details>
<summary>What you will see in part 3 (example)</summary>

```text
== PART 3 of 6: Set the names, the address and the basic settings
  Runs on   the new node
  Purpose   Azure takes over the name and the network of the node as they are when it is registered, and they cannot
            be changed afterwards. So they are set first.
  Changes   Computer name, names of the network ports, fixed address, VLAN, gateway, DNS, time. DHCP goes off.
            Windows Update no longer installs by itself. The node restarts once.
  Way back  Run part 1 again with other answers, copy the plan to the new node, and run part 3 again. This works
            until part 6.

== The network ports of this server
  No Port now   Planned name Carries             Link    Hardware          Card
  -- --------   ------------ -------             ----    --------          ----
   1 Ethernet 1 pNIC01       Management, Compute 25 Gbps 00-00-5E-00-53-01 Broadcom NetXtreme
   2 Ethernet 2 pNIC02       Management, Compute 25 Gbps 00-00-5E-00-53-02 Broadcom NetXtreme
   3 Ethernet 3 SMB01        Storage             25 Gbps 00-00-5E-00-53-03 Mellanox ConnectX-5 Adapter
   4 Ethernet 4 SMB02        Storage             25 Gbps 00-00-5E-00-53-04 Mellanox ConnectX-5 Adapter
  ? Number of the port that gets the address (it is cabled to the management network) [1]: <Enter>

== This will be set
  Setting                        Now                                            Planned
  -------                        ---                                            -------
  Computer name                  WIN-ABC                                        NODE05
  Name of port 00-00-5E-00-53-01 Ethernet 1                                     pNIC01
  Name of port 00-00-5E-00-53-02 Ethernet 2                                     pNIC02
  Name of port 00-00-5E-00-53-03 Ethernet 3                                     SMB01
  Name of port 00-00-5E-00-53-04 Ethernet 4                                     SMB02
  Address of Ethernet 1          10.20.30.99/24 dhcp                            10.20.30.15/24 manual
  DNS servers                    10.20.30.5                                     10.20.30.5, 10.20.30.6
  Ports with DHCP                Ethernet 1, Ethernet 2, Ethernet 3, Ethernet 4
  Time zone                      Pacific Standard Time                          Eastern Standard Time
  Time servers                   NTP time.windows.com,0x8                       NTP 10.20.30.5,0x8 10.20.30.6,0x8
  Updates install by themselves  yes                                            no
  ? Set this now? The server may restart at the end. Type yes to go on: yes
  OK    Windows Update no longer installs by itself.
  OK    The network ports have their planned names.
  OK    pNIC01 has the address 10.20.30.15. No other port of the table has one.
  OK    The time server answers. The clock differs by 0.4 seconds.
  OK    The name NODE05 is set. It is valid after the restart.

== Part 3 is done after the restart.
  NEXT  sign in again after the restart, and start part 4.
  ? Press Enter to restart this server now: <Enter>
```

</details>

**Go on when** the node has restarted and you have signed in again.

The code of this part, with its comments: [src/03-part3.ps1](src/03-part3.ps1)

## Part 4: Wipe the data drives and the old cluster configuration on them

| | |
|---|---|
| **Purpose** | The data drives were part of a cluster. Each of them still carries a piece of its storage pool, of its configuration and of its data. A new cluster takes empty drives only. |
| **Run it on** | The new node |
| **What it changes** | **It erases every data drive of this server.** It does not touch the drive of the operating system, USB drives, or disks of a SAN over iSCSI or Fibre Channel. If a storage system is connected to this server with SAS cables, disconnect it first: its disks look like drives of the server |
| **Way back** | **None.** What was on these drives is gone |

**Make sure that you have a backup of the VMs of your current cluster before you start this part.**

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 4
```

It shows the drives and what is on them. It starts only after you have typed the service tag of the new node. Then it removes the old storage pool, resets every data drive and clears all partitions.

It erases nothing when

- this server is not the new node of the plan, belongs to a domain or a cluster, or holds VMs,
- a volume of the current cluster was not online when part 1 read it, because its data may still need these drives,
- the plan is older than 24 hours; then run part 1 again and copy the folder again,
- Windows cannot tell what kind of drive one of them is, because it may belong to a storage system outside of this server,
- the service tag that you type is not the one of this server.

<details>
<summary>What you will see in part 4 (example)</summary>

```text
== PART 4 of 6: Wipe the data drives and the old cluster configuration on them
  Runs on   the new node
  Purpose   The data drives were part of a cluster and still carry its storage pool. A new cluster takes empty
            drives only.
  Changes   ERASES every data drive of this node. The drive of the operating system is not touched.
  Way back  None. What was on these drives is gone.

== The data drives of this server
  Disk Size    Media Bus  Model            Content
  ---- ----    ----- ---  -----            -------
     1 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     2 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     3 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01
     4 1788 GB SSD   NVMe Dell NVMe PM1733 in the old pool S2D on HCI-CL01

== ALL DATA on these 4 drive(s) will be erased for good: disk 1, 2, 3, 4
  The volumes of the current cluster were online at 2026-12-22 15:52 UTC.
  ? To erase them, type the service tag of the NEW node (see its label, its iDRAC or part 2): 7ABC123

== After the wipe
  Disk Size    Media Bus  Model            Content
  ---- ----    ----- ---  -----            -------
     1 1788 GB SSD   NVMe Dell NVMe PM1733 empty
     2 1788 GB SSD   NVMe Dell NVMe PM1733 empty
     3 1788 GB SSD   NVMe Dell NVMe PM1733 empty
     4 1788 GB SSD   NVMe Dell NVMe PM1733 empty
  OK    All 4 data drives are empty.

== Part 4 is done.
  NEXT  part 5 checks the node.
```

</details>

**Go on when** it says that all data drives are empty. If it names a drive that is not free yet, restart the node and run part 4 again.

This makes the drives ready for a new cluster. It is no certified erasure for drives that leave your company.

The code of this part, with its comments: [src/04-part4.ps1](src/04-part4.ps1)

## Part 5: Check that the node is ready for Azure

| | |
|---|---|
| **Purpose** | The portal checks the node again at the deployment. What shows here is repaired in minutes. In the portal, it costs you a failed deployment. |
| **Run it on** | The new node |
| **What it changes** | Nothing. It writes the result into `C:\AzLocal\NextNode-Result.txt` |
| **Way back** | Not needed |

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 5
```

<details>
<summary>What you will see in part 5 (example)</summary>

```text
== PART 5 of 6: Check that the node is ready for Azure
  Runs on   the new node
  Purpose   Checks what Azure checks again at the deployment, so that a problem shows now and not in the portal.
  Changes   Nothing.
  Way back  Not needed.

== The checks
  Reading. This takes about a minute ...
  OK     Name and address as planned      NODE05
  OK     One default gateway              10.20.30.1
  OK     No port with DHCP                none
  OK     Network drivers of the maker     all ports
  OK     The domain is found              corp.example
  OK     Clock                            0.4 seconds off
  OK     Way to login.microsoftonline.com port 443
  OK     Way to management.azure.com      port 443
  OK     Way to gbl.his.arc.azure.com     port 443
  OK     Memory of 32 GB or more          512 GB
  OK     System drive of 200 GB or more   446 GB
  OK     System drive is a mirror         DELLBOSS VD
  OK     Data drives are empty            4 of 4
  OK     Data drives of 500 GB or more    all
  OK     One type of flash drive          SSD NVMe
  OK     All devices have a driver        yes
  OK     Secure Boot is on
  OK     TPM 2.0 is ready
  OK     No installation disc left        none
  OK     Command for Azure Arc is there

== Part 5 is done. Nothing was changed.
  OK    The result is in C:\AzLocal\NextNode-Result.txt
  NEXT  part 6 registers the node with Azure Arc.
```

</details>

**Go on when** every line says OK. Under a line with CHECK stands what to do. Repair it, and run part 5 again. One line may stay open: "System drive is a mirror" goes by the name of the drive only. When you know that the system lies on two mirrored drives, go on.

The code of this part, with its comments: [src/05-part5.ps1](src/05-part5.ps1)

## Part 6: Register the node with Azure Arc

| | |
|---|---|
| **Purpose** | The registration makes the node visible in your Azure subscription. The portal picks it from there when you deploy the cluster. |
| **Run it on** | The new node |
| **What it changes** | It registers the node in the resource group of the plan, with Microsoft's own command. That command may install an update first and restart the node |
| **Way back** | Only a new installation of the operating system undoes it. So look at the name, the address, the subscription and the resource group once more before you type yes |

```powershell
powershell -ExecutionPolicy Bypass -File C:\AzLocal\AzLocal-NextNode.ps1 -Part 6
```

The person with the rights in Azure does not have to be at the server. The command shows a web address and a code. This person opens the address on any PC, types the code, and signs in there.

<details>
<summary>What you will see in part 6 (example)</summary>

```text
== PART 6 of 6: Register the node with Azure Arc
  Runs on   the new node
  Purpose   Makes the node visible in your Azure subscription. The portal picks it from there when you deploy the
            cluster.
  Changes   Registers this server in the resource group of the plan, with the command of Microsoft. That command may
            install an update first and restart the server.
  Way back  Only a new installation of the operating system undoes it.

== This server will be registered with these values
  Machine          NODE05
  Subscription     22222222-2222-2222-2222-222222222222
  Resource group   rg-hci-cl02 (it is made when it does not exist)
  Region           eastus
  Proxy            none

== What happens next
  1. A web address and a code are shown. Open the address on any PC, type the code, and sign in.
  2. The registration takes some minutes.
  3. An update may come first: about 45 minutes and a restart. Then start part 6 again.
  ? Register this server now? Its name and network cannot be changed afterwards. Type yes to go on: yes
To sign in, use a web browser to open the page https://microsoft.com/devicelogin and enter the code ABCD12345 to authenticate.
  OK    NODE05 is registered with Azure Arc and connected.
  OK    It is in the resource group rg-hci-cl02, eastus, subscription 22222222-2222-2222-2222-222222222222.

== The checks once more, for the result file
  Reading. This takes about a minute ...
  OK     Name and address as planned      NODE05
  OK     One default gateway              10.20.30.1
  OK     No port with DHCP                none
  OK     Network drivers of the maker     all ports
  OK     The domain is found              corp.example
  OK     Clock                            0.4 seconds off
  OK     Way to login.microsoftonline.com port 443
  OK     Way to management.azure.com      port 443
  OK     Way to gbl.his.arc.azure.com     port 443
  OK     Memory of 32 GB or more          512 GB
  OK     System drive of 200 GB or more   446 GB
  OK     System drive is a mirror         DELLBOSS VD
  OK     Data drives are empty            4 of 4
  OK     Data drives of 500 GB or more    all
  OK     One type of flash drive          SSD NVMe
  OK     All devices have a driver        yes
  OK     Secure Boot is on
  OK     TPM 2.0 is ready
  OK     No installation disc left        none
  OK     Command for Azure Arc is there

== Part 6 is done. The node is registered with Azure Arc.
  OK    The node is ready for the deployment in the Azure portal.
  Please send us these two files: C:\AzLocal\NextNode-Portal-Values.txt and C:\AzLocal\NextNode-Result.txt
```

</details>

**Go on when** it says that the node is registered with Azure Arc and connected, and names the resource group of your plan. If an update was installed and the node has restarted, sign in again and start part 6 once more.

The code of this part, with its comments: [src/06-part6.ps1](src/06-part6.ps1)

## Next: deploy the new cluster in the Azure portal

1. **Prepare Active Directory.** The deployment needs an organizational unit (OU) of its own and a deployment account. A domain administrator makes both with these two commands of Microsoft, on a computer of the domain. The name of the account has at most 20 characters, and its password at least 14.
2. **Deploy the cluster in the portal** with the values from `C:\AzLocal\NextNode-Portal-Values.txt`. The file lists them page by page.
3. **Take the same network intents with the same names as in the current cluster.** The virtual switch gets its name from the intent. When the name is the same, your VMs find their switch on the new cluster and can move without a change.
4. **If more nodes will join later**, choose the network layout that the larger cluster will have, already now for the first node.

```powershell
Install-Module AsHciADArtifactsPreCreationTool -Repository PSGallery -Force
New-HciAdObjectsPreCreation -AzureStackLCMUserCredential (Get-Credential) -AsHciOUName "OU=HCI-CL02,DC=corp,DC=example"
```

<details>
<summary>The values for the portal (example)</summary>

```text
VALUES FOR THE AZURE PORTAL (Azure Local: deploy a cluster), written 2026-12-22 15:52 UTC

PAGE BASICS
  Subscription          22222222-2222-2222-2222-222222222222
  Resource group        rg-hci-cl02
  Instance name         HCI-CL02
  Region                eastus
  Cluster options       Standard, with Storage Spaces Direct
  Machine               NODE05

PAGE CONFIGURATION
  Domain                corp.example
  OU and account        an OU of its own and a deployment account, made before with New-HciAdObjectsPreCreation

PAGE NETWORKING
  Take the same groups of traffic and the same intent names as in the current cluster. The virtual switch of
  the VMs then has the same name, and the VMs can move without a change.
  Intent                mgmt: Management + Compute on pNIC01, pNIC02
                        jumbo frames 9014, RDMA off
  Intent                storage: Storage on SMB01, SMB02
                        jumbo frames 9014, RDMA on RoCEv2, storage VLANs 711, 712
  IP allocation         Manual
  Starting IP           10.20.30.40
  Ending IP             10.20.30.45
  Subnet mask           255.255.255.0
  Default gateway       10.20.30.1
  DNS servers           10.20.30.5, 10.20.30.6

THE NEW NODE
  Name and address      NODE05, 10.20.30.15/24, VLAN 0

FOR MOVING THE VMS LATER
  Virtual switches      ConvergedSwitch(mgmt)
  VLANs of the VMs      101, 102, 103   (the switch ports of the new node must carry them)
  VMs now               9, with 72 GB of memory together
  Data in the volumes   1400 GB
  A current node has    512 GB of memory and 4 x SSD 1788 GB
  Room in the new one   about 3576 GB when it is built the same (each piece of data is kept twice)
```

</details>

Microsoft's pages for this step: [Active Directory](https://learn.microsoft.com/en-us/azure/azure-local/deploy/deployment-prep-active-directory?view=azloc-2611), [network planning](https://learn.microsoft.com/en-us/azure/azure-local/plan/cloud-deployment-network-considerations?view=azloc-2611), [deployment in the portal](https://learn.microsoft.com/en-us/azure/azure-local/deploy/deploy-via-portal?view=azloc-2611).

## If something goes wrong

A line that begins with STOP says why a part has ended. It changes nothing after that point, and you can start the part again.

| What you see | What to do |
|---|---|
| "running scripts is disabled" or "is not digitally signed" | A group policy of your domain decides which scripts may run. Ask the person who looks after these policies |
| "#requires statement for running as Administrator" | Open PowerShell as Administrator |
| STOP: there is no plan in C:\AzLocal | The folder was not copied to the new node. Enter the lines that part 1 showed under NEXT |
| STOP: this server is not the new node, or it is not ready | A safety lock. The text names the reason, for example that the server still belongs to a domain. Nothing was changed |
| STOP: this window passes no keys on to the script | You are in a PowerShell session over the network. Sign in at the console of the server or with Remote Desktop, and start the part there |
| STOP: this server is registered with Azure Arc already | A safety lock. After part 6, the name and the network must stay as they are. Look whether the right plan was copied to this server. When only DHCP is still on at a port, no new installation is needed: part 5 shows the command that switches it off |
| STOP: another computer answers at the address | The planned address is in use. Run part 1 again, choose another address, and copy the folder again |
| After part 3, the node has no network | The address is on the wrong port, or the VLAN is wrong. Run part 3 again at the console and choose another port. For another VLAN, begin with part 1 |
| STOP: no drive was erased | A safety lock of part 4. The text names the reason |
| The server is not connected yet | Wait ten minutes and run part 6 again. If it stays so, run `Collect-ArcBootstrapSupportLogs` and send us its file |

## Send us the result

Please send us the two files `NextNode-Portal-Values.txt` and `NextNode-Result.txt` from the folder `C:\AzLocal` of the new node. If a part has stopped and you cannot solve it, send us the whole folder: its log holds everything that was shown on the screen.

"Us" is the team that gave you this script. The files hold names, addresses and serial numbers of your servers, but no password. Please do not put them into a public issue on GitHub.

## What was tested

- All six parts run against a made-up server in 162 automatic checks, among them every safety lock.
- Parts 1 to 5 ran on two virtual machines with a real Azure Local system (build 26100), and every change was made for real: the computer name, port names that had to be swapped, a VLAN tag, the address, a port that was chosen wrongly and corrected in a second run, the restart, and the wipe of four drives that carried the storage pool of another cluster. Part 1 ran there under an enforced Application Control policy, as current clusters have it.
- The reads of part 1 ran on a node of a real cluster of two physical servers.
- Parts 2 to 6 ran at the iDRAC console of a physical server that was prepared and registered already. They recognised that, and changed nothing. With a plan for another resource group, part 6 stopped.
- **Not tested yet:** a new registration by part 6 up to the end, and, on a physical server, new port names and a VLAN. For part 6, the command of Microsoft and all its parameters were compared with the real system.

## In this repository

| File | What it is |
|---|---|
| `AzLocal-NextNode.ps1` | The script, one file. It is built from `src/` |
| `Azure-Local-Next-Node.html` | This guide as one web page, with the script inside |
| `src/` | The parts of the script, the text of this guide (`guide.md`), and the example screens |
| `build.py` | Builds the script, this page and the web page: `python build.py`. With `--check` it only compares |
| `tests/standin.ps1` | The automatic checks: `powershell -ExecutionPolicy Bypass -File tests\standin.ps1`. They change nothing on your computer |

License: [MIT](LICENSE). The script comes without any warranty.
