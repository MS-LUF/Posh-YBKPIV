function Set-PWSHYBKPIVPin {
    <#
    .SYNOPSIS
        Changes the PIN of a locally attached YubiKey's PIV application.
    .DESCRIPTION
        Wraps "yubico-piv-tool.exe --action change-pin". Requires the current PIN and the new
        PIN; a wrong current PIN still consumes one of the YubiKey's limited PIN retries, so this
        cmdlet supports -WhatIf/-Confirm (ConfirmImpact 'Medium', since unlike Test-PWSHYBKPIVPin
        this cmdlet changes a credential rather than merely testing one). Throws on failure
        rather than returning a boolean, matching Set- verb convention.

        Accepts the "change-pin" action's config-declared options (-Pin, -NewPin, -Reader) as
        dynamic parameters built from Config\Posh-YBKPIV.json.
    .PARAMETER Pin
        The current PIN, as a SecureString.
    .PARAMETER NewPin
        The new PIN to set, as a SecureString.
    .PARAMETER Reader
        Name of the smart card reader to target, when more than one is attached. If omitted,
        yubico-piv-tool.exe uses its own default reader selection.
    .INPUTS
        None. This cmdlet does not accept pipeline input.
    .OUTPUTS
        None. Throws a terminating error on failure; produces no output on success.
    .NOTES
        -Reader is declared dynamically from Config\Posh-YBKPIV.json and therefore does not
        appear in Get-Help's PARAMETERS/SYNTAX sections. Run
        `Get-Command Set-PWSHYBKPIVPin -Syntax` for the authoritative, current parameter list.
    .EXAMPLE
        Set-PWSHYBKPIVPin -Pin $currentPin -NewPin $newPin
        Changes the PIN after confirmation.
    .LINK
        https://developers.yubico.com/yubico-piv-tool/Actions/
    .LINK
        Test-PWSHYBKPIVPin
    .LINK
        Unblock-PWSHYBKPIVPin
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param()

    DynamicParam {
        $dynamicConfig = Read-PWSHYBKPIVConfigFile
        Get-PWSHYBKPIVActionParameter -Action 'change-pin' -CmdletWrapping $dynamicConfig.cmdletWrapping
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
        if (-not $PSCmdlet.ShouldProcess('YubiKey PIV application', 'Change PIN')) {
            return
        }

        try {
            $null = Invoke-PWSHYBKPIVTool -ExePath $exePath -Action 'change-pin' `
                -CmdletWrapping $config.cmdletWrapping -BoundParameters $PSBoundParameters
            Write-PWSHYBKPIVLog -Config $config -Level Information -CmdletName $MyInvocation.MyCommand.Name `
                -Message 'PIN changed successfully'
        } catch {
            Write-PWSHYBKPIVLog -Config $config -Level Error -CmdletName $MyInvocation.MyCommand.Name -Message "PIN change failed: $_"
            throw
        }
    }
}
