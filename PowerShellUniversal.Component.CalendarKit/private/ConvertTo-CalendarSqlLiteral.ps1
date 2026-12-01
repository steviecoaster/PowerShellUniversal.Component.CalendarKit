function ConvertTo-CalendarSqlLiteral {
    <#
.SYNOPSIS
Encodes a value as a SQLite text literal expression.
.DESCRIPTION
Converts non-null values to UTF-8 hex and emits a CAST expression so quotes and
other characters remain data. Emits SQL NULL for null. Not for SQL identifiers.
.PARAMETER Value
Value to encode as text, or null.
.EXAMPLE
$literalParameters = @{ Value = "O'Brien" }
ConvertTo-CalendarSqlLiteral @literalParameters
# Returns a SQLite expression representing the supplied text.
.OUTPUTS
System.String
    SQL NULL or a CAST of a hexadecimal blob to TEXT.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowNull()]
        [object]$Value
    )
    if ($null -eq $Value) {
        return 'NULL'
    }
    $bytes = [System.Text.Encoding]::UTF8.GetBytes([string]$Value)
    $hex = [System.BitConverter]::ToString($bytes).Replace('-', '')
    return "CAST(X'$hex' AS TEXT)"
}
