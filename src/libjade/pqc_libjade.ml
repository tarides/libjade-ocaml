module Ml_kem = Pqc_libjade_internal.Ml_kem
module Mlkem512 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw512)
module Mlkem768 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw768)
module Mlkem1024 = Pqc_libjade_internal.Kem.Make (Pqc_libjade_internal.Raw1024)
module Ml_dsa = Pqc_libjade_internal.Ml_dsa
module Mldsa44 = Pqc_libjade_internal.Dsa.Make (Pqc_libjade_internal.Raw_dsa44)
module Mldsa65 = Pqc_libjade_internal.Dsa.Make (Pqc_libjade_internal.Raw_dsa65)
module Mldsa87 = Pqc_libjade_internal.Dsa.Make (Pqc_libjade_internal.Raw_dsa87)
