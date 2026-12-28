function Get-Space {
    [CmdletBinding(
        SupportsPaging = $true
    )]
    [OutputType([ConfluencePS.Space])]
    param (
        [Parameter( Mandatory = $true )]
        [Uri]$ApiUri,

        [Parameter( Mandatory = $false )]
        [PSCredential]$Credential,

        [Parameter( Mandatory = $false )]
        [String]
        $PersonalAccessToken,

        [Parameter( Mandatory = $false )]
        [ValidateNotNull()]
        [System.Security.Cryptography.X509Certificates.X509Certificate]
        $Certificate,

        [Parameter(
            Position = 0
        )]
        [Alias('Key')]
        [String[]]$SpaceKey,

        [ValidateRange(1, [UInt32]::MaxValue)]
        [UInt32]$PageSize = 25
    )

    BEGIN {
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] Function started"

        $resourceApi = "$ApiUri/space{0}"

        $authAndApiUri = Copy-CommonParameter -InputObject $PSBoundParameters -AdditionalParameter "ApiUri"
        $cloudApiUri = Resolve-CloudApiUri @authAndApiUri
    }

    PROCESS {
        Write-Debug "[$($MyInvocation.MyCommand.Name)] ParameterSetName: $($PsCmdlet.ParameterSetName)"
        Write-Debug "[$($MyInvocation.MyCommand.Name)] PSBoundParameters: $($PSBoundParameters | Out-String)"

        $iwParameters = Copy-CommonParameter -InputObject $PSBoundParameters
        $iwParameters['Method'] = 'Get'
        $iwParameters['GetParameters'] = @{
            expand = "description.plain,icon,homepage"
            limit  = $PageSize
        }
        $iwParameters['OutputType'] = [ConfluencePS.Space]

        # Paging
        ($PSCmdlet.PagingParameters | Get-Member -MemberType Property).Name | ForEach-Object {
            $iwParameters[$_] = $PSCmdlet.PagingParameters.$_
        }

        if ($cloudApiUri) {
            $iwParameters["Uri"] = "$cloudApiUri/spaces"
            $iwParameters["GetParameters"] = @{
                "description-format" = "plain"
                "include-icon"       = "true"
                limit                = [Math]::Min($PageSize, 250)
            }

            if (-not $SpaceKey) {
                Invoke-Method @iwParameters
                return
            }

            $iwParameters.Remove("Skip")
            foreach ($_space in $SpaceKey) {
                $iwParameters["GetParameters"]["keys"] = $_space

                # The server treats a comma as a separator, so make sure that this is the requested space
                # -IncludeTotalCount adds a number to the output
                $result = Invoke-Method @iwParameters -ErrorVariable requestError |
                    Where-Object { ($_ -isnot [ConfluencePS.Space]) -or ($_.Key -eq $_space) }
                $result
                if (-not $result.Key -and -not $requestError) {
                    # API v2 answers with an empty list; report it like the 404 of the v1 endpoint
                    $errorItem = [System.Management.Automation.ErrorRecord]::new(
                        ([System.ArgumentException]"Invalid Server Response"),
                        "InvalidResponse.Status404",
                        [System.Management.Automation.ErrorCategory]::InvalidResult,
                        $_space
                    )
                    $errorItem.ErrorDetails = "No space with key '$_space' found."
                    $PSCmdlet.WriteError($errorItem)
                }
            }
        }
        elseif ($SpaceKey) {
            foreach ($_space in $SpaceKey) {
                $iwParameters["Uri"] = $resourceApi -f "/$_space"

                Invoke-Method @iwParameters
            }
        }
        else {
            $iwParameters["Uri"] = $resourceApi -f ""

            Invoke-Method @iwParameters
        }
    }

    END {
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] Function ended"
    }
}
