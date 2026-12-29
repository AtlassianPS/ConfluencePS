#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Resolve-CloudGatewayUri" -Tag 'Unit' {
        BeforeAll {
            . "$PSScriptRoot/../../Helpers/TestTools.ps1"

            $cloudId = "11111111-2222-3333-4444-555555555555"
            $gatewayUri = "https://api.atlassian.com/ex/confluence/$cloudId/wiki"
        }

        It "asks a custom domain for its site without credentials" {
            Mock Invoke-WebRequest -ModuleName ConfluencePS { New-FakeWebResponse -Json "{`"cloudId`":`"$cloudId`"}" }

            Resolve-CloudGatewayUri -BaseUri "https://docs.example.com/wiki/" | Should -Be $gatewayUri

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                ("$Uri" -eq "https://docs.example.com/_edge/tenant_info") -and -not $Credential -and -not $Headers -and ($MaximumRedirection -eq 0)
            }
        }

        It "ignores credentials that Set-Info stored, but keeps other default values" {
            Mock Invoke-WebRequest -ModuleName ConfluencePS { New-FakeWebResponse -Json "{`"cloudId`":`"$cloudId`"}" }
            $storedCredential = [PSCredential]::new("me", (ConvertTo-SecureString "password" -AsPlainText -Force))
            $stored = @{ Credential = $storedCredential; PersonalAccessToken = "token"; UserAgent = "agent" }

            try {
                foreach ($defaultValues in $script:PSDefaultParameterValues, $global:PSDefaultParameterValues) {
                    foreach ($name in $stored.Keys) { $defaultValues["Invoke-WebRequest:$name"] = $stored[$name] }
                }

                Resolve-CloudGatewayUri -BaseUri "https://docs.example.com/wiki" | Should -Be $gatewayUri
            }
            finally {
                foreach ($defaultValues in $script:PSDefaultParameterValues, $global:PSDefaultParameterValues) {
                    foreach ($name in $stored.Keys) { $defaultValues.Remove("Invoke-WebRequest:$name") }
                }
            }

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                -not $Credential -and -not $PersonalAccessToken -and ($UserAgent -eq "agent")
            }
        }

        It "returns nothing when <Case>" -TestCases @(
            @{ Case = "the server has no such address"; Response = { throw "404" } }
            @{ Case = "the server answers with a page"; Response = { New-FakeWebResponse -Json "<html></html>" } }
            @{ Case = "the answer has no cloudId"; Response = { New-FakeWebResponse -Json "{}" } }
            @{ Case = "the cloudId is empty"; Response = { New-FakeWebResponse -Json '{"cloudId":"00000000-0000-0000-0000-000000000000"}' } }
            @{ Case = "the server redirects"; Response = { New-FakeWebResponse -StatusCode 302 -Json "" } }
        ) {
            Mock Invoke-WebRequest -ModuleName ConfluencePS $Response

            Resolve-CloudGatewayUri -BaseUri "https://docs.example.com/wiki" | Should -BeNullOrEmpty
        }

        It "does not ask <BaseUri>" -TestCases @(
            @{ BaseUri = "https://tenant.atlassian.net/wiki" }
            @{ BaseUri = "https://api.atlassian.com/ex/confluence/0000/wiki" }
            @{ BaseUri = "https://confluence.example.com" }
            @{ BaseUri = "http://confluence.example.com/wiki" }
        ) {
            Mock Invoke-WebRequest -ModuleName ConfluencePS {}

            Resolve-CloudGatewayUri -BaseUri $BaseUri | Should -BeNullOrEmpty

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 0 -Scope It
        }
    }
}
