#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Get-Attachment on Confluence Cloud" -Tag 'Unit' {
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
                    "/spaces/5" { New-FakeWebResponse -Json '{"id":"5","key":"HOTH","name":"Hoth"}' }
                    "/pages/42" { New-FakeWebResponse -Json $pageJson }
                    "/pages/42/ancestors" {
                        if ($script:ancestorsFail) { New-FakeWebResponse -StatusCode 500 -Json '{}' }
                        else { New-FakeWebResponse -Json '{"results":[{"id":"10","type":"page"},{"id":"11","type":"page"}],"_links":{}}' }
                    }
                    "/pages/42/attachments" {
                        New-FakeWebResponse -Json '{"results":[{"id":"att77","status":"current","title":"Test.txt","pageId":"42","mediaType":"text/plain","fileSize":12,"comment":"note","version":{"number":2,"createdAt":"2026-12-28T01:02:03Z","authorId":"abc"},"_links":{"download":"/download/attachments/42/Test.txt"}}],"_links":{"base":"https://tenant.atlassian.net/wiki"}}'
                    }
                    default { throw "Unexpected path: $path" }
                }
            }
        }

        It "returns attachments with the details of API v1" {
            $result = Get-Attachment -ApiUri $apiUri -PageID 42 -MediaTypeFilter "text/plain"

            $result.ID | Should -Be 77
            $result.PageID | Should -Be 42
            $result.SpaceKey | Should -Be "HOTH"
            $result.Filename | Should -Be "42_Test.txt"
            $result.MediaType | Should -Be "text/plain"
            $result.FileSize | Should -Be 12
            $result.Comment | Should -Be "note"
            $result.Version.Number | Should -Be 2
            $result.URL | Should -Be "https://tenant.atlassian.net/wiki/download/attachments/42/Test.txt"
        }

        It "takes the space key from a piped page" {
            $page = [ConfluencePS.Page]@{ ID = 42; Space = [ConfluencePS.Space]@{ Key = "DAGOBAH" } }

            ($page | Get-Attachment -ApiUri $apiUri).SpaceKey | Should -Be "DAGOBAH"
            Should -Invoke -CommandName Invoke-WebRequest -ModuleName ConfluencePS -Exactly -Times 1 -Scope It
        }
    }
}
