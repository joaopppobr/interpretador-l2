(* Tipos da linguagem L2. *)
type tp = TInt | TBool | TUnit | TRef of tp

(* Operadores binarios. *)
type bop = Or | And | Eq | Lt | Gt | Le | Ge | Sum | Sub | Mul | Div

(* Arvore de expressoes; Loc representa um endereco durante a execucao. *)
type ast =
  | Num of int
  | Id of string
  | Bool of bool
  | Not of ast
  | Binop of bop * ast * ast
  | Let of string * tp * ast * ast
  | If of ast * ast * ast
  | Unit
  | Deref of ast
  | New of ast
  | Asg of string * ast
  | Seq of ast * ast
  | Whi of ast * ast
  | Loc of int

(* Elementos reconhecidos pelo scanner. *)
type token =
  | NUM of int | ID of string
  | TRUE | FALSE | NOT | OR | AND
  | EQ | LT | LE | GT | GE | SUM | SUB | MUL | DIV
  | LET | COLON | INT | BOOL | UNIT | REF | IN
  | IF | THEN | ELSE | LRPAR | DEREF | NEW | ASG | SEMI
  | WHILE | DO | LBRACE | RBRACE | LPAR | RPAR | EOF

(* Cada etapa informa sua propria categoria de erro. *)
exception Erro_Lexico of int * string
exception Erro_Sintatico of string
exception Erro_Tipo of string
exception Erro_Execucao of string

(* Nomes dos tipos usados nas mensagens e na saida. *)
let rec string_of_tp ty =
  match ty with
  | TInt -> "int"
  | TBool -> "bool"
  | TUnit -> "unit"
  | TRef t -> "ref " ^ string_of_tp t

(* Representacao do token nas mensagens do parser. *)
let string_of_token tok =
  match tok with
  | NUM n -> string_of_int n
  | ID x -> x
  | TRUE -> "true" | FALSE -> "false" | NOT -> "not"
  | OR -> "||" | AND -> "&&"
  | EQ -> "=" | LT -> "<" | LE -> "<=" | GT -> ">" | GE -> ">="
  | SUM -> "+" | SUB -> "-" | MUL -> "*" | DIV -> "/"
  | LET -> "let" | COLON -> ":" | INT -> "int" | BOOL -> "bool"
  | UNIT -> "unit" | REF -> "ref" | IN -> "in"
  | IF -> "if" | THEN -> "then" | ELSE -> "else"
  | LRPAR -> "()" | DEREF -> "!" | NEW -> "new" | ASG -> ":="
  | SEMI -> ";" | WHILE -> "while" | DO -> "do"
  | LBRACE -> "{" | RBRACE -> "}" | LPAR -> "(" | RPAR -> ")"
  | EOF -> "fim da entrada"

(* Scanner: texto -> tokens. *)
let to_id_or_kw s =
  match s with
  | "true" -> TRUE | "false" -> FALSE | "not" -> NOT
  | "if" -> IF | "then" -> THEN | "else" -> ELSE
  | "let" -> LET | "in" -> IN | "while" -> WHILE | "do" -> DO
  | "new" -> NEW | "int" -> INT | "bool" -> BOOL
  | "unit" -> UNIT | "ref" -> REF
  | _ -> ID s

let is_letter c = c >= 'a' && c <= 'z'
let is_digit c = c >= '0' && c <= '9'

(* Avanca ate o fim do identificador. *)
let rec scan_id input pos =
  if pos < String.length input &&
     (is_letter input.[pos] || is_digit input.[pos])
  then scan_id input (pos + 1)
  else pos

(* Avanca enquanto houver digitos. *)
let rec scan_nro input pos =
  if pos < String.length input && is_digit input.[pos]
  then scan_nro input (pos + 1)
  else pos

