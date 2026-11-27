<#
.SYNOPSIS
Reports the token cost of a structured workflow from the session files of the harness.

.DESCRIPTION
A harness stores the tokens and the model of every reply in its session files. This
script has one reader per harness: Claude Code and Codex. It reads the sessions of the
plan's repo that mention the plan folder, with their subagents. It gives each reply to
the phase in time.md whose span, from start to end, holds the reply's time. A reply
outside every phase counts as "Between phases".

The cost is the API list price from the prices in config.json. It does not show
subscription use. Only sessions on this machine count.

.EXAMPLE
./workflow-cost.ps1 -PlanFolder .plans/add-rate-limiting

.EXAMPLE
./workflow-cost.ps1 -PlanFolder .plans/add-rate-limiting -LogFile .plans/cost-log.jsonl
#>
param(
    [Parameter(Mandatory)]
    [string] $PlanFolder,

    # Appends one JSON line with the totals to this file.
    [string] $LogFile,

    # The file with the prices. The default is .plans/config.json when it exists, else the skill's config.json.
    [string] $ConfigFile,

    # The folder that holds the Claude Code project folders.
    [string] $ClaudeRoot = (Join-Path ($env:CLAUDE_CONFIG_DIR ?? (Join-Path $HOME '.claude')) 'projects'),

    # The Codex home folder. It holds the sessions and archived_sessions folders.
    [string] $CodexRoot = ($env:CODEX_HOME ?? (Join-Path $HOME '.codex'))
)

$ErrorActionPreference = 'Stop'
$invariant = [cultureinfo]::InvariantCulture
$betweenPhases = 'Between phases'

