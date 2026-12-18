(** ML-KEM (FIPS 203): the error type that both views share (see
    {!Libjade.Fips} and {!Libjade.Native}). *)

(** What can go wrong, as a value: FIPS 203's ⊥ and its input checks. *)
type error =
  | Invalid_length of { what : string; expected : int; actual : int }
      (** An input of the wrong length: [what] names it. *)
  | Invalid_encoding of string
      (** An input of the right length that fails a FIPS 203 input check. *)
  | Rbg_failure
      (** The random bit generator of a view failed, or gave bytes of the wrong
          length: FIPS 203's ⊥ for a failure of random bit generation. *)

(** [pp_error] formats an error for humans. *)
let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what
  | Rbg_failure -> Format.pp_print_string ppf "random bit generation failed"
