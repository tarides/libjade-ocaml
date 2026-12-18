(* The six parameter sets and their views, built here so that the cores (Kem,
   Dsa), the adapters (Views), the externals (Raw<n>, Raw_dsa<n>) and the CPU
   check stay private to this library (private_modules in dune). *)

module Ml_kem = Ml_kem
module Ml_dsa = Ml_dsa

module type RNG = Views.RNG

(* The cores, named as libjade's C functions; the interface shows only their
   types, which the views share. *)
module Types = struct
  module Mlkem512 = Kem.Make (Raw512)
  module Mlkem768 = Kem.Make (Raw768)
  module Mlkem1024 = Kem.Make (Raw1024)
  module Mldsa44 = Dsa.Make (Raw_dsa44)
  module Mldsa65 = Dsa.Make (Raw_dsa65)
  module Mldsa87 = Dsa.Make (Raw_dsa87)
end

module Fips (R : RNG) = struct
  module Mlkem512 = Views.Kem_fips (R) (Types.Mlkem512)
  module Mlkem768 = Views.Kem_fips (R) (Types.Mlkem768)
  module Mlkem1024 = Views.Kem_fips (R) (Types.Mlkem1024)
  module Mldsa44 = Views.Dsa_fips (R) (Types.Mldsa44)
  module Mldsa65 = Views.Dsa_fips (R) (Types.Mldsa65)
  module Mldsa87 = Views.Dsa_fips (R) (Types.Mldsa87)
end

module Native (R : RNG) = struct
  module Mlkem512 = Views.Kem_native (R) (Types.Mlkem512)
  module Mlkem768 = Views.Kem_native (R) (Types.Mlkem768)
  module Mlkem1024 = Views.Kem_native (R) (Types.Mlkem1024)
  module Mldsa44 = Views.Dsa_native (R) (Types.Mldsa44)
  module Mldsa65 = Views.Dsa_native (R) (Types.Mldsa65)
  module Mldsa87 = Views.Dsa_native (R) (Types.Mldsa87)
end

module For_testing = struct
  module Fips = struct
    module Mlkem512 = Views.Kem_fips_internal (Types.Mlkem512)
    module Mlkem768 = Views.Kem_fips_internal (Types.Mlkem768)
    module Mlkem1024 = Views.Kem_fips_internal (Types.Mlkem1024)
    module Mldsa44 = Views.Dsa_fips_internal (Types.Mldsa44)
    module Mldsa65 = Views.Dsa_fips_internal (Types.Mldsa65)
    module Mldsa87 = Views.Dsa_fips_internal (Types.Mldsa87)
  end

  module Native = struct
    module Mlkem512 = Views.Kem_native_derand (Types.Mlkem512)
    module Mlkem768 = Views.Kem_native_derand (Types.Mlkem768)
    module Mlkem1024 = Views.Kem_native_derand (Types.Mlkem1024)
    module Mldsa44 = Views.Dsa_native_derand (Types.Mldsa44)
    module Mldsa65 = Views.Dsa_native_derand (Types.Mldsa65)
    module Mldsa87 = Views.Dsa_native_derand (Types.Mldsa87)
  end
end
