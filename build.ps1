$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

$opamExe = Join-Path $PSScriptRoot '.tools/opam.exe'
$opamRoot = Join-Path $PSScriptRoot '.tools/opam-root'
$ocamlRuntime = Join-Path $opamRoot '5.2.1/bin/ocamlrun.exe'
if (-not (Test-Path -LiteralPath $opamExe)) {
    throw 'Compilador local ausente. Consulte o README.'
}
New-Item -ItemType Directory -Force -Path '_build' | Out-Null

foreach ($sourceName in @('l2', 'main', 'tests')) {
    & $opamExe exec --root=$opamRoot --switch=5.2.1 -- ocamlc -g -w +8+11 -warn-error +8+11 -I _build -c -o "_build/$sourceName.cmo" "$sourceName.ml"
    if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar $sourceName.ml" }
}

& $opamExe exec --root=$opamRoot --switch=5.2.1 -- ocamlc -g -use-runtime $ocamlRuntime -o _build/l2.exe _build/l2.cmo _build/main.cmo
if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar o interpretador.' }
& $opamExe exec --root=$opamRoot --switch=5.2.1 -- ocamlc -g -use-runtime $ocamlRuntime -o _build/tests.exe _build/l2.cmo _build/tests.cmo
if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar os testes.' }

& '_build/tests.exe'
if ($LASTEXITCODE -ne 0) { throw 'Os testes falharam. Veja os casos acima.' }
