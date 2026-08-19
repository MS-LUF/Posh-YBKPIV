@{
    ModuleVersion     = '0.10.0'
    GUID              = '7a1c9e2d-4b6f-4a3e-9c8d-1f2e3b4a5c6d'
    Author            = 'Lucas CUEFF'
    CompanyName       = 'Lucas-Cueff.com'
    Copyright         = '(c) Lucas CUEFF. All rights reserved.'
    Description       = 'PowerShell module wrapping yubico-piv-tool.exe to manage a locally attached YubiKey''s PIV application, including MSI installation of the tool itself.'
    PowerShellVersion = '5.1'
    RootModule        = 'Posh-YBKPIV.psm1'
    FunctionsToExport = @(
        'Install-PWSHYBKPIVTool',
        'Get-PWSHYBKPIVStatus',
        'Test-PWSHYBKPIVPin',
        'Get-PWSHYBKPIVVersion',
        'Get-PWSHYBKPIVReader',
        'Test-PWSHYBKPIVBio',
        'Set-PWSHYBKPIVPin',
        'Set-PWSHYBKPIVPuk',
        'New-PWSHYBKPIVKey',
        'Remove-PWSHYBKPIVKey',
        'Remove-PWSHYBKPIVCertificate',
        'Move-PWSHYBKPIVKey',
        'Get-PWSHYBKPIVPublicKey',
        'Import-PWSHYBKPIVKey',
        'Import-PWSHYBKPIVCertificate',
        'Get-PWSHYBKPIVCertificate',
        'Get-PWSHYBKPIVAttestation',
        'New-PWSHYBKPIVCertificateRequest',
        'New-PWSHYBKPIVSelfSignedCertificate',
        'Test-PWSHYBKPIVSignature',
        'Test-PWSHYBKPIVDecryption',
        'Set-PWSHYBKPIVObject',
        'Get-PWSHYBKPIVObject',
        'Set-PWSHYBKPIVManagementKey',
        'Set-PWSHYBKPIVRetryCount',
        'Set-PWSHYBKPIVChuid',
        'Set-PWSHYBKPIVCcc',
        'Reset-PWSHYBKPIVDevice',
        'Unblock-PWSHYBKPIVPin'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags       = @('PIV', 'YubiKey', 'Yubico', 'Smartcard', 'Windows')
            ProjectUri = 'https://github.com/MS-LUF/Posh-YBKPIV/'
            LicenseUri = 'https://dev.perl.org/licenses/artistic.html'
        }
    }
}
