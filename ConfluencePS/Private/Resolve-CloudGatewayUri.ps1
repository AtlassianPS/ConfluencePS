function Resolve-CloudGatewayUri {
    <#
    .SYNOPSIS
    Get the address of the Atlassian API gateway for the custom domain of a Confluence Cloud site, or nothing for any other address

    .DESCRIPTION
    A custom domain does not accept API tokens, but it tells the ID of its site to everyone.
    See https://jira.atlassian.com/browse/AX-649

    The request has no credentials and follows no redirect.
    A redirect would not prove that the address itself is Cloud, and the credentials for a Data Center would then go to the gateway.
    #>
    [CmdletBinding()]
    [OutputType([Uri])]
    param (
        # Address at which the user opens Confluence
        [Parameter( Mandatory = $true )]
        [Uri]$BaseUri
    )

    # Cloud always has the context path `/wiki`, but Data Center can use it as well
    if (($BaseUri.Scheme -ne 'https') -or ($BaseUri.AbsolutePath -notmatch '^/wiki/?$')) { return }
    if (Resolve-CloudApiUri -ApiUri $BaseUri) { return }

    # Set-Info also stores the credentials as default values of Invoke-WebRequest
    $PSDefaultParameterValues = $global:PSDefaultParameterValues.Clone()
    foreach ($key in @($PSDefaultParameterValues.Keys) -match ':(Credential|PersonalAccessToken)$') {
        $PSDefaultParameterValues.Remove($key)
    }

    $discoveryUri = [Uri]($BaseUri.GetLeftPart('Authority') + '/_edge/tenant_info')
    Set-TlsLevel -Tls12
    try {
        $response = Invoke-WebRequest -Uri $discoveryUri -MaximumRedirection 0 -TimeoutSec 30 -UseBasicParsing -ErrorAction Stop
        $cloudId = [Guid]($response.Content | ConvertFrom-Json -ErrorAction Stop).cloudId
        if ($cloudId -eq [Guid]::Empty) { throw "The cloudId is empty." }
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] $($BaseUri.Host) is a Confluence Cloud site; using the gateway for cloudId $cloudId"
        [Uri]"https://api.atlassian.com/ex/confluence/$cloudId/wiki"
    }
    catch {
        Write-Verbose "[$($MyInvocation.MyCommand.Name)] $($BaseUri.Host) is not a Confluence Cloud site: $($_.Exception.Message)"
    }
    finally {
        Set-TlsLevel -Revert
    }
}
