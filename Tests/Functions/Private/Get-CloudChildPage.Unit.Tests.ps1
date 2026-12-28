#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

BeforeDiscovery {
    . "$PSScriptRoot/../../Helpers/TestTools.ps1"

    $script:moduleToTest = Initialize-TestEnvironment -CallerPath $PSScriptRoot
    Import-Module $script:moduleToTest -Force -ErrorAction Stop
}

InModuleScope ConfluencePS {
    Describe "Get-CloudChildPage" -Tag 'Unit' {
        BeforeAll {
            . "$PSScriptRoot/../../Helpers/TestTools.ps1"

            # 1 > 10 > 11 (page) > 20 (folder) > 21 (page, depth 10) > 31 (page)
            #        > 12 (page), 13 (archived page)
            Mock Invoke-WebRequest -ModuleName ConfluencePS {
                $path = ([Uri]$Uri).AbsolutePath -replace '^/wiki/api/v2'
                $json = switch ($path) {
                    "/pages/10/direct-children" {
                        '{"results":[{"id":"12","type":"page","status":"current"},{"id":"13","type":"page","status":"archived"},{"id":"14","type":"whiteboard","status":"current"},{"id":"11","type":"page","status":"current"}],"_links":{}}'
                    }
                    "/pages/10/descendants" {
                        '{"results":[{"id":"12","type":"page","status":"current","parentId":"10","depth":1},{"id":"11","type":"page","status":"current","parentId":"10","depth":1},{"id":"20","type":"folder","status":"current","parentId":"11","depth":2},{"id":"21","type":"page","status":"current","parentId":"20","depth":10}],"_links":{}}'
                    }
                    "/pages/21/descendants" { '{"results":[{"id":"31","type":"page","status":"current","parentId":"21","depth":1}],"_links":{}}' }
                    "/pages/10/ancestors" { '{"results":[{"id":"1","type":"page"}],"_links":{}}' }
                    "/spaces/5" { '{"id":"5","key":"HOTH","name":"Hoth"}' }
                    "/pages" {
                        $ids = [System.Web.HttpUtility]::ParseQueryString(([Uri]$Uri).Query)["id"] -split ","
                        $pages = $ids | Sort-Object | ForEach-Object { '{"id":"' + $_ + '","title":"Page ' + $_ + '","spaceId":"5"}' }
                        '{"results":[' + ($pages -join ",") + '],"_links":{}}'
                    }
                    default { throw "Unexpected path: $path" }
                }
                New-FakeWebResponse -Json $json
            }

            $cloudApiUri = "https://tenant.atlassian.net/wiki/api/v2"
        }

        It "returns the current child pages in the order of the page tree" {
            $result = Get-CloudChildPage -CloudApiUri $cloudApiUri -PageID 10

            $result.ID | Should -Be @(12, 11)
            $result[0].Title | Should -Be "Page 12"
            $result[0].Space.Key | Should -Be "HOTH"
            $result[0].Ancestors.ID | Should -Be @(1, 10)
        }

        It "gives every page its own ancestors" {
            $result = Get-CloudChildPage -CloudApiUri $cloudApiUri -PageID 10

            $result[0].Ancestors[0].ID = 99

            $result[1].Ancestors.ID | Should -Be @(1, 10)
        }

        It "returns pages below other content types and below the maximum depth" {
            $result = Get-CloudChildPage -CloudApiUri $cloudApiUri -PageID 10 -Recurse -PageSize 3

            $result.ID | Should -Be @(12, 11, 21, 31)
            $result[-1].Ancestors.ID | Should -Be @(1, 10, 11, 20, 21)
        }

        It "applies paging to the pages" {
            $result = Get-CloudChildPage -CloudApiUri $cloudApiUri -PageID 10 -Recurse -Skip 1 -First 2

            $result.ID | Should -Be @(11, 21)
        }

        It "is used by Get-ChildPage" {
            $result = Get-ChildPage -ApiUri "https://tenant.atlassian.net/wiki/rest/api" -PageID 10 -First 1

            $result.ID | Should -Be 12
        }
    }
}
