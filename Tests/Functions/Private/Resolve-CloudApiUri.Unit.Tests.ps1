#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Resolve-CloudApiUri" -Tag 'Unit' {
        It "resolves <ApiUri> to '<Expected>'" -TestCases @(
            @{ ApiUri = "https://tenant.atlassian.net/wiki/rest/api"; Expected = "https://tenant.atlassian.net/wiki/api/v2" }
            @{ ApiUri = "https://api.atlassian.com/ex/confluence/0000/wiki/rest/api"; Expected = "https://api.atlassian.com/ex/confluence/0000/wiki/api/v2" }
            @{ ApiUri = "http://localhost:1990/confluence/rest/api"; Expected = $null }
            @{ ApiUri = "https://confluence.example.com/wiki/rest/api"; Expected = $null }
            @{ ApiUri = "https://confluence.notatlassian.net/wiki/rest/api"; Expected = $null }
        ) {
            Resolve-CloudApiUri -ApiUri $ApiUri | Should -Be $Expected
        }
    }
}
