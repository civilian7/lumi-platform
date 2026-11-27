# Drive a window through UI Automation, from outside its process, the way
# screen readers, test and RPA tools do. Works on any application; for a
# Lumi application the AutomationId of a control is its name in the .form file.
#
#   powershell -File tools\uia\uia.ps1 -Hwnd <window handle> -Out <file.json> -Do <step> [<step> ...]
#
# Steps, run in order:
#   tree                  every element under the window: type, id, name, class, enabled, bounds
#   get:<id>              an element's name, value and keyboard focus
#   invoke:<id>           press it (Invoke pattern)
#   set:<id>=<text>       set its value (Value pattern)
#   focus:<id>            give it the keyboard focus
#   wait:<id>.<prop>=<v>  wait (5 s) until name|value|focus of <id> equals <v>
#   patterns:<id>         the patterns it supports
#
# Writes {"ok":..., "steps":[{"step":..., "ok":..., ...}]} (UTF-8) to -Out.
# Needs Windows PowerShell 5.1 (UIAutomationClient), part of Windows 10+.

param(
  [Parameter(Mandatory = $true)][long]$Hwnd,
  [Parameter(Mandatory = $true)][string]$Out,
  [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Do
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -Namespace Lumi -Name User32 -MemberDefinition '[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();'
$AE = [System.Windows.Automation.AutomationElement]

function Find([string]$Id) {
  $cond = New-Object System.Windows.Automation.PropertyCondition($AE::AutomationIdProperty, $Id)
  $e = $script:Root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
  if (-not $e) { throw "no element with AutomationId '$Id'" }
  $e
}

function ValueOf($e) {
  $p = $null
  if ($e.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$p)) { $p.Current.Value } else { $null }
}

function Describe($e) {
  $c = $e.Current
  $r = $c.BoundingRectangle
  [ordered]@{
    type = $c.ControlType.ProgrammaticName -replace '^ControlType\.', ''
    id = $c.AutomationId; name = $c.Name; class = $c.ClassName; framework = $c.FrameworkId
    enabled = $c.IsEnabled; focusable = $c.IsKeyboardFocusable; focused = $c.HasKeyboardFocus
    value = (ValueOf $e)
    bounds = if ($r.IsEmpty) { $null } else { @([int]$r.X, [int]$r.Y, [int]$r.Width, [int]$r.Height) }
  }
}

function Prop($e, [string]$p) {
  switch ($p) {
    'name' { $e.Current.Name }
    'value' { ValueOf $e }
    'focus' { [string]$e.Current.HasKeyboardFocus }
    default { throw "unknown property '$p'" }
  }
}

$results = New-Object System.Collections.ArrayList
$allOk = $true
try {
  $script:Root = $AE::FromHandle([IntPtr]$Hwnd)
} catch {
  $results.Add([ordered]@{ step = 'connect'; ok = $false; error = $_.Exception.Message }) | Out-Null
  $allOk = $false
}
if ($allOk) {
  foreach ($step in $Do) {
    $r = [ordered]@{ step = $step; ok = $true }
    try {
      if ($step -eq 'tree') {
        $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
        $list = New-Object System.Collections.ArrayList
        $stack = New-Object System.Collections.Stack
        $stack.Push(@($script:Root, 0))
        while ($stack.Count -gt 0) {
          $item = $stack.Pop(); $e = $item[0]; $depth = $item[1]
          $d = Describe $e; $d.depth = $depth; $list.Add($d) | Out-Null
          $kids = @(); $k = $walker.GetFirstChild($e)
          while ($k) { $kids += $k; $k = $walker.GetNextSibling($k) }
          for ($i = $kids.Count - 1; $i -ge 0; $i--) { $stack.Push(@($kids[$i], $depth + 1)) }
        }
        $r.elements = $list
      } elseif ($step -match '^get:(.+)$') {
        $r.element = Describe (Find $Matches[1])
      } elseif ($step -match '^invoke:(.+)$') {
        ((Find $Matches[1]).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)).Invoke()
      } elseif ($step -match '^set:([^=]+)=(.*)$') {
        $v = $Matches[2]
        ((Find $Matches[1]).GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)).SetValue($v)
      } elseif ($step -match '^focus:(.+)$') {
        (Find $Matches[1]).SetFocus()
      } elseif ($step -match '^wait:([^.]+)\.(name|value|focus)=(.*)$') {
        $id = $Matches[1]; $p = $Matches[2]; $want = $Matches[3]
        $deadline = [DateTime]::Now.AddSeconds(5)
        do { $got = Prop (Find $id) $p; if ($got -eq $want) { break }; Start-Sleep -Milliseconds 50 } while ([DateTime]::Now -lt $deadline)
        $r.got = $got
        if ($got -ne $want) { $r.ok = $false; $r.error = "$id.$p is '$got', expected '$want'" }
      } elseif ($step -match '^patterns:(.+)$') {
        $r.patterns = @((Find $Matches[1]).GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName -replace 'PatternIdentifiers\.Pattern$', '' })
      } else {
        throw "unknown step '$step'"
      }
    } catch {
      $r.ok = $false; $r.error = $_.Exception.Message
    }
    # whether the window took the foreground during the step (automation should not need it)
    $r.foreground = ([Lumi.User32]::GetForegroundWindow().ToInt64() -eq $Hwnd)
    if (-not $r.ok) { $allOk = $false }
    $results.Add($r) | Out-Null
  }
}
$json = [ordered]@{ ok = $allOk; steps = $results } | ConvertTo-Json -Depth 8 -Compress
[IO.File]::WriteAllText($Out, $json, (New-Object System.Text.UTF8Encoding($false)))
if ($allOk) { exit 0 } else { exit 1 }
