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
            $discoveryUri = "https://docs.example.com/_edge/tenant_info"

            function New-DiscoveryResponse {
                param ($Json = "{`"cloudId`":`"$cloudId`"}", $FinalUri = $discoveryUri)

                New-FakeWebResponse -Json $Json |
                    Add-Member -NotePropertyName BaseResponse -PassThru -NotePropertyValue ([PSCustomObject]@{
                            RequestMessage = [PSCustomObject]@{ RequestUri = [Uri]$FinalUri }
                        })
            }
        }

        It "asks a custom domain for its site without credentials" {
            Mock Invoke-WebRequest -ModuleName ConfluencePS { New-DiscoveryResponse }

            Resolve-CloudGatewayUri -BaseUri "https://docs.example.com/wiki/" | Should -Be $gatewayUri

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                ("$Uri" -eq $discoveryUri) -and -not $Credential -and -not $Headers -and ($MaximumRedirection -eq 1)
            }
        }

        It "accepts a redirect to the custom domain" {
            Mock Invoke-WebRequest -ModuleName ConfluencePS { New-DiscoveryResponse -FinalUri "https://home.example.com/_edge/tenant_info" }

            Resolve-CloudGatewayUri -BaseUri "https://docs.example.com/wiki" | Should -Be $gatewayUri
        }

        It "returns nothing when <Case>" -TestCases @(
            @{ Case = "the server has no such address"; Response = { throw "404" } }
            @{ Case = "the server answers with a page"; Response = { New-DiscoveryResponse -Json "<html></html>" } }
            @{ Case = "the answer has no cloudId"; Response = { New-DiscoveryResponse -Json "{}" } }
            @{ Case = "a redirect leads to plain HTTP"; Response = { New-DiscoveryResponse -FinalUri "http://docs.example.com/_edge/tenant_info" } }
            @{ Case = "a redirect leads to another page"; Response = { New-DiscoveryResponse -FinalUri "https://docs.example.com/login" } }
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
