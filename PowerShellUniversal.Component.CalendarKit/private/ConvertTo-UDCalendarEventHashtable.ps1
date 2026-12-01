function ConvertTo-UDCalendarEventHashtable {
    <#
.SYNOPSIS
Copies event properties into a hashtable.
.DESCRIPTION
Creates a shallow copy of a dictionary or custom object's properties without
changing the source. Throws for unsupported input types; does not validate fields.
.PARAMETER Event
Dictionary or PSCustomObject containing event properties.
.EXAMPLE
$eventParameters = @{
    Event = [pscustomobject]@{ id = '1'; title = 'Meeting' }
}
ConvertTo-UDCalendarEventHashtable @eventParameters
# Returns a hashtable containing the object's properties.
.OUTPUTS
System.Collections.Hashtable
    A shallow copy of the event properties.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Event
    )

    $result = @{}
    if ($Event -is [System.Collections.IDictionary]) {
        foreach ($key in $Event.Keys) {
            $result[$key] = $Event[$key]
        }
    } elseif ($Event -is [pscustomobject]) {
        foreach ($property in $Event.PSObject.Properties) {
            $result[$property.Name] = $property.Value
        }
    } else {
        throw 'Event data must be a hashtable or object with event properties.'
    }
    return $result
}
