#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Resolve-CloudApiUri" -Tag 'Unit' {
        BeforeEach {
            $script:cloudApiCache = @{}
            Mock Get-ServerInformation -ModuleName ConfluencePS { throw "unexpected request" }
        }

        AfterAll {
            $script:cloudApiCache = @{}
        }

        It "resolves <ApiUri> to '<Expected>' without a request" -TestCases @(
            @{ ApiUri = "https://tenant.atlassian.net/wiki/rest/api"; Expected = "https://tenant.atlassian.net/wiki/api/v2" }
            @{ ApiUri = "https://api.atlassian.com/ex/confluence/0000/wiki/rest/api"; Expected = "https://api.atlassian.com/ex/confluence/0000/wiki/api/v2" }
            @{ ApiUri = "http://localhost:1990/confluence/rest/api"; Expected = $null }
            @{ ApiUri = "https://confluence.example.com/rest/api"; Expected = $null }
        ) {
            Resolve-CloudApiUri -ApiUri $ApiUri | Should -Be $Expected

            Should -Invoke -CommandName Get-ServerInformation -ModuleName ConfluencePS -Exactly -Times 0 -Scope It
        }

        It "asks every other server under /wiki once" {
            Mock Get-ServerInformation -ModuleName ConfluencePS {
                $deploymentType = if ($ApiUri.Host -eq "cloud.example.com") { "Cloud" } else { "DataCenter" }
                [ConfluencePS.ServerInformation]@{ DeploymentType = $deploymentType }
            }

            foreach ($attempt in 1, 2) {
                Resolve-CloudApiUri -ApiUri "https://cloud.example.com/wiki/rest/api" | Should -Be "https://cloud.example.com/wiki/api/v2"
                Resolve-CloudApiUri -ApiUri "https://dc.example.com/wiki/rest/api" | Should -BeNullOrEmpty
            }

            Should -Invoke -CommandName Get-ServerInformation -ModuleName ConfluencePS -Exactly -Times 2 -Scope It
        }

        It "uses v1 when the server gives no information, and asks again the next time" {
            Resolve-CloudApiUri -ApiUri "https://docs.example.com/wiki/rest/api" | Should -BeNullOrEmpty
            Mock Get-ServerInformation -ModuleName ConfluencePS { [ConfluencePS.ServerInformation]@{ DeploymentType = "Cloud" } }

            Resolve-CloudApiUri -ApiUri "https://docs.example.com/wiki/rest/api" | Should -Be "https://docs.example.com/wiki/api/v2"
        }
    }
}
