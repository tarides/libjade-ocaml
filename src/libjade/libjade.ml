(* The six parameter sets and their views, built here so that the cores (Kem,
   Dsa), the adapters (View_common, Fips_view, Native_view), the externals
   (Raw<n>, Raw_dsa<n>) and the CPU check stay private to this library
   (private_modules in dune). The views' types are in fips.ml and native.ml. *)

module Ml_kem = Ml_kem
module Ml_dsa = Ml_dsa

module type RNG = View_common.RNG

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

module Fips = struct
  include Fips

  module Make (R : RNG) = struct
    module Mlkem512 = Fips_view.Kem (R) (Types.Mlkem512)
    module Mlkem768 = Fips_view.Kem (R) (Types.Mlkem768)
    module Mlkem1024 = Fips_view.Kem (R) (Types.Mlkem1024)
    module Mldsa44 = Fips_view.Dsa (R) (Types.Mldsa44)
    module Mldsa65 = Fips_view.Dsa (R) (Types.Mldsa65)
    module Mldsa87 = Fips_view.Dsa (R) (Types.Mldsa87)
  end
end

module Native = struct
  include Native

  module Make (R : RNG) = struct
    module Mlkem512 = Native_view.Kem (R) (Types.Mlkem512)
    module Mlkem768 = Native_view.Kem (R) (Types.Mlkem768)
    module Mlkem1024 = Native_view.Kem (R) (Types.Mlkem1024)
    module Mldsa44 = Native_view.Dsa (R) (Types.Mldsa44)
    module Mldsa65 = Native_view.Dsa (R) (Types.Mldsa65)
    module Mldsa87 = Native_view.Dsa (R) (Types.Mldsa87)
  end
end

module For_testing = struct
  module Fips = struct
    module Mlkem512 = Fips_view.Kem_deterministic (Types.Mlkem512)
    module Mlkem768 = Fips_view.Kem_deterministic (Types.Mlkem768)
    module Mlkem1024 = Fips_view.Kem_deterministic (Types.Mlkem1024)
    module Mldsa44 = Fips_view.Dsa_deterministic (Types.Mldsa44)
    module Mldsa65 = Fips_view.Dsa_deterministic (Types.Mldsa65)
    module Mldsa87 = Fips_view.Dsa_deterministic (Types.Mldsa87)
  end

  module Native = struct
    module Mlkem512 = Native_view.Kem_deterministic (Types.Mlkem512)
    module Mlkem768 = Native_view.Kem_deterministic (Types.Mlkem768)
    module Mlkem1024 = Native_view.Kem_deterministic (Types.Mlkem1024)
    module Mldsa44 = Native_view.Dsa_deterministic (Types.Mldsa44)
    module Mldsa65 = Native_view.Dsa_deterministic (Types.Mldsa65)
    module Mldsa87 = Native_view.Dsa_deterministic (Types.Mldsa87)
  end
end
