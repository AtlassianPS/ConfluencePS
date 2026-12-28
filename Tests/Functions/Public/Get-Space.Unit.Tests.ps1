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
    }

    Describe "Get-Space on Confluence Cloud" -Tag 'Unit' {
        BeforeAll {
            . "$PSScriptRoot/../../Helpers/TestTools.ps1"

            $apiUri = "https://tenant.atlassian.net/wiki/rest/api"

            Mock Invoke-WebRequest -ModuleName ConfluencePS {
                $hoth = '{"id":"5","key":"HOTH","name":"Hoth","type":"global","homepageId":"7","description":{"plain":{"value":"Cold"}},"icon":{"path":"/icon.png"},"_links":{"webui":"/spaces/HOTH"}}'
                $endor = '{"id":"6","key":"ENDOR","name":"Endor","_links":{"webui":"/spaces/ENDOR"}}'
                $spaces = switch ([System.Web.HttpUtility]::ParseQueryString(([Uri]$Uri).Query)["keys"]) {
                    $null { "$hoth,$endor" }
                    "HOTH" { $hoth }
                    "HOTH,MISSING" { $hoth }
                    "SECRET" { return New-FakeWebResponse -StatusCode 403 -Json '{"errors":[{"status":403,"title":"Forbidden","detail":"No access"}]}' }
                }
                New-FakeWebResponse -Json "{`"results`":[$spaces],`"_links`":{}}"
            }
        }

        It "gets a space by key" {
            $result = Get-Space -ApiUri $apiUri -SpaceKey "HOTH" -PageSize 1000

            $result.ID | Should -Be 5
            $result.Homepage.ID | Should -Be 7
            $result.Description | Should -Be "Cold"
            $result.Icon.Path | Should -Be "/icon.png"
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                "$Uri" -like "https://tenant.atlassian.net/wiki/api/v2/spaces[?]*" -and "$Uri" -match "limit=250"
            }
        }

        It "gets all spaces" {
            (Get-Space -ApiUri $apiUri).Key | Should -Be @("HOTH", "ENDOR")
        }

        It "reports an unknown key like API v1 and continues" {
            $result = Get-Space -ApiUri $apiUri -SpaceKey "MISSING", "HOTH" -ErrorAction SilentlyContinue -ErrorVariable spaceError

            $result.Key | Should -Be "HOTH"
            $spaceError[0].FullyQualifiedErrorId | Should -BeLike "InvalidResponse.Status404*"
            { Get-Space -ApiUri $apiUri -SpaceKey "MISSING" -ErrorAction Stop } | Should -Throw -ExceptionType ([System.ArgumentException])
        }

        It "keeps the count of -IncludeTotalCount in front of the space" {
            $result = Get-Space -ApiUri $apiUri -SpaceKey "HOTH" -IncludeTotalCount

            $result.Count | Should -Be 2
            $result[0] | Should -Not -BeOfType [ConfluencePS.Space]
            $result[1].Key | Should -Be "HOTH"
            { Get-Space -ApiUri $apiUri -SpaceKey "MISSING" -IncludeTotalCount -ErrorAction Stop } | Should -Throw -ErrorId "InvalidResponse.Status404*"
        }

        It "does not take a comma-separated key for one of its parts" {
            { Get-Space -ApiUri $apiUri -SpaceKey "HOTH,MISSING" -ErrorAction Stop } | Should -Throw -ErrorId "InvalidResponse.Status404*"
        }

        It "reports only the error of a failed request, with its message" {
            $spaceError = Get-Space -ApiUri $apiUri -SpaceKey "SECRET" -ErrorAction Continue -WarningAction SilentlyContinue 2>&1

            @($spaceError).Count | Should -Be 1
            $spaceError.FullyQualifiedErrorId | Should -BeLike "InvalidResponse.Status403*"
            $spaceError.ErrorDetails.Message | Should -Be "Forbidden: No access"
        }
    }
}