(* Retorna o proximo token e a posicao seguinte no texto. *)
let rec next_token input pos =
  let n = String.length input in
  if pos >= n then (EOF, pos)
  else
    let next_is c = pos + 1 < n && input.[pos + 1] = c in
    match input.[pos] with
    | ' ' | '\t' | '\n' | '\r' -> next_token input (pos + 1)
    | 'a'..'z' ->
        let stop = scan_id input (pos + 1) in
        (to_id_or_kw (String.sub input pos (stop - pos)), stop)
    | '0'..'9' ->
        let stop = scan_nro input (pos + 1) in
        let digits = String.sub input pos (stop - pos) in
        let value =
          try int_of_string digits with
          | Failure _ ->
              raise (Erro_Lexico (pos, "inteiro fora do limite de OCaml"))
        in
        (NUM value, stop)
    | '(' when next_is ')' -> (LRPAR, pos + 2)
    | '(' -> (LPAR, pos + 1)
    | ')' -> (RPAR, pos + 1)
    | '{' -> (LBRACE, pos + 1)
    | '}' -> (RBRACE, pos + 1)
    | ';' -> (SEMI, pos + 1)
    | '=' -> (EQ, pos + 1)
    | '+' -> (SUM, pos + 1)
    | '-' -> (SUB, pos + 1)
    | '*' -> (MUL, pos + 1)
    | '/' -> (DIV, pos + 1)
    | '!' -> (DEREF, pos + 1)
    | '|' when next_is '|' -> (OR, pos + 2)
    | '&' when next_is '&' -> (AND, pos + 2)
    | ':' when next_is '=' -> (ASG, pos + 2)
    | ':' -> (COLON, pos + 1)
    | '<' when next_is '=' -> (LE, pos + 2)
    | '<' -> (LT, pos + 1)
    | '>' when next_is '=' -> (GE, pos + 2)
    | '>' -> (GT, pos + 1)
    | c ->
        raise (Erro_Lexico (pos, "caractere inesperado: " ^ String.make 1 c))

(* Produz tokens ate encontrar o fim da entrada. *)
let rec scan_from input pos =
  let (tok, next_pos) = next_token input pos in
  match tok with
  | EOF -> [EOF]
  | _ -> tok :: scan_from input next_pos

let scan (input : string) : token list = scan_from input 0

(* Parser descendente recursivo, seguindo o template. *)
let syntax_error expected tokens =
  let found =
    match tokens with
    | tok :: _ -> string_of_token tok
    | [] -> "lista de tokens vazia"
  in
  raise (Erro_Sintatico ("esperado " ^ expected ^ "; encontrado " ^ found))

(* Consome o token esperado ou informa erro. *)
let expect token tokens =
  match tokens with
  | tok :: rest when tok = token -> rest
  | _ -> syntax_error (string_of_token token) tokens

(* FOLLOW indica quando uma continuacao pode terminar sem consumir tokens. *)
let is_follow_El tok =
  match tok with
  | EOF | THEN | ELSE | RBRACE | IN | DO | RPAR -> true
  | _ -> false

let is_follow_Easgl tok = is_follow_El tok || tok = SEMI
let is_follow_Eorl tok = is_follow_Easgl tok || tok = ASG
let is_follow_Eandl tok = is_follow_Eorl tok || tok = OR
let is_follow_Ecmpl tok = is_follow_Eandl tok || tok = AND

let is_follow_Eaddl tok =
  is_follow_Ecmpl tok ||
  tok = EQ || tok = LT || tok = LE || tok = GT || tok = GE

let is_follow_Emull tok =
  is_follow_Eaddl tok || tok = SUM || tok = SUB

