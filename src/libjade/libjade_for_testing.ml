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
module Fips : Libjade.Fips.DETERMINISTIC = Libjade.For_testing.Fips

(** Under the names of the native C implementations (libjade, mlkem-native,
    mldsa-native): [keypair_derand], [enc_derand], [dec]; [keypair_internal],
    [signature], [verify]. *)
module Native : Libjade.Native.DETERMINISTIC = Libjade.For_testing.Native
