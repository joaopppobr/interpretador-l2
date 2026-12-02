# Interpretador L2 em OCaml

Trabalho de Linguagens de Programação I. Implementa scanner, parser descendente recursivo, verificação de tipos e avaliador big-step com memória explícita.

## Arquivos

| Arquivo | Responsabilidade |
| --- | --- |
| `l2.ml` | AST, tokens, scanner, parser, tipos, memória e avaliador. |
| `main.ml` | Leitura do arquivo e saída no terminal. |
| `tests.ml` | Testes de sintaxe, tipos, valores, escopo e memória. |
| `examples/` | Programas L2 para executar e apresentar. |
| `build.ps1` | Compila e executa os testes no Windows desta pasta. |

O código usa apenas a biblioteca padrão de OCaml. O scanner e as funções do parser seguem o template fornecido pelo professor, incluindo a organização por precedência e as funções FOLLOW. Os trechos incompletos foram preenchidos e foram acrescentados tipagem, avaliação, testes e entrada/saída.

## Correspondência com o enunciado

| Parte exigida | Onde está implementada |
| --- | --- |
| Análise léxica e construção da AST | `scan`, `parse_string` e as funções `parse_E*`. |
| Inferência/verificação de tipos | `typeinfer`, seguindo as regras de cada construção. |
| Avaliação big-step | `eval`, que devolve valor e memória atualizada. |
| Referências, leitura e escrita | Casos `New`, `Deref` e `Asg`; funções `load` e `update`. |
| Escopo de variáveis | Ambientes de tipos e valores estendidos no corpo de cada `let`. |
| Sequência e repetição | Casos `Seq` e `Whi`, com passagem explícita da memória. |
| Atribuição restrita a identificador | `Asg of string * ast` e validação em `parse_Easgl`. |

Os comentários no código identificam as funções e as decisões de precedência, escopo e memória.

## Ordem para ler o código

1. Em `l2.ml`, reconhecer os construtores de `tp`, `ast` e `token`.
2. Seguir `scan`, que transforma o texto em tokens.
3. Seguir `parse_string` e `parse_E`, que constroem a AST usando as funções de precedência.
4. Ler `typeinfer`, com um caso para cada construção.
5. Ler `lookup_value`, `load` e `update`, separando ambiente de valores e memória.
6. Ler `eval`, prestando atenção em como `memory1` passa para a próxima expressão.
7. Ler `run`, que conecta as etapas, e depois `main.ml`, que lê o arquivo e mostra a saída.

Para começar, acompanhe apenas a soma nos três pontos: parser, tipagem e avaliador. Depois repita com `let`, atribuição e `while`.

## Compilar e testar no Windows

O compilador local é OCaml 5.2.1 e fica em `.tools/`, junto do opam e de suas dependências. Não é necessário copiar essa pasta para entregar o trabalho.

No PowerShell, dentro da pasta do projeto:

```powershell
.\build.ps1
```

O comando gera o interpretador e os testes em `_build/`. Uma falha de compilação ou teste interrompe o comando com erro.

Os executáveis do Windows usam o runtime instalado em `.tools/`. O script indica seu caminho na compilação para que a execução direta não dependa de alterar o PATH. Para usar em outra máquina, compile os fontes no ambiente de destino.

Para executar:

```powershell
.\_build\l2.exe .\examples\conta.l2
.\_build\l2.exe --memoria .\examples\contador.l2
.\_build\l2.exe --memoria .\examples\alias.l2
.\_build\l2.exe --memoria .\examples\fatorial.l2
.\_build\l2.exe --memoria .\examples\referencias.l2
```

Saídas esperadas:

| Arquivo | Tipo | Valor | Memória final com `--memoria` |
| --- | --- | --- | --- |
| `conta.l2` | `int` | `14` | `[]` |
| `contador.l2` | `int` | `3` | `[0 -> 3]` |
| `alias.l2` | `int` | `20` | `[0 -> 20]` |
| `fatorial.l2` | `int` | `120` | `[0 -> 6; 1 -> 120]` |
| `referencias.l2` | `int` | `11` | `[0 -> 9; 1 -> loc(2); 2 -> 2]` |

`erro_lexico.l2`, `erro_sintatico.l2` e `erro_tipos.l2` falham nas etapas indicadas pelos nomes. `divisao_zero.l2` passa na tipagem e falha na execução. Esses quatro exemplos encerram com código 1. Uso incorreto dos argumentos encerra com código 2; execução bem-sucedida encerra com código 0.

Revisão em 02/12/2026, no Windows com OCaml 5.2.1: o `build.ps1` compilou os três arquivos e executou 127 testes, todos aprovados. Outras 15 verificações da interface conferiram resultados, mensagens e códigos de saída, incluindo arquivo ausente, argumentos inválidos, caminho com espaços e execução a partir de outro diretório. As instruções de Linux abaixo não foram executadas em uma máquina Linux nesta etapa.

## Compilar em outro ambiente com OCaml

Em Linux, com `ocamlc` disponível:

```sh
ocamlc -g -o l2 l2.ml main.ml
ocamlc -g -o tests l2.ml tests.ml
./tests
./l2 --memoria examples/contador.l2
```

