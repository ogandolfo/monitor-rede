# Libera o painel do Monitor de Rede SOMENTE para a rede local (Wi-Fi/cabo de casa).
#
#   instalar: cria regras de entrada para o Python (porta do painel, só sub-rede local)
#             e restringe à rede local as regras "Permitir" que o Windows já tenha
#             criado para esse mesmo Python (as do aviso "Permitir acesso?").
#   remover:  apaga as regras criadas por este script.
#   status:   mostra as regras de entrada do Python.
#
#   powershell -ExecutionPolicy Bypass -File scripts\firewall.ps1 -Acao instalar
#
# Precisa de administrador: se não estiver, pede elevação (janela do UAC) sozinho.
param(
    [ValidateSet("instalar", "remover", "status")]
    [string]$Acao = "instalar",
    [int]$Porta = 8501,
    [string]$Python = ""
)

$ErrorActionPreference = "Stop"
$Grupo = "Monitor de Rede (NetMon)"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-PythonExes {
    # python.exe e pythonw.exe da mesma instalação usada pelo monitor
    $py = $Python
    if (-not $py) { $py = (Get-Command python -ErrorAction Stop).Source }
    $dir = & $py -c "import sys, os; print(os.path.dirname(sys.executable))"
    foreach ($n in "python.exe", "pythonw.exe") {
        $p = Join-Path $dir $n
        if (Test-Path $p) { (Resolve-Path $p).Path }
    }
}

function Get-InboundRulesFor($exe) {
    Get-NetFirewallApplicationFilter |
        Where-Object { $_.Program -and ([Environment]::ExpandEnvironmentVariables($_.Program) -ieq $exe) } |
        Get-NetFirewallRule | Where-Object { $_.Direction -eq "Inbound" }
}

if ($Acao -eq "status") {
    & { foreach ($exe in Get-PythonExes) {
        Get-InboundRulesFor $exe | ForEach-Object {
            $a = $_ | Get-NetFirewallAddressFilter
            $p = $_ | Get-NetFirewallPortFilter
            [pscustomobject]@{
                Regra = $_.DisplayName; Acao = $_.Action; Ativa = $_.Enabled; Perfil = $_.Profile
                Origem = ($a.RemoteAddress -join ","); Porta = ($p.LocalPort -join ","); Programa = (Split-Path $exe -Leaf)
            }
        }
    } } | Format-Table -AutoSize
    exit 0
}

if (-not (Test-Admin)) {
    # Reabre este script como administrador e devolve o resultado
    $exes = @(Get-PythonExes)
    $pyArg = if ($exes.Count) { $exes[0] } else { "" }
    $args2 = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Acao $Acao -Porta $Porta -Python `"$pyArg`""
    try {
        $p = Start-Process powershell -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList $args2
    } catch {
        Write-Host "Permissao de administrador negada. Nada foi alterado no Firewall."
        exit 2
    }
    if ($p.ExitCode -eq 0) {
        if ($Acao -eq "instalar") { Write-Host "Firewall configurado: o painel abre so para aparelhos da sua rede local." }
        else { Write-Host "Regras do Firewall do monitor removidas." }
    } else {
        Write-Host "Nao consegui alterar o Firewall (codigo $($p.ExitCode))."
    }
    exit $p.ExitCode
}

try {
    Get-NetFirewallRule -Group $Grupo -ErrorAction SilentlyContinue | Remove-NetFirewallRule

    if ($Acao -eq "remover") { exit 0 }

    foreach ($exe in Get-PythonExes) {
        # Regras do aviso "Permitir acesso?" do Windows valem para qualquer origem:
        # restringe à rede local (e bloqueia acesso vindo da internet via túnel).
        Get-InboundRulesFor $exe | Where-Object { $_.Action -eq "Allow" } |
            Set-NetFirewallRule -RemoteAddress LocalSubnet -EdgeTraversalPolicy Block

        $nome = (Split-Path $exe -Leaf)
        New-NetFirewallRule -DisplayName "Monitor de Rede - painel ($nome)" -Group $Grupo `
            -Description "Painel do Monitor de Rede (porta $Porta), so para a rede local." `
            -Direction Inbound -Action Allow -Program $exe -Protocol TCP -LocalPort $Porta `
            -RemoteAddress LocalSubnet -Profile Any -EdgeTraversalPolicy Block | Out-Null
    }
    exit 0
} catch {
    exit 1
}
