function ConvertTo-Version {
    <#
    .SYNOPSIS
    Extracted the conversion to private function in order to have a single place to
    select the properties to use when casting to custom object type
    #>
    [CmdletBinding()]
    [OutputType( [ConfluencePS.Version] )]
    param (
        # object to convert
        [Parameter( Position = 0, ValueFromPipeline = $true )]
        $InputObject
    )

    process {
        foreach ($object in $InputObject) {
            Write-Verbose "[$($MyInvocation.MyCommand.Name)] Converting Object to Version"
            [ConfluencePS.Version](ConvertTo-Hashtable -InputObject ($object | Select-Object `
                    @{Name = "by"; Expression = {
                            if ($_.authorId) {
                                [ConfluencePS.User]@{ UserKey = $_.authorId }
                            }
                            else { ConvertTo-User $_.by }
                        }
                    },
                    @{Name = "when"; Expression = { if ($_.createdAt) { $_.createdAt } else { $_.when } } },
                    friendlyWhen,
                    number,
                    message,
                    minoredit
                ))
        }
    }
}
