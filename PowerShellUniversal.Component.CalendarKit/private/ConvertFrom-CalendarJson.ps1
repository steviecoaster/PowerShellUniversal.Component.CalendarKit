function ConvertFrom-CalendarJson {
    <#
.SYNOPSIS
Deserializes calendar JSON using the available PowerShell JSON parser.
.DESCRIPTION
Requests DateKind String when supported to preserve date text. Older PowerShell
versions use their standard conversion behavior. Invalid JSON raises an error.
.PARAMETER Json
JSON text to deserialize.
.EXAMPLE
$jsonParameters = @{ Json = '{"title":"Meeting","start":"2026-12-01"}' }
ConvertFrom-CalendarJson @jsonParameters
# Deserializes an event object.
.OUTPUTS
System.Object
    The value produced by ConvertFrom-Json.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Json
    )
    $commandParameters = @{ Name = 'ConvertFrom-Json' }
    $jsonParameters = @{ InputObject = $Json; ErrorAction = 'Stop' }
    if ((Get-Command @commandParameters).Parameters.ContainsKey('DateKind')) {
        $jsonParameters.DateKind = 'String'
    }
    return (ConvertFrom-Json @jsonParameters)
}
