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

Describe 'Get-PWSHYBKPIVObject' -Tag Unit {
    BeforeEach {
        $script:InstallExePath = 'C:\Program Files\Yubico\Yubico PIV Tool\bin\yubico-piv-tool.exe'
        Mock -ModuleName Posh-YBKPIV Test-Path { $true } -ParameterFilter { $Path -eq $script:InstallExePath }
        Mock -ModuleName Posh-YBKPIV Resolve-PWSHYBKPIVArchitecture { 'win64' }
        Mock -ModuleName Posh-YBKPIV Get-PWSHYBKPIVInstallPath { $script:InstallExePath }
        Mock -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool { [PSCustomObject]@{ ExitCode = 0; Output = @('deadbeef') } }
    }

    It 'Requires the -ObjectId dynamic parameter' {
        { Get-PWSHYBKPIVObject -ErrorAction Stop } | Should -Throw
    }

    It 'Returns the raw object data output' {
        Get-PWSHYBKPIVObject -ObjectId 6488329 | Should -Be @('deadbeef')
    }

    It 'Calls Invoke-PWSHYBKPIVTool with the read-object action' {
        Get-PWSHYBKPIVObject -ObjectId 6488329 | Out-Null
        Should -Invoke -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool -Times 1 -ParameterFilter { $Action -eq 'read-object' }
    }

    It 'Throws a clear error when yubico-piv-tool.exe is not installed' {
        Mock -ModuleName Posh-YBKPIV Test-Path { $false } -ParameterFilter { $Path -eq $script:InstallExePath }
        { Get-PWSHYBKPIVObject -ObjectId 6488329 } | Should -Throw -ExpectedMessage '*Install-PWSHYBKPIVTool*'
    }

    It 'Logs and rethrows when Invoke-PWSHYBKPIVTool fails' {
        Mock -ModuleName Posh-YBKPIV Invoke-PWSHYBKPIVTool { throw 'boom' }
        { Get-PWSHYBKPIVObject -ObjectId 6488329 } | Should -Throw -ExpectedMessage '*boom*'
    }
}
