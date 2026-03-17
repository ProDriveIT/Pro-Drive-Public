# Update RDS Certificates (RD Gateway, Web, Publishing, Redirector)

This guide starts with the raw certificate text files supplied by GlobalSign (server certificate + intermediate) and walks through creating a `.pfx`, then binding it to every RDS role using `Set-RDCertificate`.

## 1. Turn the GlobalSign .txt files into installed certificates

1. Copy the certificate block from the GlobalSign email (including `-----BEGIN CERTIFICATE-----` / `-----END CERTIFICATE-----`) into **Notepad** and save as `yourdomain.cer`. You can keep the `.txt` extension, but `.cer` makes the next steps clearer.
2. Download the correct intermediate CA from <https://support.globalsign.com/customer/portal/articles/1464460-domainssl-intermediate-certificates>, copy the block into Notepad, and save as `intermediate_domain_ca.cer`.
3. On the RD Connection Broker (or whichever server generated the CSR), run `mmc.exe`.
4. Add the **Certificates** snap-in for **Computer account → Local computer**.
5. Expand **Certificates (Local Computer) → Intermediate Certification Authorities → Certificates**. Right-click → **All Tasks → Import**, choose `intermediate_domain_ca.cer`, and complete the wizard. This populates the chain.
6. Expand **Certificates (Local Computer) → Personal → Certificates** **on the same server that created the CSR** (that machine holds the private key). If you are unsure which host that is, check each RD server until you find one where the certificate shows a small key icon.
7. Right-click **Certificates** → **All Tasks → Import**, pick `yourdomain.cer`, and finish the wizard—or run `certreq -accept C:\CSR\yourdomain.cer`. When imported on the right server, the certificate details will state “You have a private key that corresponds to this certificate.”
8. If you never see the key icon, the private key is gone. Generate a new CSR on the target server and have GlobalSign reissue the certificate before proceeding.

## 2. Export the installed certificate to .pfx

1. Staying in MMC under **Personal → Certificates**, right-click the new certificate → **All Tasks → Export**.
2. Choose **Yes, export the private key**.
3. Keep the default **Personal Information Exchange (.PFX)** format and tick:
   - **Include all certificates in the certification path**
   - **Export all extended properties** (optional but recommended).
4. Set a strong password when prompted; you will use it with PowerShell.
5. Save the file somewhere accessible, e.g. `C:\CSR\CertExport.pfx`. This file plus the password is all you need for the remaining steps.

## 3. Apply the certificate using the .pfx (works on all RDS versions)

Run these commands from an elevated PowerShell session on the RD Connection Broker. Replace the password placeholder but keep the quotation marks.

```
$Password = ConvertTo-SecureString -String "INSERTPASSWORD" -AsPlainText -Force

Set-RDCertificate -Role RDPublishing  -ImportPath C:\CSR\CertExport.pfx -Password $Password
Set-RDCertificate -Role RDGateway     -ImportPath C:\CSR\CertExport.pfx -Password $Password
Set-RDCertificate -Role RDRedirector  -ImportPath C:\CSR\CertExport.pfx -Password $Password
Set-RDCertificate -Role RDWebAccess   -ImportPath C:\CSR\CertExport.pfx -Password $Password
```

Wait for a `Succeeded` message after each command. If the `.pfx` lives elsewhere, change the `-ImportPath` accordingly.

## 4. Alternate method (Server 2012 R2+ when the cert already lives in the store)

1. Import the `.pfx` into **Local Computer → Personal → Certificates** if it is not already there.
2. Grab the thumbprint:

   ```
   Get-ChildItem Cert:\LocalMachine\My |
     Where-Object { $_.Subject -like "*yourdomain*" } |
     Select-Object Subject,Thumbprint
   ```

3. Use the thumbprint for each role (no spaces in the string):

   ```
   Set-RDCertificate -Role RDPublishing -Thumbprint 720ded83fac1c13117c9fb631955d0e7336bef78
   Set-RDCertificate -Role RDGateway    -Thumbprint 720ded83fac1c13117c9fb631955d0e7336bef78
   Set-RDCertificate -Role RDRedirector -Thumbprint 720ded83fac1c13117c9fb631955d0e7336bef78
   Set-RDCertificate -Role RDWebAccess  -Thumbprint 720ded83fac1c13117c9fb631955d0e7336bef78
   ```

Replace the thumbprint string with the one retrieved in step 2.

## 5. Verification checklist

- Server Manager → **Remote Desktop Services → Overview** displays the green check next to every role’s certificate.
- `Get-RDCertificate` (run without parameters) shows each role bound to the correct thumbprint:

  ```
  Get-RDCertificate | Select-Object Role,Thumbprint
  ```

- From a workstation, browse to the RD Web portal and confirm the certificate chain and subject match the new cert.
- If you publish through RD Gateway, run `qwinsta` or connect via Remote Desktop once to confirm no certificate warnings appear.
- Optionally restart the **Remote Desktop Gateway** service to force clients to pick up the change immediately.

Keep this markdown with the certificate password stored separately in a secure vault. The same `.pfx` can be deployed to additional hosts by repeating section 2.


