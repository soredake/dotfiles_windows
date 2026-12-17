# Outputs the skills defined in skills.ps1 twice: first as "$skill", then as "/skill".
$skillsFile = Join-Path $PSScriptRoot "..\skills.ps1"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
  (Resolve-Path $skillsFile).Path, [ref]$tokens, [ref]$errors
)
if ($errors) { throw "Failed to parse ${skillsFile}: $($errors[0].Message)" }

$assignment = $ast.FindAll({
  param($node)
  $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and
  $node.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
  $node.Left.VariablePath.UserPath -eq "skillsByRepo"
}, $true) | Select-Object -First 1
if (-not $assignment) { throw "Could not find \`$skillsByRepo in $skillsFile" }

$hashtable = $assignment.Right.Find({
  param($node)
  $node -is [System.Management.Automation.Language.HashtableAst]
}, $true)
if (-not $hashtable) {
  throw "`$skillsByRepo is not a hashtable literal in $skillsFile"
}

$skills = [System.Collections.Generic.List[string]]::new()
$seen = [System.Collections.Generic.HashSet[string]]::new()
foreach ($pair in $hashtable.KeyValuePairs) {
  $strings = $pair.Item2.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.StringConstantExpressionAst]
  }, $true)
  foreach ($string in $strings) {
    if ($seen.Add($string.Value)) { $skills.Add($string.Value) }
  }
}

foreach ($skill in $skills) { Write-Output "`$$skill" }
foreach ($skill in $skills) { Write-Output "/$skill" }
