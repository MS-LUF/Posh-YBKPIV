function Remove-PWSHYBKPIVCertificate {
    <#
    .SYNOPSIS
        Deletes the certificate in a PIV slot of a locally attached YubiKey.
    .DESCRIPTION
        Wraps "yubico-piv-tool.exe --action delete-certificate". Deleting a certificate is
        irreversible, so this cmdlet supports -WhatIf/-Confirm with ConfirmImpact 'High'. Throws
        on failure rather than returning a value, matching Remove- verb convention.

        Accepts the "delete-certificate" action's config-declared options (-Slot,
        -ManagementKey, -Reader) as dynamic parameters built from Config\Posh-YBKPIV.json.
    .PARAMETER Slot
        The PIV slot to delete the certificate from, e.g. '9a'.
    .PARAMETER ManagementKey
        The management key authorizing the operation, as a SecureString. Defaults to
        yubico-piv-tool.exe's built-in default management key when omitted.
    .PARAMETER Reader
        Name of the smart card reader to target, when more than one is attached. If omitted,
        yubico-piv-tool.exe uses its own default reader selection.
    .INPUTS
        None. This cmdlet does not accept pipeline input.
    .OUTPUTS
        None. Throws a terminating error on failure; produces no output on success.
    .NOTES
        -Slot, -ManagementKey, and -Reader are declared dynamically from Config\Posh-YBKPIV.json
        and therefore do not appear in Get-Help's PARAMETERS/SYNTAX sections. Run
        `Get-Command Remove-PWSHYBKPIVCertificate -Syntax` for the authoritative, current
        parameter list.
    .EXAMPLE
        Remove-PWSHYBKPIVCertificate -Slot '9a'
        Deletes the certificate in slot 9a after confirmation.
    .LINK
        https://developers.yubico.com/yubico-piv-tool/Actions/
    .LINK
        Get-PWSHYBKPIVCertificate
    .LINK
        Import-PWSHYBKPIVCertificate
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param()

    DynamicParam {
        $dynamicConfig = Read-PWSHYBKPIVConfigFile
        Get-PWSHYBKPIVActionParameter -Action 'delete-certificate' -CmdletWrapping $dynamicConfig.cmdletWrapping
    }

    begin {
        $config = Read-PWSHYBKPIVConfigFile
        Write-PWSHYBKPIVLog -Config $config -Level Debug -CmdletName $MyInvocation.MyCommand.Name `
            -Message 'Cmdlet invoked' -BoundParameters $PSBoundParameters

        $architecture = Resolve-PWSHYBKPIVArchitecture -Architecture $config.installation.architecture
        $exePath = Get-PWSHYBKPIVInstallPath -Installation $config.installation -Architecture $architecture
        if (-not (Test-Path -Path $exePath -PathType Leaf)) {
            throw "yubico-piv-tool.exe was not found at '$exePath'. Run Install-PWSHYBKPIVTool first."
        }
    }

    end {
        $slotDescription = "PIV slot $($PSBoundParameters['Slot'])"
        if (-not $PSCmdlet.ShouldProcess($slotDescription, 'Delete certificate')) {
            return
        }

        try {
            $null = Invoke-PWSHYBKPIVTool -ExePath $exePath -Action 'delete-certificate' `
                -CmdletWrapping $config.cmdletWrapping -BoundParameters $PSBoundParameters
            Write-PWSHYBKPIVLog -Config $config -Level Information -CmdletName $MyInvocation.MyCommand.Name `
                -Message "Certificate deleted from $slotDescription"
        } catch {
            Write-PWSHYBKPIVLog -Config $config -Level Error -CmdletName $MyInvocation.MyCommand.Name -Message "Certificate deletion failed: $_"
            throw
        }
    }
}
