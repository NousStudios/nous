# Auditoria rápida de aderência ao Design System do Nous (`docs/design-system.md`)
$ErrorActionPreference = 'SilentlyContinue'

Write-Host "=== Auditoria de Padrão Visual (Nous) ===" -ForegroundColor Cyan

$checks = @(
  @{ Nome = "Uso proibido de .withOpacity("; Padrao = "\.withOpacity\(" },
  @{ Nome = "Uso proibido de BottomSheet"; Padrao = "showModalBottomSheet|BottomSheet\(" },
  @{ Nome = "Uso de Switch nativo fora de themed_switch.dart"; Padrao = "\bSwitch\(" }
)

foreach ($c in $checks) {
  $matches = git grep -n -E $c.Padrao -- lib/ ':!lib/src/core/widgets/themed_switch.dart'
  $count = if ($matches) { ($matches | Measure-Object).Count } else { 0 }
  if ($count -eq 0) {
    Write-Host "[OK] $($c.Nome): 0 ocorrências" -ForegroundColor Green
  } else {
    Write-Host "[ATENÇÃO] $($c.Nome): $count ocorrência(s)" -ForegroundColor Yellow
    $matches | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" }
  }
}
