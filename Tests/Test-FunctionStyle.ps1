$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

foreach ($directory in @(
    (Join-Path $root 'PowerShellUniversal.Component.CalendarKit'),
    (Join-Path $root 'output\PowerShellUniversal.Component.CalendarKit')
)) {
    foreach ($scope in @('public', 'private')) {
        $scripts = Get-ChildItem -LiteralPath (Join-Path $directory $scope) -Filter '*.ps1' -File
        foreach ($script in $scripts) {
            $tokens = $null
            $parseErrors = $null
            $ast = [System.Management.Automation.Language.Parser]::ParseFile(
                $script.FullName, [ref]$tokens, [ref]$parseErrors
            )
            if ($parseErrors.Count) {
                throw "Parse errors in $($script.FullName): $($parseErrors -join '; ')"
            }
            $functions = @($ast.FindAll({
                param($node)
                $node -is [System.Management.Automation.Language.FunctionDefinitionAst]
            }, $true))
            if ($functions.Count -ne 1) {
                throw "Expected one function in $($script.FullName)."
            }
            $function = $functions[0]
            $block = $function.Body.ParamBlock
            if ($null -eq $block -or -not @($block.Attributes | Where-Object {
                $_.TypeName.Name -eq 'CmdletBinding'
            }).Count) {
                throw "$($function.Name) must have a CmdletBinding parameter block."
            }
            $previous = $null
            foreach ($parameter in $block.Parameters) {
                $attributes = @($parameter.Attributes | Where-Object {
                    $_ -is [System.Management.Automation.Language.AttributeAst]
                })
                if (-not @($attributes | Where-Object { $_.TypeName.Name -eq 'Parameter' }).Count) {
                    throw "$($function.Name): $($parameter.Name.Extent.Text) needs a Parameter attribute."
                }
                if ($previous -and $parameter.Extent.StartLineNumber -le ($previous.Extent.EndLineNumber + 1)) {
                    throw "$($function.Name): parameters must be separated by a blank line."
                }
                foreach ($attribute in $attributes) {
                    if ($attribute.Extent.StartLineNumber -eq $parameter.Name.Extent.StartLineNumber -or
                        @($parameter.Attributes | Where-Object {
                            $_ -ne $attribute -and $_.Extent.StartLineNumber -eq $attribute.Extent.StartLineNumber
                        }).Count) {
                        throw "$($function.Name): parameter attributes must be on separate lines."
                    }
                }
                $previous = $parameter
            }
            $controlStatements = $function.Body.FindAll({
                param($node)
                $node -is [System.Management.Automation.Language.IfStatementAst] -or
                    $node -is [System.Management.Automation.Language.ForEachStatementAst]
            }, $true)
            foreach ($statement in $controlStatements) {
                $bodies = if ($statement -is [System.Management.Automation.Language.IfStatementAst]) {
                    @($statement.Clauses | ForEach-Object { $_.Item2 }) +
                        @($statement.ElseClause | Where-Object { $_ })
                } else {
                    @($statement.Body)
                }
                foreach ($body in $bodies) {
                    if ($body.Extent.StartLineNumber -eq $body.Extent.EndLineNumber -or
                        ($body.Statements.Count -and
                            ($body.Statements[0].Extent.StartLineNumber -eq $body.Extent.StartLineNumber -or
                             $body.Statements[-1].Extent.EndLineNumber -eq $body.Extent.EndLineNumber))) {
                        throw "If and foreach bodies must be on separate lines in $($script.FullName):$($body.Extent.StartLineNumber)."
                    }
                }
            }
            $commands = $function.Body.FindAll({
                param($node)
                $node -is [System.Management.Automation.Language.CommandAst] -and
                    $node.CommandElements.Count -gt 1
            }, $true)
            foreach ($command in $commands) {
                foreach ($argument in $command.CommandElements | Select-Object -Skip 1) {
                    if ($argument -isnot [System.Management.Automation.Language.VariableExpressionAst] -or -not $argument.Splatted) {
                        throw "Unsplatted command in $($script.FullName):$($command.Extent.StartLineNumber): $($command.Extent.Text)"
                    }
                }
            }
        }
    }
    Write-Host "Function style verified: $directory"
}
