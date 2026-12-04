# Normaliz bridge for GetRegions

A clean [Wolfram LibraryLink](https://reference.wolfram.com/language/guide/WOLFFunctions.html)
wrapper around **libnormaliz**, used by `GetRegions` as an alternative to
`ConvexHullMesh` for computing the normal fan of a Newton polytope
(`InnerNormals[pts, Method->"normaliz"]`).

## Files

| File                     | Role                                                            |
|--------------------------|-----------------------------------------------------------------|
| `ConvexHullNormaliz.cpp` | LibraryLink wrapper: `NormalizInnerNormals[pts]` → normals      |
| `GmpBootstrap.c`         | Helper that preloads the *system* GMP before libnormaliz loads  |
| `Makefile`               | Builds both shared objects (`make`)                              |
| `makeNormaliz.wls`       | One-shot build + self-test + install (`wolframscript`)          |
| `Backup/`                | Original (pre-refactor) versions of the files                   |

## Why two libraries? (the "bootstrap")

The Wolfram kernel ships its **own** build of `libgmp` inside
`SystemFiles/Libraries/`. That build is compiled from GMP *master* and only
exports CPU-dispatched internal symbols (`__gmpn_add_nc_x86_64`, …) — it does
**not** export the classic symbol `__gmpn_add_nc`.

`libnormaliz` → `libflint` → `libgmp`. A libflint built against classic GMP
needs `__gmpn_add_nc`, so loading libnormaliz inside the kernel fails with:

```
undefined symbol: __gmpn_add_nc
```

`GmpBootstrap` solves this with a C **constructor** that, at load time,
`dlopen`s the *system* `libgmp`/`libgmpxx` with `RTLD_NOW | RTLD_GLOBAL`.
Because it is loaded first, every GMP symbol resolved by later-loaded
libraries (libflint/libnormaliz) binds to the system copy.

**Loading order is mandatory:**

```wolfram
LibraryLoad[FindLibrary["GmpBootstrap"]]     (* first  *)
LibraryLoad[FindLibrary["ConvexHullNormaliz"]]; (* second *)
```

`GetRegions.wl` already does this automatically; the user does not need to.

## Build

Prerequisites (Debian/Ubuntu):

```
sudo apt install libnormaliz-dev libflint-dev libgmp-dev libgmpxx-dev
```

Then, from this directory:

```
wolframscript makeNormaliz.wls
```

which will:
1. **check whether Wolfram's own `libgmp` is compatible with `libflint`**
   (i.e. whether it exports the classic symbol `__gmpn_add_nc` that
   `libnormaliz` needs);
2. compile `ConvexHullNormaliz.so`, and `GmpBootstrap.so` **only if** that
   check says the kernel's GMP is not compatible;
3. load them in a test kernel and check a known 2-D case;
4. install the built library(ies) to
   `$UserBaseDirectory/SystemFiles/LibraryResources/<system>/`
   (the directory `FindLibrary` searches).

After that, in a **new** Wolfram session:

```wolfram
<<GetRegions`
InnerNormals[{{0,0},{1,0},{0,1}}]                     (* Method -> "normaliz" by default *)
InnerNormals[pts, Method -> "qhull"]                  (* fall back to ConvexHullMesh *)
```

## Verification / debugging

```wolfram
FindLibrary["GmpBootstrap"]       (* must not be $Failed *)
FindLibrary["ConvexHullNormaliz"]
Head@GetRegions`NormalizInnerNormals   (* LibraryFunction, not Symbol *)
```

To inspect the actual libnormaliz output for a case:

```wolfram
GetRegions`NormalizInnerNormals[{{0,0,0},{1,0,0},{0,1,0},{0,0,1},{1,1,1}}]
```

## Notes on sign convention

libnormaliz's `SupportHyperplanes` returns outward normals with the same
orientation as Qhull's `Fv`, so both methods produce identical normal sets for
the same point configuration.
