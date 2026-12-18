(* Reads the CSV of scripts/bench.sh (rep,scheme,backend,operation,
   median_cycles) on standard input and prints a Markdown table per scheme:
   for each operation and backend, the median over the passes of the
   per-pass medians, their range, the overhead of each OCaml binding over
   its C baseline, and the ratio to pqc-libjade. *)

(* Each OCaml binding and the C build of the same code. *)
let baselines =
  [
    ("pqc-libjade", "libjade-c");
    ("ocaml-mldsa-native", "mldsa-native-c");
    ("nox-crypto-pq", "libcrux-c");
  ]

let order =
  [
    "pqc-libjade";
    "libjade-c";
    "ocaml-mldsa-native";
    "mldsa-native-c";
    "nox-crypto-pq";
    "libcrux-c";
    "ocaml-pq";
  ]

let schemes =
  [
    "ML-KEM-512";
    "ML-KEM-768";
    "ML-KEM-1024";
    "ML-DSA-44";
    "ML-DSA-65";
    "ML-DSA-87";
  ]

let operations =
  [ "keypair"; "encaps"; "decaps"; "keygen"; "sign"; "verify" ]

let rank l x =
  let rec go i = function
    | [] -> i
    | y :: _ when y = x -> i
    | _ :: r -> go (i + 1) r
  in
  go 0 l

let median l =
  let a = Array.of_list (List.sort compare l) in
  let n = Array.length a in
  if n mod 2 = 1 then float a.(n / 2)
  else float (a.((n / 2) - 1) + a.(n / 2)) /. 2.

let read () =
  let tbl = Hashtbl.create 64 in
  (try
     while true do
       match String.split_on_char ',' (input_line stdin) with
       | [ "rep"; _; _; _; _ ] -> ()
       | [ _; scheme; backend; op; v ] -> (
           match int_of_string_opt v with
           | Some v ->
               let k = (scheme, backend, op) in
               Hashtbl.replace tbl k
                 (v :: Option.value ~default:[] (Hashtbl.find_opt tbl k))
           | None -> Printf.eprintf "ignored: %s,%s,%s,%s\n" scheme backend op v)
       | _ -> ()
     done
   with End_of_file -> ());
  tbl

let () =
  let tbl = read () in
  let keys = Hashtbl.fold (fun k _ acc -> k :: acc) tbl [] in
  let get k = Option.map median (Hashtbl.find_opt tbl k) in
  List.iter
    (fun scheme ->
      let rows = List.filter (fun (s, _, _) -> s = scheme) keys in
      if rows <> [] then begin
        Printf.printf "\n### %s\n\n" scheme;
        print_string
          "| operation | backend | median ticks | range over passes | OCaml \
           overhead over its C | / pqc-libjade |\n\
           | --- | --- | ---: | ---: | ---: | ---: |\n";
        let rows =
          List.sort
            (fun (_, b1, o1) (_, b2, o2) ->
              compare (rank operations o1, rank order b1, b1)
                (rank operations o2, rank order b2, b2))
            rows
        in
        List.iter
          (fun ((_, backend, op) as k) ->
            let vs = Hashtbl.find tbl k in
            let m = median vs in
            let lo = List.fold_left min max_int vs
            and hi = List.fold_left max min_int vs in
            let overhead =
              match List.assoc_opt backend baselines with
              | None -> ""
              | Some c -> (
                  match get (scheme, c, op) with
                  | None -> "no C run"
                  | Some c ->
                      Printf.sprintf "%+.0f (%+.1f %%)" (m -. c)
                        (100. *. (m -. c) /. c))
            in
            let ratio =
              match get (scheme, "pqc-libjade", op) with
              | Some r -> Printf.sprintf "%.2f" (m /. r)
              | None -> ""
            in
            Printf.printf "| %s | %s | %.0f | %d–%d (%d) | %s | %s |\n" op
              backend m lo hi (List.length vs) overhead ratio)
          rows
      end)
    schemes
