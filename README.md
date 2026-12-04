# Interpretador L2 em OCaml

Trabalho de Linguagens de Programação I. O programa faz análise léxica, constrói a AST, verifica os tipos e avalia expressões L2 com memória explícita. O scanner e o parser partem do template fornecido na disciplina. A implementação usa apenas a biblioteca padrão de OCaml.

## Grupo 9

- MATHEUS KRZESINSKI DA SILVA
- JOAO PEDRO PORTO PIRES DE OLIVEIRA
- NORBERTO SCHOSSLER DE NARDIN TEIXEIRA

## Arquivos

| Arquivo | Conteúdo |
| --- | --- |
| `l2.ml` | Tipos, scanner, parser, verificação de tipos, memória e avaliador big-step. |
| `main.ml` | Leitura do arquivo, argumentos e apresentação dos resultados ou erros. |
| `tests.ml` | Testes de sintaxe, tipos, escopo, avaliação e memória. |
| `examples/` | Programas válidos e exemplos de cada categoria de erro. |
| `build.ps1` | Compilação e testes no Windows. |

## Compilar e executar

É necessário ter OCaml instalado. O compilador é `ocamlc`; no Windows, também é necessário `ocamlrun.exe`. Consulte a [documentação oficial de instalação](https://ocaml.org/install). A versão usada na validação foi OCaml 5.2.1, no Windows.

### Windows

No PowerShell, com o ambiente OCaml ativo, execute na pasta do projeto:

```powershell
ocamlc -version
.\build.ps1
.\_build\l2.exe --memoria .\examples\contador.l2
```

O script procura `ocamlc` no ambiente e gera os executáveis em `_build/`. Também aceita o caminho do compilador:

```powershell
.\build.ps1 -Ocamlc "C:\OCaml\bin\ocamlc.exe"
```

Substitua esse caminho pelo da sua instalação. Como alternativa, o script reconhece `.tools/opam-root/5.2.1/`, quando presente. A pasta `.tools/` não acompanha a entrega e não é necessária se OCaml já estiver disponível no ambiente.

Os executáveis gerados usam o runtime encontrado na compilação. Em outra máquina, recompile os fontes com o OCaml instalado nela.

### Linux

Com `ocamlc` disponível, execute na pasta do projeto:

```sh
ocamlc -g -o l2 l2.ml main.ml
ocamlc -g -o tests l2.ml tests.ml
./tests
./l2 --memoria examples/contador.l2
```

Essas são as instruções para Linux; a validação realizada neste projeto foi no Windows.

## Uso e exemplos

Cada arquivo contém uma expressão L2 completa, sem `;;` no final. Os formatos de chamada são:

- `l2 arquivo.l2`: mostra tipo e valor final.
- `l2 --memoria arquivo.l2`: mostra também a memória final.
- `l2 --help` ou `l2 -h`: mostra o uso.

No Windows, use `_build/l2.exe`; no Linux, `./l2`. O exemplo `contador.l2` produz:

```text
Tipo: int
Valor: 3
Memoria: [0 -> 3]
```

| Arquivo | Tipo | Valor | Memória final |
| --- | --- | --- | --- |
| `conta.l2` | `int` | `14` | `[]` |
| `alias.l2` | `int` | `20` | `[0 -> 20]` |
| `fatorial.l2` | `int` | `120` | `[0 -> 6; 1 -> 120]` |
| `referencias.l2` | `int` | `11` | `[0 -> 9; 1 -> loc(2); 2 -> 2]` |

`loc(2)` indica uma referência à célula 2. Localizações são internas e não são literais da entrada.

## Testes e erros

`build.ps1` executa os 127 testes de `tests.ml`. Em Linux, compile e execute `tests` pelos comandos acima. A suíte verifica valores e memória, precedência, escopo, referências compartilhadas e aninhadas, ordem de avaliação e rejeição de entradas inválidas. Falhas identificam o caso e encerram os testes com código 1.

`erro_lexico.l2`, `erro_sintatico.l2` e `erro_tipos.l2` falham nas etapas indicadas pelos nomes. `divisao_zero.l2` passa na tipagem e falha na avaliação.

| Código de saída | Significado |
| --- | --- |
| `0` | Execução bem-sucedida ou pedido de ajuda. |
| `1` | Erro de arquivo, léxico, sintático, de tipos ou de execução. |
| `2` | Argumentos ausentes, extras, opção desconhecida ou formato de chamada inválido. |

Erros léxicos informam uma posição no texto, contada a partir de zero. Os tokens não guardam linha e coluna; erros sintáticos indicam o esperado e o encontrado. Para um arquivo cujo nome começa com `-`, use um prefixo de caminho, como `./-entrada.l2`.

## Sintaxe e decisões da linguagem

Na resposta do Moodle de 01/12/2026, às 17h03, o professor autorizou `if E then E else { E }` e `Asg of string * ast`, com validação do destino no parser.

- `else`, corpo do `let` e corpo do `while` usam chaves. O ramo `then` é uma expressão, sem bloco genérico de chaves.
- A atribuição exige um identificador como destino; `(x) := 2` também representa esse identificador.
- Atribuição agrupa à direita; sequência e operadores binários agrupam à esquerda, respeitando as precedências da gramática.
- `!` lê uma referência; `not` nega um booleano. `deref` é identificador.
- Aritmética, comparações de ordem e igualdade `=` recebem inteiros.
- `&&` e `||` recebem booleanos e avaliam ambos os operandos da esquerda para a direita, sem curto-circuito.
- Divisão é inteira, truncada em direção a zero; divisão por zero gera erro.
- Literais numéricos contêm dígitos. Para obter um negativo, use `0 - 3`; não foi acrescentado menos unário.
- Identificadores começam com letra minúscula e continuam com letras minúsculas ou dígitos.
- A unidade é escrita `()`, com parênteses adjacentes, conforme a tokenização adotada. `( )` não é aceito.

O enunciado detalha adição e menor-que e permite outras operações binárias. Igualdade restrita a inteiros, avaliação estrita dos booleanos, formato dos literais e tokenização da unidade são convenções da implementação, não novas confirmações do professor. Não foram acrescentadas funções, strings ou comentários a L2.

Números usam `int` de OCaml: literais fora do limite geram erro léxico; overflow aritmético segue o comportamento desse tipo. Um programa bem tipado pode dividir por zero ou não terminar. O `while` não tem limite artificial de iterações.

## Avaliação e memória

O fluxo é texto → tokens → AST → verificação de tipos → avaliação. Cada execução começa com ambientes e memória vazios.

O ambiente de tipos associa nomes a tipos; o ambiente de valores associa nomes a valores; a memória associa endereços inteiros a valores armazenados. As três estruturas usam listas de pares.

`new` calcula o conteúdo inicial e cria uma célula com endereço igual ao tamanho da memória resultante. Isso fornece um endereço novo porque células não são apagadas e `update` substitui entradas sem duplicá-las. `!` consulta uma célula; `:=` atualiza seu conteúdo e devolve `()`.

Se `x` e `y` guardam o mesmo `Loc`, escrever por um altera o conteúdo lido pelo outro. O ambiente guarda a localização, não uma cópia do conteúdo. Busca e atualização são lineares no número de entradas.

`let` estende o ambiente somente no corpo. `if` verifica os tipos dos dois ramos, mas executa apenas o escolhido. Em `e1; e2`, a primeira expressão deve ter tipo `unit`. O `while` exige condição `bool` e corpo `unit`; reavalia a condição com a memória atualizada e preserva os efeitos da última condição falsa.
