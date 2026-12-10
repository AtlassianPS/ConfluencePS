#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2.0"; MaximumVersion = "6.999" }

Describe 'AtlassianPS.Standards version consistency' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:projectRoot = Resolve-ProjectRoot

        $requirements = Import-PowerShellDataFile -Path (Join-Path $script:projectRoot 'Tools/build.requirements.psd1')
        $standardsRequirement = $requirements |
            Where-Object ModuleName -EQ 'AtlassianPS.Standards' |
            Select-Object -First 1
        $script:standardsVersion = [string]$standardsRequirement.RequiredVersion
    }

    # Renovate moves the workflow pins and the build pin in one pull request,
    # but the GitHub tag and the Gallery release can clear the release-age wait on different days,
    # so a pull request can arrive with only one of them moved.
    It 'pins every Standards workflow dependency to one commit of the released build dependency' {
        $workflowRoot = Join-Path $script:projectRoot '.github/workflows'
        $matches = foreach ($workflow in Get-ChildItem $workflowRoot -Filter '*.yml') {
            $content = Get-Content -LiteralPath $workflow.FullName -Raw
            [regex]::Matches(
                $content,
                'AtlassianPS/AtlassianPS\.Standards/[^\s@]+@(?<ref>\S+)(?:[^\S\r\n]+#[^\S\r\n]+v(?<version>\S+))?'
            )
        }

        @($matches).Count | Should -BeGreaterThan 0
        foreach ($match in $matches) {
            $match.Groups['ref'].Value | Should -Match '^[0-9a-f]{40}$' -Because $match.Value
            $match.Groups['version'].Value | Should -Be $script:standardsVersion -Because $match.Value
        }
        @($matches | ForEach-Object { $_.Groups['ref'].Value } | Select-Object -Unique) |
            Should -HaveCount 1
    }

    It 'reads the Standards version from build.requirements in build and setup tools' {
        $setupScript = Get-Content (Join-Path $script:projectRoot 'Tools/setup.ps1') -Raw
        $buildScript = Get-Content (Join-Path $script:projectRoot 'ConfluencePS.build.ps1') -Raw

        $setupScript | Should -Match '\$buildRequirements\s*=\s*Import-PowerShellDataFile'
        $setupScript | Should -Match '-RequiredVersion\s+\$standardsVersion'
        $buildScript | Should -Match '\$buildRequirements\s*=\s*Import-PowerShellDataFile'
        $buildScript | Should -Match '-RequiredVersion\s+\$standardsRequirement\.RequiredVersion'
    }
}
