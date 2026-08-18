BeforeDiscovery {
    Import-Module (Resolve-Path "$PSScriptRoot\..\..\Posh-YBKPIV.psd1") -Force
}

BeforeAll {
    Import-Module (Resolve-Path "$PSScriptRoot\..\..\Posh-YBKPIV.psd1") -Force
}

AfterAll {
    Remove-Module Posh-YBKPIV -ErrorAction SilentlyContinue
}

InModuleScope Posh-YBKPIV {

    Describe 'Get-PWSHYBKPIVLoggingConfig' -Tag Unit {
        BeforeEach {
            $script:LoggingConfigWarned = $false
        }

        It 'Defaults Enabled to $false when Logging key is absent entirely' {
            $config = [PSCustomObject]@{ installation = [PSCustomObject]@{} }
            $result = Get-PWSHYBKPIVLoggingConfig -Config $config
            $result.Enabled | Should -Be $false
        }

        It 'Defaults MinimumLevel, Mode, and nested File/EventLog values' {
            $config = [PSCustomObject]@{ installation = [PSCustomObject]@{} }
            $result = Get-PWSHYBKPIVLoggingConfig -Config $config
            $result.MinimumLevel                | Should -Be 'Information'
            $result.Mode                        | Should -Be 'File'
            $result.File.FileName               | Should -Be 'Posh-YBKPIV-{yyyyMMdd}.log'
            $result.EventLog.LogName            | Should -Be 'Application'
            $result.EventLog.Source             | Should -Be 'Posh-YBKPIV'
            $result.EventLog.EventIdInformation | Should -Be 1000
            $result.EventLog.EventIdWarning     | Should -Be 2000
            $result.EventLog.EventIdError       | Should -Be 3000
        }

        It 'Returns the configured values when the Logging section is fully populated' {
            $config = [PSCustomObject]@{
                Logging = [PSCustomObject]@{
                    Enabled      = $true
                    MinimumLevel = 'Debug'
                    Mode         = 'EventLog'
                    File         = [PSCustomObject]@{ Path = 'C:\Logs'; FileName = 'app-{yyyyMMdd}.log' }
                    EventLog     = [PSCustomObject]@{
                        LogName = 'CustomLog'; Source = 'MySource'
                        EventIdInformation = 1; EventIdWarning = 2; EventIdError = 3
                    }
                }
            }
            $result = Get-PWSHYBKPIVLoggingConfig -Config $config
            $result.Enabled               | Should -Be $true
            $result.MinimumLevel          | Should -Be 'Debug'
            $result.Mode                  | Should -Be 'EventLog'
            $result.File.Path             | Should -Be 'C:\Logs'
            $result.EventLog.Source       | Should -Be 'MySource'
            $result.EventLog.EventIdError | Should -Be 3
        }

        It 'Falls back to Information and warns when MinimumLevel is not a known level' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ MinimumLevel = 'Verbose' } }
            $warnings = $null
            $result = Get-PWSHYBKPIVLoggingConfig -Config $config -WarningVariable warnings -WarningAction SilentlyContinue
            $result.MinimumLevel | Should -Be 'Information'
            $warnings | Should -Not -BeNullOrEmpty
        }

        It 'Falls back to File and warns when Mode is not File or EventLog' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Mode = 'Syslog' } }
            $warnings = $null
            $result = Get-PWSHYBKPIVLoggingConfig -Config $config -WarningVariable warnings -WarningAction SilentlyContinue
            $result.Mode | Should -Be 'File'
            $warnings | Should -Not -BeNullOrEmpty
        }
    }

    Describe 'Resolve-PWSHYBKPIVLogFilePath' -Tag Unit {
        BeforeEach {
            $script:TestLogDir = Join-Path $env:TEMP "PoshYBKPIVLogTest-$([guid]::NewGuid())"
        }

        AfterEach {
            Remove-Item -Path $script:TestLogDir -Recurse -Force -ErrorAction SilentlyContinue
        }

        It 'Expands environment variables in Path' {
            $file = [PSCustomObject]@{ Path = '%TEMP%\PoshYBKPIVLogTest-EnvExpand'; FileName = 'x.log' }
            $result = Resolve-PWSHYBKPIVLogFilePath -File $file
            $result | Should -Not -BeLike '*%TEMP%*'
            $result | Should -BeLike "*$env:TEMP*"
            Remove-Item -Path (Split-Path $result -Parent) -Recurse -Force -ErrorAction SilentlyContinue
        }

        It 'Expands a {DateFormat} token in FileName using the current date' {
            $file = [PSCustomObject]@{ Path = $script:TestLogDir; FileName = 'app-{yyyyMMdd}.log' }
            $result = Resolve-PWSHYBKPIVLogFilePath -File $file
            $expected = "app-$((Get-Date).ToString('yyyyMMdd')).log"
            (Split-Path $result -Leaf) | Should -Be $expected
        }

        It 'Creates the target directory when it does not exist' {
            Test-Path $script:TestLogDir | Should -Be $false
            $file = [PSCustomObject]@{ Path = $script:TestLogDir; FileName = 'x.log' }
            Resolve-PWSHYBKPIVLogFilePath -File $file | Out-Null
            Test-Path $script:TestLogDir | Should -Be $true
        }
    }

    Describe 'Write-PWSHYBKPIVFileLogEntry' -Tag Unit {
        BeforeEach {
            $script:TestLogDir = Join-Path $env:TEMP "PoshYBKPIVLogTest-$([guid]::NewGuid())"
            $script:LoggingSinkFailed = $false
        }

        AfterEach {
            Remove-Item -Path $script:TestLogDir -Recurse -Force -ErrorAction SilentlyContinue
        }

        It 'Appends a formatted line containing level, user, cmdlet, and message' {
            $file  = [PSCustomObject]@{ Path = $script:TestLogDir; FileName = 'x.log' }
            $entry = [PSCustomObject]@{
                Timestamp = Get-Date; Level = 'Debug'; UserName = 'DOMAIN\alice'
                CmdletName = 'Test-Cmdlet'; Message = 'hello'
            }
            Write-PWSHYBKPIVFileLogEntry -File $file -Entry $entry
            $line = Get-Content -Path (Join-Path $script:TestLogDir 'x.log')
            $line | Should -BeLike '*[DEBUG]*'
            $line | Should -BeLike '*DOMAIN\alice*'
            $line | Should -BeLike '*Test-Cmdlet*'
            $line | Should -BeLike '*hello*'
        }

        It 'Does not throw and warns once when the destination cannot be written' {
            Mock Resolve-PWSHYBKPIVLogFilePath { throw 'access denied' }
            $file  = [PSCustomObject]@{ Path = $script:TestLogDir; FileName = 'x.log' }
            $entry = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Error'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            $warnings = $null
            Write-PWSHYBKPIVFileLogEntry -File $file -Entry $entry -WarningVariable warnings -WarningAction SilentlyContinue
            $warnings | Should -Not -BeNullOrEmpty
            $script:LoggingSinkFailed | Should -Be $true
        }
    }

    Describe 'Write-PWSHYBKPIVEventLogEntry' -Tag Unit {
        BeforeEach {
            $script:LoggingSinkFailed = $false
        }

        It 'Creates the event source when it does not already exist' {
            Mock Test-PWSHYBKPIVEventSource { $false }
            Mock New-EventLog {}
            Mock Write-EventLog {}

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Information'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry
            Should -Invoke New-EventLog -Times 1 -ParameterFilter { $LogName -eq 'Application' -and $Source -eq 'Posh-YBKPIV' }
        }

        It 'Skips source creation when the source already exists' {
            Mock Test-PWSHYBKPIVEventSource { $true }
            Mock New-EventLog {}
            Mock Write-EventLog {}

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Information'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry
            Should -Invoke New-EventLog -Times 0
        }

        It 'Writes with EventIdWarning and EntryType Warning for Level Warning' {
            Mock Test-PWSHYBKPIVEventSource { $true }
            Mock Write-EventLog {}

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Warning'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry
            Should -Invoke Write-EventLog -Times 1 -ParameterFilter {
                $EventId -eq 2000 -and $EntryType -eq [System.Diagnostics.EventLogEntryType]::Warning
            }
        }

        It 'Writes with EventIdError and EntryType Error for Level Error' {
            Mock Test-PWSHYBKPIVEventSource { $true }
            Mock Write-EventLog {}

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Error'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry
            Should -Invoke Write-EventLog -Times 1 -ParameterFilter {
                $EventId -eq 3000 -and $EntryType -eq [System.Diagnostics.EventLogEntryType]::Error
            }
        }

        It 'Writes Debug-level entries as EventIdInformation/Information with a [DEBUG] prefix' {
            Mock Test-PWSHYBKPIVEventSource { $true }
            Mock Write-EventLog {}

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Debug'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry
            Should -Invoke Write-EventLog -Times 1 -ParameterFilter {
                $EventId -eq 1000 -and $EntryType -eq [System.Diagnostics.EventLogEntryType]::Information -and $Message -like '*[DEBUG]*'
            }
        }

        It 'Does not throw and warns once when writing to the event log fails' {
            Mock Test-PWSHYBKPIVEventSource { $true }
            Mock Write-EventLog { throw 'access denied' }

            $eventLog = [PSCustomObject]@{ LogName = 'Application'; Source = 'Posh-YBKPIV'; EventIdInformation = 1000; EventIdWarning = 2000; EventIdError = 3000 }
            $entry    = [PSCustomObject]@{ Timestamp = Get-Date; Level = 'Information'; UserName = 'u'; CmdletName = 'c'; Message = 'm' }

            $warnings = $null
            Write-PWSHYBKPIVEventLogEntry -EventLog $eventLog -Entry $entry -WarningVariable warnings -WarningAction SilentlyContinue
            $warnings | Should -Not -BeNullOrEmpty
            $script:LoggingSinkFailed | Should -Be $true
        }
    }

    Describe 'Write-PWSHYBKPIVLog' -Tag Unit {
        BeforeEach {
            $script:LoggingSinkFailed = $false
            $script:LoggingConfigWarned = $false
            Mock Write-PWSHYBKPIVFileLogEntry {}
            Mock Write-PWSHYBKPIVEventLogEntry {}
        }

        It 'No-ops without dispatching when Logging.Enabled is $false' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $false } }
            Write-PWSHYBKPIVLog -Config $config -Level Error -CmdletName 'Test' -Message 'm'
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 0
            Should -Invoke Write-PWSHYBKPIVEventLogEntry -Times 0
        }

        It 'No-ops when the entry Level is below MinimumLevel' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $true; MinimumLevel = 'Warning'; Mode = 'File' } }
            Write-PWSHYBKPIVLog -Config $config -Level Information -CmdletName 'Test' -Message 'm'
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 0
        }

        It 'Dispatches to Write-PWSHYBKPIVFileLogEntry when Mode is File and Level meets MinimumLevel' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $true; MinimumLevel = 'Debug'; Mode = 'File' } }
            Write-PWSHYBKPIVLog -Config $config -Level Debug -CmdletName 'Test' -Message 'm'
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 1
            Should -Invoke Write-PWSHYBKPIVEventLogEntry -Times 0
        }

        It 'Dispatches to Write-PWSHYBKPIVEventLogEntry when Mode is EventLog' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $true; MinimumLevel = 'Debug'; Mode = 'EventLog' } }
            Write-PWSHYBKPIVLog -Config $config -Level Debug -CmdletName 'Test' -Message 'm'
            Should -Invoke Write-PWSHYBKPIVEventLogEntry -Times 1
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 0
        }

        It 'Stamps the current Windows identity on the entry' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $true; MinimumLevel = 'Debug'; Mode = 'File' } }
            Write-PWSHYBKPIVLog -Config $config -Level Debug -CmdletName 'Test' -Message 'm'
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 1 -ParameterFilter {
                $Entry.UserName -eq [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
            }
        }

        It 'Redacts Credential/Password/Secret/Token/PIN/PUK-named bound parameters' {
            $config = [PSCustomObject]@{ Logging = [PSCustomObject]@{ Enabled = $true; MinimumLevel = 'Debug'; Mode = 'File' } }
            $bound  = @{ Slot = '9a'; Credential = 'should-not-appear'; ApiToken = 'should-not-appear-either'; PIN = 'should-not-appear-3'; PUK = 'should-not-appear-4' }
            Write-PWSHYBKPIVLog -Config $config -Level Debug -CmdletName 'Test' -Message 'm' -BoundParameters $bound
            Should -Invoke Write-PWSHYBKPIVFileLogEntry -Times 1 -ParameterFilter {
                $Entry.Message -notlike '*should-not-appear*' -and $Entry.Message -like '*<redacted>*' -and $Entry.Message -like '*Slot=9a*'
            }
        }

        It 'Does not throw when Get-PWSHYBKPIVLoggingConfig itself throws' {
            Mock Get-PWSHYBKPIVLoggingConfig { throw 'bad config' }
            $config = [PSCustomObject]@{}
            { Write-PWSHYBKPIVLog -Config $config -Level Error -CmdletName 'Test' -Message 'm' -WarningAction SilentlyContinue } |
                Should -Not -Throw
        }
    }
}
