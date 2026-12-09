[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$PromptFile,
 [string]$OutputDir=(Join-Path $PSScriptRoot 'runtime'),
 [switch]$OpenPanel
)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$prompt=Get-Content -LiteralPath $PromptFile -Raw
if([string]::IsNullOrWhiteSpace($prompt) -or $prompt.Length -gt 12000){throw 'Prompt vacío o mayor a 12 000 caracteres.'}
$claude=(Get-Command claude -CommandType Application -ErrorAction Stop).Source
[IO.Directory]::CreateDirectory($OutputDir)|Out-Null
$lock=[Threading.Mutex]::new($false,'Local\AgentRelayWindowsClaude')
$owned=$false
$view=Join-Path $OutputDir 'RELEVO-EN-VIVO.html'
$journal=Join-Path $OutputDir 'relevo.json'
$log=[System.Collections.Generic.List[object]]::new()
function E([string]$s){[Net.WebUtility]::HtmlEncode($s)}
function Add-Event([string]$from,[string]$to,[string]$label,[string]$body){
 $log.Add([ordered]@{hora=(Get-Date -Format 'HH:mm:ss');de=$from;para=$to;evento=$label;mensaje=$body})
}
function Render([string]$mode){
 $log.ToArray() | ConvertTo-Json -AsArray -Depth 5 | Set-Content -LiteralPath "$journal.tmp" -Encoding utf8
 Move-Item -LiteralPath "$journal.tmp" -Destination $journal -Force
 $refresh=if($mode -in @('enviando','procesando')){'<meta http-equiv="refresh" content="3">'}else{''}
 $cards=($log|ForEach-Object{$tone=if($_.de -eq 'Dot'){'dot'}elseif($_.de -eq 'Claude'){'claude'}else{'system'}
 "<article class='$tone'><header><b>$(E $_.de) → $(E $_.para)</b><time>$(E $_.hora)</time></header><h2>$(E $_.evento)</h2><p>$(E $_.mensaje)</p></article>"}) -join ''
 $modeLabel=switch($mode){'enviando'{'Enviando a Claude Code'}'procesando'{'Sesión iniciada · esperando respuesta'}'recibido'{'Respuesta recibida'}default{'Intercambio interrumpido'}}
 $motion=if($mode -eq 'procesando' -or $mode -eq 'enviando'){'moving'}elseif($mode -eq 'recibido'){'returning'}else{''}
 $html=@"
<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">$refresh<title>Relevo en vivo · Dot y Claude</title><style>
:root{color-scheme:dark;--text:#eef2ff;--muted:#b8c4dc;--dot:#8bdaff;--claude:#ffbb9a}*{box-sizing:border-box}body{background:radial-gradient(ellipse at top,#232445,#0c1220 62%);margin:0;color:var(--text);font:16px/1.55 system-ui,sans-serif}main{max-width:1080px;margin:auto;padding:45px max(20px,5vw)}h1{font-size:clamp(2.5rem,6vw,4.5rem);line-height:1;margin:.45rem 0;letter-spacing:-.05em}.kicker{letter-spacing:.15em;font-weight:750;color:#bebaffe}.subtitle{color:var(--muted);margin-bottom:25px}.lane{display:grid;grid-template-columns:auto 1fr auto;gap:18px;align-items:center;padding:20px 0}.agent{padding:7px 15px;border-radius:30px;border:1px solid currentColor}.agent:first-child{color:var(--dot)}.agent:last-child{color:var(--claude)}.track{height:3px;background:linear-gradient(90deg,var(--dot),var(--claude));position:relative;border-radius:9px}.track i{display:none;position:absolute;width:12px;height:12px;background:#fff;box-shadow:0 0 16px #fff;border-radius:50%;top:-5px}.moving i,.returning i{display:block;animation:flight 2s ease-in-out}.moving i{animation-iteration-count:infinite}.returning i{animation-direction:reverse}@keyframes flight{from{left:0}to{left:calc(100% - 12px)}}.status{color:var(--muted);font-weight:700}.feed{display:grid;gap:14px}article{padding:18px 21px;border:1px solid #384969;border-left:4px solid #b2b9ca;border-radius:16px;background:#18243a;overflow-wrap:anywhere}.dot{border-left-color:var(--dot)}.claude{border-left-color:var(--claude)}article header{display:flex;justify-content:space-between;color:var(--muted);gap:12px;flex-wrap:wrap}article h2{font-size:1.04rem;margin:8px 0}article p{white-space:pre-wrap;margin:0}small{color:var(--muted)}@media(prefers-reduced-motion:reduce){.track i{animation:none!important}}
</style></head><body><main><small class="kicker">INTERCAMBIO REGISTRADO · WINDOWS</small><h1>Dot ⇄ Claude</h1><p class="subtitle">Mensajes reales y decisiones compartidas. No muestra el razonamiento privado.</p><div class="lane"><span class="agent">Dot</span><div class="track $motion" aria-hidden="true"><i></i></div><span class="agent">Claude</span></div><p class="status">$(E $modeLabel)</p><section class="feed" aria-label="Conversación registrada">$cards</section></main></body></html>
"@
 Set-Content -LiteralPath "$view.tmp" -Value $html -Encoding utf8
 Move-Item -LiteralPath "$view.tmp" -Destination $view -Force
}
try{
 try{$owned=$lock.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
 if(-not $owned){throw 'Ya hay otro intercambio en ejecución.'}
 Add-Event 'Dot' 'Claude' 'Encargo enviado al iniciar Claude Code' $prompt
 Render 'enviando'
 if($OpenPanel){Invoke-Item -LiteralPath $view;Start-Sleep -Seconds 4}
 $answer=$null;$started=$false;$bad=$false
 & $claude -p $prompt --tools "" --strict-mcp-config --setting-sources "" --no-session-persistence --max-turns 1 --output-format stream-json --verbose | ForEach-Object {
   try{$event=$_|ConvertFrom-Json -AsHashtable}catch{return}
   if($event.type -eq 'system' -and $event.subtype -eq 'init' -and -not $started){
     $started=$true;Add-Event 'Claude Code' 'Panel' 'Sesión iniciada' 'El proceso local de Claude Code confirmó el inicio. Aún no hay respuesta.';Render 'procesando'
   }
   if($event.type -eq 'result'){$answer=[string]$event.result;$bad=[bool]$event.is_error}
 }
 if($LASTEXITCODE -ne 0 -or $bad -or [string]::IsNullOrWhiteSpace($answer)){
  Add-Event 'Panel' 'Dot' 'Sin respuesta verificable' 'El proceso terminó sin una respuesta utilizable. No se reintentó ni se publicó nada.'
  Render 'error'
  throw 'Claude Code no devolvió una respuesta utilizable.'
 }
 Add-Event 'Claude' 'Dot' 'Respuesta verificable' $answer
 Render 'recibido'
 [pscustomobject]@{panel=$view;estado='recibido';eventos=$log.Count} | ConvertTo-Json -Compress
}finally{if($owned){$lock.ReleaseMutex()};$lock.Dispose()}

