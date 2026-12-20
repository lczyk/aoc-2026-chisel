# How It Works

A computation model built on `chisel cut`.

**Core rule:** Ruby generates every candidate answer; Chisel's glob matcher selects the valid one. The Ruby driver never inspects operand values to decide what to keep.

See also the [Ubuntu Discourse write-up](https://discourse.ubuntu.com/t/all-i-want-for-christmas-is-a-slice-of-a-debian-package/93454) for a gentler, step-by-step introduction.

## Overview

State lives in a directory tree. Each `chisel cut` reads from one rootfs (`rootfs1/` or `rootfs2/`) and writes to the other, ping-ponging between the two.

- **Lane** -- one independent computation under `/<id>/...`. Every cut runs across all lanes in parallel (`/_/` is reserved for dummy directories).
- **Value** -- a 3-digit base-10 unsigned integer (`000`..`999`), stored as a directory name.
- **Leaf** -- an empty tag directory inside the scratch directory at the end of a lane, e.g. `xxx/t/`.
- **Slice** -- a Chisel YAML slice whose `contents` globs encode a truth table for one micro-op.
- **Driver (`lib.rb`)** -- thin Ruby plumbing that expands candidates, manages scratch/tags, runs cuts, and handles I/O.

## Anatomy of a Lane

Completed values are never popped or overwritten. The result under construction, scratch directory and tag directory can change.

```text
/l03/052/027/025/xxx/tt/
 |   |   |   |   |   '-- tag stack: one t/f char per nesting depth (active / paused)
 |   |   |   |   '------ carry row: 3 scratch slots, filled right to left (x = empty)
 |   |   |   '---------- result (52 - 27 = 25)
 |   |   '-------------- second operand
 |   '------------------ first operand
 '---------------------- lane ID
```

Globs choose which values an op reads:

- `lt` compares the last two values.
- `lt-ends` / `equal-ends` compare the first and last values (with `/**/` in between).
- `copy4` copies the 4th value from the end onto the top of the stack.

## Arithmetic and Byte Ops

### 3-column decimal ops (`add`, `sub`, `lt`)

Binary ops avoid a million-glob truth table by running one decimal column at a time: units (`xxd`), tens (`xdx`), then hundreds (`dxx`).

Tracing `52 - 27` from `/l00/052/027/xxx/t/`:

1. **Reserve result:** `push_dir("xxx")` -> `/l00/052/027/xxx/xxx/t/`.
2. **Units (`xxd`):** expand the rightmost `x` in result (`0..9`) and carry (`0..1`) into 20 candidates. Cut keeps the matching row (`2 - 7` -> digit `5`, borrow `1`):
   ```yaml
   "/**/??2/??7/xx5/xx1/*t/":
   ```
   Surviving path: `/l00/052/027/xx5/xx1/t/`.
3. **Tens (`xdx`):** expand the middle `x` into 20 candidates. Cut reads both digits and the incoming borrow (`5 - 2 - 1` -> digit `2`, borrow `0`):
   ```yaml
   "/**/?5?/?2?/x2?/x01/*t/":
   ```
   Surviving path: `/l00/052/027/x25/x01/t/`.
4. **Hundreds (`dxx`):** one more 20-candidate fill and cut (`"/**/0??/0??/0??/00?/*t/"`) -> `/l00/052/027/025/001/t/`.
5. **Tidy:** reset the carry row back to `xxx` while keeping the tag stack -> `/l00/052/027/025/xxx/t/`.

`lt` reuses the same borrow chain without storing result digits: `xxd` and `xdx` only need 2 borrow candidates each, and `dxx` selects a `t`/`f` tag based on the final borrow (`a < b`).

### Byte ops (`byte_op`)

Single-operand and small-range ops (`inc2`, `dec2`, `copy2`, `copy4`, etc.) don't need three columns. `byte_op` expands candidate values directly (default `0..255`, or `0..3` for mod-4 helpers) and cuts once.

### The dummy-directory trick (`/_/`)

Chisel errors if *any* glob in a slice matches zero paths. Before each cut, `lib.rb` seeds one dummy path per glob under `/_/`, then strips `/_/` from the output rootfs. The lane ID (or `_`) also satisfies the leading directory required by `/**/`.

## Predicated Control Flow

Because every cut applies globally to all lanes, control flow uses **predication**: each leaf carries a tag stack of `t` (active) and `f` (paused), one character per nesting depth.

- All lanes start at depth 0 with `/t/`.
- Arithmetic ops only expand active leaves (`*t/`) and pass paused leaves through unchanged via `"/**/xxx/*f/"`.

### `if` / `else` and nesting

`branch` blindly appends both `t` and `f` to **every** leaf (even paused ones). The condition slice then keeps:

| Ending | Meaning |
| --- | --- |
| `*tt` | outer scope active, condition true (runs `then`) |
| `*tf` | outer scope active, condition false (runs `else`) |
| `*ff` | outer scope already paused (stays asleep in both) |

No condition glob ever matches `*ft`.

To enter `else`, `flip` runs `branch` -> `cut("flip")` -> `narrow` (which deletes the penultimate tag character):

| Before | Candidates | Selected by `flip` | After `narrow` | Effect |
| --- | --- | --- | --- | --- |
| `tt` | `ttt`, `ttf` | `ttf` | `tf` | `then` lanes sleep |
| `tf` | `tft`, `tff` | `tft` | `tt` | `else` lanes wake |
| `ff` | `fft`, `fff` | `fff` | `ff` | outer-paused lanes stay asleep |

After `else`, `join` pops the last tag character to return to the parent depth. Because `*ff` stays asleep across every `branch` and `flip`, arbitrary nesting works automatically.

### `while` loops

To keep tag length bounded across arbitrarily many iterations:

1. **`enter`** duplicates the last tag character once before the loop (depth + 1).
2. **Each iteration** runs `branch` -> condition -> **`narrow`** (folding the new test result into the loop frame), exits once no `*t` leaf remains, and otherwise runs the body.
3. **`join`** pops the loop frame after all lanes exit.

Lanes that exit early become `*tf` and stay asleep; lanes paused by an outer scope remain `*ff` throughout.

## Driver Primitives vs. Chisel Slices

| Layer | Responsibility |
| --- | --- |
| **Ruby driver (`lib.rb`)** | Mechanical plumbing only: expand candidates (`fill`, `branch`, `byte_op`), run `cut`, append constants/inputs (`push`, `push_dir`), tidy scratch (`tidy`), tag bookkeeping (`enter`, `narrow`, `join`), and I/O (`put`, `lanes`, `any_active?`). |
| **Chisel slices (`slices/*.yaml`)** | All actual logic and truth tables: `add`, `sub`, `lt`, `div3`, `flip`, `equal-ends`, byte ops, and Brainfuck fetch/decode/execute ops. |

## Examples

### AoC 2026 Day 1 Part 1 (`aoc-1-1.rb`)

Finds the 3 most frequent IDs in the [Day 1 sample](https://adventofcode.com/2026/day/1):

1. **Count:** create one lane per distinct ID (`/l57/057/000/xxx/t/`). Push each input onto every lane; `equal-ends` matches lane ID against input. Matches run `inc2`, misses run `flip` + `copy2`, then `join`.
2. **Race:** cuts can't compare across lanes, so push `021` (max possible count) and run `lt` + `flip` in a loop. Active lanes have reached `21`; record their IDs, bench them with `flip`, and advance remaining counters with `inc2` until 3 winners cross the line (`57`, `43`, `76`).

### Three Brainfuck interpreters

All three run on 4 circular byte cells (`,` reads stdin, `.` writes stdout; default program `,[+.,]`):

- **`example_bf.rb`** -- single lane; last 4 values are the tape with the current cell on top. `copy4` rotates right; 3x `copy4` rotates left; 3x `copy4` + `inc4` mutates the current cell.
- **`example_bf_2.rb`** -- one lane per cell, each storing `(byte, distance_from_head)`. Moving right copies the byte and decrements distance mod 4 across all lanes; `is-zero` selects the current cell.
- **`example_bf_3.rb`** -- **stored-program VM**, one full program per lane. Ruby compiles up to 16 instructions into `(300 + addr, opcode, jump_target)` triples (addresses `>= 300` never collide with bytes `0..255`), followed by initial state `(pc, a, b, c, d)`. Ruby then just loops a single fixed `step` (`bf-fetch`, running/output/jump/tape/input cuts) until all lanes halt.

## Limits

- **Overflow/underflow** in 3-digit decimal arithmetic (`000`..`999`) is undefined.
- **Path length (`PATH_MAX`)**: tag stacks stay bounded in loops, but append-only value history grows on every op, so long programs can hit the filesystem path-length limit.
