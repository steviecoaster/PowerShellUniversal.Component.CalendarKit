$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$moduleName = 'PowerShellUniversal.Component.CalendarKit'
if (-not ('Endpoint' -as [type])) {
    Add-Type -TypeDefinition 'public class Endpoint {}'
}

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
                $parameterNames = @($function.Body.ParamBlock.Parameters | ForEach-Object {
                    $_.Name.VariablePath.UserPath
                })
                foreach ($name in $parameterNames) {
                    if ([string]::IsNullOrWhiteSpace($help.Parameters[$name.ToUpperInvariant()])) {
                        throw "$($function.Name) needs help for parameter $name."
                    }
                }
                foreach ($name in $help.Parameters.Keys) {
                    if ($name -notin $parameterNames) {
                        throw "$($function.Name) documents nonexistent parameter $name."
                    }
                }
                foreach ($example in $help.Examples) {
                    $exampleTokens = $null
                    $exampleErrors = $null
                    $exampleAst = [System.Management.Automation.Language.Parser]::ParseInput(
                        $example, [ref]$exampleTokens, [ref]$exampleErrors
                    )
                    if ($exampleErrors.Count) {
                        throw "Parse errors in $($function.Name) example: $($exampleErrors -join '; ')"
                    }
                    $commands = $exampleAst.FindAll({
                        param($node)
                        $node -is [System.Management.Automation.Language.CommandAst]
                    }, $true)
                    if (-not @($commands | Where-Object { $_.GetCommandName() -eq $function.Name }).Count) {
                        throw "$($function.Name) example must invoke the documented function."
                    }
                }
                $count++
            }
        }
    }
    Write-Host "Comment-based help verified for $count functions: $directory"

    $modulePath = Join-Path $directory "$moduleName.psd1"
    Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
    try {
        $module = Import-Module $modulePath -Force -PassThru
        foreach ($command in $module.ExportedFunctions.Values) {
            $rendered = Get-Help $command.Name -Full
            if ([string]::IsNullOrWhiteSpace($rendered.Synopsis) -or
                -not $rendered.description -or -not $rendered.examples.example -or
                -not $rendered.returnValues.returnValue) {
                throw "Get-Help is incomplete for $($command.Name) in $directory."
            }
            foreach ($parameter in $command.ScriptBlock.Ast.Body.ParamBlock.Parameters) {
                $name = $parameter.Name.VariablePath.UserPath
                $renderedParameter = @($rendered.parameters.parameter | Where-Object { $_.name -eq $name })
                if ($renderedParameter.Count -ne 1 -or
                    [string]::IsNullOrWhiteSpace(($renderedParameter[0].description.Text -join ' '))) {
                    throw "Get-Help is missing parameter $name for $($command.Name) in $directory."
                }
            }
        }
        Write-Host "Rendered help verified for $($module.ExportedFunctions.Count) exported commands: $directory"
    } finally {
        Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
    }
}
