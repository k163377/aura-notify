<#
  aura-notify.ps1
  Plays lighting effects written in JSON on ASUS Aura devices, borrowing the lighting
  from Armoury Crate only while the effect plays.
  Uses the REST API of the Aura Ready Game SDK that Armoury Crate serves:
  https://www.asus.com/microsite/aurareadygamesdk/game_sdk_restful.html
  Runs on Windows PowerShell 5.1.

  aura-notify.ps1 <effect.json> [<effect.json> ...] [-Log]
  aura-notify.ps1 -Release
#>
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)][string[]]$Files,
    [switch]$Release, # release control after an interrupted run
    [switch]$Log      # write progress to %TEMP%\aura-notify.log
)

$ErrorActionPreference = 'Stop'
$Api = 'http://127.0.0.1:27339/AuraSDK'

function Write-Log([string]$Message) {
    if ($Log) {
        $line = '{0:HH:mm:ss.fff} [{1}] {2}' -f (Get-Date), $PID, $Message
        [IO.File]::AppendAllText((Join-Path ([IO.Path]::GetTempPath()) 'aura-notify.log'), $line + "`r`n")
    }
}

# Sends a request without waiting. Pass the result to Wait-Api.
function Send-Api([string]$Method, [string]$Path, $Body) {
    $msg = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), $Api + $Path)
    if ($null -ne $Body) {
        $msg.Content = [System.Net.Http.StringContent]::new((ConvertTo-Json $Body -Compress -Depth 5), [Text.Encoding]::UTF8, 'application/json')
    }
    return [pscustomobject]@{ What = "$Method $Api$Path"; Task = $Http.SendAsync($msg) }
}

# Waits for the response. The API reports success as "result": "0".
function Wait-Api($Sent) {
    $text = $Sent.Task.GetAwaiter().GetResult().Content.ReadAsStringAsync().GetAwaiter().GetResult()
    $obj = ConvertFrom-Json -InputObject $text
    if ($obj.result -ne '0') { throw "$($Sent.What) -> $text" }
    return $obj
}

# An effect file is a JSON array of { "color": "#RRGGBB", "duration": <ms> }.
# The API takes a color as a BGR number written as a decimal string.
function Read-Steps {
    foreach ($path in $Files) {
        foreach ($s in (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)) {
            $rgb = [Convert]::ToInt32($s.color.Substring(1), 16)
            $bgr = (($rgb -band 0xFF) -shl 16) -bor ($rgb -band 0xFF00) -bor (($rgb -shr 16) -band 0xFF)
            [pscustomobject]@{ Color = [string]$bgr; Duration = [int]$s.duration }
        }
    }
}

function Invoke-Play {
    # Effects play one at a time; a later run waits until the current one is done.
    $lock = [System.Threading.Mutex]::new($false, 'Local\aura-notify')
    $null = $lock.WaitOne()
    $init = $null
    try {
        # Taking control is slow (4-6 s on the developer's PC), so send it first and read the
        # effect files meanwhile.
        # The device list is only answered after that, so ask for it next.
        $init = Send-Api 'POST' '' @{ category = 'SDK' }
        $steps = @(Read-Steps)
        $null = Wait-Api $init
        $list = Wait-Api (Send-Api 'GET' '/AuraDevice' $null)
        $devices = @($list.PSObject.Properties.Name | Where-Object { $_ -ne 'result' })
        Write-Log ('playing on {0}' -f ($devices -join ', '))

        # Sending a color is slow and uneven (about 70 ms on the developer's PC, sometimes far longer).
        # Follow one clock to keep the pace: a step lasts its duration including the send, and steps
        # already over are skipped.
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $end = 0
        for ($i = 0; $i -lt $steps.Count; $i++) {
            $end += $steps[$i].Duration
            if ($clock.ElapsedMilliseconds -ge $end -and $i -lt $steps.Count - 1) { continue }
            $data = @(foreach ($d in $devices) { [ordered]@{ device = $d; range = 'all'; color = $steps[$i].Color; apply = 'true' } })
            $null = Wait-Api (Send-Api 'PUT' '/AuraDevice' @{ data = $data })
            $rest = $end - $clock.ElapsedMilliseconds
            if ($rest -gt 0) { Start-Sleep -Milliseconds $rest }
        }
    }
    finally {
        # Always release control, also after an error. Let init finish first,
        # or the release could reach the API before it.
        if ($null -ne $init) {
            try { $init.Task.Wait() } catch { }
            $null = Wait-Api (Send-Api 'DELETE' '' $null)
            Write-Log 'released'
        }
        $lock.ReleaseMutex()
    }
}

try {
    if (-not $Release -and -not $Files) {
        Write-Output 'usage: aura-notify.ps1 <effect.json> [<effect.json> ...] [-Log]'
        Write-Output '       aura-notify.ps1 -Release      (release control after an interrupted run)'
        exit 0
    }
    Add-Type -AssemblyName System.Net.Http
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.UseProxy = $false   # skip proxy detection, which can delay local requests
    $Http = [System.Net.Http.HttpClient]::new($handler)
    Write-Log ($(if ($Release) { '-Release' } else { $Files -join ' ' }))

    if ($Release) { $null = Wait-Api (Send-Api 'DELETE' '' $null) } else { Invoke-Play }
    exit 0
}
catch {
    $msg = $_.Exception.GetBaseException().Message
    Write-Log "error: $msg"
    [Console]::Error.WriteLine('error: ' + $msg)
    exit 1
}
