# blood-ulid

Generate, parse and sort [ULIDs](https://github.com/ulid/spec) in Blood 0.0.30. The library uses the standard library only. Generation reads `std.sys.Clock` and `std.sys.Random`, so tests can provide deterministic layers. The codec is pure.

## Install

Add this dependency to your `package.blood`, run `blood pkg lock` and commit the lockfile. The package name is `ulid`.

```blood
Dep {
    name: "ulid"
    source: .Git {
        url: "https://github.com/hsyntax/blood-ulid.git"
        tag: "v0.1.0"
    }
    caps: [.Clock, .Random]
}
```

## Generate and parse

```blood
namespace demo;

pub fn main() fails { ulid.Error, std.sys.IoError } {
    provide { std.sys.Host } {
        let id = ulid.generate()?
        let text = id.encode()
        let parsed = ulid.parse(text)?
        std.sys.Stdio.write_out("$parsed was issued at ${parsed.timestamp_ms()} ms since epoch\n")?
    }
}
```

An `ulid.Id` holds 16 bytes. The first six encode Unix milliseconds and the remaining ten hold the suffix. Values implement `Copy`, `Eq`, `Ord`, `Hash` and `Show`. Interpolation and `encode()` produce the same 26 uppercase Crockford Base32 characters. Canonical text sorts in binary order under ASCII comparison.

| Operation | Behavior |
| --- | --- |
| `ulid.generate()` | Read the wall clock and draw ten fresh random bytes. |
| `ulid.generate_at(ms)` | Supply Unix milliseconds and draw a fresh suffix. |
| `ulid.from_parts(ms, suffix)` | Supply both the timestamp and exactly ten bytes. |
| `ulid.from_bytes(bytes)` and `id.to_bytes()` | Convert to and from 16 network-order bytes. |
| `ulid.parse(text)` | Accept either case. Reject whitespace, separators, I, L, O, U, and values larger than `7ZZZZZZZZZZZZZZZZZZZZZZZZZ`. |
| `id.timestamp_ms()` | Read the 48-bit timestamp as a `u64`. |

## Ordering within a millisecond

Use independent `generate()` calls when sorting by millisecond is sufficient. To order every successful call, keep one mutable [sequence](example/main.blood).

```blood
let sequence = ulid.Sequence.new()
let first = sequence.next()?
let second = sequence.next()?
```

A new millisecond draws fresh randomness. If the clock stays still or moves backward, the sequence holds its last timestamp and increments the suffix. `sequence.next_at(ms)` accepts an explicit time and uses the same rule. Ordering is local to one sequence. Separate processes, restarts and copies of a sequence have no shared ordering guarantee. ULIDs reveal time and successive suffixes can be predictable. Use separate secrets for authentication.

Errors leave sequence state unchanged. `Exhausted` means the suffix reached its maximum and the clock must advance. `InvalidTimestamp` covers pre-epoch clock readings and values above `ulid.MAX_TIMESTAMP_MS`. `RandomUnavailable` covers failed or incomplete random reads. Invalid input can return `InvalidLength`, `InvalidCharacter` or `Overflow`.

## Verify

```sh
blood pkg fetch
blood check
blood lint
blood test --dev src/
blood test --release src/
mkdir -p dist
blood build --release example.main -o dist/example
./dist/example
./test-install.sh
```

The [codec properties](src/id_tests.blood) compare against a bit-by-bit encoder and test ordering, mixed case, malformed text and binary round trips. The [generation tests](src/generate_tests.blood) exercise clock changes, carry propagation, exhaustion and random-source failures. The [bounded model](src/sequence_model_tests.blood) explores six calls over three timestamps from three initial states. It must also find a counterexample when a simulated implementation forgets its state on clock rollback. The model checks sequence behavior under these bounds and makes no claims about entropy quality or distributed uniqueness.
