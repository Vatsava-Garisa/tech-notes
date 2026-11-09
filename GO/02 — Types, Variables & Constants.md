
| | |
|---|---|
| **Prerequisites** | Topic 01 (you can run `go run .`, `go vet`, `go build`). |
| **Reading time** | ~50 min (plus ~30 min for exercises) |
| **Go version notes** | Written against **Go 1.27.x**. Version-specific items: `min`/`max`/`clear` builtins *(1.21+)*; `for i := range 10` and per-iteration loop variables *(1.22+)*; `new(expr)` *(1.26+)*. |
| **How examples were verified** | ✅ = executed in a sandbox with **Go 1.24.13** (the newest available there). ⚠️ = not executed (needs a newer toolchain than the sandbox had). Compiler error text is quoted from the real compiler; wording may differ slightly in newer releases. |

---

## 1. TL;DR

- Every variable has a **zero value**. There is no `undefined`, no uninitialized memory: `0`, `""`, `false`, `nil`.
- Go is **statically and strongly typed with no implicit conversions**: `int` + `float64` doesn't compile; you convert explicitly. There is no JS-style coercion.
- Declare with `var x T`, `var x = v`, or `x := v` (functions only). `:=` needs at least one **new** variable on the left, and it **shadows** silently in inner scopes: the #1 source of "why is my error nil?" bugs.
- Unused **local variables and imports are compile errors**. (Unused constants, package-level vars, and function parameters are fine.)
- `int` is the default integer (64-bit on 64-bit platforms). Overflow **wraps silently**; narrowing conversions **truncate silently**; integer divide-by-zero **panics**.
- `const` is compile-time only and limited to basic types. **Untyped constants** have arbitrary precision and adapt to context. **Typed constants** don't.
- `iota` + a defined type is Go's enum. Go won't stop anyone from creating invalid enum values, so make the zero value meaningful and add `String()`/validation.
- `type UserID int64` creates a **new, distinct type** (compiler-enforced; better than TS "branded" types). `type A = B` is only an alias.
- Money in `float64` is a bug. Use integer minor units.

---

## 2. Mental model for JS/TS devs

| JavaScript / TypeScript                            | Go                                                                 | Notes                                                                                                        |
| -------------------------------------------------- | ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| `let x = 1` / `const x = 1`                        | `x := 1` / `var x = 1` / `const x = 1`                             | Go `const` is a **compile-time constant**, not a "binding you can't reassign". No const arrays/maps/structs. |
| `undefined`, `null`                                | zero values; `nil` for pointers/slices/maps/chans/funcs/interfaces | A declared-but-unset `string` is `""`, not `undefined`.                                                      |
| `number` (float64 for everything)                  | `int`, `int8…int64`, `uint…`, `float32/64`                         | Pick the type on purpose.                                                                                    |
| `BigInt`                                           | `math/big` (`*big.Int`)                                            | Or `int64`/`uint64` when they fit.                                                                           |
| `Number.MAX_SAFE_INTEGER` (2⁵³−1)                  | `math.MaxInt64` (2⁶³−1)                                            | **Bites at the JS↔Go boundary** (see §7, item 6).                                                            |
| `"5" + 1 === "51"`, `"5" * 2 === 10`               | compile error                                                      | No coercion. Use `strconv`.                                                                                  |
| `typeof x`                                         | `fmt.Printf("%T", x)` / `reflect.TypeOf(x)`                        | Types are known at compile time.                                                                             |
| `"héllo".length === 5` (UTF-16 units)              | `len("héllo") == 6` (UTF-8 **bytes**)                              | Topic 06 covers strings/runes.                                                                               |
| `[a, b] = [b, a]`                                  | `a, b = b, a`                                                      | Same idea, no array allocation.                                                                              |
| `enum Color { Red, Green }` (TS)                   | `type Color int` + `const (Red Color = iota; Green)`               | No exhaustiveness checking by the compiler.                                                                  |
| Branded types: `type UserId = string & {__b: 'u'}` | `type UserID string`                                               | Go's version is enforced by the compiler, and it's the normal idiom.                                         |
| `any` / `unknown`                                  | `any` (alias for `interface{}`)                                    | Closest to `unknown`: you must type-assert before use. Topic 08.                                             |
| `===` vs `==`                                      | `==` is always strict and typed                                    | Comparing different types doesn't compile (except through interfaces).                                       |
| `var` hoisting, function scope                     | Block scope only, no hoisting                                      | A name is usable only after its declaration in a block.                                                      |
| `Symbol`, getters, etc.                            | n/a                                                                |                                                                                                              |

**Where JS intuition will mislead you**

