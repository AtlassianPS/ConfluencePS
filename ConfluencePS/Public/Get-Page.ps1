function Get-Page {
    [CmdletBinding(
        SupportsPaging = $true,
        DefaultParameterSetName = "byId"
    )]
    [OutputType([ConfluencePS.Page])]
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
            Position = 0,
            Mandatory = $true,
            ParameterSetName = "byId",
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [ValidateRange(1, [UInt64]::MaxValue)]
        [Alias('ID')]
        [UInt64[]]$PageID,

        [Parameter(
            ParameterSetName = "bySpace"
        )]
        [Parameter(
            ParameterSetName = "bySpaceObject"
        )]
        [Alias('Name')]
        [String]$Title,

        [Parameter(
            Mandatory = $true,
            ParameterSetName = "bySpace"
        )]
        [Parameter(
            ParameterSetName = "byLabel"
        )]
        [Alias('Key')]
        [String]$SpaceKey,

        [Parameter(
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            ParameterSetName = "bySpaceObject"
        )]
        [Parameter(
            ValueFromPipeline = $true,
            ParameterSetName = "byLabel"
        )]
        [ConfluencePS.Space]$Space,

        [Parameter(
            Mandatory = $true,
            ParameterSetName = "byLabel"
        )]
        [ValidateNotNullOrEmpty()]
        [String[]]$Label,

        [Parameter(ParameterSetName = "byLabel")]
        [ValidateSet('current', 'archived', 'trashed')]
        [String[]]$Status = 'current',

        [Parameter(
            Position = 0,
            Mandatory = $true,
            ParameterSetName = "byQuery"
        )]
        [String]$Query,

        [ValidateRange(1, [UInt32]::MaxValue)]
        [UInt32]$PageSize = 25,

        [Switch]$ExcludePageBody
    )

    BEGIN {
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] Function started"

        $resourceApi = "$ApiUri/content{0}"

        #setup defaults that don't change based on the pipeline or the parameter set
        $iwParameters = Copy-CommonParameter -InputObject $PSBoundParameters
        $iwParameters['Method'] = 'Get'
        $iwParameters['GetParameters'] = @{
            expand = "space,version,body.storage,ancestors"
            limit  = $PageSize
        }

        if ($ExcludePageBody) {
            $iwParameters.GetParameters.expand = "space,version,ancestors"
        }

        $iwParameters['OutputType'] = [ConfluencePS.Page]

        # Search is only available in v1, also on Cloud
        $cloudApiUri = $null
        if (-not ($Label -or $Query)) {
            $authentication = Copy-CommonParameter -InputObject $PSBoundParameters
            $cloudApiUri = Resolve-CloudApiUri -ApiUri $ApiUri
        }
        if ($cloudApiUri) {
            $spaceCache = @{}
            $iwParameters['GetParameters'] = @{}
            if (-not $ExcludePageBody) {
                $iwParameters['GetParameters']['body-format'] = 'storage'
            }
        }
    }

    PROCESS {
        Write-Debug "[$($MyInvocation.MyCommand.Name)] ParameterSetName: $($PsCmdlet.ParameterSetName)"
        Write-Debug "[$($MyInvocation.MyCommand.Name)] PSBoundParameters: $($PSBoundParameters | Out-String)"

        if ($Space -is [ConfluencePS.Space] -and ($Space.Key)) {
            $SpaceKey = $Space.Key
        }

        # Paging
        ($PSCmdlet.PagingParameters | Get-Member -MemberType Property).Name | ForEach-Object {
            $iwParameters[$_] = $PSCmdlet.PagingParameters.$_
        }

        switch -regex ($PsCmdlet.ParameterSetName) {
            "byId" {
                foreach ($_pageID in $PageID) {
                    if ($cloudApiUri) {
                        $iwParameters["Uri"] = "$cloudApiUri/pages/$_pageID"

                        Invoke-Method @iwParameters |
                            Add-CloudPageContext @authentication -CloudApiUri $cloudApiUri -SpaceCache $spaceCache
                        continue
                    }

                    $iwParameters["Uri"] = $resourceApi -f "/$_pageID"

                    Invoke-Method @iwParameters
                }
                break
            }
            "bySpace" {
                # This includes 'bySpaceObject'
                if ($cloudApiUri) {
                    if (-not $SpaceKey) {
                        throw [System.ArgumentException]"The space has no key."
                    }
                    # Without a space ID, the server would return the pages of all spaces
                    $targetSpace = Get-Space -SpaceKey $SpaceKey @authentication -ApiUri $ApiUri
                    if (-not $targetSpace) { return }
                    $spaceCache[$targetSpace.Id] = $targetSpace

                    $iwParameters["Uri"] = "$cloudApiUri/pages"
                    $iwParameters["GetParameters"]["space-id"] = $targetSpace.Id
                    $iwParameters["GetParameters"]["status"] = "current"
                    $iwParameters["GetParameters"]["limit"] = [Math]::Min($PageSize, 250)

                    # Fetching all ancestors would take a request per page
                    Invoke-Method @iwParameters |
                        Add-CloudPageContext @authentication -CloudApiUri $cloudApiUri -SpaceCache $spaceCache -ExcludeAncestors |
                        Where-Object { (-not $Title) -or ($_.Title -like "$Title") }
                    break
                }

                $iwParameters["Uri"] = $resourceApi -f ''
                $iwParameters["GetParameters"]["type"] = "page"
                if ($SpaceKey) { $iwParameters["GetParameters"]["spaceKey"] = $SpaceKey }

                if ($Title) {
                    Invoke-Method @iwParameters | Where-Object { $_.Title -like "$Title" }
                }
                else {
                    Invoke-Method @iwParameters
                }
                break
            }
            "byLabel" {
                $iwParameters["Uri"] = $resourceApi -f "/search"

                $CQLparameters = @("type=page")
                $Label | ForEach-Object { $CQLparameters += "label=`"$_`"" }
                if ($SpaceKey) { $CQLparameters += "space=$SpaceKey" }
                $iwParameters["GetParameters"]["cql"] = ($CQLparameters -join " AND ")

                Invoke-Method @iwParameters | Where-Object { $_.Status -in $Status }
                break
            }
            "byQuery" {
                $iwParameters["Uri"] = $resourceApi -f "/search"

                $iwParameters["GetParameters"]["cql"] = "type=page AND $Query"

                Invoke-Method @iwParameters
            }
        }
    }

    END {
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] Function ended"
    }
}
