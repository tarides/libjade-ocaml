(* The six parameter sets, built here so that the functors (Kem, Dsa,
   Derand, Dsa_derand), the externals (Raw<n>, Raw_dsa<n>) and the CPU check
   stay private to this library (private_modules in dune). *)

module Ml_kem = Ml_kem
module Ml_dsa = Ml_dsa
module Mlkem512 = Kem.Make (Raw512)
module Mlkem768 = Kem.Make (Raw768)
module Mlkem1024 = Kem.Make (Raw1024)
module Mldsa44 = Dsa.Make (Raw_dsa44)
module Mldsa65 = Dsa.Make (Raw_dsa65)
module Mldsa87 = Dsa.Make (Raw_dsa87)

module For_testing = struct
  module Mlkem512 = Derand.Make (Raw512)
  module Mlkem768 = Derand.Make (Raw768)
  module Mlkem1024 = Derand.Make (Raw1024)
  module Mldsa44 = Dsa_derand.Make (Raw_dsa44)
  module Mldsa65 = Dsa_derand.Make (Raw_dsa65)
  module Mldsa87 = Dsa_derand.Make (Raw_dsa87)
end
