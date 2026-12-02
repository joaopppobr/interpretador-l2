open L2

(* Le o arquivo inteiro e fecha o canal mesmo se a leitura falhar. *)
let read_file filename =
  let channel = open_in_bin filename in
  try
    let text = really_input_string channel (in_channel_length channel) in
    close_in channel;
    text
  with exn ->
    close_in_noerr channel;
    raise exn

(* Argumentos aceitos pela linha de comando. *)
let usage code =
  let message = "Uso: l2 [--memoria] arquivo.l2\nAjuda: l2 --help" in
  if code = 0 then print_endline message else prerr_endline message;
  exit code

let is_filename name = String.length name > 0 && name.[0] <> '-'

let () =
  Printexc.record_backtrace true;
  (* --memoria acrescenta o estado final das celulas a saida. *)
  let (show_memory, filename) =
    match Array.to_list Sys.argv with
    | [_; "--help"] | [_; "-h"] -> usage 0
    | [_; filename] when is_filename filename -> (false, filename)
    | [_; "--memoria"; filename] when is_filename filename -> (true, filename)
    | _ -> usage 2
  in
  try
    (* run conecta analise, tipagem e avaliacao. *)
    let input = read_file filename in
    let (ty, value, memory) = run input in
    Printf.printf "Tipo: %s\nValor: %s\n" (string_of_tp ty) (string_of_value value);
    if show_memory then Printf.printf "Memoria: %s\n" (string_of_store memory)
  (* Erros conhecidos sao mostrados e encerram com codigo 1. *)
  with
  | Erro_Lexico (pos, message) ->
      Printf.eprintf "Erro lexico na posicao %d: %s\n" pos message;
      exit 1
  | Erro_Sintatico message ->
      Printf.eprintf "Erro sintatico: %s\n" message;
      exit 1
  | Erro_Tipo message ->
      Printf.eprintf "Erro de tipos: %s\n" message;
      exit 1
  | Erro_Execucao message ->
      Printf.eprintf "Erro de execucao: %s\n" message;
      exit 1
  | Sys_error message ->
      Printf.eprintf "Erro de arquivo: %s\n" message;
      exit 1
