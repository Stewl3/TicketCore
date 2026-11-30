# TicketCore

## Install on Windows

Download `TicketCore-Setup-<version>.exe` from the repository's [Releases](https://github.com/Stewl3/TicketCore-Work-Iteration/releases), run it, and follow the setup wizard. The installer creates a Start menu shortcut, an optional desktop shortcut, and an uninstall entry for the current Windows user. It does not require administrator privileges.

The installer starts with no ticket or parts records. TicketCore stores its data in `%LOCALAPPDATA%\TicketCore\output\data`, including the `Tickets` folder. Updates and uninstallation leave this data in place; remove it manually only if you no longer need it.

New releases built by the current workflow are signed with a self-signed test certificate; older releases may be unsigned. A test signature does not establish a trusted publisher, so Windows may show an unknown publisher or SmartScreen warning.

## Publish a Windows release

Push the source changes, then push a version tag such as `v1.0.0`. The Windows installer workflow builds the executable and attaches the installer to a GitHub Release for that tag. Tags must use the `vMAJOR.MINOR.PATCH` format. GitHub Actions must have permission to write repository contents.

The release installer contains the executable only, not the checkout's ticket or parts data. Removing files from the current checkout does not remove previously committed records from Git history.

### Required test signatures

The workflow signs the application before packaging it, then signs the installer, using the same password-protected, self-signed code-signing certificate for testing. Create one on Windows, keeping the PFX and password private:

```powershell
$cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject 'CN=TicketCore Test Signing' -CertStoreLocation 'Cert:\CurrentUser\My' -KeyExportPolicy Exportable
$password = Read-Host 'PFX password' -AsSecureString
Export-PfxCertificate -Cert $cert -FilePath "$env:USERPROFILE\TicketCore-test-signing.pfx" -Password $password
```

Add two repository secrets under **Settings → Secrets and variables → Actions → New repository secret**:

1. For **Name**, enter `SIGNING_PFX_PASSWORD`. For **Secret**, enter the password you typed at the `PFX password` prompt above.
2. For **Name**, enter `SIGNING_PFX_BASE64`. Run this in PowerShell:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\TicketCore-test-signing.pfx"))
   ```

   Copy the entire Base64 text printed by the command and paste that text as the secret value. Do not paste the command, file path, or PFX file itself. If the workflow reports invalid Base64, run the command again and replace the `SIGNING_PFX_BASE64` secret with its complete output, then rerun the release job. Treat the Base64 text like the private key: do not commit or share it. The runner deletes its temporary PFX after each signing step. If either secret is missing or signing fails, the release fails.

The signatures are untrusted on other machines unless they explicitly trust the test certificate. Do not ask users to trust it for production; a trusted publisher requires a certificate from a recognized code-signing provider and a release signing setup that supports it.

For development builds, see [the build guide](docs/START_HERE.md). Development builds continue to use the checkout's `output\data` directory.
