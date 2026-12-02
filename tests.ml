open L2

let total = ref 0
let failures = ref 0

(* Registra falhas e continua executando os demais casos. *)
let check name test =
  incr total;
  try
    test ();
    Printf.printf "OK    %s\n" name
  with exn ->
    incr failures;
    Printf.eprintf "FALHA %s: %s\n%s" name
      (Printexc.to_string exn) (Printexc.get_backtrace ())

let assert_equal expected found =
  if expected <> found then failwith "resultado diferente do esperado"

let error_kind exn =
  match exn with
  | Erro_Lexico _ -> "lexico"
  | Erro_Sintatico _ -> "sintatico"
  | Erro_Tipo _ -> "tipos"
  | Erro_Execucao _ -> "execucao"
  | _ -> "inesperado"

let check_error name expected action =
  check name (fun () ->
    let caught = try action (); None with exn -> Some exn in
    match caught with
    | Some exn when error_kind exn = expected -> ()
    | Some exn -> failwith
        ("esperado erro " ^ expected ^ "; recebido " ^ Printexc.to_string exn)
    | None -> failwith ("esperado erro " ^ expected ^ ", mas houve sucesso"))

let check_run name input expected_type expected_value expected_memory =
  check name (fun () ->
    let (ty, value, memory) = run input in
    if ty <> expected_type || value <> expected_value || memory <> expected_memory then
      failwith
        ("esperado " ^ string_of_tp expected_type ^ ", " ^
         string_of_value expected_value ^ ", " ^ string_of_store expected_memory ^
         "; recebido " ^ string_of_tp ty ^ ", " ^ string_of_value value ^
         ", " ^ string_of_store memory))