A instalação nativa de OCaml e opam está descrita na [documentação oficial](https://ocaml.org/install). O código do projeto não depende de opam depois que um compilador está disponível.

## Entrada e resultado

Cada arquivo contém uma expressão L2 completa. Quebras de linha e espaços são ignorados. Não use `;;` para terminar a entrada.

A execução segue: texto → tokens → AST → tipo → valor e memória. O avaliador recebe a AST aprovada, e não o tipo como se fosse um programa novo. Cada execução começa com ambientes e memória vazios.

Os erros são classificados como léxicos, sintáticos, de tipos, de execução ou de leitura de arquivo. A posição do erro léxico começa em zero. Os tokens não guardam linha e coluna; os erros sintáticos informam o esperado e o encontrado.

## Decisões da linguagem

Autorizado pelo professor na resposta do Moodle de 01/12/2026, às 17h03:

- O condicional é `if E then E else { E }`. Chaves não são um agrupamento genérico; o ramo `then` não usa um bloco de chaves.
- A atribuição usa `Asg of string * ast`. O parser verifica se a árvore à esquerda de `:=` é um identificador. Um agrupamento como `(x) := 2` também representa esse identificador.

Convenções adotadas onde os PDFs não detalham todos os operadores:

- `!` lê referências; `not` nega booleanos. `deref` não é palavra-chave.
- Aritmética e comparações de ordem recebem inteiros. `=` compara somente inteiros.
- `&&` e `||` recebem booleanos e avaliam ambos os operandos, da esquerda para a direita. Não há curto-circuito na avaliação de L2.
- A divisão é inteira, truncada em direção a zero. Divisão por zero gera erro.
- Literais numéricos contêm apenas dígitos. Para obter um negativo, escreva `0 - 3`; não há menos unário na gramática adotada.
- Números usam `int` de OCaml, de tamanho limitado. Um literal fora do limite gera erro léxico; operações aritméticas seguem o comportamento de `int` de OCaml para overflow.
- Identificadores começam com letra minúscula e continuam com letras minúsculas ou dígitos, como no scanner do template.
- O valor unit é escrito `()`, com os parênteses adjacentes, conforme o token `LRPAR` do template.
- Não foram acrescentados comentários, funções, strings, entrada interativa nem outros recursos a L2.

O enunciado detalha as operações de adição e menor-que e permite outras operações binárias. As convenções acima para igualdade, operadores booleanos e literais numéricos são decisões da implementação; a resposta do Moodle confirma especificamente o formato do `if` e da atribuição.

## Regras que precisam ser respeitadas

- `let` verifica a anotação e introduz o nome somente no corpo. Um nome interno pode sombrear um externo.
- `if` exige condição booleana e ramos do mesmo tipo. Ambos são tipados; somente o escolhido é executado.
- Atribuição exige que o nome tenha tipo referência e que o conteúdo novo seja compatível. Retorna `()`.
- Em `e1; e2`, `e1` precisa ter tipo `unit`; o resultado é o de `e2`.
- `while` exige condição `bool` e corpo `unit`. Retorna `()` e reavalia a condição a cada repetição.
- A atribuição agrupa à direita. Soma, subtração, multiplicação, divisão, comparações e operações booleanas agrupam à esquerda.
- `Loc` é interno. O parser nunca cria localizações a partir de números escritos pelo usuário.

Um programa bem tipado ainda pode dividir por zero ou não terminar. Não há limite artificial de iterações no `while`.

## Como a memória é simulada

O ambiente de tipos associa nomes a tipos. O ambiente de valores associa nomes a valores. A memória associa endereços inteiros a valores, todos usando listas de pares.

Por exemplo, um nome `x` pode estar ligado a `Loc 0`, enquanto a memória contém a célula 0 com `Num 10`. `!x` consulta essa célula; `x := 20` substitui seu conteúdo e mantém o endereço. Se `y` também estiver ligado a `Loc 0`, a alteração será visível por ambos.

`new` avalia a expressão inicial e cria uma célula com endereço igual ao tamanho da memória resultante. Isso funciona porque células não são apagadas e atualização não acrescenta entradas duplicadas. A memória de uma execução válida cresce com endereços 0, 1, 2 e assim por diante.

O avaliador recebe ambiente, memória e expressão, e devolve valor e memória atualizada. A memória resultante da expressão esquerda é entregue à direita. O `while` preserva também os efeitos da última avaliação falsa da condição. A implementação do `let` usa ambiente de valores para realizar as ligações descritas por substituição nas regras do enunciado.

Consulta e atualização são lineares no número de células. As listas foram escolhidas pela simplicidade e pelo tamanho dos programas do trabalho.

## Para apresentar

1. Executar `conta.l2` e explicar a precedência no parser.
2. Executar `contador.l2` com `--memoria` e acompanhar a célula 0.
3. Executar `alias.l2` e explicar por que alterar `y` muda o conteúdo lido por `x`.
4. Executar `fatorial.l2` e mostrar duas células independentes.
5. Executar os quatro exemplos de erro e distinguir suas etapas.
6. Localizar `parse_Easgl`, `typeinfer` e `eval`, relacionando os três casos de atribuição.

A saída no terminal mostra tipo, valor e, opcionalmente, memória. Os exemplos permitem conferir os resultados e demonstrar as construções da linguagem.

## Entrega

Antes de enviar, preencher os nomes dos três integrantes conforme a orientação da disciplina e confirmar o prazo no Moodle. Não enviar `.tools/`, `_build/` nem `tmp/`; são ferramentas e arquivos gerados nesta máquina.

O pacote `entrega-l2.zip` contém os fontes, este README, o script de compilação e os exemplos.
