(** The deterministic entry points of the [libjade] package, which take
    their randomness as bytes, under FIPS 203 and FIPS 204's names ({!Fips})
    and under those of the native C implementations ({!Native}): for
    known-answer tests only, as FIPS asks. Protocols use {!Libjade}'s views
    instead.

    Where a view's [available ()] is [false], every function here raises
    [Invalid_argument], unless a length check fails first. *)

(** Under FIPS 203 and FIPS 204's names: the internal algorithms
    ([keygen_internal], [encaps_internal], [decaps_internal];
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

(** Under the names of the native C implementations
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
