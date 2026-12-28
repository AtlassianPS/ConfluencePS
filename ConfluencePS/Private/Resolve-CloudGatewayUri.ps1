function Resolve-CloudGatewayUri {
    <#
    .SYNOPSIS
    Get the address of the Atlassian API gateway for the custom domain of a Confluence Cloud site, or nothing for any other address

    .DESCRIPTION
    A custom domain does not accept API tokens, but it tells the ID of its site to everyone.
    See https://jira.atlassian.com/browse/AX-649

    The request has no credentials.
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

    $discoveryUri = [Uri]($BaseUri.GetLeftPart('Authority') + '/_edge/tenant_info')
    Set-TlsLevel -Tls12
    try {
        # One redirect, because Windows PowerShell would also follow a longer chain through plain HTTP
        $response = Invoke-WebRequest -Uri $discoveryUri -MaximumRedirection 1 -TimeoutSec 30 -UseBasicParsing -ErrorAction Stop

        # Windows PowerShell and PowerShell 7 keep the final address in different properties
        $finalUri = if ($response.BaseResponse.ResponseUri) { $response.BaseResponse.ResponseUri } else { $response.BaseResponse.RequestMessage.RequestUri }
        if (($finalUri.Scheme -ne 'https') -or ($finalUri.PathAndQuery -ne $discoveryUri.PathAndQuery)) {
            throw "Unexpected redirect to $finalUri"
        }

        $cloudId = [Guid]($response.Content | ConvertFrom-Json -ErrorAction Stop).cloudId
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
