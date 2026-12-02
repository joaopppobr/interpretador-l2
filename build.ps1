param([string]$Ocamlc = 'ocamlc')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

$compilerCommand = Get-Command $Ocamlc -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$localCompiler = Join-Path $PSScriptRoot '.tools/opam-root/5.2.1/bin/ocamlc.exe'
if ($compilerCommand) {
    $compilerPath = $compilerCommand.Source
} elseif ($Ocamlc -eq 'ocamlc' -and (Test-Path -LiteralPath $localCompiler)) {
    $compilerPath = $localCompiler
} else {
    throw 'ocamlc nao encontrado. Ative o ambiente OCaml ou informe -Ocamlc com o caminho do compilador.'
}

$ocamlRuntime = Join-Path (Split-Path -Parent $compilerPath) 'ocamlrun.exe'
if (-not (Test-Path -LiteralPath $ocamlRuntime)) {
    $runtimeCommand = Get-Command ocamlrun -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $runtimeCommand) { throw 'ocamlrun nao encontrado. Ative o ambiente OCaml antes de compilar.' }
    $ocamlRuntime = $runtimeCommand.Source
}
New-Item -ItemType Directory -Force -Path '_build' | Out-Null

foreach ($sourceName in @('l2', 'main', 'tests')) {
    & $compilerPath -g -w +8+11 -warn-error +8+11 -I _build -c -o "_build/$sourceName.cmo" "$sourceName.ml"
    if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar $sourceName.ml" }
}

& $compilerPath -g -use-runtime $ocamlRuntime -o _build/l2.exe _build/l2.cmo _build/main.cmo
if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar o interpretador.' }
& $compilerPath -g -use-runtime $ocamlRuntime -o _build/tests.exe _build/l2.cmo _build/tests.cmo
if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar os testes.' }

& '_build/tests.exe'
if ($LASTEXITCODE -ne 0) { throw 'Os testes falharam. Veja os casos acima.' }
