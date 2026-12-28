#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "New-Page on Confluence Cloud" -Tag 'Unit' {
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
                    "/pages" { New-FakeWebResponse -Json $pageJson }
                    "/pages/42/ancestors" {
                        if ($script:ancestorsFail) { New-FakeWebResponse -StatusCode 500 -Json '{}' }
                        else { New-FakeWebResponse -Json '{"results":[{"id":"10","type":"page"},{"id":"11","type":"page"}],"_links":{}}' }
                    }
                    default { throw "Unexpected path: $path" }
                }
            }
        }

        It "creates a page at the root of the space without a parent" {
            $null = New-Page -ApiUri $apiUri -Title "Echo Base" -SpaceKey "HOTH" -Body "<p>Hi</p>"

            $script:lastBody.spaceId | Should -BeExactly "5"
            $script:lastBody.title | Should -Be "Echo Base"
            $script:lastBody.body.storage.value | Should -Be "<p>Hi</p>"
            $script:lastBody.PSObject.Properties.Name | Should -Not -Contain "parentId"
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                "$Uri" -eq "$cloudApiUri/pages?root-level=true"
            }
        }

        It "creates a page below the last ancestor of the input object" {
            $page = [ConfluencePS.Page]@{
                Title     = "Echo Base"
                Space     = [ConfluencePS.Space]@{ Key = "HOTH" }
                Ancestors = @([ConfluencePS.Page]@{ ID = 10 }, [ConfluencePS.Page]@{ ID = 11 })
            }

            $result = $page | New-Page -ApiUri $apiUri

            $script:lastBody.parentId | Should -BeExactly "11"
            $result.Space.Key | Should -Be "HOTH"
            $result.Ancestors.ID | Should -Be @(10, 11)
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It -ParameterFilter {
                "$Uri" -eq "$cloudApiUri/pages"
            }
        }

        It "returns the created page with a warning when its ancestors cannot be read" {
            $script:ancestorsFail = $true

            $result = New-Page -ApiUri $apiUri -Title "Echo Base" -SpaceKey "HOTH" -ParentID 11 -WarningVariable createWarning -WarningAction SilentlyContinue -ErrorAction Stop

            $result.ID | Should -Be 42
            "$createWarning" | Should -Match "Page 42 was created"
        }

        It "does not create a page when the space is unknown" {
            Mock Get-Space -ModuleName ConfluencePS {}

            $null = New-Page -ApiUri $apiUri -Title "Echo Base" -SpaceKey "MISSING"
            { New-Page -ApiUri $apiUri -Title "Echo Base" } | Should -Throw "The space of the new page is unknown."

            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 0 -Scope It
        }
    }
}
