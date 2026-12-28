function Resolve-CloudApiUri {
    <#
    .SYNOPSIS
    Get the root of the Cloud REST API v2 for an API URI, or nothing if the server is not Confluence Cloud

    .DESCRIPTION
    Atlassian removed several v1 endpoints from Confluence Cloud. Data Center only has v1.

    The host name is enough to recognize Cloud: a custom domain does not accept API tokens.
    See https://jira.atlassian.com/browse/AX-649
    #>
    [CmdletBinding()]
    [OutputType([String])]
    param (
        # Root of the REST API v1, as the commands get it in their parameter `-ApiUri`
        [Parameter( Mandatory = $true )]
        [Uri]$ApiUri
    )

    if ($ApiUri.Host -match '\.atlassian\.net$|^api\.atlassian\.com$') {
        $ApiUri.AbsoluteUri -replace '/rest/api/?$', '/api/v2'
    }
}
