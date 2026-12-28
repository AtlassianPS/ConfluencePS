#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Get-Space" -Tag 'Unit' {
        BeforeEach {
            $script:lastGetParameters = $null

            Mock Invoke-Method -ModuleName ConfluencePS {
                param(
                    [hashtable]$GetParameters
                )

                $script:lastGetParameters = $GetParameters
                [ConfluencePS.Space]::new()
            }
        }

        It "does not request metadata labels when listing spaces" {
            $null = Get-Space -ApiUri "https://example.com/wiki/rest/api"

            $script:lastGetParameters['expand'] | Should -BeExactly "description.plain,icon,homepage"
        }

        Context "Confluence Cloud" {
            BeforeAll {
                $apiUri = "https://tenant.atlassian.net/wiki/rest/api"
            }

            BeforeEach {
                Mock Invoke-Method -ModuleName ConfluencePS {
                    $script:lastUri = $Uri
                    $script:lastGetParameters = $GetParameters
                    if ($GetParameters["keys"] -ne "MISSING") {
                        ConvertFrom-Json '{"id":"5","key":"HOTH","name":"Hoth","type":"global","homepageId":"7","description":{"plain":{"value":"Cold"}},"icon":{"path":"/icon.png"}}' | ConvertTo-Space
                    }
                }
            }

            It "gets a space by key" {
                $result = Get-Space -ApiUri $apiUri -SpaceKey "HOTH" -PageSize 1000

                $script:lastUri | Should -Be "https://tenant.atlassian.net/wiki/api/v2/spaces"
                $script:lastGetParameters["keys"] | Should -Be "HOTH"
                $script:lastGetParameters["limit"] | Should -Be 250
                $result.ID | Should -Be 5
                $result.Homepage.ID | Should -Be 7
                $result.Description | Should -Be "Cold"
                $result.Icon.Path | Should -Be "/icon.png"
            }

            It "reports an unknown key like API v1 and continues" {
                $result = Get-Space -ApiUri $apiUri -SpaceKey "MISSING", "HOTH" -ErrorAction SilentlyContinue -ErrorVariable spaceError

                $result.Key | Should -Be "HOTH"
                $spaceError[0].FullyQualifiedErrorId | Should -BeLike "InvalidResponse.Status404*"
                { Get-Space -ApiUri $apiUri -SpaceKey "MISSING" -ErrorAction Stop } | Should -Throw -ExceptionType ([System.ArgumentException])
            }
        }
    }
}
