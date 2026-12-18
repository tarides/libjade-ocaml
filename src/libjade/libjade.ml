(* The six parameter sets and their FIPS and native views, built here so
   that the functors (Kem, Dsa, Derand, Dsa_derand, Views), the externals
   (Raw<n>, Raw_dsa<n>) and the CPU check stay private to this library
   (private_modules in dune). *)

module Ml_kem = Ml_kem
module Ml_dsa = Ml_dsa

module type RNG = Views.RNG
module Mlkem512 = Kem.Make (Raw512)
module Mlkem768 = Kem.Make (Raw768)
module Mlkem1024 = Kem.Make (Raw1024)
module Mldsa44 = Dsa.Make (Raw_dsa44)
module Mldsa65 = Dsa.Make (Raw_dsa65)
module Mldsa87 = Dsa.Make (Raw_dsa87)

module Fips (R : RNG) = struct
  module Mlkem512 = Views.Kem_fips (R) (Mlkem512)
  module Mlkem768 = Views.Kem_fips (R) (Mlkem768)
  module Mlkem1024 = Views.Kem_fips (R) (Mlkem1024)
  module Mldsa44 = Views.Dsa_fips (R) (Mldsa44)
  module Mldsa65 = Views.Dsa_fips (R) (Mldsa65)
  module Mldsa87 = Views.Dsa_fips (R) (Mldsa87)
end

module Native (R : RNG) = struct
  module Mlkem512 = Views.Kem_native (R) (Mlkem512)
  module Mlkem768 = Views.Kem_native (R) (Mlkem768)
  module Mlkem1024 = Views.Kem_native (R) (Mlkem1024)
  module Mldsa44 = Views.Dsa_native (R) (Mldsa44)
  module Mldsa65 = Views.Dsa_native (R) (Mldsa65)
  module Mldsa87 = Views.Dsa_native (R) (Mldsa87)
end

module For_testing = struct
  module Mlkem512 = Derand.Make (Raw512)
  module Mlkem768 = Derand.Make (Raw768)
  module Mlkem1024 = Derand.Make (Raw1024)
  module Mldsa44 = Dsa_derand.Make (Raw_dsa44)
  module Mldsa65 = Dsa_derand.Make (Raw_dsa65)
  module Mldsa87 = Dsa_derand.Make (Raw_dsa87)

  module Fips = struct
    module Mlkem512 = Views.Kem_fips_internal (Mlkem512)
    module Mlkem768 = Views.Kem_fips_internal (Mlkem768)
    module Mlkem1024 = Views.Kem_fips_internal (Mlkem1024)
    module Mldsa44 = Views.Dsa_fips_internal (Mldsa44)
    module Mldsa65 = Views.Dsa_fips_internal (Mldsa65)
    module Mldsa87 = Views.Dsa_fips_internal (Mldsa87)
  end

  module Native = struct
    module Mlkem512 = Views.Kem_native_derand (Mlkem512)
    module Mlkem768 = Views.Kem_native_derand (Mlkem768)
    module Mlkem1024 = Views.Kem_native_derand (Mlkem1024)
    module Mldsa44 = Views.Dsa_native_derand (Mldsa44)
    module Mldsa65 = Views.Dsa_native_derand (Mldsa65)
    module Mldsa87 = Views.Dsa_native_derand (Mldsa87)
  end
end