let () =
  Printexc.record_backtrace true;

  (* Scanner: tokens, espacos e caracteres invalidos. *)
  check "scanner: todos os simbolos" (fun () ->
    assert_equal
      [LPAR; RPAR; LRPAR; LBRACE; RBRACE; SEMI; COLON; ASG;
       EQ; LT; LE; GT; GE; SUM; SUB; MUL; DIV; DEREF; OR; AND; EOF]
      (scan "( ) () { } ; : := = < <= > >= + - * / ! || &&"));
  check "scanner: palavras-chave e identificador completo" (fun () ->
    assert_equal
      [TRUE; FALSE; NOT; IF; THEN; ELSE; LET; IN; WHILE; DO; NEW;
       INT; BOOL; UNIT; REF; ID "while1"; NUM 123; EOF]
      (scan "true false not if then else let in while do new int bool unit ref while1 123"));
  check "scanner: espacos e operadores adjacentes" (fun () ->
    assert_equal [ID "x"; ASG; DEREF; ID "x"; SUM; NUM 1; LE; NUM 2; EOF]
      (scan " \n\t x:=!x+1<=2\r\n"));
  List.iter (fun input ->
    check_error ("scanner: rejeita " ^ input) "lexico"
      (fun () -> ignore (scan input))) ["@"; "&"; "|"; "X"; "x_y"];
  check_error "scanner: inteiro fora do limite" "lexico"
    (fun () -> ignore (scan "999999999999999999999999999999999999999"));
  check "scanner: preserva posicao do erro" (fun () ->
    try
      ignore (scan "1 + @");
      failwith "caractere invalido foi aceito"
    with Erro_Lexico (pos, _) -> assert_equal 4 pos);

  (* Parser: formato da AST, precedencia e rejeicao de sintaxe invalida. *)
  check "parser: multiplicacao antes da soma" (fun () ->
    assert_equal (Binop (Sum, Num 2, Binop (Mul, Num 3, Num 4)))
      (parse_string "2 + 3 * 4"));
  check "parser: subtracao associativa a esquerda" (fun () ->
    assert_equal (Binop (Sub, Binop (Sub, Num 10, Num 3), Num 2))
      (parse_string "10 - 3 - 2"));
  check "parser: atribuicao associativa a direita" (fun () ->
    assert_equal (Asg ("x", Asg ("y", Num 1)))
      (parse_string "x := y := 1"));
  check "parser: identificador entre parenteses como destino" (fun () ->
    assert_equal (Asg ("x", Num 1)) (parse_string "(x) := 1"));
  check_error "parser: sequencia nao pode ser destino" "sintatico"
    (fun () -> ignore (parse_string "((); x) := 1"));
  check "parser: sequencia associativa a esquerda" (fun () ->
    assert_equal (Seq (Seq (Unit, Unit), Num 2)) (parse_string "(); (); 2"));
  check "parser: precedencia booleana" (fun () ->
    assert_equal (Binop (Or, Bool true, Binop (And, Bool false, Not (Bool true))))
      (parse_string "true || false && not true"));
  check "parser: comparacoes encadeadas" (fun () ->
    assert_equal (Binop (Lt, Binop (Lt, Num 1, Num 2), Num 3))
      (parse_string "1 < 2 < 3"));
  check "parser: tipos de referencia aninhados" (fun () ->
    assert_equal (TRef (TRef TInt), [EOF]) (parse_T [REF; REF; INT; EOF]));
  check "parser: if aninhado" (fun () ->
    assert_equal (If (Bool true, If (Bool false, Num 1, Num 2), Num 3))
      (parse_string "if true then if false then 1 else { 2 } else { 3 }"));
  List.iter (fun input ->
    check_error ("parser: rejeita " ^ input) "sintatico"
      (fun () -> ignore (parse_string input)))
    [""; "1 +"; "1 2"; "1;"; "(1 + 2"; "() )";
     "if true then 1 else 2"; "if true then { 1 } else { 2 }";
     "let x : int = 1 in { }"; "let x int = 1 in { x }";
     "while false do { ()"; "1 := 2"; "!x := 2";
     "new 0 := 2"; "-3"; "( )"];

  (* Expressoes sem referencias: valores, escopo e controle. *)
  List.iter (fun (name, input, value) -> check_run name input TInt (Num value) [])
    ["soma e multiplicacao", "2 + 3 * 4", 14;
     "parenteses", "(2 + 3) * 4", 20;
     "subtracao", "10 - 3 - 2", 5;
     "divisao associativa a esquerda", "20 / 2 / 2", 5;
     "divisao inteira", "7 / 2", 3;
     "resultado negativo", "0 - 3", -3;
     "divisao negativa", "(0 - 7) / 2", -3;
     "let", "let x : int = 2 in { x + 3 }", 5;
     "if verdadeiro", "if true then 2 else { 3 }", 2;
     "if falso", "if false then 2 else { 3 }", 3;
     "if nao executa ramo descartado", "if true then 2 else { 1 / 0 }", 2;
     "sequencia", "(); 2", 2;
     "sombreamento", "let x : int = 1 in { let x : int = 2 in { x } }", 2;
     "inicializacao usa ambiente externo",
       "let x : int = 2 in { let x : int = x + 1 in { x } }", 3;
     "escopo interno nao vaza",
       "let x : int = 1 in { (let x : int = 2 in { x }) + x }", 3];
  List.iter (fun (input, value) -> check_run ("booleano: " ^ input) input TBool (Bool value) [])
    ["not false", true; "not not true", true;
     "false || true && false", false; "true && true", true;
     "2 = 2", true; "2 = 3", false; "2 < 3", true;
     "2 <= 2", true; "3 > 2", true; "3 >= 3", true];
  check_run "unit" "()" TUnit Unit [];
  check_run "let de unit" "let x : unit = () in { x }" TUnit Unit [];
  check_run "let de booleano" "let x : bool = true in { not x }" TBool (Bool false) [];

  (* Tipagem: cada exigencia deve rejeitar operandos incompativeis. *)
  List.iter (fun input ->
    check_error ("tipagem: rejeita " ^ input) "tipos"
      (fun () -> ignore (run input)))
    ["1 + true"; "true - 1"; "not 1"; "1 && true"; "false || 1";
     "true = false"; "new 1 = new 1"; "true < false"; "1 < 2 < 3";
     "if 1 then 2 else { 3 }"; "if true then 2 else { false }";
     "let x : bool = 1 in { x }"; "let x : int = x in { x }";
     "x"; "!3"; "let x : int = 1 in { x := 2 }";
     "let x : ref int = new 1 in { x := false }";
     "let x : ref bool = new 1 in { !x }";
     "let x : ref ref int = new 1 in { x }";
     "1; 2"; "while 1 do { () }"; "while false do { 1 }";
     "new 1 + 2";
     "let x : ref int = new 0 in { let y : ref int = new 0 in { x := y := 1 } }";
     "if true then 1 else { true + 1 }";
     "let x : bool = 1 / 0 in { x }"];

  (* Referencias: conferir tanto o valor quanto a memoria final. *)
  check_run "alocacao" "new 5" (TRef TInt) (Loc 0) [0, Num 5];
  check_run "leitura" "!(new 5)" TInt (Num 5) [0, Num 5];
  check_run "leitura de booleano" "!(new true)" TBool (Bool true) [0, Bool true];
  check_run "referencia para unit" "!(new ())" TUnit Unit [0, Unit];
  check_run "atribuicao retorna unit"
    "let x : ref int = new 0 in { x := 1 }" TUnit Unit [0, Num 1];
  check_run "incremento"
    "let x : ref int = new 0 in { x := !x + 1; !x }" TInt (Num 1) [0, Num 1];
  check_run "atribuicao com destino entre parenteses"
    "let x : ref int = new 0 in { (x) := 2; !x }" TInt (Num 2) [0, Num 2];
  check_run "atribuicao em cadeia com referencias para unit"
    "let x : ref unit = new () in { let y : ref unit = new () in { x := y := (); !x } }"
    TUnit Unit [1, Unit; 0, Unit];
  check_run "atribuicao em cadeia aceita retorno unit no destino externo"
    "let x : ref unit = new () in { let y : ref int = new 0 in { x := y := 7; !y } }"
    TInt (Num 7) [1, Num 7; 0, Unit];
  check_run "alias preserva localizacao"
    "let x : ref int = new 10 in { let y : ref int = x in { y := 20; !x } }"
    TInt (Num 20) [0, Num 20];
  check_run "celulas distintas"
    "let x : ref int = new 0 in { let y : ref int = new 0 in { x := 7; !y } }"
    TInt (Num 0) [1, Num 0; 0, Num 7];
  check_run "referencias aninhadas"
    "let r : ref ref int = new (new 5) in { !!r }"
    TInt (Num 5) [1, Loc 0; 0, Num 5];
  check_run "atribuicao de referencia"
    "let x : ref int = new 1 in { let r : ref ref int = new x in { r := new 7; !!r } }"
    TInt (Num 7) [2, Num 7; 1, Loc 2; 0, Num 1];
  check_run "escrita por referencia aninhada"
    "let x : ref int = new 1 in { let r : ref ref int = new x in { let y : ref int = !r in { y := 8; !x } } }"
    TInt (Num 8) [1, Loc 0; 0, Num 8];
  check_run "sombreamento preserva referencias externas"
    "let x : ref int = new 1 in { let y : ref int = x in { (let x : ref int = new 2 in { y := !x }); !x } }"
    TInt (Num 2) [1, Num 2; 0, Num 2];
  check_run "trocar referencia preserva alias da celula antiga"
    "let x : ref int = new 1 in { let r : ref ref int = new x in { let old : ref int = !r in { r := new 2; old := 9; !!r + !x } } }"
    TInt (Num 11) [2, Num 2; 1, Loc 2; 0, Num 9];
  check_run "ordem esquerda para direita"
    "let x : ref int = new 0 in { (x := 1; !x) + (x := !x + 1; !x) }"
    TInt (Num 3) [0, Num 2];
  check_run "condicao do if preserva memoria"
    "let x : ref int = new 0 in { if (x := 4; false) then 1 else { !x } }"
    TInt (Num 4) [0, Num 4];
  check_run "if aloca so no ramo escolhido e preserva alocacao da condicao"
    "if (let r : ref bool = new false in { !r }) then new 1 else { new 2 }"
    (TRef TInt) (Loc 1) [1, Num 2; 0, Bool false];
  check_run "if pode inicializar uma referencia"
    "let x : ref int = if false then new 1 else { new 2 } in { x := 3; !x }"
    TInt (Num 3) [0, Num 3];
  check_run "while inicialmente falso"
    "let x : ref int = new 0 in { while false do { x := 1 }; !x }"
    TInt (Num 0) [0, Num 0];
  check_run "contador"
    "let x : ref int = new 0 in { while !x < 3 do { x := !x + 1 }; !x }"
    TInt (Num 3) [0, Num 3];
  check_run "while preserva efeito da ultima condicao"
    "let x : ref int = new 0 in { while (x := !x + 1; !x < 3) do { () }; !x }"
    TInt (Num 3) [0, Num 3];
  check_run "while preserva alocacoes de todas as condicoes"
    "let x : ref int = new 0 in { while (let t : ref int = new !x in { x := !x + 1; !t < 2 }) do { () }; !x }"
    TInt (Num 3) [3, Num 2; 2, Num 1; 1, Num 0; 0, Num 3];
  check_run "alocacao dentro do laço"
    "let x : ref int = new 0 in { while !x < 2 do { let y : ref int = new !x in { x := !x + 1 } }; !x }"
    TInt (Num 2) [2, Num 1; 1, Num 0; 0, Num 2];
  check_run "AND avalia o lado direito mesmo com false"
    "let x : ref int = new 0 in { let b : bool = false && (x := 1; true) in { !x } }"
    TInt (Num 1) [0, Num 1];
  check_run "OR avalia o lado direito mesmo com true"
    "let x : ref int = new 0 in { let b : bool = true || (x := 1; false) in { !x } }"
    TInt (Num 1) [0, Num 1];
  check_run "while longo usa chamada em cauda"
    "let x : ref int = new 0 in { while !x < 100000 do { x := !x + 1 }; !x }"
    TInt (Num 100000) [0, Num 100000];
  check "execucoes comecam com memoria vazia" (fun () ->
    ignore (run "new 1");
    assert_equal (TRef TInt, Loc 0, [0, Num 2]) (run "new 2"));

  (* Erros de execucao precisam aparecer, sem valores substitutos. *)
  List.iter (fun input ->
    check_error ("execucao: " ^ input) "execucao" (fun () -> ignore (run input)))
    ["1 / 0"; "false && (1 / 0 = 0)"; "true || (1 / 0 = 0)"];
  check_error "memoria: consulta inexistente" "execucao"
    (fun () -> ignore (load 3 []));
  check_error "memoria: escrita inexistente" "execucao"
    (fun () -> ignore (update 3 (Num 1) []));
  check_error "tipagem: localizacao interna" "tipos"
    (fun () -> ignore (typeinfer [] (Loc 0)));
  check_error "avaliador: localizacao inexistente" "execucao"
    (fun () -> ignore (eval [] [] (Deref (Loc 0))));
  check_error "avaliador: nao inventa valor para nome desconhecido" "execucao"
    (fun () -> ignore (eval [] [] (Id "x")));

  Printf.printf "\n%d testes, %d falhas.\n" !total !failures;
  if !failures > 0 then exit 1
