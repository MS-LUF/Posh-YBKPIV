BeforeAll {
    Import-Module (Resolve-Path "$PSScriptRoot\..\..\Posh-YBKPIV.psd1") -Force

    $script:RealConfigPath = (Resolve-Path "$PSScriptRoot\..\..\Config\Posh-YBKPIV.json").Path
    InModuleScope Posh-YBKPIV -Parameters @{ ConfigPath = $script:RealConfigPath } {
        param($ConfigPath)
        $script:ConfigPath = $ConfigPath
    }
}

AfterAll {
    Remove-Module Posh-YBKPIV -ErrorAction SilentlyContinue
}

Describe 'Get-PWSHYBKPIVStatus' -Tag Unit {
    BeforeEach {
        $script:InstallExePath = 'C:\Program Files\Yubico\Yubico PIV Tool\bin\yubico-piv-tool.exe'
        Mock -ModuleName Posh-YBKPIV Test-Path { $true } -ParameterFilter { $Path -eq $script:InstallExePath }
        Mock -ModuleName Posh-YBKPIV Resolve-PWSHYBKPIVArchitecture { 'win64' }
        Mock -ModuleName Posh-YBKPIV Get-PWSHYBKPIVInstallPath { $script:InstallExePath }
        Mock -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool { [PSCustomObject]@{ ExitCode = 0; Output = @('PIV version: 2.7.3', 'PIN tries left: 3') } }
    }

    It 'Returns the raw status output' {
        $result = Get-PWSHYBKPIVStatus
        $result | Should -Be @('PIV version: 2.7.3', 'PIN tries left: 3')
    }

    It 'Calls Invoke-PWSHYBKPIVTool with the status action' {
        Get-PWSHYBKPIVStatus | Out-Null
        Should -Invoke -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool -Times 1 -ParameterFilter { $Action -eq 'status' }
    }

    It 'Accepts the config-driven -Reader dynamic parameter' {
        { Get-PWSHYBKPIVStatus -Reader 'Yubico YubiKey' } | Should -Not -Throw
        Should -Invoke -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool -Times 1 -ParameterFilter { $BoundParameters['Reader'] -eq 'Yubico YubiKey' }
    }

    It 'Throws a clear error when yubico-piv-tool.exe is not installed' {
        Mock -ModuleName Posh-YBKPIV Test-Path { $false } -ParameterFilter { $Path -eq $script:InstallExePath }
        { Get-PWSHYBKPIVStatus } | Should -Throw -ExpectedMessage '*Install-PWSHYBKPIVTool*'
    }

    It 'Logs and rethrows when Invoke-PWSHYBKPIVTool fails' {
        Mock -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool { throw 'boom' }
        { Get-PWSHYBKPIVStatus } | Should -Throw -ExpectedMessage '*boom*'
    }
}
