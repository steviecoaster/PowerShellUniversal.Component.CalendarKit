function ConvertTo-CalendarDateText {
    <#
.SYNOPSIS
Formats date objects as round-trip date text.
.DESCRIPTION
Converts DateTime and DateTimeOffset using the o format. Other values, including
null and existing date strings, pass through unchanged.
.PARAMETER Value
Date or other value to normalize.
.EXAMPLE
$dateParameters = @{ Value = [datetimeoffset]'2026-12-01T18:00:00Z' }
ConvertTo-CalendarDateText @dateParameters
# Returns an ISO 8601 round-trip timestamp.
.OUTPUTS
System.Object
    A string for date objects, or the unchanged input value.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowNull()]
        $Value
    )
    if ($Value -is [datetime] -or $Value -is [datetimeoffset]) { 
        return $Value.ToString('o') 
    }
    
    return $Value
}
