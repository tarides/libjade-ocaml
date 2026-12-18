(** Deterministic and expanded-key entry points of the [libjade] package, of
    type {!Libjade.Ml_kem.DERAND} for ML-KEM and {!Libjade.Ml_dsa.DERAND} for
    ML-DSA, for known-answer tests only. Protocols use {!Libjade}
    instead.

    Where {!Libjade.Mlkem768.available} is [false], every function here
    raises [Invalid_argument], unless a length check fails first. *)

module Mlkem512 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem512

module Mlkem768 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem768

module Mlkem1024 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem1024

module Mldsa44 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa44

module Mldsa65 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa65

module Mldsa87 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa87

(** The same entry points under FIPS 203 and FIPS 204's names: the internal
    algorithms ([keygen_internal], [encaps_internal], [decaps_internal];
    [keygen_internal]) and signing with a given rnd. *)
module Fips = struct
  module Mlkem512 : Libjade.Ml_kem.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mlkem512

  module Mlkem768 : Libjade.Ml_kem.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mlkem768

  module Mlkem1024 : Libjade.Ml_kem.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mlkem1024

  module Mldsa44 : Libjade.Ml_dsa.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mldsa44

  module Mldsa65 : Libjade.Ml_dsa.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mldsa65

  module Mldsa87 : Libjade.Ml_dsa.Fips.INTERNAL =
    Libjade.For_testing.Fips.Mldsa87
end

(** The same entry points under the names of the native C implementations
    (libjade, mlkem-native, mldsa-native): [keypair_derand], [enc_derand],
    [dec]; [keypair_internal], [signature], [verify]. *)
module Native = struct
  module Mlkem512 : Libjade.Ml_kem.Native.DERAND =
    Libjade.For_testing.Native.Mlkem512

  module Mlkem768 : Libjade.Ml_kem.Native.DERAND =
    Libjade.For_testing.Native.Mlkem768

  module Mlkem1024 : Libjade.Ml_kem.Native.DERAND =
    Libjade.For_testing.Native.Mlkem1024

  module Mldsa44 : Libjade.Ml_dsa.Native.DERAND =
    Libjade.For_testing.Native.Mldsa44

  module Mldsa65 : Libjade.Ml_dsa.Native.DERAND =
    Libjade.For_testing.Native.Mldsa65

  module Mldsa87 : Libjade.Ml_dsa.Native.DERAND =
    Libjade.For_testing.Native.Mldsa87
end
