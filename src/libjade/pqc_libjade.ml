module Ml_kem = Pqc_libjade_internal.Ml_kem
module Mlkem512 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw512)
module Mlkem768 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw768)
module Mlkem1024 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw1024)