$planPath = (Resolve-Path $PlanFolder).Path.TrimEnd('\', '/')
$timeFile = Join-Path $planPath 'time.md'
if (-not (Test-Path $timeFile)) {
    throw "$timeFile does not exist."
}

$planName = Split-Path $planPath -Leaf
$plansIndex = $planPath.LastIndexOf("$([IO.Path]::DirectorySeparatorChar).plans$([IO.Path]::DirectorySeparatorChar)")
if ($plansIndex -lt 0) {
    throw "$planPath is not inside a .plans folder."
}
$repoRoot = $planPath.Substring(0, $plansIndex)

if (-not $ConfigFile) {
    $projectConfig = Join-Path $repoRoot '.plans' 'config.json'
    $ConfigFile = (Test-Path $projectConfig) ? $projectConfig : (Join-Path $PSScriptRoot '..' 'config.json')
}
$ConfigFile = (Resolve-Path $ConfigFile).Path

# --- Phases -----------------------------------------------------------------

$now = [DateTimeOffset]::UtcNow
$stampPattern = '\b(start|pause|resume|end)\s+(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z)'
$phases = @(foreach ($line in Get-Content $timeFile) {
    if ($line -match '^- (.+?): (start\s.*)$') {
        $name = $Matches[1]
        $stamps = @([regex]::Matches($Matches[2], $stampPattern))
        $last = $stamps[-1]
        [pscustomobject]@{
            Phase = $name
            Start = [DateTimeOffset]::Parse($stamps[0].Groups[2].Value, $invariant)
            # An open phase runs until now.
            End   = if ($last.Groups[1].Value -eq 'end') { [DateTimeOffset]::Parse($last.Groups[2].Value, $invariant) } else { $now }
        }
    }
})
if ($phases.Count -eq 0) {
    throw "$timeFile holds no phase line."
}
$workflowStart = ($phases | Measure-Object Start -Minimum).Minimum
$workflowEnd = ($phases | Measure-Object End -Maximum).Maximum
# The phase with the latest start wins when two phases overlap.
$phasesByLatestStart = @($phases | Sort-Object Start -Descending)

# --- Sessions ---------------------------------------------------------------

# A drive made with subst gives one folder two paths, and a harness records the path it started in.
$rootPaths = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
[void] $rootPaths.Add($repoRoot)
if ($IsWindows) {
    foreach ($mapping in (subst)) {
        if ($mapping -match '^(\w:)\\: => (.+)$') {
            $drive = $Matches[1]
            $target = $Matches[2].TrimEnd('\')
            if ($repoRoot.StartsWith("$drive\", [StringComparison]::OrdinalIgnoreCase)) {
                [void] $rootPaths.Add($target + $repoRoot.Substring(2))
            }
            if ($repoRoot.StartsWith("$target\", [StringComparison]::OrdinalIgnoreCase)) {
                [void] $rootPaths.Add($drive + $repoRoot.Substring($target.Length))
            }
        }
    }
}

# The plan folder as a session file shows it: with forward slashes, or with JSON-escaped backslashes.
$needles = @(".plans/$planName", ".plans\\$planName")

function Test-MentionsPlan([string] $line) {
    foreach ($needle in $needles) {
        if ($line.Contains($needle, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }

    return $false
}

function Get-Tokens($value) { if ($null -eq $value) { 0L } else { [long] $value } }

# Each reader fills this table with one entry per reply. Every entry has the same fields:
# At, Model, IsSubagent, IsFast, Input (not cached), CacheRead, CacheWrite5m, CacheWrite1h, Output.
$replies = @{}
$sessionCount = 0
$sessionSources = [System.Collections.Generic.List[string]]::new()

# --- Reader: Claude Code ----------------------------------------------------

function Read-ClaudeTranscript([string] $path, [bool] $isSubagent, [hashtable] $into) {
    $mentionsPlan = $false
    foreach ($line in [IO.File]::ReadLines($path)) {
        if (-not $mentionsPlan) { $mentionsPlan = Test-MentionsPlan $line }
        if (-not $line.Contains('"usage":{')) { continue }

        $record = $line | ConvertFrom-Json -Depth 64
        $message = $record.message
        if ($record.type -ne 'assistant' -or -not $message.id -or -not $message.usage -or $message.model -eq '<synthetic>') { continue }

        $usage = $message.usage
        $cacheWrite = Get-Tokens $usage.cache_creation_input_tokens
        $cacheWrite1h = Get-Tokens $usage.cache_creation.ephemeral_1h_input_tokens

        # Claude Code writes one line per content block, each with the usage of the whole reply. The last line holds the final numbers.
        $into[$message.id] = [pscustomobject]@{
            At           = [DateTimeOffset] $record.timestamp
            Model        = $message.model -replace '-\d{8}$', ''
            IsSubagent   = $isSubagent
            IsFast       = $usage.speed -eq 'fast'
            Input        = Get-Tokens $usage.input_tokens
            CacheRead    = Get-Tokens $usage.cache_read_input_tokens
            CacheWrite5m = $cacheWrite - $cacheWrite1h
            CacheWrite1h = $cacheWrite1h
            Output       = Get-Tokens $usage.output_tokens
        }
    }

    return $mentionsPlan
}

if (Test-Path $ClaudeRoot) {
    # Claude Code names a project folder after the path it started in. A session started in a subfolder of the repo has a longer name.
    $slugs = @($rootPaths | ForEach-Object { $_ -replace '[^A-Za-z0-9]', '-' })
    $projectFolders = @(Get-ChildItem $ClaudeRoot -Directory | Where-Object {
        $folder = $_.Name
        $slugs | Where-Object { $folder -ieq $_ -or $folder.StartsWith("$_-", [StringComparison]::OrdinalIgnoreCase) }
    })

    foreach ($session in ($projectFolders | Get-ChildItem -File -Filter '*.jsonl' | Where-Object { $_.LastWriteTimeUtc -ge $workflowStart.UtcDateTime })) {
        $sessionReplies = @{}
        if (-not (Read-ClaudeTranscript $session.FullName $false $sessionReplies)) { continue }

        $sessionCount++
        $subagentFolder = Join-Path $session.DirectoryName $session.BaseName
        if (Test-Path $subagentFolder) {
            foreach ($subagent in (Get-ChildItem $subagentFolder -Recurse -File -Filter '*.jsonl')) {
                [void] (Read-ClaudeTranscript $subagent.FullName $true $sessionReplies)
            }
        }
        foreach ($id in $sessionReplies.Keys) { $replies[$id] = $sessionReplies[$id] }
    }
    foreach ($folder in $projectFolders) { $sessionSources.Add("claude: $($folder.Name)") }
}

# --- Reader: Codex ----------------------------------------------------------

function Test-InRepo([string] $folder) {
    foreach ($root in $rootPaths) {
        if ($folder -ieq $root -or $folder.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }

    return $false
}

# Returns the replies of one Codex session, or nothing when the session is outside the repo or never mentions the plan.
function Read-CodexSession([string] $path) {
    $mentionsPlan = $false
    $model = $null
    $sessionId = [IO.Path]::GetFileNameWithoutExtension($path)
    $previous = $null
    $found = @{}
    $isFirstLine = $true

    foreach ($line in [IO.File]::ReadLines($path)) {
        if ($isFirstLine) {
            # The first line holds the folder the session started in.
            $isFirstLine = $false
            $meta = $line | ConvertFrom-Json -Depth 64
            if ($meta.type -ne 'session_meta' -or -not (Test-InRepo ([string] $meta.payload.cwd))) { return @{} }
            continue
        }
        if (-not $mentionsPlan) { $mentionsPlan = Test-MentionsPlan $line }

        if ($line.Contains('"type":"turn_context"')) {
            $model = ($line | ConvertFrom-Json -Depth 64).payload.model
            continue
        }
        if (-not $line.Contains('"type":"token_count"')) { continue }

        $record = $line | ConvertFrom-Json -Depth 64
        $total = $record.payload.info.total_token_usage
        if ($record.type -ne 'event_msg' -or -not $total) { continue }

        # Codex repeats a count, so the difference between two running totals is the usage of one reply.
        $inputTokens = (Get-Tokens $total.input_tokens) - (Get-Tokens $previous.input_tokens)
        $cached = (Get-Tokens $total.cached_input_tokens) - (Get-Tokens $previous.cached_input_tokens)
        $output = (Get-Tokens $total.output_tokens) - (Get-Tokens $previous.output_tokens)
        $previous = $total
        if ($inputTokens -le 0 -and $output -le 0) { continue }

        # The input count of Codex includes the cached tokens. Its output count includes the reasoning tokens.
        $found["$sessionId#$($found.Count)"] = [pscustomobject]@{
            At           = [DateTimeOffset] $record.timestamp
            Model        = $model ?? 'unknown'
            IsSubagent   = $false
            IsFast       = $false
            Input        = $inputTokens - $cached
            CacheRead    = $cached
            CacheWrite5m = 0L
            CacheWrite1h = 0L
            Output       = $output
        }
    }

    if ($mentionsPlan) { return $found }

    return @{}
}

$codexFolders = @('sessions', 'archived_sessions' | ForEach-Object { Join-Path $CodexRoot $_ } | Where-Object { Test-Path $_ })
$codexSessionCount = 0
foreach ($session in ($codexFolders | Get-ChildItem -Recurse -File -Filter '*.jsonl' | Where-Object { $_.LastWriteTimeUtc -ge $workflowStart.UtcDateTime })) {
    $sessionReplies = Read-CodexSession $session.FullName
    if ($sessionReplies.Count -eq 0) { continue }

    $codexSessionCount++
    foreach ($id in $sessionReplies.Keys) { $replies[$id] = $sessionReplies[$id] }
}
if ($codexSessionCount -gt 0) {
    $sessionCount += $codexSessionCount
    $sessionSources.Add("codex: $codexSessionCount sessions")
}

# --- Cost -------------------------------------------------------------------

# A model id belongs to one harness, so one table holds the prices of every section.
$config = Get-Content $ConfigFile -Raw | ConvertFrom-Json
$priceByModel = @{}
foreach ($section in $config.PSObject.Properties) {
    $sectionPrices = $section.Value.prices
    if (-not $sectionPrices.models) { continue }
    foreach ($model in $sectionPrices.models.PSObject.Properties) {
        $priceByModel[$model.Name] = [pscustomobject]@{
            Price             = $model.Value
            CacheWrite5mPrice = $model.Value.input * ($sectionPrices.cacheWrite5mMultiplier ?? 1)
            CacheWrite1hPrice = $model.Value.input * ($sectionPrices.cacheWrite1hMultiplier ?? 1)
        }
    }
}

$unpricedModels = [System.Collections.Generic.SortedSet[string]]::new()
$rows = @(foreach ($reply in $replies.Values) {
    if ($reply.At -lt $workflowStart -or $reply.At -gt $workflowEnd) { continue }

    $phase = ($phasesByLatestStart | Where-Object { $reply.At -ge $_.Start -and $reply.At -le $_.End } | Select-Object -First 1)?.Phase ?? $betweenPhases

    $entry = $priceByModel[$reply.Model]
    $cost = 0.0
    if ($entry) {
        $price = $entry.Price
        $cost = ($reply.Input * $price.input +
            $reply.CacheWrite5m * $entry.CacheWrite5mPrice +
            $reply.CacheWrite1h * $entry.CacheWrite1hPrice +
            $reply.CacheRead * ($price.cacheRead ?? $price.input) +
            $reply.Output * $price.output) / 1e6
        if ($reply.IsFast) { $cost *= ($price.fastMultiplier ?? 1) }
    }
    else {
        [void] $unpricedModels.Add($reply.Model)
    }

    [pscustomobject]@{
        Phase       = $phase
        Model       = $reply.Model
        IsSubagent  = $reply.IsSubagent
        Tokens      = $reply.Input + $reply.Output + $reply.CacheRead + $reply.CacheWrite5m + $reply.CacheWrite1h
        CostUsd     = $cost
    }
})

function Measure-Cost($group) {
    $subagent = ($group | Where-Object IsSubagent | Measure-Object CostUsd -Sum).Sum ?? 0
    $main = ($group | Where-Object { -not $_.IsSubagent } | Measure-Object CostUsd -Sum).Sum ?? 0
    [ordered]@{
        Replies     = @($group).Count
        Tokens      = [long] (($group | Measure-Object Tokens -Sum).Sum ?? 0)
        SubagentUsd = [Math]::Round($subagent, 2)
        MainUsd     = [Math]::Round($main, 2)
        TotalUsd    = [Math]::Round($subagent + $main, 2)
    }
}

$phaseOrder = @($phases.Phase) + $betweenPhases
$byPhase = @(foreach ($name in $phaseOrder) {
    $group = @($rows | Where-Object Phase -eq $name)
    if ($group.Count -gt 0 -or $name -ne $betweenPhases) {
        [pscustomobject] ([ordered]@{ Phase = $name } + (Measure-Cost $group))
    }
})
$byModel = @($rows | Group-Object Model | ForEach-Object {
    [pscustomobject] ([ordered]@{ Model = $_.Name } + (Measure-Cost $_.Group))
} | Sort-Object TotalUsd -Descending)
$total = Measure-Cost $rows

$summary = [pscustomobject] ([ordered]@{
    Workflow       = $planName
    Sessions       = $sessionCount
    Sources        = @($sessionSources)
} + $total + [ordered]@{
    UnpricedModels = @($unpricedModels)
})

$byPhase | Format-Table -AutoSize | Out-Host
$byModel | Format-Table -AutoSize | Out-Host
$summary | Format-List | Out-Host
if ($unpricedModels.Count -gt 0) {
    Write-Warning "No price for: $($unpricedModels -join ', '). Their replies count as 0 USD. Add them to the prices in $ConfigFile."
}

if ($LogFile) {
    $entry = [ordered]@{
        workflow       = $planName
        at             = $now.ToString('yyyy-MM-ddTHH:mm:ssZ', $invariant)
        sessions       = $sessionCount
        replies        = $total.Replies
        tokens         = $total.Tokens
        subagentUsd    = $total.SubagentUsd
        mainUsd        = $total.MainUsd
        totalUsd       = $total.TotalUsd
        unpricedModels = @($unpricedModels)
        phases         = @($byPhase | ForEach-Object { [ordered]@{ phase = $_.Phase; subagentUsd = $_.SubagentUsd; mainUsd = $_.MainUsd; totalUsd = $_.TotalUsd } })
        models         = @($byModel | ForEach-Object { [ordered]@{ model = $_.Model; totalUsd = $_.TotalUsd } })
    }
    Add-Content -Path $LogFile -Value ($entry | ConvertTo-Json -Compress -Depth 4) -Encoding utf8NoBOM
}
