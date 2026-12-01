$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$moduleName = 'PowerShellUniversal.Component.CalendarKit'

foreach ($directory in @((Join-Path $root $moduleName), (Join-Path $root "output\$moduleName"))) {
    $count = 0
    foreach ($scope in @('public', 'private')) {
        foreach ($script in Get-ChildItem -LiteralPath (Join-Path $directory $scope) -Filter '*.ps1' -File) {
            $tokens = $null
            $errors = $null
            $ast = [System.Management.Automation.Language.Parser]::ParseFile(
                $script.FullName, [ref]$tokens, [ref]$errors
            )
            if ($errors.Count) {
                throw "Parse errors in $($script.FullName): $($errors -join '; ')"
            }
            foreach ($function in $ast.FindAll({
                param($node)
                $node -is [System.Management.Automation.Language.FunctionDefinitionAst]
            }, $true)) {
                $help = $function.GetHelpContent()
                if (-not $help -or [string]::IsNullOrWhiteSpace($help.Synopsis) -or
                    [string]::IsNullOrWhiteSpace($help.Description) -or
                    $help.Examples.Count -eq 0 -or $help.Outputs.Count -eq 0) {
                    throw "$($function.Name) needs synopsis, description, example, and output help."
                }
                foreach ($parameter in $function.Body.ParamBlock.Parameters) {
                    $name = $parameter.Name.VariablePath.UserPath
                    if ([string]::IsNullOrWhiteSpace($help.Parameters[$name.ToUpperInvariant()])) {
                        throw "$($function.Name) needs help for parameter $name."
                    }
                }
                $count++
            }
        }
    }
    Write-Host "Comment-based help verified for $count functions: $directory"
}
