#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Set-Info" -Tag 'Unit' {
        BeforeAll {
            $savedDefaults = $global:PSDefaultParameterValues.Clone()
            $gatewayUri = "https://api.atlassian.com/ex/confluence/0000/wiki"
        }

        AfterAll {
            $global:PSDefaultParameterValues.Clear()
            foreach ($key in $savedDefaults.Keys) { $global:PSDefaultParameterValues[$key] = $savedDefaults[$key] }
        }

        BeforeEach {
            Mock Resolve-CloudGatewayUri -ModuleName ConfluencePS { [Uri]$gatewayUri }
        }

        It "uses the gateway for a custom domain of Confluence Cloud" {
            Set-Info -BaseURi "https://docs.example.com/wiki"

            $global:PSDefaultParameterValues["Get-ConfluencePage:ApiUri"] | Should -Be "$gatewayUri/rest/api"
        }

        It "forgets the personal access token of a Data Center when it switches to a custom domain" {
            $credential = [PSCredential]::new("me@example.com", (ConvertTo-SecureString "token" -AsPlainText -Force))
            Mock Resolve-CloudGatewayUri -ModuleName ConfluencePS {}
            Set-Info -BaseURi "https://confluence.example.com" -PersonalAccessToken "stored"
            $global:PSDefaultParameterValues["Get-ConfluencePage:PersonalAccessToken"] | Should -Be "stored"

            Mock Resolve-CloudGatewayUri -ModuleName ConfluencePS { [Uri]$gatewayUri }
            # With its public name, the command gets the stored token as a default value
            Set-ConfluenceInfo -BaseURi "https://docs.example.com/wiki" -Credential $credential

            $global:PSDefaultParameterValues["Get-ConfluencePage:Credential"] | Should -Be $credential
            foreach ($defaultValues in $script:PSDefaultParameterValues, $global:PSDefaultParameterValues) {
                $defaultValues.Keys | Where-Object { $_ -like "*Confluence*:PersonalAccessToken" } | Should -BeNullOrEmpty
            }
        }

        It "keeps any other address" {
            Mock Resolve-CloudGatewayUri -ModuleName ConfluencePS {}

            Set-Info -BaseURi "https://confluence.example.com/wiki/"

            $global:PSDefaultParameterValues["Get-ConfluencePage:ApiUri"] | Should -Be "https://confluence.example.com/wiki/rest/api"
        }
    }
}
