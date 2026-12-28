function Add-CloudPageContext {
    <#
    .SYNOPSIS
    Add what the Cloud REST API v2 leaves out of a page: the space and all ancestors

    .DESCRIPTION
    API v2 returns only the ID of the space and of the direct parent.
    #>
    [CmdletBinding()]
    [OutputType([ConfluencePS.Page])]
    param (
        # Page as API v2 returned it; anything else is passed through unchanged
        [Parameter( Mandatory = $true, ValueFromPipeline = $true )]
        $InputObject,

        # Root of the REST API v2, see Resolve-CloudApiUri
        [Parameter( Mandatory = $true )]
        [String]$CloudApiUri,

        # Email address and API token; passed on to every request
        [Parameter( Mandatory = $false )]
        [PSCredential]$Credential,

        # Token for bearer authentication; passed on to every request
        [Parameter( Mandatory = $false )]
        [String]
        $PersonalAccessToken,

        # Client certificate; passed on to every request
        [Parameter( Mandatory = $false )]
        [ValidateNotNull()]
        [System.Security.Cryptography.X509Certificates.X509Certificate]
        $Certificate,

        # Known spaces by ID; spaces that are looked up are added
        [Hashtable]$SpaceCache = @{},

        # Keep only the direct parent, which saves one request per page
        [Switch]$ExcludeAncestors
    )

    BEGIN {
        $iwParameters = Copy-CommonParameter -InputObject $PSBoundParameters
        $iwParameters['Method'] = 'Get'
    }

    PROCESS {
        # -IncludeTotalCount adds a number to the output
        if ($InputObject -isnot [ConfluencePS.Page]) {
            return $InputObject
        }

        $spaceId = $InputObject.Space.Id
        if (-not $SpaceCache.ContainsKey($spaceId)) {
            # Get-Space finds a space only by its key, and API v2 returns only the ID
            $SpaceCache[$spaceId] = Invoke-Method @iwParameters -Uri "$CloudApiUri/spaces/$spaceId" -OutputType ([ConfluencePS.Space])
        }
        if ($SpaceCache[$spaceId]) {
            # Every page gets its own object, so that changing one page does not change the others
            $InputObject.Space = [ConfluencePS.Space]@{
                Id   = $spaceId
                Key  = $SpaceCache[$spaceId].Key
                Name = $SpaceCache[$spaceId].Name
                Type = $SpaceCache[$spaceId].Type
            }
        }

        if ($InputObject.Ancestors -and -not $ExcludeAncestors) {
            $ancestors = Invoke-Method @iwParameters -Uri "$CloudApiUri/pages/$($InputObject.ID)/ancestors" -GetParameters @{ limit = 250 } -OutputType ([ConfluencePS.Page])
            if ($ancestors) {
                $InputObject.Ancestors = $ancestors
            }
        }

        $InputObject
    }
}
