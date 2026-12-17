external available : unit -> bool = "pqc_libjade_available" [@@noalloc]

(* Computed once, when the program starts: a Lazy.t forced from two domains
   at once could raise. *)
let ok = available ()

let guard backend =
  if not ok then
    invalid_arg
      (backend
     ^ ": this CPU or operating system lacks AVX2, BMI1, BMI2 or POPCNT")
