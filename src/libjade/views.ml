(* The FIPS and native views (Ml_kem.Fips, Ml_kem.Native, Ml_dsa.Fips,
   Ml_dsa.Native) over the modules of Kem, Dsa, Derand and Dsa_derand: the
   same functions under each standard's names, with their arguments and
   results in its order. The main views share their types with the modules
   they adapt (Libjade's interface says so), so a key made through one view
   serves in another. *)

module type KEM = sig
  include Ml_kem.S

  val decapsulation_key_size : int
  val decapsulation_key_to_octets : decapsulation_key -> string
end

module Kem_fips (K : KEM) = struct
  include K

  let keygen = K.generate
  let encaps = K.encapsulate
  let decaps = K.decapsulate
end

module Kem_native (K : KEM) = struct
  let backend = K.backend
  let available = K.available

  type error = Ml_kem.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string

  let pp_error = K.pp_error

  type public_key = K.encapsulation_key
  type secret_key = K.decapsulation_key
  type ciphertext = K.ciphertext
  type shared_secret = K.shared_secret_key

  let seed_size = K.seed_size
  let public_key_size = K.encapsulation_key_size
  let secret_key_size = K.decapsulation_key_size
  let ciphertext_size = K.ciphertext_size
  let shared_secret_size = K.shared_secret_key_size
  let keypair = K.generate

  let enc ~random pk =
    let k, c = K.encapsulate ~random pk in
    (c, k)

  let dec ct sk = K.decapsulate sk ct
  let public_key_of_octets = K.encapsulation_key_of_octets
  let public_key_to_octets = K.encapsulation_key_to_octets
  let public_key_of_secret_key = K.encapsulation_key_of_decapsulation_key
  let secret_key_of_seed = K.decapsulation_key_of_seed
  let secret_key_to_seed = K.decapsulation_key_to_seed
  let secret_key_to_octets = K.decapsulation_key_to_octets
  let ciphertext_of_octets = K.ciphertext_of_octets
  let ciphertext_to_octets = K.ciphertext_to_octets
  let shared_secret_to_octets = K.shared_secret_key_to_octets
end

module Kem_fips_internal (D : Ml_kem.DERAND) = struct
  type keypair = Ml_kem.Fips.keypair = {
    encapsulation_key : string;
    decapsulation_key : string;
  }

  type encapsulation = Ml_kem.Fips.encapsulation = {
    shared_secret_key : string;
    ciphertext : string;
  }

  let encapsulation_key_size = D.encapsulation_key_size
  let decapsulation_key_size = D.expanded_decapsulation_key_size
  let ciphertext_size = D.ciphertext_size

  let keygen_internal ~d ~z =
    Result.map
      (fun { Ml_kem.encapsulation_key; expanded_decapsulation_key } ->
        { encapsulation_key; decapsulation_key = expanded_decapsulation_key })
      (D.keygen ~d ~z)

  let encaps_internal ~encapsulation_key ~m =
    Result.map
      (fun { Ml_kem.shared_secret_key; ciphertext } ->
        { shared_secret_key; ciphertext })
      (D.encapsulate ~encapsulation_key ~randomness:m)

  let decaps_internal ~decapsulation_key ~ciphertext =
    D.decapsulate ~expanded_decapsulation_key:decapsulation_key ~ciphertext

  let check_encapsulation_key = D.check_encapsulation_key
  let check_decapsulation_key = D.check_decapsulation_key
end

module Kem_native_derand (D : Ml_kem.DERAND) = struct
  type keypair = Ml_kem.Native.keypair = {
    public_key : string;
    secret_key : string;
  }

  type encapsulation = Ml_kem.Native.encapsulation = {
    ciphertext : string;
    shared_secret : string;
  }

  let public_key_size = D.encapsulation_key_size
  let secret_key_size = D.expanded_decapsulation_key_size
  let ciphertext_size = D.ciphertext_size

  (* coins is d || z, which D.keygen takes apart. *)
  let keypair_derand ~coins =
    let n = String.length coins in
    if n <> 64 then
      Error
        (Ml_kem.Invalid_length { what = "coins"; expected = 64; actual = n })
    else
      Result.map
        (fun { Ml_kem.encapsulation_key; expanded_decapsulation_key } ->
          {
            public_key = encapsulation_key;
            secret_key = expanded_decapsulation_key;
          })
        (D.keygen ~d:(String.sub coins 0 32) ~z:(String.sub coins 32 32))

  let enc_derand ~public_key ~coins =
    Result.map
      (fun { Ml_kem.shared_secret_key; ciphertext } ->
        { ciphertext; shared_secret = shared_secret_key })
      (D.encapsulate ~encapsulation_key:public_key ~randomness:coins)

  let dec ~ciphertext ~secret_key =
    D.decapsulate ~expanded_decapsulation_key:secret_key ~ciphertext

  let check_pk = D.check_encapsulation_key
  let check_sk = D.check_decapsulation_key
end

module Dsa_fips (S : Ml_dsa.S) = struct
  include S

  let keygen = S.generate
end

module Dsa_native (S : Ml_dsa.S) = struct
  let backend = S.backend
  let available = S.available

  type error = Ml_dsa.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed

  let pp_error = S.pp_error

  type public_key = S.public_key
  type secret_key = S.private_key
  type signature = S.signature

  let seed_size = S.seed_size
  let public_key_size = S.public_key_size
  let secret_key_size = S.private_key_size
  let signature_size = S.signature_size
  let keypair = S.generate
  let signature ?context ~random ~message sk =
    S.sign ?context ~random sk ~message

  let verify ?context sg ~message pk = S.verify ?context pk ~message sg
  let secret_key_of_seed = S.private_key_of_seed
  let secret_key_to_seed = S.private_key_to_seed
  let secret_key_to_octets = S.private_key_to_octets
  let public_key_of_secret_key = S.public_key_of_private_key
  let public_key_of_octets = S.public_key_of_octets
  let public_key_to_octets = S.public_key_to_octets
  let signature_of_octets = S.signature_of_octets
  let signature_to_octets = S.signature_to_octets
end

module Dsa_fips_internal (D : Ml_dsa.DERAND) = struct
  type keypair = Ml_dsa.Fips.keypair = {
    public_key : string;
    private_key : string;
  }

  let public_key_size = D.public_key_size
  let private_key_size = D.private_key_size
  let signature_size = D.signature_size

  let keygen_internal ~xi =
    Result.map
      (fun { Ml_dsa.public_key; expanded_private_key } ->
        { public_key; private_key = expanded_private_key })
      (D.keygen ~xi)

  let sign ~private_key ~message ~context ~rnd =
    D.sign ~expanded_private_key:private_key ~context ~message ~randomness:rnd

  let verify ~public_key ~message ~signature ~context =
    D.verify ~public_key ~context ~message ~signature
end

module Dsa_native_derand (D : Ml_dsa.DERAND) = struct
  type keypair = Ml_dsa.Native.keypair = {
    public_key : string;
    secret_key : string;
  }

  let public_key_size = D.public_key_size
  let secret_key_size = D.private_key_size
  let signature_size = D.signature_size

  let keypair_internal ~seed =
    Result.map
      (fun { Ml_dsa.public_key; expanded_private_key } ->
        { public_key; secret_key = expanded_private_key })
      (D.keygen ~xi:seed)

  let signature ~message ~context ~rnd ~secret_key =
    D.sign ~expanded_private_key:secret_key ~context ~message ~randomness:rnd

  let verify ~signature ~message ~context ~public_key =
    D.verify ~public_key ~context ~message ~signature
end
