#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Set-Page" -Tag 'Unit' {
        BeforeAll {
            $script:lastRequestBody = $null
            Mock Invoke-Method -ModuleName ConfluencePS {
                param(
                    [string]$Body
                )

                $script:lastRequestBody = ConvertFrom-Json -InputObject $Body -ErrorAction Stop
                [ConfluencePS.Page]::new()
            }
        }

        It "includes version.message from input object even when unchanged" {
            $page = [ConfluencePS.Page]::new()
            $page.ID = 42
            $page.Title = "Page title"
            $page.Body = "<p>Body</p>"
            $page.Version = [ConfluencePS.Version]::new()
            $page.Version.Number = 7
            $page.Version.Message = "Same message on purpose"

            $null = Set-Page -ApiUri "https://example.com/wiki/rest/api" -InputObject $page -Confirm:$false

            $script:lastRequestBody.version.number | Should -Be 8
            $script:lastRequestBody.version.message | Should -Be "Same message on purpose"
        }

        It "omits version.message when input object message is not provided" {
            $page = [ConfluencePS.Page]::new()
            $page.ID = 43
            $page.Title = "Page title"
            $page.Body = "<p>Body</p>"
            $page.Version = [ConfluencePS.Version]::new()
            $page.Version.Number = 2

            $null = Set-Page -ApiUri "https://example.com/wiki/rest/api" -InputObject $page -Confirm:$false

            $script:lastRequestBody.version.number | Should -Be 3
            $script:lastRequestBody.version.PSObject.Properties.Name | Should -Not -Contain "message"
        }
    }

    Describe "Set-Page on Confluence Cloud" -Tag 'Unit' {
        BeforeAll {
            . "$PSScriptRoot/../../Helpers/TestTools.ps1"

            $apiUri = "https://tenant.atlassian.net/wiki/rest/api"
            $pageJson = '{"id":"42","status":"current","title":"Echo Base","spaceId":"5","parentId":"11","version":{"number":3,"createdAt":"2026-12-28T01:02:03Z","authorId":"abc"},"body":{"storage":{"value":"<p>Hi</p>"}},"_links":{"webui":"/spaces/HOTH/pages/42","tinyui":"/x/Kg","base":"https://tenant.atlassian.net/wiki"}}'
        }

        BeforeEach {
            $script:lastBody = $null
            $script:ancestorsFail = $false

            Mock Invoke-WebRequest -ModuleName ConfluencePS {
                if ($Body) { $script:lastBody = ConvertFrom-Json ([Text.Encoding]::UTF8.GetString($Body)) }

                $path = ([Uri]$Uri).AbsolutePath -replace '^/wiki/api/v2'
                switch ($path) {
                    "/spaces/5" { New-FakeWebResponse -Json '{"id":"5","key":"HOTH","name":"Hoth"}' }
                    "/pages/42" { New-FakeWebResponse -Json $pageJson }
                    "/pages/42/ancestors" {
                        if ($script:ancestorsFail) { New-FakeWebResponse -StatusCode 500 -Json '{}' }
                        else { New-FakeWebResponse -Json '{"results":[{"id":"10","type":"page"},{"id":"11","type":"page"}],"_links":{}}' }
                    }
                    default { throw "Unexpected path: $path" }
                }
            }
        }

        It "updates the body and keeps title and parent" {
            $result = Set-Page -ApiUri $apiUri -PageID 42 -Body ""

            $script:lastBody.id | Should -BeExactly "42"
            $script:lastBody.status | Should -Be "current"
            $script:lastBody.title | Should -Be "Echo Base"
            $script:lastBody.version.number | Should -Be 4
            $script:lastBody.body.storage.value | Should -BeExactly ""
            $script:lastBody.PSObject.Properties.Name | Should -Not -Contain "parentId"
            $result.Space.Key | Should -Be "HOTH"
            $result.Ancestors.ID | Should -Be @(10, 11)
        }

        It "moves the page below a new parent" {
            $null = Set-Page -ApiUri $apiUri -PageID 42 -ParentID 11

            $script:lastBody.parentId | Should -BeExactly "11"
            $script:lastBody.body.storage.value | Should -Be "<p>Hi</p>"
        }

        It "does not restore a page from the trash" {
            $page = [ConfluencePS.Page]@{ ID = 42; Status = "trashed"; Title = "Echo Base"; Version = [ConfluencePS.Version]@{ Number = 2 } }

            $null = Set-Page -ApiUri $apiUri -InputObject $page

            $script:lastBody.status | Should -Be "trashed"
        }

        It "returns the updated page with a warning when its ancestors cannot be read" {
            $script:ancestorsFail = $true
            $page = [ConfluencePS.Page]@{ ID = 42; Title = "Echo Base"; Body = "x"; Version = [ConfluencePS.Version]@{ Number = 2 } }

            $result = Set-Page -ApiUri $apiUri -InputObject $page -WarningVariable updateWarning -WarningAction SilentlyContinue -ErrorAction Stop

            $result.ID | Should -Be 42
            $result.Ancestors.ID | Should -Be 11
            "$updateWarning" | Should -Match "Page 42 was updated"
        }
    }
}
