# This entry point runs in the fresh guest only.
param([Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{32}$')][string]$RunId)
$ErrorActionPreference = 'Stop'
if ($env:USERNAME -ne 'WDAGUtilityAccount' -or $PSScriptRoot -ne 'C:\PrivateTest') {
    throw 'Windows Sandbox account and mapping required.'
}
$output = 'C:\TestResults'
$result = [ordered]@{ run = $RunId; stage = 'Isolation'; passed = $false; exitCode = $null }
try {
    for ($i = 0; $i -lt 180; $i++) {
        if (Test-Path C:\PrivateTest\approved.txt) { break }
        Start-Sleep -Milliseconds 500
    }
    if ((Get-Content C:\PrivateTest\approved.txt -Raw).Trim() -ne $RunId) { throw 'Unconfirmed isolation' }
    $result.stage = 'Fixture'
    $env:PRIVATE_TEST_OUTPUT = $output
    if (Test-Path C:\PrivateTest\payload\Test.ps1) {
        Copy-Item -LiteralPath C:\PrivateTest\payload -Destination C:\Fixture -Recurse
        Set-Location C:\Fixture
        # Run in a child so an explicit exit cannot skip the guest's result.
        & "$PSHOME\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File C:\Fixture\Test.ps1
        $result.exitCode = $LASTEXITCODE
    } else {
        if (Test-Path C:\PrivateTest\payload) { throw 'Missing test entry point' }
        Add-Type -AssemblyName System.Windows.Forms
        $form = New-Object System.Windows.Forms.Form
        try {
            $form.Text = 'Private desktop smoke test'
            $form.Show()
            [System.Windows.Forms.Application]::DoEvents()
            if (!$form.IsHandleCreated -or !$form.Visible) { throw 'No guest UI' }
            $result.exitCode = 0
        } finally { $form.Dispose() }
    }
    $result.passed = $result.exitCode -eq 0
} catch {
    $result.stage = 'Exception in ' + $result.stage
} finally {
    try {
        $result | ConvertTo-Json | Set-Content -LiteralPath "$output\status.tmp" -Encoding ascii
        Rename-Item -LiteralPath "$output\status.tmp" -NewName status.json
    } finally {
        Start-Process -FilePath "$env:SystemRoot\System32\shutdown.exe" -ArgumentList '/s /t 0' -WindowStyle Hidden
    }
}
