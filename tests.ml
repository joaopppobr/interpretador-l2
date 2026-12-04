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

  (* Sintaxe, operacoes e escopo. *)
  check "parser: multiplicacao antes da soma" (fun () ->
    assert_equal (Binop (Sum, Num 2, Binop (Mul, Num 3, Num 4)))
      (parse_string "2 + 3 * 4"));
  check_run "aritmetica e parenteses"
    "(2 + 3) * 4 - 7 / 2" TInt (Num 17) [];
  check_run "operacoes booleanas"
    "not false && 2 < 3 || false" TBool (Bool true) [];
  check_run "unit" "()" TUnit Unit [];
  check_run "escopo interno nao vaza"
    "let x : int = 1 in { (let x : int = 2 in { x }) + x }"
    TInt (Num 3) [];
  check_run "if nao executa ramo descartado"
    "if true then 2 else { 1 / 0 }" TInt (Num 2) [];
  check_run "if falso"
    "if false then 2 else { 3 }" TInt (Num 3) [];

  (* Referencias, memoria e repeticao. *)
  check_run "atribuicao retorna unit"
    "let x : ref int = new 0 in { x := 1 }" TUnit Unit [0, Num 1];
  check_run "referencias compartilham a mesma celula"
    "let x : ref int = new 10 in { let y : ref int = x in { y := 20; !x } }"
    TInt (Num 20) [0, Num 20];
  check_run "referencias aninhadas"
    "let r : ref ref int = new (new 5) in { !!r }"
    TInt (Num 5) [1, Loc 0; 0, Num 5];
  check_run "ordem esquerda para direita"
    "let x : ref int = new 0 in { (x := 1; !x) + (x := !x + 1; !x) }"
    TInt (Num 3) [0, Num 2];
  check_run "contador"
    "let x : ref int = new 0 in { while !x < 3 do { x := !x + 1 }; !x }"
    TInt (Num 3) [0, Num 3];
  check_run "while preserva efeito da ultima condicao"
    "let x : ref int = new 0 in { while (x := !x + 1; !x < 3) do { () }; !x }"
    TInt (Num 3) [0, Num 3];

  (* Erros lexicos, sintaticos, de tipos e de execucao. *)
  check_error "scanner: caractere invalido" "lexico"
    (fun () -> ignore (scan "1 + @"));
  check_error "parser: destino da atribuicao deve ser identificador" "sintatico"
    (fun () -> ignore (parse_string "1 := 2"));
  check_error "tipagem: operandos incompativeis" "tipos"
    (fun () -> ignore (run "1 + true"));
  check_error "tipagem: anotacao do let" "tipos"
    (fun () -> ignore (run "let x : bool = 1 in { x }"));
  check_error "tipagem: conteudo da referencia" "tipos"
    (fun () -> ignore (run "let x : ref int = new 1 in { x := false }"));
  check_error "tipagem: corpo do while deve ser unit" "tipos"
    (fun () -> ignore (run "while false do { 1 }"));
  check_error "execucao: divisao por zero" "execucao"
    (fun () -> ignore (run "1 / 0"));

  Printf.printf "\n%d testes, %d falhas.\n" !total !failures;
  if !failures > 0 then exit 1
