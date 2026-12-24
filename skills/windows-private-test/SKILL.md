---
name: windows-private-test
description: Test a Windows GUI, installer or accessibility workflow on a private desktop without taking focus or disturbing the user's work. Use for requests such as private Windows testing, invisible UI tests or Windows Sandbox off the active desktop.
---

# Private Windows testing

Choose the smallest boundary that exercises the behavior.

- For parsing, layout math and provider logic, prefer a window-free fixture.
- For trusted UI that needs no real keyboard or mouse, use an existing project runner on a never-switched Win32 desktop. Confirm it routes the child with `STARTUPINFO.lpDesktop`, checks `UOI_IO` and cleans up child processes. A minimized window or another Task View workspace can still affect the user's session.
- For interactive input, installer side effects or desktop changes, run the application inside Windows Sandbox. Put the **Sandbox client** on an inactive host desktop. The guest then has its own active input desktop. Use the bundled runner below.

A [Win32 desktop](https://learn.microsoft.com/en-us/windows/win32/winstation/desktops) separates windows and hooks. Processes on another host desktop still share the user's account, files and system policy. Never send synthetic input or change magnification on the host to exercise a background fixture. Keep host trust, UAC, focus and the user's existing accessibility tools intact.

## Run a private Sandbox

Use 64-bit PowerShell 7 on a Windows host with Windows Sandbox already enabled and the [Sandbox CLI](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-cli) available. Run from this skill directory. First test the environment with a generated form.

```powershell
./scripts/Invoke-PrivateSandbox.ps1
```

For the actual test, prepare a fresh directory with **only** the reviewed fixture files and a root `Test.ps1`. Its contents get copied into a disposable guest. Keep private keys, credentials, personal documents, repository history and unrelated files out. Never point the runner at a project root. Use the permissions already granted for the task.

```powershell
./scripts/Invoke-PrivateSandbox.ps1 -Payload $fixtureDirectory -TimeoutSeconds 240
```

- The guest runs `Test.ps1` with Windows PowerShell 5.1 in a writable copy at `C:\Fixture`. Use `$PSScriptRoot` for inputs. Wait for the actual assertion or application exit and return an explicit nonzero exit code on failure. Propagate native exit codes.
- Write small results to `$env:PRIVATE_TEST_OUTPUT`. Reserve `status.json` and `status.tmp` for the runner. The results folder is a writable host mapping. Treat all returned data as untrusted. Do not execute it.
- The [configuration](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-configure-using-wsb-file) disables networking, clipboard, microphone, camera, printers and virtual GPU. Keep speech silent or use a fake sink. Audio input isolation does not mute guest speakers.
- The runner checks for a visible client window on the inactive desktop and zero visible client windows on the calling desktop before releasing the fixture. It waits for a run-specific result, closes its own client, then checks the Sandbox inventory. The temporary run directory retains a copy of the payload and results. Inspect the named directory before any cleanup.

## Interpret the result

Report the application behavior verified, the isolation and cleanup checks, and what still needs hardware or an interactive machine. A passing smoke test verifies the runner only. A launcher exit alone proves nothing about the guest.

If the client cannot be isolated, another Sandbox is open, the test times out or teardown is uncertain, inspect `wsb.exe list --raw` and the run folder. Leave unrelated sessions alone. Do not switch to a visible desktop without the user's agreement. A headless `wsb start` can lack an interactive logon session.

For accessibility tests, check the actual UIAccess token and the input mapping in the guest. A signed executable can still start without UIAccess. Record missing prerequisites separately from a failed application assertion. Use a disposable VM with the required policy for unsupported tests. Avoid changing the host to compensate.
