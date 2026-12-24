#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string] $Payload,
    [ValidateRange(30,3600)][int] $TimeoutSeconds = 180,
    [string] $WorkRoot = (Join-Path $env:TEMP 'PrivateWindowsTests')
)
$ErrorActionPreference = 'Stop'
if (!$IsWindows -or ![Environment]::Is64BitProcess) { throw 'Use 64-bit PowerShell 7 on Windows.' }
if (Get-Process WindowsSandbox,WindowsSandboxRemoteSession -ErrorAction SilentlyContinue) {
    throw 'A Sandbox client already exists. Leaving it alone.'
}
$inventory = wsb.exe list --raw | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $null -eq $inventory.WindowsSandboxEnvironments -or @($inventory.WindowsSandboxEnvironments).Count) {
    throw 'Cannot confirm an empty Windows Sandbox inventory.'
}
if (!('PrivateTestDesktop' -as [type])) { Add-Type -Path "$PSScriptRoot\PrivateDesktop.cs" }

# Copy only an explicitly prepared payload. Do not map a checkout or follow links.
function Copy-TestPayload([string]$From, [string]$To) {
    $folder = Get-Item -LiteralPath $From -Force
    if (!$folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'The payload must be a regular directory.'
    }
    New-Item -ItemType Directory -Path $To | Out-Null
    foreach ($item in Get-ChildItem -LiteralPath $From -Force) {
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Name -in '.git','.ssh','.env') {
            throw 'Prepare a clean payload without repository metadata, credentials or links.'
        }
        if ($item.PSIsContainer) {
            Copy-TestPayload $item.FullName (Join-Path $To $item.Name)
        } else {
            Copy-Item -LiteralPath $item.FullName -Destination $To
        }
    }
}

$id = [Guid]::NewGuid().ToString('N')
$run = [IO.Path]::GetFullPath((Join-Path $WorkRoot $id))
$source = Join-Path $run 'input'
$reports = Join-Path $run 'reports'
if ($Payload) {
    if ([string]::IsNullOrWhiteSpace($Payload)) { throw 'Expected a payload directory.' }
    $Payload = (Get-Item -LiteralPath $Payload).FullName
    if ($run.StartsWith(($Payload.TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase) -or
        !(Test-Path -LiteralPath (Join-Path $Payload 'Test.ps1') -PathType Leaf)) {
        throw 'Provide a payload with Test.ps1 and keep WorkRoot outside the payload.'
    }
}
New-Item -ItemType Directory -Path $source,$reports | Out-Null
Copy-Item -LiteralPath "$PSScriptRoot\guest.ps1" -Destination $source
if ($Payload) { Copy-TestPayload $Payload (Join-Path $source 'payload') }
$cfg = Join-Path $run 'session.wsb'
@"
<Configuration>
  <Networking>Disable</Networking><ClipboardRedirection>Disable</ClipboardRedirection>
  <PrinterRedirection>Disable</PrinterRedirection><AudioInput>Disable</AudioInput>
  <VideoInput>Disable</VideoInput><VGpu>Disable</VGpu><MemoryInMB>4096</MemoryInMB>
  <MappedFolders>
    <MappedFolder><HostFolder>$([Security.SecurityElement]::Escape($source))</HostFolder>
      <SandboxFolder>C:\PrivateTest</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>
    <MappedFolder><HostFolder>$([Security.SecurityElement]::Escape($reports))</HostFolder>
      <SandboxFolder>C:\TestResults</SandboxFolder><ReadOnly>false</ReadOnly></MappedFolder>
  </MappedFolders>
  <LogonCommand><Command>powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File C:\PrivateTest\guest.ps1 -RunId $id</Command></LogonCommand>
</Configuration>
"@ | Set-Content -LiteralPath $cfg -Encoding utf8
Write-Host "Local test directory $run"
$desktop = [PrivateTestDesktop]::new()
$client = $null
$disposalFailure = $null
$clock = [Diagnostics.Stopwatch]::StartNew()
try {
    $desktop.LaunchSandbox($cfg)
    while (!$client -and $clock.Elapsed.TotalSeconds -lt [Math]::Min(85,$TimeoutSeconds)) {
        foreach ($p in @(Get-Process WindowsSandboxRemoteSession -ErrorAction SilentlyContinue)) {
            if ($desktop.WindowCount($p.Id,$false) -gt 0) { throw 'Sandbox client appeared on the calling desktop.' }
            if ($desktop.WindowCount($p.Id,$true) -gt 0) { $client = $p; break }
        }
        if (!$client) { Start-Sleep -Milliseconds 400 }
    }
    if (!$client) { throw 'Client placement unverified. No payload authorized.' }
    $desktop.CheckIsolation()
    if ($desktop.WindowCount($client.Id,$false) -ne 0) { throw 'Unexpected client window on calling desktop.' }
    Write-Host 'Private client confirmed. Zero visible client windows on calling desktop.'
    $approval = Join-Path $source 'approved.txt'
    Set-Content -LiteralPath $approval -Value $id -Encoding ascii
    $status = Join-Path $reports 'status.json'
    while (!(Test-Path -LiteralPath $status) -and !$client.HasExited -and $clock.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        $desktop.CheckIsolation()
        if ($desktop.WindowCount($client.Id,$false) -gt 0) { throw 'Client placement changed.' }
        Start-Sleep -Milliseconds 400
    }
    $desktop.CheckIsolation()
    if (!$client.HasExited -and $desktop.WindowCount($client.Id,$false) -gt 0) { throw 'Client placement changed.' }
    if (!(Test-Path -LiteralPath $status -PathType Leaf)) { throw 'Guest stopped or timed out without evidence.' }
    $file = Get-Item -LiteralPath $status
    if ($file.Length -gt 4096 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Invalid status file.' }
    $data = Get-Content -LiteralPath $status -Raw | ConvertFrom-Json
    if ($data.run -isnot [string] -or $data.run -cne $id -or $data.passed -isnot [bool] -or !$data.passed -or
        $data.exitCode -isnot [long] -or $data.exitCode -ne 0) {
        throw "Test failed. Inspect $status."
    }
} finally {
    try {
        if ($client -and !$client.HasExited -and !$client.WaitForExit(5000)) {
            if ($desktop.WindowCount($client.Id,$true) -eq 0) { throw 'Client ownership uncertain. Check wsb list.' }
            Stop-Process -InputObject $client -Force
            if (!$client.WaitForExit(10000)) { throw 'Client cleanup incomplete. Check wsb list.' }
        }
    } finally {
        try { $desktop.Dispose() }
        catch { $disposalFailure = $_ }
    }
    $finish = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 500
        $remaining = wsb.exe list --raw | ConvertFrom-Json
    } while (@($remaining.WindowsSandboxEnvironments).Count -and $finish.Elapsed.TotalSeconds -lt 12)
    if ($LASTEXITCODE -ne 0 -or $null -eq $remaining.WindowsSandboxEnvironments -or @($remaining.WindowsSandboxEnvironments).Count) {
        throw 'A clean Sandbox inventory could not be verified. Inspect wsb list before retrying.'
    }
    if ($disposalFailure) { throw $disposalFailure }
    if ($client) { Write-Host 'Client closed. Sandbox inventory is empty.' }
}
[pscustomobject]@{ Passed = $true; Evidence = $reports; RunId = $id }
