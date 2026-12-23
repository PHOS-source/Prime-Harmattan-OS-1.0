$base = 'c:\Users\redst\.gemini\antigravity\scratch\Prime Harmattan OS 1.0\'
$files = @(
  'ui\qml\components\BootAnimation.qml',
  'ui\qml\components\PrimeKeyboard.qml',
  'ui\qml\components\PrimeAssistantPopup.qml',
  'ui\qml\main.qml',
  'ui\qml\apps\SettingsApp.qml'
)
foreach ($f in $files) {
  $t = Get-Content -Raw -LiteralPath ($base + $f)
  $o  = ([regex]::Matches($t, '\{')).Count
  $c  = ([regex]::Matches($t, '\}')).Count
  $po = ([regex]::Matches($t, '\(')).Count
  $pc = ([regex]::Matches($t, '\)')).Count
  $bo = ([regex]::Matches($t, '\[')).Count
  $bc = ([regex]::Matches($t, '\]')).Count
  Write-Output ('{0}: braces {1}/{2}  parens {3}/{4}  brackets {5}/{6}' -f $f, $o, $c, $po, $pc, $bo, $bc)
}
