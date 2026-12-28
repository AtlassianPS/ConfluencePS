#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Get-Page" -Tag 'Unit' {
        BeforeEach {
            $script:lastCql = $null
            $script:lastUri = $null

            Mock Invoke-Method -ModuleName ConfluencePS {
                param(
                    [string]$Uri,
                    [hashtable]$GetParameters
                )

                $script:lastUri = $Uri
                $script:lastCql = $GetParameters['cql']
                [ConfluencePS.Page]::new()
            }
        }

        It "builds one quoted label clause per label value for byLabel queries" {
            $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label @("labelA", "labelB")

            $script:lastUri | Should -Be "https://example.com/wiki/rest/api/content/search"
            $script:lastCql | Should -Be 'type=page AND label="labelA" AND label="labelB"'
        }

        It "builds one quoted label clause for a single byLabel value" {
            $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label @("labelA")

            $script:lastCql | Should -Be 'type=page AND label="labelA"'
        }

        It "quotes hyphenated label values in byLabel queries" {
            $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label "noarchive-single"

            $script:lastCql | Should -Be 'type=page AND label="noarchive-single"'
        }

        It "appends space filtering to multi-label byLabel queries" {
            $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -SpaceKey "HOTH" -Label @("labelA", "labelB")

            $script:lastCql | Should -Be 'type=page AND label="labelA" AND label="labelB" AND space=HOTH'
        }

        It "returns only current pages by default for byLabel results" {
            Mock Invoke-Method -ModuleName ConfluencePS {
                $currentPage = [ConfluencePS.Page]::new()
                $currentPage.ID = 1
                $currentPage.Status = 'current'

                $trashedPage = [ConfluencePS.Page]::new()
                $trashedPage.ID = 2
                $trashedPage.Status = 'trashed'

                $archivedPage = [ConfluencePS.Page]::new()
                $archivedPage.ID = 3
                $archivedPage.Status = 'archived'

                $currentPage, $trashedPage, $archivedPage
            }

            $result = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label "labelA"

            $result | Should -HaveCount 1
            $result.ID | Should -Be 1
        }

        It "returns pages matching the requested byLabel status values" {
            Mock Invoke-Method -ModuleName ConfluencePS {
                $currentPage = [ConfluencePS.Page]::new()
                $currentPage.ID = 1
                $currentPage.Status = 'current'

                $trashedPage = [ConfluencePS.Page]::new()
                $trashedPage.ID = 2
                $trashedPage.Status = 'trashed'

                $archivedPage = [ConfluencePS.Page]::new()
                $archivedPage.ID = 3
                $archivedPage.Status = 'archived'

                $currentPage, $trashedPage, $archivedPage
            }

            $result = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label "labelA" -Status current, trashed

            $result | Should -HaveCount 2
            $result.ID | Should -Be 1, 2
        }

        It "prefixes byQuery CQL with type=page without pre-encoding" {
            $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Query 'space=HOTH and title~"*Object"'

            $script:lastUri | Should -Be "https://example.com/wiki/rest/api/content/search"
            $script:lastCql | Should -Be 'type=page AND space=HOTH and title~"*Object"'
        }

        It "throws when Label is an empty array" {
            { $null = Get-Page -ApiUri "https://example.com/wiki/rest/api" -Label @() } | Should -Throw

            Should -Invoke -CommandName Invoke-Method -ModuleName ConfluencePS -Exactly -Times 0 -Scope It
        }

        It "sets prefixed defaults when called from inside a function" {
            function Set-TestConfluenceDefaults {
                Set-Info -BaseUri "https://example.com/wiki"
            }

            Set-TestConfluenceDefaults

            $script:PSDefaultParameterValues["Get-ConfluencePage:ApiUri"] | Should -Be "https://example.com/wiki/rest/api"
        }
    }

    Describe "Get-Page on Confluence Cloud" -Tag 'Unit' {
        BeforeAll {
            . "$PSScriptRoot/../../Helpers/TestTools.ps1"

            $apiUri = "https://tenant.atlassian.net/wiki/rest/api"
            $cloudApiUri = "https://tenant.atlassian.net/wiki/api/v2"
            $pageJson = '{"id":"42","status":"current","title":"Echo Base","spaceId":"5","parentId":"11","version":{"number":3,"createdAt":"2026-12-28T01:02:03Z","authorId":"abc"},"body":{"storage":{"value":"<p>Hi</p>"}},"_links":{"webui":"/spaces/HOTH/pages/42","tinyui":"/x/Kg","base":"https://tenant.atlassian.net/wiki"}}'
        }

        BeforeEach {
            $script:lastBody = $null
            $script:ancestorsFail = $false

            Mock Invoke-WebRequest -ModuleName ConfluencePS {
                if ($Body) { $script:lastBody = ConvertFrom-Json ([Text.Encoding]::UTF8.GetString($Body)) }

                $path = ([Uri]$Uri).AbsolutePath -replace '^/wiki/api/v2'
                switch ($path) {
                    "/spaces" { New-FakeWebResponse -Json '{"results":[{"id":"5","key":"HOTH","name":"Hoth"}],"_links":{}}' }
                    "/spaces/5" { New-FakeWebResponse -Json '{"id":"5","key":"HOTH","name":"Hoth"}' }
                    "/pages/42" { New-FakeWebResponse -Json $pageJson }
                    "/pages/42/ancestors" {
                        if ($script:ancestorsFail) { New-FakeWebResponse -StatusCode 500 -Json '{}' }
                        else { New-FakeWebResponse -Json '{"results":[{"id":"10","type":"page"},{"id":"11","type":"page"}],"_links":{}}' }
                    }
                    "/pages" { New-FakeWebResponse -Json ('{"results":[' + $pageJson.Replace(',"base":"https://tenant.atlassian.net/wiki"', '') + '],"_links":{"base":"https://tenant.atlassian.net/wiki"}}') }
                    default { throw "Unexpected path: $path" }
                }
            }
        }

        It "returns a page by ID with its space and all ancestors" {
            $result = Get-Page -ApiUri $apiUri -PageID 42

            $result.ID | Should -Be 42
            $result.Body | Should -Be "<p>Hi</p>"
            $result.Space.ToString() | Should -Be "[HOTH] Hoth"
            $result.Ancestors.ID | Should -Be @(10, 11)
            $result.Version.Number | Should -Be 3
            $result.Version.When.ToUniversalTime().ToString("s") | Should -Be "2026-12-28T01:02:03"
            $result.Version.By.UserKey | Should -Be "abc"
            $result.URL | Should -Be "https://tenant.atlassian.net/wiki/spaces/HOTH/pages/42"
            $result.ShortURL | Should -Be "https://tenant.atlassian.net/wiki/x/Kg"
        }

        It "returns the pages of a space with their direct parent" {
            $result = Get-Page -ApiUri $apiUri -SpaceKey "HOTH" -Title "echo*"

            $result.ID | Should -Be 42
            $result.Space.Name | Should -Be "Hoth"
            $result.Ancestors.ID | Should -Be 11
            $result.URL | Should -Be "https://tenant.atlassian.net/wiki/spaces/HOTH/pages/42"
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                "$Uri" -match '/pages\?' -and "$Uri" -match 'space-id=5' -and "$Uri" -match 'body-format=storage' -and "$Uri" -match 'status=current'
            }
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 2 -Scope It
        }

        It "does not request pages when the space is unknown" {
            Mock Get-Space -ModuleName ConfluencePS {}

            Get-Page -ApiUri $apiUri -SpaceKey "MISSING" | Should -BeNullOrEmpty
            { Get-Page -ApiUri $apiUri -Space ([ConfluencePS.Space]::new()) } | Should -Throw "The space has no key."

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 0 -Scope It
        }
    }
}
