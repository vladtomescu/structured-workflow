<#
.SYNOPSIS
Reports the active time of a structured workflow from its time.md.

.DESCRIPTION
Each phase line in time.md holds stamps: start, pause <reason>, resume, end.
An "Estimate (Wave N): <hours> h" line gives that wave its own estimate.
Running stretches count in full. A pause with the reason "question" counts up to
the question cap, because the user thinks and discusses while it runs. Every
other pause, and the wait between phases, counts zero.

.EXAMPLE
./workflow-time.ps1 -PlanFolder .plans/add-rate-limiting

.EXAMPLE
./workflow-time.ps1 -PlanFolder .plans/add-rate-limiting -LogFile .plans/time-log.jsonl
#>
param(
    [Parameter(Mandatory)]
    [string] $PlanFolder,

    # Appends one JSON line with the totals to this file.
    [string] $LogFile,

    [int] $QuestionCapMinutes = 30
)

$ErrorActionPreference = 'Stop'

$timeFile = Join-Path $PlanFolder 'time.md'
if (-not (Test-Path $timeFile)) {
    throw "$timeFile does not exist."
}

$lines = Get-Content $timeFile
$questionCap = [TimeSpan]::FromMinutes($QuestionCapMinutes)
$invariant = [cultureinfo]::InvariantCulture
$stampPattern = '\b(start|pause|resume|end)\s+(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z)'

function Get-Estimate([string] $label) {
    $match = $lines | Select-String -CaseSensitive -Pattern "^Estimate \($([regex]::Escape($label))\):\s*([\d.,]+)\s*h" | Select-Object -First 1
    if ($match) {
        return [double]::Parse($match.Matches[0].Groups[1].Value.Replace(',', '.'), $invariant)
    }

    return $null
}

function Measure-Phase([string] $name, [string] $stampText) {
    $running = [TimeSpan]::Zero
    $questions = [TimeSpan]::Zero
    $runningSince = $null
    $pausedAt = $null
    $pauseReason = $null
    $isOpen = $true
    $isOutOfOrder = $false
    $previous = [DateTimeOffset]::MinValue

    $stamps = [regex]::Matches($stampText, $stampPattern)
    for ($index = 0; $index -lt $stamps.Count; $index++) {
        $stamp = $stamps[$index]
        $word = $stamp.Groups[1].Value
        $at = [DateTimeOffset]::Parse($stamp.Groups[2].Value, $invariant)
        if ($at -lt $previous) { $isOutOfOrder = $true }
        $previous = $at

        switch ($word) {
            'start' {
                $runningSince = $at
            }
            'pause' {
                if ($runningSince) { $running += $at - $runningSince }
                $runningSince = $null
                $pausedAt = $at
                $reasonEnd = if ($index + 1 -lt $stamps.Count) { $stamps[$index + 1].Index } else { $stampText.Length }
                $reasonStart = $stamp.Index + $stamp.Length
                $pauseReason = $stampText.Substring($reasonStart, $reasonEnd - $reasonStart).Trim(' ', "`t", '·', ';', '|', ',', '-')
            }
            'resume' {
                if ($pausedAt -and $pauseReason -eq 'question') {
                    $wait = $at - $pausedAt
                    $questions += [TimeSpan]::FromTicks([Math]::Min($wait.Ticks, $questionCap.Ticks))
                }
                $runningSince = $at
                $pausedAt = $null
            }
            'end' {
                if ($runningSince) { $running += $at - $runningSince }
                $runningSince = $null
                $isOpen = $false
            }
        }
    }

    # A stamp earlier than the one before it is a typing error, so the phase counts nothing until someone fixes it.
    if ($isOutOfOrder) {
        $running = [TimeSpan]::Zero
        $questions = [TimeSpan]::Zero
    }

    [pscustomobject]@{
        Phase         = $name
        # Only waves carry an estimate of their own. The PRD and plan estimates cover the whole workflow.
        EstimateHours = if ($name -match '^Wave \d+$') { Get-Estimate $name } else { $null }
        ActiveHours   = [Math]::Round($running.TotalHours + $questions.TotalHours, 2)
        QuestionHours = [Math]::Round($questions.TotalHours, 2)
        IsOpen        = $isOpen
        IsOutOfOrder  = $isOutOfOrder
    }
}

$phases = @(foreach ($line in $lines) {
    if ($line -match '^- (.+?): (start\s.*)$') {
        Measure-Phase $Matches[1] $Matches[2]
    }
})

$summary = [pscustomobject]@{
    Workflow          = Split-Path $PlanFolder -Leaf
    PrdEstimateHours  = Get-Estimate 'PRD'
    PlanEstimateHours = Get-Estimate 'plan'
    ActiveHours       = [Math]::Round(($phases | Measure-Object ActiveHours -Sum).Sum, 2)
    QuestionHours     = [Math]::Round(($phases | Measure-Object QuestionHours -Sum).Sum, 2)
    OpenPhases        = @($phases | Where-Object IsOpen | ForEach-Object Phase)
    OutOfOrderPhases  = @($phases | Where-Object IsOutOfOrder | ForEach-Object Phase)
}

$phases | Format-Table -AutoSize | Out-Host
$summary | Format-List | Out-Host

if ($LogFile) {
    $entry = [ordered]@{
        workflow          = $summary.Workflow
        at                = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ', $invariant)
        prdEstimateHours  = $summary.PrdEstimateHours
        planEstimateHours = $summary.PlanEstimateHours
        activeHours       = $summary.ActiveHours
        questionHours     = $summary.QuestionHours
        openPhases        = $summary.OpenPhases
        outOfOrderPhases  = $summary.OutOfOrderPhases
        phases            = @($phases | ForEach-Object { [ordered]@{ phase = $_.Phase; estimateHours = $_.EstimateHours; activeHours = $_.ActiveHours } })
    }
    Add-Content -Path $LogFile -Value ($entry | ConvertTo-Json -Compress -Depth 4) -Encoding utf8NoBOM
}