1. *"I'll just add these two numbers."* `int + int64`, `int + float64`, `time.Duration * int` all fail to compile. Convert explicitly, and pick the right type up front.
2. *"Assignment to a declared variable is a usage."* It isn't. `x := 1; x = 2` → `declared and not used: x`.
3. *`:=` means "assign".* It means "declare (at least one new name) **and** assign", and inside a nested block it creates a *new* variable that shadows the outer one.
4. *Numbers are safe.* Go integers wrap on overflow; JS numbers go to `Infinity`/lose precision instead. Different failure modes, both silent.
5. *`const` works like `Object.freeze`.* It doesn't. You can't make a constant slice or struct. Use a `var` (and don't mutate it) or a function.
6. *"Missing" is a distinct state.* In Go a missing field and a zero field look the same. Distinguishing them takes a pointer (`*int`) or a "valid" flag.

---

## 3. Core concepts

### 3.1 The basic types

| Category | Types | Notes |
|---|---|---|
| Boolean | `bool` | Only `true`/`false`. **No truthiness**: `if n {` won't compile for an int. |
| Signed ints | `int8 int16 int32 int64`, `int` | `int` is 32 or 64 bits depending on the platform (64 on 64-bit targets). |
| Unsigned ints | `uint8 … uint64`, `uint`, `uintptr` | `uintptr` is for low-level pointer arithmetic (topic 22). |
| Aliases | `byte` = `uint8`, `rune` = `int32` | `rune` holds a Unicode code point. |
| Floats | `float32`, `float64` | Default for `3.14` is `float64`. |
| Complex | `complex64`, `complex128` | Rare. |
| String | `string` | Immutable sequence of **bytes** (usually UTF-8). |
| Composite | arrays, slices, maps, structs, pointers, funcs, chans, interfaces | Topics 05–08, 14. |
| Special | `error` (interface), `any` (alias of `interface{}`), `comparable` (constraint) | |

**Which integer should I use?** Default to `int` for counts, indexes, and lengths (it's what `len()` returns and what slices index with). Use sized types when the size is part of the contract: wire formats, file formats, database columns (`int64` for BIGINT ids), hashing/bit-twiddling (`uint32`, `uint64`), or big arrays where memory matters. Don't use `uint` "because it can't be negative"; underflow (`0 - 1`) wraps to a huge number instead of failing.

### 3.2 Declaring variables

```go
var a int            // zero value: 0
var b int = 1        // explicit type + value
var c = 2            // type inferred (int)
var d, e = 3, "four" // multiple, different types
f := 5               // short declaration: functions only
g, h := 6.0, true    // multiple
```

```go
var (                // grouped block, common at package level
	appName = "orders"
	port    = 8080
)
```

Rules worth memorizing:

- **`:=` is only legal inside functions.** At package level use `var`/`const`. (`x := 5` at top level → `syntax error: non-declaration statement outside function body`.)
- **`:=` requires at least one new variable** on its left side; existing ones are *assigned* (only if they're in the *same scope*; otherwise a new variable is created, i.e. shadowing).
- **Use `var x T` when you want the zero value** (`var mu sync.Mutex`, `var buf bytes.Buffer`, `var users []User`). It signals "intentionally the zero value".
- **Use `:=` everywhere else** in function bodies; it's the idiom.
- Type inference: `x := 1` → `int`; `1.0` → `float64`; `'x'` → `rune` (`int32`); `"s"` → `string`; `1i` → `complex128`.
- The blank identifier `_` discards a value: `_, err := f()`.
- **Every declared local variable must be *used*** (read). Assigning isn't using.

### 3.3 Zero values

| Type | Zero value |
|---|---|
| numbers | `0` |
| `bool` | `false` |
| `string` | `""` |
| pointer, slice, map, channel, func, interface (incl. `error`) | `nil` |
| array | every element is its zero value |
| struct | every field is its zero value |

The idiom **"make the zero value useful"** is central to Go API design: `sync.Mutex`, `bytes.Buffer`, and `strings.Builder` work without a constructor; a `var wg sync.WaitGroup` is ready to use. Design your own types so `var x MyType` is valid to use where possible.

A nil slice is a perfectly valid empty slice (`append`, `len`, `range` all work); a **nil map** can be read but **writing panics** (`assignment to entry in nil map`). Topic 05 digs in.

### 3.4 Numeric semantics you must know

- **Overflow wraps** (two's complement) for both signed and unsigned ints. No exception, no saturation.
- **Integer division truncates toward zero**; `%` takes the **sign of the dividend**: `-7/2 == -3`, `-7%3 == -1`, `7%-3 == 1`.
- **Integer division by zero panics at runtime.** (A *constant* zero divisor is a compile error.) **Floats** produce `+Inf`, `-Inf`, `NaN` instead.
- **Float → int** truncates toward zero. If the value doesn't fit, the result is implementation-dependent per the spec. Don't rely on it.
- **Narrowing int conversions truncate silently**: `int8(300) == 44`, `uint8(-1) == 255` (non-constant values).
- **`NaN != NaN`**; use `math.IsNaN`. Never compare floats with `==` after arithmetic; use a tolerance.
- **Bit operators:** `& | ^ &^` (AND-NOT / bit clear), `<< >>`, and unary `^x` for bitwise NOT.
- **Shifts** with signed shift counts are allowed since Go 1.13; a negative count panics.
- Go has **no** `++`/`--` expressions: `i++` is a statement, and there's no prefix form.

### 3.5 Constants

```go
const Pi = 3.14159             // untyped float constant
const Timeout = 5 * time.Second // typed constant (time.Duration)
const Max int32 = 1 << 20      // typed constant
```

- Constants are evaluated at **compile time**. The initializer must itself be constant: literals, other constants, operators, and a few builtins (`len` of a constant string, `unsafe.Sizeof`, …). A function call like `fmt.Sprint(1)` is **not** constant (`fmt.Sprint(1) (value of type string) is not constant`).
- Only basic types (bool, numbers, strings) can be constants. No constant slices, maps, structs, or arrays.
- **Untyped constants** (declared without a type) have a *kind* (boolean, rune, integer, floating-point, complex, string) and are represented at **arbitrary precision** (the spec requires at least 256 bits for integers). They're only converted to a concrete type where they're *used*:

```go
const Big = 1 << 100          // fine as a constant; too large for any int type
fmt.Println(Big >> 98)        // 4: constant expression, result fits in int

var f32 float32 = math.Pi * 2 // math.Pi is untyped, adapts to float32
var f64 float64 = math.Pi * 2 // ...and to float64
```

- Each untyped kind has a **default type** used when a type is needed and none is given: `bool`, `rune` (`int32`), `int`, `float64`, `complex128`, `string`.
- **Typed constants don't adapt.** `const n int = 5; var f float64 = n` fails to compile, while `const n = 5; var f float64 = n` works.
- Constant arithmetic is **exact**, unlike variable arithmetic: `0.1+0.2 == 0.3` is **true** for constants but **false** for `float64` variables.
- Constant integer division is integer division: `const x = 10; var f float64 = x / 4` gives `2`, not `2.5`. (Use `10 / 4.0` or `float64(n) / 4`.)
- A constant that doesn't fit its destination type is a **compile-time error** (`overflows`), which is a nice safety net for literals, versus silent wraparound for variables.

### 3.6 `iota` and enums

`iota` is a counter that starts at 0 in each `const (...)` block and increments per **line**. A line with no expression repeats the previous one.

```go
type Weekday int

const (
	Sunday Weekday = iota // 0
	Monday                // 1  (repeats "Weekday = iota")
	Tuesday               // 2
)

const (
	_  = iota             // skip 0
	KB = 1 << (10 * iota) // 1 << 10
	MB                    // 1 << 20
	GB                    // 1 << 30
)

type Perm uint8

const (
	Read Perm = 1 << iota // 1
	Write                 // 2
	Exec                  // 4
)
```

Design guidance for enums:

1. **Make the zero value meaningful**, typically `Unknown`/`Invalid`, so a forgotten field isn't silently "the first real value". (See `StatusUnknown` below.)
2. **Add `String()`** (satisfies `fmt.Stringer`) so logs/`%v` show names instead of numbers.
3. **Go doesn't restrict values**: `Status(99)` compiles. Validate at the boundary (`Valid()` / `UnmarshalText`).
4. **If the value is persisted or sent over the wire, give explicit values** (`StatusPaid Status = 2`) or serialize as strings. Reordering an `iota` list silently changes meaning for stored data.
5. Bit-flag sets (`Read|Write`) use `1 << iota` and `&`/`|`/`&^`.
6. For long enums, `go generate` with the `stringer` tool (`golang.org/x/tools/cmd/stringer`) writes `String()` for you; for JSON/DB text, implement `MarshalText`/`UnmarshalText` (see §5).

### 3.7 Defined types vs aliases

```go
type UserID int64   // NEW type, underlying type int64 (a "defined type")
type OrderID int64
type Alias = int64  // alias: exactly the same type as int64, just another name
```

- A **defined type** is *not* interchangeable with its underlying type or with other defined types. That's what makes `UserID` vs `OrderID` mix-ups **compile errors**:

```
./main.go:10:9: cannot use o (variable of int64 type OrderID) as UserID value in argument to lookup
./main.go:12:9: cannot use raw (variable of type int64) as UserID value in argument to lookup
```

- Convert explicitly when you mean it: `UserID(raw)`. Allowed when the underlying types match.
- **Untyped constants flow into any compatible defined type**: `lookup(5)` works.
- Defined types can have **methods** (`func (s Status) String() string`); aliases just name an existing type (use them for gradual refactors and renames across packages, not for domain modeling).
- `int`, `int64`, and `Alias` are distinct from `UserID` at compile time and print differently with `%T` (`main.UserID` vs `int64`).

### 3.8 Conversions

Go has **conversions** (`T(x)`) not casts, and they are always explicit:

| From → To | How | Notes |
|---|---|---|
| int ↔ int of another size | `int8(x)`, `int64(x)` | Narrowing truncates silently. Range-check first if input is untrusted. |
| int ↔ float | `float64(n)`, `int(f)` | Float→int truncates toward zero. |
| number → string (text) | `strconv.Itoa(n)`, `strconv.FormatInt`, `fmt.Sprint(n)` | **Not** `string(n)`. |
| string → number | `strconv.Atoi`, `ParseInt`, `ParseFloat`, `ParseBool` | Return `(value, error)`. |
| rune → string | `string(r)` | `r` must be a `rune`/`byte`-typed value. |
| int → string | `string(n)` | **Compiles, but yields the Unicode character with that code point** (`string(65) == "A"`). `go vet` flags it. |
| string ↔ `[]byte` / `[]rune` | `[]byte(s)`, `string(b)` | Copies. Topic 06. |
| defined type ↔ underlying | `UserID(x)`, `int64(id)` | Same underlying type required. |

Prefer `strconv` over `fmt.Sprintf`/`Sscanf` for simple conversions; it's faster and its errors are clearer.

### 3.9 Scope and shadowing

Go is **block-scoped**: package, function, and every `{}` block (including `if`, `for`, `switch` headers) create scopes. An inner declaration with the same name **shadows** the outer one for the rest of the inner block. The compiler doesn't warn, and default `go vet` doesn't either (verified ✅). An opt-in `shadow` analyzer exists, and `golangci-lint` can enable it.

```go
if v, err := load(); err != nil { // v, err exist ONLY within this if/else chain
    ...
} else {
    ...
}
```

Package-level identifiers can be declared in any order (the compiler resolves dependencies among package-level `var`s for initialization), but **inside functions** a name is only visible after its declaration.

### 3.10 A few modern builtins and forms

- `min(a, b, c…)`, `max(…)` *(Go 1.21+)* work on any ordered type (numbers, strings). Go's own docs on `min`/`max` with floats mention NaN handling; if NaNs can occur, check the spec.
- `clear(m)` *(1.21+)* empties a map (or zeroes a slice's elements).
- `for i := range 10` *(1.22+)* iterates `0..9` with `i` of type `int`.
- **Per-iteration loop variables** *(1.22+, for modules whose `go.mod` says `go 1.22` or later)*: each iteration gets its own `i`, so closures capturing it behave as you'd expect. (More in topic 03.)
- `new(expr)` *(Go 1.26+)* ⚠️ (not executed here; sandbox is 1.24): `new` now accepts an initial-value expression, e.g. `Age: new(yearsSince(born))`, which is convenient for optional `*int` fields in JSON/protobuf structs. Before 1.26 you'd write a helper or a temp variable.

---

## 4. Examples

### Example 1 — Zero values ✅

```go
package main

import "fmt"

type User struct {
	Name string
	Age  int
}

func main() {
	var i int
	var f float64
	var b bool
	var s string
	var p *int
	var sl []int
	var m map[string]int
	var e error
	var fn func()
	var u User
	var arr [3]int

	fmt.Printf("int=%v float=%v bool=%v string=%q\n", i, f, b, s)
	fmt.Printf("ptr=%v slice=%v (nil? %t) map=%v (nil? %t)\n", p, sl, sl == nil, m, m == nil)
	fmt.Printf("error=%v func nil? %t\n", e, fn == nil)
	fmt.Printf("struct=%+v array=%v\n", u, arr)

	// reading a nil map is fine; writing panics
	fmt.Println("read nil map:", m["x"])
	defer func() { fmt.Println("recovered:", recover()) }()
	m["x"] = 1
}
```

```
int=0 float=0 bool=false string=""
ptr=<nil> slice=[] (nil? true) map=map[] (nil? true)
error=<nil> func nil? true
struct={Name: Age:0} array=[0 0 0]
read nil map: 0
recovered: assignment to entry in nil map
```

### Example 2 — Declaration forms ✅

```go
package main

import "fmt"

// package level: only var/const/type/func allowed. No := here.
var (
	appName = "orders"
	port    = 8080
)

const Version = "1.0"

func main() {
	var a int = 1
	var b = 2 // inferred int
	c := 3    // short declaration, inferred int
	var d, e = 4, "five"
	f, g := 6.0, true

	fmt.Printf("%T %T %T %T %T %T %T\n", a, b, c, d, e, f, g)

	// multiple assignment & swap
	x, y := 1, 2
	x, y = y, x
	fmt.Println(x, y)

	// := needs at least one NEW variable on the left
	h, err := 1, error(nil)
	i, err := 2, fmt.Errorf("boom") // err reused, i new
	fmt.Println(h, i, err)

	// blank identifier
	_, z := 10, 20
	fmt.Println(appName, port, Version, z)
}
```

```
int int int int string float64 bool
2 1
1 2 boom
orders 8080 1.0 20
```

### Example 3 — Numbers behave differently than in JS ✅

```go
package main

import (
	"fmt"
	"unsafe"
)

func main() {
	fmt.Println("int:", unsafe.Sizeof(int(0)), "int8:", unsafe.Sizeof(int8(0)), "int64:", unsafe.Sizeof(int64(0)))
	fmt.Println("float32:", unsafe.Sizeof(float32(0)), "float64:", unsafe.Sizeof(float64(0)), "complex128:", unsafe.Sizeof(complex128(0)))
	fmt.Println("bool:", unsafe.Sizeof(true), "string hdr:", unsafe.Sizeof(""), "slice hdr:", unsafe.Sizeof([]int{}), "ptr:", unsafe.Sizeof(new(int)))

	// integer overflow wraps silently
	var u8 uint8 = 255
	u8++
	var i8 int8 = 127
	i8++
	fmt.Println("uint8 255+1 =", u8, " int8 127+1 =", i8)

	// integer division truncates toward zero; % takes sign of dividend
	fmt.Println(7/2, -7/2, 7%3, -7%3, 7%-3)

	// float weirdness
	fmt.Println(0.1+0.2 == 0.3) // constants: exact!
	a, b := 0.1, 0.2
	fmt.Println(a+b, a+b == 0.3) // variables: IEEE 754
	zero := 0.0
	fmt.Println(1/zero, -1/zero, zero/zero)

	// conversion float->int truncates
	f := 3.99
	fmt.Println(int(f), int(-f))

	// bit ops: & | ^ &^ << >>
	fmt.Println(6&3, 6|3, 6^3, 6&^3, 1<<10, 1024>>3)

	// int division by zero panics at runtime
	defer func() { fmt.Println("recovered:", recover()) }()
	n := 0
	fmt.Println(10 / n)
}
```

```
int: 8 int8: 1 int64: 8
float32: 4 float64: 8 complex128: 16
bool: 1 string hdr: 16 slice hdr: 24 ptr: 8
uint8 255+1 = 0  int8 127+1 = -128
3 -3 1 -1 1
true
0.30000000000000004 false
+Inf -Inf NaN
3 -3
2 7 5 4 1024 128
recovered: runtime error: integer divide by zero
```

Note `0.1+0.2 == 0.3` printing `true`: both sides are *untyped constant expressions* evaluated with exact arithmetic. With variables you get IEEE-754 behavior, same as JS.

### Example 4 — Untyped vs typed constants ✅

```go
package main

import (
	"fmt"
	"math"
	"time"
)

const Big = 1 << 100 // untyped integer constant: arbitrary precision at compile time

const (
	Pi2         = math.Pi * 2     // untyped float
	Timeout     = 5 * time.Second // typed: time.Duration
	Max   int32 = math.MaxInt32
)

func main() {
	fmt.Println(Big >> 98)      // fine: constant expression, result fits
	fmt.Println(0.1+0.2 == 0.3) // constants are exact -> true
	var f32 float32 = Pi2
	var f64 float64 = Pi2
	fmt.Println(f32, f64)

	// untyped constant adapts to context
	var i int = 3
	var x float64 = 3
	fmt.Println(i, x, x/2, 3/2, 3/2.0)

	// default types for untyped constants
	a, b, c, d := 1, 1.0, 1i, 'x'
	fmt.Printf("%T %T %T %T\n", a, b, c, d)

	fmt.Println(Timeout, Timeout*2, Timeout.Seconds(), Max)

	const typed int = 5
	// var bad float64 = typed // compile error: typed constants do NOT adapt
	fmt.Println(float64(typed))
}
```

```
4
true
6.2831855 6.283185307179586
3 3 1.5 1 1.5
int float64 complex128 int32
5s 10s 5 2147483647
5
```

### Example 5 — What the compiler rejects ✅

```go
package main

import "fmt"

func main() {
	const typed int = 5
	var bad float64 = typed
	var small int8 = 200
	var n int = 3
	var f float64 = n
	x := "a" + 1
	fmt.Println(bad, small, f, x)
}
```

```
./main.go:7:20: cannot use typed (constant 5 of type int) as float64 value in variable declaration
./main.go:8:19: cannot use 200 (untyped int constant) as int8 value in variable declaration (overflows)
./main.go:10:18: cannot use n (variable of type int) as float64 value in variable declaration
./main.go:11:7: invalid operation: "a" + 1 (mismatched types untyped string and untyped int)
```

More compiler behavior, each verified ✅:

```go
x := 10
x = 20            // ./main.go:12:2: declared and not used: x
a, b := 1, 2
a, b := 3, 4      // ./main.go:7:7: no new variables on left side of :=
const d = fmt.Sprint(1) // ./main.go:11:12: fmt.Sprint(1) (value of type string) is not constant
var i32 int32 = 1 << 40 // ... (untyped int constant 1099511627776) as int32 value in variable declaration (overflows)
fmt.Println(math.MaxUint64)
// cannot use math.MaxUint64 (untyped int constant 18446744073709551615) as int value in argument to fmt.Println (overflows)
```

The last one surprises people: `fmt.Println` takes `any`, so the untyped constant takes its **default type** `int`, and `MaxUint64` doesn't fit. Write `uint64(math.MaxUint64)`.

### Example 6 — `iota` patterns ✅

```go
package main

import "fmt"

type Weekday int

const (
	Sunday Weekday = iota // 0
	Monday                // 1 (implicit repetition of "Weekday = iota")
	Tuesday               // 2
)

const (
	_  = iota             // skip 0
	KB = 1 << (10 * iota) // 1 << 10
	MB                    // 1 << 20
	GB                    // 1 << 30
)

type Perm uint8

const (
	Read Perm = 1 << iota // 1
	Write                 // 2
	Exec                  // 4
)

const (
	a = iota // 0
	b        // 1
	_        // 2 skipped
	d        // 3
	e = "x"  // 4 (iota still counts)
	f        // "x" (repeats previous expression)
	g = iota // 6
)

func main() {
	fmt.Println(Sunday, Monday, Tuesday)
	fmt.Println(KB, MB, GB)
	p := Read | Exec
	fmt.Println(p, p&Write != 0, p&Exec != 0, p&^Read)
	fmt.Println(a, b, d, e, f, g)
}
```

```
0 1 2
1024 1048576 1073741824
5 false true 4
0 1 3 x x 6
```

### Example 7 — An enum with `String()` and validation ✅

```go
package main

import (
	"fmt"
	"strconv"
)

type Status int

const (
	StatusUnknown Status = iota // zero value is deliberately "unknown/invalid"
	StatusPending
	StatusPaid
	StatusShipped
)

var statusNames = [...]string{"unknown", "pending", "paid", "shipped"}

// String makes Status print nicely with fmt (implements fmt.Stringer).
func (s Status) String() string {
	if s < 0 || int(s) >= len(statusNames) {
		return "Status(" + strconv.Itoa(int(s)) + ")"
	}
	return statusNames[s]
}

func (s Status) Valid() bool { return s > StatusUnknown && s <= StatusShipped }

func main() {
	var s Status // zero value
	fmt.Println(s, s.Valid())
	s = StatusPaid
	fmt.Printf("%v %d %s\n", s, s, s)
	fmt.Println(Status(42), Status(42).Valid())

	// Go does NOT stop you from making up values:
	var t Status = 99
	fmt.Println(t)
}
```

```
unknown false
paid 2 paid
Status(42) false
Status(99)
```

### Example 8 — Defined types stop mix-ups ✅

```go
package main

import (
	"fmt"
	"time"
)

type UserID int64 // new distinct type (defined type)
type OrderID int64
type Celsius float64
type Alias = int64 // alias: identical type, just another name

func lookup(id UserID) string { return fmt.Sprint("user-", int64(id)) }

func main() {
	var u UserID = 7
	var o OrderID = 7
	fmt.Println(lookup(u))
	// lookup(o)      // compile error: cannot use o (variable of int64 type OrderID) as UserID value
	// u == o         // compile error: mismatched types
	fmt.Println(u == UserID(o)) // explicit conversion OK: same underlying type

	var raw int64 = 9
	// lookup(raw)    // compile error
	fmt.Println(lookup(UserID(raw)))

	var al Alias = raw // alias = same type, no conversion
	fmt.Printf("%T %T %T\n", u, al, Celsius(1))

	// untyped constants flow into any compatible defined type
	fmt.Println(lookup(5), Celsius(36.6)+0.4, 2*time.Minute)
}
```

```
user-7
true
user-9
main.UserID int64 main.Celsius
user-5 37 2m0s
```

### Example 9 — The `time.Duration` trap ✅

```go
n := 3
d := time.Second * n                  // compile error
const c = 3
fmt.Println(time.Second * c)          // OK: untyped constant becomes Duration
fmt.Println(time.Duration(n) * time.Second) // OK: convert the variable
```

```
./main.go:10:7: invalid operation: time.Second * n (mismatched types time.Duration and int)
```

`time.Duration` is `type Duration int64` (nanoseconds), so a variable `int` can't multiply it. JS's `n * 1000` habit becomes `time.Duration(n) * time.Second`.

### Example 10 — Shadowing swallows errors ✅

```go
package main

import (
	"errors"
	"fmt"
)

func load() (int, error) { return 0, errors.New("db down") }

// Don't do this: inner err shadows outer err, outer stays nil.
func buggy() error {
	var err error
	if true {
		_, err := load() // NEW variable, shadows outer err
		if err != nil {
			fmt.Println("buggy: saw error:", err)
		}
	}
	return err // always nil!
}

func fixed() error {
	var err error
	if true {
		var v int
		v, err = load() // plain assignment: reuses outer err
		_ = v
	}
	return err
}

func main() {
	fmt.Println("buggy returns:", buggy())
	fmt.Println("fixed returns:", fixed())

	x := 1
	{
		x := 2 // shadows
		x++
		_ = x
	}
	fmt.Println("x =", x)

	// if-init scoping: v and err only exist inside the if/else chain
	if v, err := load(); err != nil {
		fmt.Println("if-scope:", v, err)
	} else {
		fmt.Println(v)
	}
}
```

```
buggy: saw error: db down
buggy returns: <nil>
fixed returns: db down
x = 1
if-scope: 0 db down
```

`go vet .` reports nothing for this file: shadowing is invisible to default vet.

### Example 11 — Conversions and their silent failures ✅

```go
package main

import (
	"fmt"
	"strconv"
)

func main() {
	// number <-> string: strconv, not conversion
	n := 65
	fmt.Println(string(rune(n)), strconv.Itoa(n), fmt.Sprint(n))
	i, err := strconv.Atoi("42x")
	fmt.Println(i, err)
	f, _ := strconv.ParseFloat("3.14", 64)
	b, _ := strconv.ParseBool("true")
	i64, _ := strconv.ParseInt("ff", 16, 64)
	fmt.Println(f, b, i64)

	// narrowing conversions silently truncate at runtime
	big := int64(300)
	fmt.Println(int8(big), uint8(big))
	neg := -1
	fmt.Println(uint32(neg), uint8(neg))

	// string <-> []byte / []rune
	s := "héllo"
	fmt.Println(len(s), len([]rune(s)), []byte(s)[:3], string([]rune(s)[1]))
}
```

```
A 65 65
0 strconv.Atoi: parsing "42x": invalid syntax
3.14 true 255
44 44
4294967295 255
6 5 [104 195 169] é
```

And the conversion that compiles but is almost always a bug:

```go
n := 65
fmt.Println(string(n)) // build OK
```

```
$ go vet .
./main.go:7:14: conversion from int to string yields a string of one rune, not a string of digits
```

### Example 12 — Builtins and loop forms ✅

```go
package main

import "fmt"

func main() {
	fmt.Println(min(3, 1, 2), max(2.5, 1), min("b", "a")) // Go 1.21+
	m := map[string]int{"a": 1}
	clear(m) // Go 1.21+
	fmt.Println(len(m))
	for i := range 3 { // Go 1.22+
		fmt.Print(i, " ")
	}
	fmt.Println()

	var fns []func()
	for i := 0; i < 3; i++ {
		fns = append(fns, func() { fmt.Print(i, " ") })
	}
	for _, f := range fns {
		f()
	}
	fmt.Println("(Go 1.22+: each iteration has its own i)")
}
```

```
1 2.5 a
0
0 1 2 
0 1 2 (Go 1.22+: each iteration has its own i)
```

(With a `go.mod` that says `go 1.21` or older, the last line would print `3 3 3`; the `go` line controls loop-variable semantics.)

---

## 5. Real-world scenario: typed config, a JSON-safe enum, and money

A slice of an orders service backing an Angular UI: load config from environment variables into **typed** fields, expose an order status enum that serializes to `"paid"` rather than `2`, and do money math in **integer cents**. This exercises zero values, defined types, constants, `iota`, and conversions together. (`encoding/json` gets its own treatment in topic 13, and the HTTP layer in topic 16.)

```go
// Command rw shows how types, constants and zero values shape a real service:
// typed config from env vars, an enum that survives JSON, and money as integers.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"strconv"
	"time"
)

// ---- Enum with text/JSON support ----------------------------------------

type Status int

const (
	StatusUnknown Status = iota // zero value = invalid on purpose
	StatusPending
	StatusPaid
	StatusShipped
)

var statusNames = map[Status]string{
	StatusPending: "pending",
	StatusPaid:    "paid",
	StatusShipped: "shipped",
}

func (s Status) String() string {
	if n, ok := statusNames[s]; ok {
		return n
	}
	return "unknown"
}

// MarshalText/UnmarshalText make Status a JSON string (and a map key, flag, env value...).
func (s Status) MarshalText() ([]byte, error) {
	if _, ok := statusNames[s]; !ok {
		return nil, fmt.Errorf("invalid status %d", int(s))
	}
	return []byte(s.String()), nil
}

func (s *Status) UnmarshalText(b []byte) error {
	for k, v := range statusNames {
		if v == string(b) {
			*s = k
			return nil
		}
	}
	return fmt.Errorf("unknown status %q", b)
}

// ---- Money: integers, never floats ---------------------------------------

type Money int64 // minor units (cents)

func (m Money) String() string {
	sign := ""
	if m < 0 {
		sign, m = "-", -m
	}
	return fmt.Sprintf("%s$%d.%02d", sign, m/100, m%100)
}

// Percent returns m * pct/100, rounded half up, using integer math only.
func (m Money) Percent(pct int64) Money { return Money((int64(m)*pct + 50) / 100) }

// ---- Config -------------------------------------------------------------

type Config struct {
	Port         int
	ReadTimeout  time.Duration
	Debug        bool
	DefaultState Status
}

const (
	defaultPort    = 8080
	defaultTimeout = 5 * time.Second // typed constant: time.Duration
)

func loadConfig(getenv func(string) string) (Config, error) {
	cfg := Config{Port: defaultPort, ReadTimeout: defaultTimeout, DefaultState: StatusPending}
	var errs []error

	if v := getenv("PORT"); v != "" {
		p, err := strconv.Atoi(v)
		if err != nil || p < 1 || p > 65535 {
			errs = append(errs, fmt.Errorf("PORT %q: must be an integer in 1..65535", v))
		} else {
			cfg.Port = p
		}
	}
	if v := getenv("READ_TIMEOUT"); v != "" {
		d, err := time.ParseDuration(v)
		if err != nil {
			errs = append(errs, fmt.Errorf("READ_TIMEOUT: %w", err))
		} else {
			cfg.ReadTimeout = d
		}
	}
	if v := getenv("DEBUG"); v != "" {
		b, err := strconv.ParseBool(v)
		if err != nil {
			errs = append(errs, fmt.Errorf("DEBUG: %w", err))
		}
		cfg.Debug = b
	}
	return cfg, errors.Join(errs...)
}

type Order struct {
	ID     int64  `json:"id"`
	Status Status `json:"status"`
	Total  Money  `json:"total_cents"`
}

func main() {
	env := map[string]string{"PORT": "9090", "READ_TIMEOUT": "750ms", "DEBUG": "true"}
	cfg, err := loadConfig(func(k string) string { return env[k] })
	fmt.Printf("%+v err=%v\n", cfg, err)

	_, err = loadConfig(func(k string) string {
		return map[string]string{"PORT": "99999", "READ_TIMEOUT": "5 seconds", "DEBUG": "maybe"}[k]
	})
	fmt.Println("bad config:\n" + err.Error())

	o := Order{ID: 1, Status: StatusPaid, Total: 1999}
	b, _ := json.Marshal(o)
	fmt.Println(string(b))

	var in Order
	fmt.Println(json.Unmarshal([]byte(`{"id":2,"status":"shipped","total_cents":500}`), &in), in.Status, in.Total)
	fmt.Println(json.Unmarshal([]byte(`{"id":3,"status":"lost"}`), &in))

	fmt.Println(Money(1999), Money(1999).Percent(8), Money(-5), Money(5).Percent(50))

	// the float trap money code falls into
	price := 19.99
	fmt.Println(int(price * 100)) // 1998!, not 1999
	_ = os.Args
}
```

Run ✅ (`go vet` clean):

```
{Port:9090 ReadTimeout:750ms Debug:true DefaultState:pending} err=<nil>
bad config:
PORT "99999": must be an integer in 1..65535
READ_TIMEOUT: time: unknown unit " seconds" in duration "5 seconds"
DEBUG: strconv.ParseBool: parsing "maybe": invalid syntax
{"id":1,"status":"paid","total_cents":1999}
<nil> shipped $5.00
unknown status "lost"
$19.99 $1.60 -$0.05 $0.03
1998
```

What to notice:

- `getenv` is passed in as a function, so the loader is testable without touching the real environment (a common Go idiom).
- Config holds **typed** values (`int`, `time.Duration`, `Status`), and all parsing/validation happens once at startup, collecting **all** errors with `errors.Join` rather than failing on the first.
- `Status` implements `encoding.TextMarshaler`/`TextUnmarshaler`, and `encoding/json` uses them, so the API emits and accepts `"paid"`. Unknown strings are rejected at the boundary instead of becoming `Status(99)`.
- `Money` is an `int64` of cents: exact arithmetic, safe in Postgres `BIGINT`, and it can't be accidentally added to a `UserID`. `int(19.99 * 100)` is `1998`, the classic floating-point loss.
- **Angular tip:** JS numbers are IEEE-754 doubles, so an `int64` above 2⁵³−1 (`9007199254740991`) silently loses precision when `JSON.parse`d. Verified ✅ with Node: the id `9007199254740993` parsed as `9007199254740992`. For ids that may exceed that (Snowflake ids, some bigserial ranges), send them as strings. In Go: `` `json:"id,string"` `` on an `int64` field emits `"id":"9007199254740993"` ✅. Cents-sized money fits comfortably; large ids are the real hazard.

---

## 6. Under the hood

**Sizes (amd64, verified ✅):** `int`/`int64`/pointer/`map` = 8 bytes; `int8`/`bool` = 1; `float32` = 4; `complex128` = 16; `string` header = 16 (pointer + length); slice header = 24 (pointer + length + capacity); interface value (`any`, `error`) = 16 (type pointer + data pointer); `struct{}` = 0. A `string` variable holds only the header; the bytes live elsewhere and are shared, never copied on assignment, because strings are immutable.

**Zero values are free and safe.** Go memory is always zeroed by the allocator before you see it (stack slots and heap objects alike), so there's no "uninitialized read" class of bug. `var x T` costs the same as writing `0`.

**Constants don't exist at runtime.** An untyped constant expression is folded by the compiler using arbitrary-precision arithmetic and then *converted once* to the destination type; if the result doesn't fit, it's a compile error. That's why `1<<100 >> 98` works while `var x int = 1 << 64` doesn't, and why `0.1+0.2 == 0.3` is `true` for constants.

**Type identity and assignability** (simplified from the spec):

- Every type has an *underlying type* (`type UserID int64` → underlying `int64`).
- Values are assignable when the types are identical, or when at least one side is not a *named* (defined) type and underlying types match, or an untyped constant is representable in the target, or the value implements the interface type. Two *different defined types* are never assignable to each other even with the same underlying type; you must convert.
- Methods belong to the *defined* type. That's why `func (s Status) String()` doesn't exist for a bare `int`, and why you can't add methods to `int` or to a type from another package.

**Integer arithmetic is two's complement**, and the spec defines wraparound for signed overflow (unlike C, where it's undefined behavior). The compiler and runtime don't check; if you need overflow detection use explicit range checks (Exercise 4) or `math/bits` helpers.

**`:=` and inference** are purely compile-time; there's no runtime cost or dynamic typing involved. `%T` and `reflect.TypeOf` recover the static (or, for interfaces, dynamic) type by reading type metadata the compiler emitted.

**Scope resolution** is lexical and done entirely at compile time. That's also why shadowing bugs are compiler-invisible: from the compiler's perspective, the inner `err` is just a different variable.

---

## 7. Common pitfalls & gotchas

1. **Shadowed `err`** with `:=` in an inner block (✅ Example 10). If a function "swallows" an error, look for `:=` inside `if`/`for`/`switch` blocks. Fix: declare with `var` beforehand and use `=`, or return early inside the block. Consider enabling the `shadow` analyzer in CI.
2. **Assigned but never used** still fails the build. `x = 20` doesn't count as a use.
3. **Expecting `const` to be `Object.freeze`.** No constant slices/maps/structs, and initializers must be constant expressions.
4. **`time.Second * n`** with an `int` variable (✅ Example 9). Convert: `time.Duration(n) * time.Second`.
5. **Floats for money.** `int(19.99 * 100)` → `1998` (✅). Use integer minor units (or a decimal library such as `shopspring/decimal` when you need arbitrary precision).
6. **`int64` ids > 2⁵³ into JavaScript** lose precision silently (✅ verified with Node). Use `,string` or string ids.
7. **Silent narrowing.** `int8(300)` → `44`, `uint8(-1)` → `255`, and integer overflow wraps. Range-check untrusted input before converting; `strconv.ParseInt(s, 10, 8)` does the range check for you and returns an error.
8. **`string(n)` for an int.** Compiles, yields a rune (`"A"`), and `go vet` warns. Use `strconv.Itoa(n)`.
9. **Constant integer division:** `const x = 10; var f float64 = x / 4` is `2`. Make one operand a float constant (`10 / 4.0`) or convert a *variable*: `float64(n) / 4`.
10. **`math.MaxUint64` in `fmt.Println`** doesn't compile (✅): the untyped constant defaults to `int`. Convert it explicitly.
11. **Shift in a float context:** `var f float64 = 1 << s` with a non-constant `s` fails: `shifted operand 1 (type float64) must be integer` ✅. Compute with an integer and convert.
12. **Enum zero value = first real value.** If `StatusPending` is `iota` 0, a forgotten field looks "pending". Start with `Unknown`. Also don't reorder `iota` lists that are persisted.
13. **Writing to a nil map** panics; a nil slice is fine. Initialize maps with `make` or a literal.
14. **`len(s)` is bytes,** not characters. `len("héllo") == 6` (JS says 5).
15. **`==` on `NaN`,** and float equality after arithmetic. Use `math.IsNaN` and tolerances.
16. **Comparing `any` values holding uncomparable types panics** (✅): `var a, b any = []int{1}, []int{1}; a == b` → `runtime error: comparing uncomparable type []int`. Maps, slices, and funcs aren't comparable.
17. **`int` vs sized ints in binary/wire formats.** `int` is platform-sized; use `int32`/`int64`/`uint32`… for anything serialized.
18. **`:=` at package level** is a syntax error; use `var`.
19. **Using aliases as "strong types".** `type Alias = int64` adds no safety; use a defined type (`type UserID int64`).
20. **A "missing" JSON field equals the zero value.** If you must distinguish "absent" from "0/false/empty", use a pointer field (`*int`, `*bool`); `new(expr)` (1.26+) makes populating those less noisy.

---

## 8. Best practices & idioms

- **Model the domain with defined types**: `UserID`, `OrderID`, `Money`, `Status`. It costs nothing at runtime and turns argument-order bugs into compile errors. Don't overdo it for local, obvious values.
- **Make the zero value useful** (or at least safe/invalid-by-design for enums). Design structs so `var x T` works.
- **Use `:=` in functions; use `var` for zero values** and for package-level declarations.
- **Keep variable scope small.** Prefer `if v, err := f(); err != nil { … }` to keep `v`/`err` from leaking. Short names for short scopes (`i`, `n`, `err`), descriptive names for long ones.
- **Default to `int`;** use sized types when the size is part of the contract.
- **Validate at the boundary.** Convert untrusted strings to typed values (enums, durations, ports) once at startup or request decode, then pass typed values around.
- **Money = integer minor units** (or a decimal type). Never `float64`.
- **Enums:** `iota` + defined type + `String()` + validation (`UnmarshalText`). Explicit numeric values if persisted. Use `stringer` for large sets.
- **Prefer `strconv` for conversions;** always check the returned error.
- **Use typed constants when a specific type is required** (`time.Duration`); use untyped constants for numeric flexibility (`math.Pi`).
- **Group related constants** in `const ( … )` blocks; export only what callers need.
- **Language rules vs. taste:** the compiler *enforces* unused vars/imports, explicit conversions, and constant representability. *Convention* says "short variable names in small scopes", "zero value should be useful", and "`Unknown` first in enums". I'm giving you an opinion on `uint` avoidance (widely shared, not a rule).

**When NOT to…**

- Don't create a defined type for every primitive; if it has no behavior and no confusion risk, plain `string`/`int` is fine.
- Don't use `iota` for values you don't control (HTTP status codes, protocol opcodes): write the numbers explicitly.
- Don't use `float32` "to save memory" unless you've measured; arithmetic on it loses precision quickly.
- Don't reach for `math/big` unless values really exceed 64 bits; it's allocation-heavy.

---

## 9. Exercises

**1. (Easy) Zero-value tour.** Write a program that declares one variable of each type: `int`, `float64`, `bool`, `string`, pointer, slice, map, `error`, a struct with two fields, and an array `[3]int`, without initializing them, and prints each with `%v` and `%T`. Which ones are `nil`? Then try to write to the map and observe what happens.

**2. (Easy) Fix the compile errors.** This file fails to build. Fix **all four** errors without changing the program's intent, and say what each error message means.

```go
package main

import (
	"fmt"
	"time"
)

func main() {
	retries := 3
	var timeout time.Duration = 2 * time.Second * retries
	ratio := 7 / 2
	var pct float64 = ratio * 100
	var port uint8 = 8080
	count := 0
	fmt.Println(timeout, pct, port)
}
```

**3. (Medium) A `Weekday` enum.** Define `type Weekday int` with `Sunday`…`Saturday` via `iota`. Add `String()` (return `Weekday(9)` for out-of-range values) and `ParseWeekday(string) (Weekday, error)` that is case-insensitive.

**4. (Medium) Checked conversions.** Write `ToInt8(n int) (int8, error)` and `AddInt64(a, b int64) (int64, error)` that return a wrapped `ErrOverflow` (test with `errors.Is`) instead of silently wrapping. Don't use `math/big`.

**5. (Hard) Parse money without floats.** Write `type Money int64` (cents) with `String()` (handle negatives) and `ParseMoney(s string) (Money, error)` accepting `"19.99"`, `"$5"`, `"0.05"`, rejecting `"1.5"`, `"abc"`, and negatives. Use only `strings` and `strconv`. Bonus: add `Money.Percent(pct int64)` that rounds half up using integer math, and explain where the rounding rule matters in a real system.

<details>
<summary>Solutions</summary>

**1.** Same shape as Example 1. `nil`: pointer, slice, map, `error`. `%T` for the `error` prints `<nil>` (an interface with no dynamic type). Writing to the nil map panics with `assignment to entry in nil map`; fix with `m = make(map[string]int)`.

**2.** Compiler output ✅:

```
./main.go:10:30: invalid operation: 2 * time.Second * retries (mismatched types time.Duration and int)
./main.go:12:20: cannot use ratio * 100 (value of type int) as float64 value in variable declaration
./main.go:13:19: cannot use 8080 (untyped int constant) as uint8 value in variable declaration (overflows)
./main.go:14:2: declared and not used: count
```

Fixed:

```go
package main

import (
	"fmt"
	"time"
)

func main() {
	retries := 3
	timeout := 2 * time.Second * time.Duration(retries) // convert the variable
	ratio := 7.0 / 2                                     // float division -> 3.5 (was int 3)
	pct := ratio * 100                                   // float64 * untyped const
	var port uint16 = 8080                               // uint8 max is 255
	fmt.Println(timeout, pct, port)                      // count removed (was unused)
}
```

(Note that `ratio := 7 / 2` compiled but was *integer* division, giving `3`. The compiler flagged the type mismatch further down, but the real logic bug is upstream. That's a typical case where the error points at a symptom.)

**3 + 4 + 5.** One combined program; run ✅ (`go vet` clean):

```go
package main

import (
	"errors"
	"fmt"
	"math"
	"strconv"
	"strings"
)

// ---- Exercise 3: enum ----
type Weekday int

const (
	Sunday Weekday = iota
	Monday
	Tuesday
	Wednesday
	Thursday
	Friday
	Saturday
)

var dayNames = [...]string{"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}

func (d Weekday) String() string {
	if d < Sunday || d > Saturday {
		return "Weekday(" + strconv.Itoa(int(d)) + ")"
	}
	return dayNames[d]
}

func ParseWeekday(s string) (Weekday, error) {
	for i, n := range dayNames {
		if strings.EqualFold(n, s) {
			return Weekday(i), nil
		}
	}
	return 0, fmt.Errorf("unknown weekday %q", s)
}

// ---- Exercise 4: checked conversions ----
var ErrOverflow = errors.New("integer overflow")

func ToInt8(n int) (int8, error) {
	if n < math.MinInt8 || n > math.MaxInt8 {
		return 0, fmt.Errorf("%d does not fit in int8: %w", n, ErrOverflow)
	}
	return int8(n), nil
}

func AddInt64(a, b int64) (int64, error) {
	if (b > 0 && a > math.MaxInt64-b) || (b < 0 && a < math.MinInt64-b) {
		return 0, fmt.Errorf("%d + %d: %w", a, b, ErrOverflow)
	}
	return a + b, nil
}

// ---- Exercise 5: ParseMoney without floats ----
type Money int64

func (m Money) String() string {
	sign := ""
	if m < 0 {
		sign, m = "-", -m
	}
	return fmt.Sprintf("%s$%d.%02d", sign, m/100, m%100)
}

func ParseMoney(s string) (Money, error) {
	s = strings.TrimPrefix(strings.TrimSpace(s), "$")
	whole, frac, hasFrac := strings.Cut(s, ".")
	if hasFrac && len(frac) != 2 {
		return 0, fmt.Errorf("money %q: want exactly 2 decimal places", s)
	}
	w, err := strconv.ParseInt(whole, 10, 64)
	if err != nil || w < 0 {
		return 0, fmt.Errorf("money %q: bad dollars", s)
	}
	var c int64
	if hasFrac {
		if c, err = strconv.ParseInt(frac, 10, 64); err != nil || c < 0 {
			return 0, fmt.Errorf("money %q: bad cents", s)
		}
	}
	return Money(w*100 + c), nil
}

func main() {
	fmt.Println(Wednesday, Weekday(9))
	d, err := ParseWeekday("friday")
	fmt.Println(d, err)
	_, err = ParseWeekday("Funday")
	fmt.Println(err)

	fmt.Println(ToInt8(100))
	v, err := ToInt8(300)
	fmt.Println(v, err, errors.Is(err, ErrOverflow))
	fmt.Println(AddInt64(math.MaxInt64, 1))
	fmt.Println(AddInt64(40, 2))

	for _, in := range []string{"19.99", "$5", "0.05", "1.5", "abc", "-3.00"} {
		m, err := ParseMoney(in)
		fmt.Printf("%-6s -> %v %v\n", in, m, err)
	}
}
```

```
Wednesday Weekday(9)
Friday <nil>
unknown weekday "Funday"
100 <nil>
0 300 does not fit in int8: integer overflow true
0 9223372036854775807 + 1: integer overflow
42 <nil>
19.99  -> $19.99 <nil>
$5     -> $5.00 <nil>
0.05   -> $0.05 <nil>
1.5    -> $0.00 money "1.5": want exactly 2 decimal places
abc    -> $0.00 money "abc": bad dollars
-3.00  -> $0.00 money "-3.00": bad dollars
```

Notes: `ParseMoney` rejects negatives because `strconv.ParseInt("-3", …)` succeeds but `w < 0` is checked. A real system would decide explicitly whether refunds/negatives are representable. Rounding rule (bonus): `Money.Percent` in §5 rounds half up; which rule you choose (half up, half even/banker's) matters for tax and invoicing (line-item vs. invoice-level rounding can differ by a cent), and it should be specified, documented, and tested, since accounting and regulators care.

</details>

---

## 10. Interview Q&A

### Basic

**Q1. What is the zero value of each Go type, and why does Go have zero values?**
Numbers `0`, `bool` `false`, `string` `""`, and `nil` for pointers, slices, maps, channels, functions, and interfaces; arrays and structs are zeroed element/field-wise. Go always initializes memory, which eliminates uninitialized-read bugs and encourages types whose zero value is ready to use (`sync.Mutex`, `bytes.Buffer`).

**Q2. What's the difference between `var x = 1`, `var x int = 1`, and `x := 1`?**
Same result (`int` variable) with different mechanics: the first infers the type, the second states it, the third is a short declaration allowed only inside functions and requiring at least one new variable on the left. `var` works at package level; `:=` doesn't.

**Q3. What does this print, or does it compile?**

```go
const x = 10
var f float64 = x / 4
fmt.Println(f)
```

It compiles and prints `2`. `x` is an untyped integer constant, so `x / 4` is *integer* constant division (`2`), then converted to `float64`. To get `2.5`: `10 / 4.0`, or with a variable `n`, `float64(n) / 4`.

**Q4. Why does `time.Second * n` fail when `n` is an `int` variable, and how do you fix it?**
`time.Duration` is a defined type (`int64` underneath); Go has no implicit conversion between it and `int`, so the operands are mismatched types. Convert: `time.Duration(n) * time.Second`. It works with an untyped constant (`time.Second * 3`) because the constant takes the `Duration` type.

### Intermediate

**Q5. Explain typed vs. untyped constants.**
Untyped constants carry only a kind (integer, float, rune, string, bool, complex), have arbitrary-precision exact arithmetic, and are converted to a concrete type where used, failing at compile time if not representable. They default to `int`, `float64`, `rune`, `string`, etc. when no type is demanded. Typed constants have a fixed type and don't adapt: `const n int = 5; var f float64 = n` fails.

**Q6. What does this print, and why?**

```go
func f() error {
	var err error
	if true {
		_, err := load() // load returns (int, error) and fails
		_ = err
	}
	return err
}
```

`f()` returns `nil`. `:=` inside the `if` block declares a **new** `err` that shadows the outer one, so the outer stays `nil`. Fix: `var v int; v, err = load()`, or handle/return the error inside the block. Default `go vet` doesn't detect it; an opt-in `shadow` analyzer can.

**Q7. How do you implement an enum in Go, and what are its weaknesses?**
A defined integer type plus `iota` constants, with `String()` and validation. Weaknesses: the compiler doesn't prevent `Status(99)`, `switch` isn't checked for exhaustiveness (linters like `exhaustive` can help), and reordering constants changes persisted values. Mitigations: `Unknown` as zero value, explicit values or string serialization for persisted data, and `UnmarshalText` validation.

**Q8. What happens on integer overflow? On integer division by zero? On float division by zero?**
Integer overflow wraps (two's complement, defined by the spec, no panic). Integer division by a zero *variable* panics at runtime (`integer divide by zero`); a constant zero divisor is a compile error. Float division by zero yields `±Inf`/`NaN` without panicking.

### Advanced

**Q9. What's the difference between `type A B` and `type A = B`? When would you use each?**
`type A B` creates a new **defined type** with `B` as its underlying type. It's not assignable to/from `B` without conversion, and it can have its own methods; use it for domain modeling (`UserID`, `Money`). `type A = B` creates an **alias**: the very same type under another name, no new method set; use it for migrations/renames (moving a type between packages) rather than for type safety.

**Q10. Why does `0.1 + 0.2 == 0.3` print `true` in one program and `false` in another?**
With literal constants, the compiler evaluates untyped constant expressions exactly (arbitrary precision), so both sides are exactly `0.3`. With `float64` variables (`a, b := 0.1, 0.2`), arithmetic is IEEE-754 double precision: `0.1 + 0.2` is `0.30000000000000004`. Never compare computed floats with `==`; use a tolerance.

**Q11. What does this print?**

```go
var i8 int8 = 127
i8++
big := int64(300)
fmt.Println(i8, int8(big), uint8(big))
```

`-128 44 44`. Signed overflow wraps to `-128`. Narrowing conversion of a non-constant value truncates to the low 8 bits: `300 = 0x12C`, low byte `0x2C = 44`. (A *constant* `int8(300)` would be a compile error.)

**Q12. Follow-up trap: "So integers wrap. Then why doesn't `var i8 int8 = 128` wrap too?"**
Because `128` there is an untyped **constant**, and the compiler checks that constants are representable in the destination type; it fails to compile with `cannot use 128 (untyped int constant) as int8 value in variable declaration (overflows)`. Wraparound applies to *runtime* arithmetic on variables. The same asymmetry explains why `int8(300)` fails as a constant conversion but `int8(big)` compiles and truncates for a variable. The trap answer "Go silently wraps everything" is wrong; the truth is "the compiler catches constants, the runtime doesn't catch variables".

---

## 11. Cheat sheet

**Declaring**

| Form | Where | Notes |
|---|---|---|
| `var x T` | anywhere | zero value |
| `var x = v` / `var x T = v` | anywhere | |
| `x := v` | **functions only** | ≥1 new var on the left; shadows in inner scopes |
| `const c = v` | anywhere | compile-time; basic types only |
| `type T U` / `type T = U` | package/func | defined type / alias |

**Zero values:** `0`, `false`, `""`, `nil` (pointer/slice/map/chan/func/interface); arrays & structs zeroed recursively.

**Types quick map**

| Need | Use |
|---|---|
| counts, indexes, `len()` | `int` |
| DB BIGINT / ids | `int64` (or defined `UserID int64`) |
| bytes | `byte` (`uint8`) |
| Unicode code points | `rune` (`int32`) |
| ratios, measurements | `float64` |
| money | `int64` minor units (defined type) |
| durations | `time.Duration` |
| flags | `uint8/16/32` + `1 << iota` |
| huge numbers | `*big.Int` |

**Numeric rules:** wraps on overflow · `/` truncates toward zero · `%` sign follows dividend · int ÷ 0 panics · float ÷ 0 → Inf/NaN · float→int truncates · narrowing truncates · `NaN != NaN`.

**Constants:** untyped = exact & adaptive (defaults `int`/`float64`/`rune`/`string`); typed = fixed. Const integer division is integer division. Overflowing constants don't compile.

**`iota`:** resets per `const` block, +1 per line, empty lines repeat the previous expression. `_ = iota` skips. Bit flags: `1 << iota`.

**Conversions:** `T(x)` explicit only · number↔string via `strconv` · `string(int)` is a rune conversion (vet warns) · `[]byte(s)`/`string(b)` copy.

**Compiler-enforced:** unused local var/import · no implicit conversion · `:=` no new vars · constant overflow · non-constant const initializer.

**Not compiler-enforced (be careful):** shadowing · silent runtime overflow/narrowing · invalid enum values · nil-map writes · uncomparable `any ==`.

**Version map**

| Go | Feature |
|---|---|
| 1.13 | signed shift counts |
| 1.18 | `any`, generics (topic 11) |
| 1.21 | `min`, `max`, `clear` builtins |
| 1.22 | `for i := range N`; per-iteration loop variables (module `go ≥ 1.22`) |
| 1.26 | `new(expr)` |

---

## 12. Next up

**03 — Control Flow.** Now that you know how values and types behave, we'll cover how to steer them: `if` with init statements (the scoping you just saw), `for` as Go's only loop (three forms plus `range`, including range-over-int and the loop-variable change), `switch` (no fallthrough by default, expression-less and type switches), labels and `goto`, and a first look at `defer`. The shadowing rules from §3.9 apply to every one of those constructs.