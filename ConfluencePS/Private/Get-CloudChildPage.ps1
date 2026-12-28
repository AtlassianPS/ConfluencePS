function Get-CloudChildPage {
    <#
    .SYNOPSIS
    Get the child pages of a page from the Cloud REST API v2

    .DESCRIPTION
    API v2 lists children of all content types without their details.
    The pages among them are then fetched in batches.
    #>
    [CmdletBinding( SupportsPaging = $true )]
    [OutputType([ConfluencePS.Page])]
    param (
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

        # Page whose children are returned
        [Parameter( Mandatory = $true )]
        [UInt64]$PageID,

        # Return the pages of all levels below the page, not only its direct children
        [Switch]$Recurse,

        # Number of pages to fetch with one request; the server allows up to 250
        [UInt32]$PageSize = 25,

        # Leave out the body of the pages
        [Switch]$ExcludePageBody
    )

    $authentication = Copy-CommonParameter -InputObject $PSBoundParameters
    $iwParameters = $authentication + @{ Method = 'Get' }
    $maxDepth = 10

    if ($Recurse) {
        $children = New-Object -TypeName System.Collections.Generic.List[PSObject]
        $nodesToVisit = New-Object -TypeName System.Collections.Generic.Queue[PSObject]
        $nodesToVisit.Enqueue([PSCustomObject]@{ id = $PageID; type = 'page' })

        while ($nodesToVisit.Count -gt 0) {
            $node = $nodesToVisit.Dequeue()
            $descendants = Invoke-Method @iwParameters -Uri "$CloudApiUri/$($node.type)s/$($node.id)/descendants" -GetParameters @{ depth = $maxDepth; limit = 250 }
            foreach ($descendant in $descendants) {
                $children.Add($descendant)
                if ($descendant.depth -eq $maxDepth) {
                    $nodesToVisit.Enqueue($descendant)
                }
            }
        }
    }
    else {
        $children = Invoke-Method @iwParameters -Uri "$CloudApiUri/pages/$PageID/direct-children" -GetParameters @{ limit = 250 }
    }

    $parentIds = @{}
    $childIds = @(
        foreach ($child in $children) {
            $parentIds["$($child.id)"] = "$($child.parentId)"
            if (($child.type -eq 'page') -and ($child.status -ne 'archived')) { "$($child.id)" }
        }
    )

    if ($PSCmdlet.PagingParameters.IncludeTotalCount) {
        [double]$accuracy = 1.0
        $PSCmdlet.PagingParameters.NewTotalCount($childIds.Count, $accuracy)
    }
    if ($PSBoundParameters.ContainsKey('Skip')) {
        $childIds = @($childIds | Select-Object -Skip $PSCmdlet.PagingParameters.Skip)
    }
    if ($PSBoundParameters.ContainsKey('First')) {
        $childIds = @($childIds | Select-Object -First $PSCmdlet.PagingParameters.First)
    }
    if (-not $childIds) { return }

    $parentAncestors = Invoke-Method @iwParameters -Uri "$CloudApiUri/pages/$PageID/ancestors" -GetParameters @{ limit = 250 }
    $spaceCache = @{}
    $batchSize = [Math]::Min($PageSize, 250)

    for ($index = 0; $index -lt $childIds.Count; $index += $batchSize) {
        $batch = @($childIds | Select-Object -Skip $index -First $batchSize)
        $getParameters = @{
            id    = $batch -join ','
            limit = $batchSize
        }
        if (-not $ExcludePageBody) { $getParameters['body-format'] = 'storage' }

        $pages = @{}
        Invoke-Method @iwParameters -Uri "$CloudApiUri/pages" -GetParameters $getParameters -OutputType ([ConfluencePS.Page]) |
            Add-CloudPageContext @authentication -CloudApiUri $CloudApiUri -SpaceCache $spaceCache -ExcludeAncestors |
            ForEach-Object { $pages["$($_.ID)"] = $_ }

        # The server sorts the batch by ID; keep the order of the page tree
        foreach ($childId in $batch) {
            $page = $pages[$childId]
            if (-not $page) { continue }

            $ancestorIds = @()
            $ancestorId = $parentIds[$childId]
            while ($ancestorId -and ($ancestorId -ne "$PageID")) {
                $ancestorIds = @($ancestorId) + $ancestorIds
                $ancestorId = $parentIds[$ancestorId]
            }
            # Every page gets its own objects, so that changing one page does not change the others
            $page.Ancestors = @($parentAncestors.id) + $PageID + $ancestorIds | Where-Object { $_ } | ForEach-Object { [ConfluencePS.Page]@{ ID = $_ } }
            $page
        }
    }
}
