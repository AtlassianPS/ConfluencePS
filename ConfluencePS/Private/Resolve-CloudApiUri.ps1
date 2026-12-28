function Resolve-CloudApiUri {
    <#
    .SYNOPSIS
    Get the root of the Cloud REST API v2 for an API URI, or nothing if the server is not Confluence Cloud

    .DESCRIPTION
    Atlassian removed several v1 endpoints from Confluence Cloud. Data Center only has v1.
    #>
    [CmdletBinding()]
    [OutputType([String])]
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
        $Certificate
    )

    # Cloud always has the context path `/wiki`, but Data Center can use it as well
    if ($ApiUri.AbsolutePath -notmatch '/wiki/rest/api/?$') { return }

    if ($ApiUri.Host -match '(^|\.)atlassian\.net$|^api\.atlassian\.com$') {
        $isCloud = $true
    }
    else {
        if (-not $script:cloudApiCache) { $script:cloudApiCache = @{} }

        if (-not $script:cloudApiCache.ContainsKey($ApiUri.AbsoluteUri)) {
            try {
                $serverInfo = Get-ServerInformation @PSBoundParameters -ErrorAction Stop -WarningAction SilentlyContinue
                if ($serverInfo.DeploymentType) {
                    $script:cloudApiCache[$ApiUri.AbsoluteUri] = $serverInfo.DeploymentType -eq 'Cloud'
                }
            }
            catch {
                Write-Verbose "[$($MyInvocation.MyCommand.Name)] Server information unavailable; assuming Data Center"
            }
        }
        $isCloud = $script:cloudApiCache[$ApiUri.AbsoluteUri]
    }

    if ($isCloud) {
        $ApiUri.AbsoluteUri -replace '/rest/api/?$', '/api/v2'
    }
}