(* T: int, bool, unit ou ref T. *)
let rec parse_T (tokens : token list) : tp * token list =
  match tokens with
  | INT :: rest -> (TInt, rest)
  | BOOL :: rest -> (TBool, rest)
  | UNIT :: rest -> (TUnit, rest)
  | REF :: rest ->
      let (ty, rest') = parse_T rest in
      (TRef ty, rest')
  | _ -> syntax_error "int, bool, unit ou ref" tokens

(* E -> Ec El. Cada parser devolve a AST e os tokens restantes. *)
let rec parse_E (tokens : token list) : ast * token list =
  let (e1, rest) = parse_Ec tokens in
  parse_El e1 rest

(* Sequencia a esquerda; lhs acumula a expressao ja lida. *)
and parse_El lhs tokens =
  match tokens with
  | SEMI :: rest ->
      let (e2, rest') = parse_Ec rest in
      parse_El (Seq (lhs, e2)) rest'
  | tok :: _ when is_follow_El tok -> (lhs, tokens)
  | _ -> syntax_error "sequencia ou fim de expressao" tokens

(* Construcoes de controle: if, let e while. *)
and parse_Ec tokens =
  match tokens with
  | IF :: rest ->
      let (cond, rest1) = parse_E rest in
      let rest2 = expect THEN rest1 in
      let (yes_branch, rest3) = parse_E rest2 in
      let rest4 = expect ELSE rest3 in
      let (no_branch, rest5) = parse_block rest4 in
      (If (cond, yes_branch, no_branch), rest5)
  | LET :: ID name :: COLON :: rest ->
      let (ty, rest1) = parse_T rest in
      let rest2 = expect EQ rest1 in
      let (initial, rest3) = parse_E rest2 in
      let rest4 = expect IN rest3 in
      let (body, rest5) = parse_block rest4 in
      (Let (name, ty, initial, body), rest5)
  | LET :: _ -> syntax_error "let identificador : tipo = expressao in { corpo }" tokens
  | WHILE :: rest ->
      let (cond, rest1) = parse_E rest in
      let rest2 = expect DO rest1 in
      let (body, rest3) = parse_block rest2 in
      (Whi (cond, body), rest3)
  | _ -> parse_Easg tokens

(* Corpo delimitado por chaves. *)
and parse_block tokens =
  let rest = expect LBRACE tokens in
  let (body, rest') = parse_E rest in
  (body, expect RBRACE rest')

(* Atribuicao: primeiro reconhece o lado esquerdo. *)
and parse_Easg tokens =
  let (lhs, rest) = parse_Eor tokens in
  parse_Easgl lhs rest

(* := agrupa a direita e exige um identificador como destino. *)
and parse_Easgl lhs tokens =
  match tokens with
  | ASG :: rest ->
      (match lhs with
       | Id name ->
           let (rhs, rest') = parse_Easg rest in
           (Asg (name, rhs), rest')
       | _ -> raise (Erro_Sintatico "lado esquerdo de := deve ser um identificador"))
  | tok :: _ when is_follow_Easgl tok -> (lhs, tokens)
  | _ -> syntax_error ":= ou fim de atribuicao" tokens

(* OU booleano: usa a camada de AND para seus operandos. *)
and parse_Eor tokens =
  let (lhs, rest) = parse_Eand tokens in
  parse_Eorl lhs rest

(* Continua uma cadeia de ||, acumulando a esquerda. *)
and parse_Eorl lhs tokens =
  match tokens with
  | OR :: rest ->
      let (rhs, rest') = parse_Eand rest in
      parse_Eorl (Binop (Or, lhs, rhs)) rest'
  | tok :: _ when is_follow_Eorl tok -> (lhs, tokens)
  | _ -> syntax_error "|| ou fim de expressao booleana" tokens

(* E booleano: seus operandos passam pela camada de comparacoes. *)
and parse_Eand tokens =
  let (lhs, rest) = parse_Ecmp tokens in
  parse_Eandl lhs rest

(* Continua uma cadeia de &&. *)
and parse_Eandl lhs tokens =
  match tokens with
  | AND :: rest ->
      let (rhs, rest') = parse_Ecmp rest in
      parse_Eandl (Binop (And, lhs, rhs)) rest'
  | tok :: _ when is_follow_Eandl tok -> (lhs, tokens)
  | _ -> syntax_error "&& ou fim de expressao booleana" tokens

(* Comparacoes tem precedencia menor que soma e subtracao. *)
and parse_Ecmp tokens =
  let (lhs, rest) = parse_Eadd tokens in
  parse_Ecmpl lhs rest

(* Reconhece =, <, <=, > e >=. *)
and parse_Ecmpl lhs tokens =
  match tokens with
  | ((EQ | LT | LE | GT | GE) as tok) :: rest ->
      let op =
        match tok with
        | EQ -> Eq | LT -> Lt | LE -> Le | GT -> Gt | GE -> Ge
        | _ -> syntax_error "comparacao" tokens
      in
      let (rhs, rest') = parse_Eadd rest in
      parse_Ecmpl (Binop (op, lhs, rhs)) rest'
  | tok :: _ when is_follow_Ecmpl tok -> (lhs, tokens)
  | _ -> syntax_error "comparacao ou fim de expressao" tokens

(* Soma e subtracao usam a camada de multiplicacao. *)
and parse_Eadd tokens =
  let (lhs, rest) = parse_Emul tokens in
  parse_Eaddl lhs rest

(* + e - agrupam a esquerda. *)
and parse_Eaddl lhs tokens =
  match tokens with
  | ((SUM | SUB) as tok) :: rest ->
      let op = if tok = SUM then Sum else Sub in
      let (rhs, rest') = parse_Emul rest in
      parse_Eaddl (Binop (op, lhs, rhs)) rest'
  | tok :: _ when is_follow_Eaddl tok -> (lhs, tokens)
  | _ -> syntax_error "+, - ou fim de expressao" tokens

(* Multiplicacao e divisao usam a camada de unarios. *)
and parse_Emul tokens =
  let (lhs, rest) = parse_Eun tokens in
  parse_Emull lhs rest

(* * e / agrupam a esquerda. *)
and parse_Emull lhs tokens =
  match tokens with
  | ((MUL | DIV) as tok) :: rest ->
      let op = if tok = MUL then Mul else Div in
      let (rhs, rest') = parse_Eun rest in
      parse_Emull (Binop (op, lhs, rhs)) rest'
  | tok :: _ when is_follow_Emull tok -> (lhs, tokens)
  | _ -> syntax_error "*, / ou fim de expressao" tokens

(* Operadores unarios: not, ! e new. *)
and parse_Eun tokens =
  match tokens with
  | NOT :: rest ->
      let (e, rest') = parse_Eun rest in
      (Not e, rest')
  | DEREF :: rest ->
      let (e, rest') = parse_Eun rest in
      (Deref e, rest')
  | NEW :: rest ->
      let (e, rest') = parse_Eun rest in
      (New e, rest')
  | _ -> parse_Eatm tokens

(* Literais, nomes, unit e expressoes entre parenteses. *)
and parse_Eatm tokens =
  match tokens with
  | NUM n :: rest -> (Num n, rest)
  | ID name :: rest -> (Id name, rest)
  | TRUE :: rest -> (Bool true, rest)
  | FALSE :: rest -> (Bool false, rest)
  | LRPAR :: rest -> (Unit, rest)
  | LPAR :: rest ->
      let (e, rest') = parse_E rest in
      (e, expect RPAR rest')
  | _ -> syntax_error "numero, identificador, booleano, () ou (expressao)" tokens

(* A entrada so e aceita quando nao sobram tokens alem de EOF. *)
let parse (tokens : token list) : ast =
  let (tree, rest) = parse_E tokens in
  match rest with
  | [EOF] -> tree
  | _ -> syntax_error "fim da entrada" rest

(* Conecta scanner e parser. *)
let parse_string (input : string) : ast = parse (scan input)

(* Tipagem: nomes -> tipos. *)
let rec lookup_type name gamma =
  match gamma with
  | [] -> raise (Erro_Tipo ("variavel nao declarada: " ^ name))
  | (x, ty) :: rest -> if x = name then ty else lookup_type name rest

(* Compara tipos e identifica a incompatibilidade. *)
let require_type context expected found =
  if expected <> found then
    raise (Erro_Tipo
      (context ^ ": esperado " ^ string_of_tp expected ^
       "; encontrado " ^ string_of_tp found))

(* Percorre a AST aplicando as regras de tipos; gamma associa nomes a tipos. *)
let rec typeinfer (gamma : (string * tp) list) (expr : ast) : tp =
  match expr with
  | Num _ -> TInt
  | Bool _ -> TBool
  | Unit -> TUnit
  | Id name -> lookup_type name gamma
  | Not e ->
      require_type "not" TBool (typeinfer gamma e);
      TBool
  | Binop (op, e1, e2) ->
      let t1 = typeinfer gamma e1 in
      let t2 = typeinfer gamma e2 in
      (match op with
       | Or | And ->
           require_type "operando esquerdo booleano" TBool t1;
           require_type "operando direito booleano" TBool t2;
           TBool
       | Sum | Sub | Mul | Div ->
           require_type "operando esquerdo aritmetico" TInt t1;
           require_type "operando direito aritmetico" TInt t2;
           TInt
       | Eq | Lt | Le | Gt | Ge ->
           require_type "operando esquerdo da comparacao" TInt t1;
           require_type "operando direito da comparacao" TInt t2;
           TBool)
  | Let (name, ty, initial, body) ->
      (* O nome novo so entra no ambiente do corpo. *)
      require_type ("declaracao de " ^ name) ty (typeinfer gamma initial);
      typeinfer ((name, ty) :: gamma) body
  | If (cond, yes_branch, no_branch) ->
      require_type "condicao do if" TBool (typeinfer gamma cond);
      let ty = typeinfer gamma yes_branch in
      require_type "ramos do if" ty (typeinfer gamma no_branch);
      ty
  | New e -> TRef (typeinfer gamma e)
  | Deref e ->
      (match typeinfer gamma e with
       | TRef ty -> ty
       | ty -> raise (Erro_Tipo ("!: esperado ref; encontrado " ^ string_of_tp ty)))
  | Asg (name, e) ->
      (* O destino deve ser ref T e o novo conteudo deve ser T. *)
      (match lookup_type name gamma with
       | TRef ty ->
           require_type ("atribuicao a " ^ name) ty (typeinfer gamma e);
           TUnit
       | ty -> raise (Erro_Tipo
           (name ^ ": esperado ref; encontrado " ^ string_of_tp ty)))
  | Seq (e1, e2) ->
      require_type "primeira expressao da sequencia" TUnit (typeinfer gamma e1);
      typeinfer gamma e2
  | Whi (cond, body) ->
      require_type "condicao do while" TBool (typeinfer gamma cond);
      require_type "corpo do while" TUnit (typeinfer gamma body);
      TUnit
  | Loc _ -> raise (Erro_Tipo "localizacao interna nao pertence ao programa de entrada")

(* Ambiente de valores: nome -> valor (Num, Bool, Unit ou Loc). *)
type env = (string * ast) list

(* Memoria: endereco -> valor armazenado na celula. *)
type store = (int * ast) list

(* A primeira ligacao encontrada resolve o sombreamento de nomes. *)
let rec lookup_value name (rho : env) =
  match rho with
  | [] -> raise (Erro_Execucao ("variavel nao declarada: " ^ name))
  | (x, value) :: rest -> if x = name then value else lookup_value name rest

(* Le uma celula existente. *)
let rec load loc (memory : store) =
  match memory with
  | [] -> raise (Erro_Execucao ("localizacao inexistente: " ^ string_of_int loc))
  | (address, value) :: rest -> if address = loc then value else load loc rest

(* Substitui o conteudo da celula, mantendo seu endereco. *)
let rec update loc value (memory : store) =
  match memory with
  | [] -> raise (Erro_Execucao ("localizacao inexistente: " ^ string_of_int loc))
  | (address, old_value) :: rest ->
      if address = loc then (address, value) :: rest
      else (address, old_value) :: update loc value rest

(* Aplica o operador a valores ja calculados. *)
let apply_bop op v1 v2 =
  match (op, v1, v2) with
  | Sum, Num a, Num b -> Num (a + b)
  | Sub, Num a, Num b -> Num (a - b)
  | Mul, Num a, Num b -> Num (a * b)
  | Div, Num _, Num 0 -> raise (Erro_Execucao "divisao por zero")
  | Div, Num a, Num b -> Num (a / b)
  | Eq, Num a, Num b -> Bool (a = b)
  | Lt, Num a, Num b -> Bool (a < b)
  | Le, Num a, Num b -> Bool (a <= b)
  | Gt, Num a, Num b -> Bool (a > b)
  | Ge, Num a, Num b -> Bool (a >= b)
  | And, Bool a, Bool b -> Bool (a && b)
  | Or, Bool a, Bool b -> Bool (a || b)
  | _ -> raise (Erro_Execucao "operandos invalidos na operacao binaria")

(* Big-step: devolve valor final e memoria atualizada. *)
let rec eval (rho : env) (memory : store) (expr : ast) : ast * store =
  match expr with
  | Num _ | Bool _ | Unit -> (expr, memory)
  | Loc loc ->
      let _ = load loc memory in
      (expr, memory)
  | Id name -> (lookup_value name rho, memory)
  | Not e ->
      let (value, memory1) = eval rho memory e in
      (match value with
       | Bool b -> (Bool (not b), memory1)
       | _ -> raise (Erro_Execucao "not recebeu um valor nao booleano"))
  | Binop (op, e1, e2) ->
      (* A direita recebe os efeitos da esquerda, inclusive em && e ||. *)
      let (v1, memory1) = eval rho memory e1 in
      let (v2, memory2) = eval rho memory1 e2 in
      (apply_bop op v1 v2, memory2)
  | Let (name, _, initial, body) ->
      (* A inicializacao usa o ambiente anterior; a ligacao vale no corpo. *)
      let (value, memory1) = eval rho memory initial in
      eval ((name, value) :: rho) memory1 body
  | If (cond, yes_branch, no_branch) ->
      (* Somente o ramo escolhido e executado. *)
      let (value, memory1) = eval rho memory cond in
      (match value with
       | Bool true -> eval rho memory1 yes_branch
       | Bool false -> eval rho memory1 no_branch
       | _ -> raise (Erro_Execucao "condicao do if nao booleana"))
  | New e ->
      let (value, memory1) = eval rho memory e in
      (* Sem remocao de celulas, o tamanho fornece um endereco novo. *)
      let loc = List.length memory1 in
      (Loc loc, (loc, value) :: memory1)
  | Deref e ->
      (* Obtem o endereco e consulta a memoria resultante. *)
      let (value, memory1) = eval rho memory e in
      (match value with
       | Loc loc -> (load loc memory1, memory1)
       | _ -> raise (Erro_Execucao "! recebeu um valor que nao e referencia"))
  | Asg (name, e) ->
      (* Atualiza a celula referenciada pelo nome e devolve (). *)
      (match lookup_value name rho with
       | Loc loc ->
           let (value, memory1) = eval rho memory e in
           (Unit, update loc value memory1)
       | _ -> raise (Erro_Execucao ("destino nao e referencia: " ^ name)))
  | Seq (e1, e2) ->
      (* Executa e1 antes de e2, repassando a memoria. *)
      let (value, memory1) = eval rho memory e1 in
      (match value with
       | Unit -> eval rho memory1 e2
       | _ -> raise (Erro_Execucao "primeira expressao da sequencia nao retornou ()"))
  | Whi (cond, body) ->
      (* Cada repeticao reavalia a condicao com a memoria atual. *)
      let (value, memory1) = eval rho memory cond in
      (match value with
       | Bool false -> (Unit, memory1)
       | Bool true ->
           let (body_value, memory2) = eval rho memory1 body in
           (match body_value with
            | Unit -> eval rho memory2 expr
            | _ -> raise (Erro_Execucao "corpo do while nao retornou ()"))
       | _ -> raise (Erro_Execucao "condicao do while nao booleana"))

(* Mostra somente valores finais. *)
let string_of_value value =
  match value with
  | Num n -> string_of_int n
  | Bool b -> string_of_bool b
  | Unit -> "()"
  | Loc loc -> "loc(" ^ string_of_int loc ^ ")"
  | _ -> raise (Erro_Execucao "expressao nao e um valor final")

(* Exibe as celulas na ordem em que foram criadas. *)
let string_of_store memory =
  let cells = List.map
    (fun (loc, value) -> string_of_int loc ^ " -> " ^ string_of_value value)
    (List.rev memory)
  in
  "[" ^ String.concat "; " cells ^ "]"

(* Analisa, verifica os tipos e executa com ambientes e memoria vazios. *)
let run (input : string) : tp * ast * store =
  let tree = parse_string input in
  let ty = typeinfer [] tree in
  let (value, memory) = eval [] [] tree in
  (ty, value, memory)
