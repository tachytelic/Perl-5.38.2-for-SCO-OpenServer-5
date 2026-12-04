# Perl 5.38.2 for SCO OpenServer 5

A working build of [Perl](https://www.perl.org/) **5.38.2** for **SCO
OpenServer 5.0.7**, which ships Perl 5.8.8 from 2006.

```
$ /usr/local/perl-5.38.2/bin/perl -v
This is perl 5, version 38, subversion 2 (v5.38.2) built for i386-sco
```

Installs alongside the system Perl rather than replacing it.

## Why

Two reasons.

**Modern OpenSSL cannot be built without it.** OpenSSL 1.1.1 and 3.x open their
`Configure` script with `use 5.10.0;`, and OpenServer ships 5.8.8. That single
line is what stands between this platform and a current TLS stack. Perl is the
first link in the chain:

```
Perl 5.38.2  ->  OpenSSL 3.5.0  ->  OpenSSH with RSA and ECDSA, modern curl, Python TLS
```

**Perl 5.8.8 is from 2006.** Nearly two decades of language features, module
compatibility and bug fixes.

## Install

> **Fresh SCO box?** Install
> [curl with TLS](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5)
> first. The full set of builds is indexed at
> [scoexpert.com](https://scoexpert.com/guides/sco-openserver-5-binaries/).

The prebuilt tarball extracts from `/` into `/usr/local/perl-5.38.2`:

```sh
curl -LO https://github.com/tachytelic/Perl-5.38.2-for-SCO-OpenServer-5/releases/download/v1.0.0/perl-5.38.2-sco.tar.gz
cd / && gunzip -c perl-5.38.2-sco.tar.gz | /usr/bin/tar xf -
/usr/local/perl-5.38.2/bin/perl -v
```

**Do not install over the system Perl in `/usr/bin`.** SCO's own tooling
depends on 5.8.8, and so does anything else on the box built against it. This
build uses a versioned prefix so the two coexist; put
`/usr/local/perl-5.38.2/bin` early in `PATH` when you want the new one.

## Building from source

```sh
CC=/usr/local/bin/gcc-3.4.6 ./build.sh
```

Needs GCC 3.4.6 or newer; SCO's stock 2.95.3 is C89 only.

Upstream still ships `hints/sco.sh`, and it is not vestigial: it detects
`3.2v5.*` as OSR 5, recommends gcc over SCO's own `cc` ("you cannot optimize
with genuine sco cc, miniperl core dumps") and handles dynamic loading. It has
been there since at least 5.10.1 and is still present in 5.38.2.

Two platform issues, both handled by `build.sh`:

**`libpthread` must be excluded from `libswanted`.** Configure finds GNU Pth's
`libpthread` in `/usr/local/lib` and links it, but `/usr/local/lib` is not on
the runtime library search path, so its test binary compiles and then refuses
to load:

```
dynamic linker : ./try : could not open libpthread.so14
```

Anything on this box that auto-detects `-lpthread` will hit the same wall. We
build unthreaded and do not need it.

**One source patch, to `ext/POSIX/POSIX.xs`.** SCO's `<math.h>` has:

```c
#define isgreater(x, y)		(!((x) !> (y)))
```

Those `!>` `!<` `!<>=` are SCO's own IEEE-754 unordered-comparison operators.
SCO's native `cc` understands them; **gcc never has**. `POSIX.xs` uses
`#ifdef isgreater` as a "canary for all the C99 is*<cmp>* macros", assuming
that if the macro exists it can be compiled. The patch undefines those six
under `__GNUC__ && PERL_SCO` so the `not_here()` fallbacks are used, which is
the honest result: those functions genuinely are not available here.

Worth knowing beyond Perl. Any port that touches `isgreater` and friends on
this platform will hit it.

## Test results

`gmake test`: **failed 29 of 2491, 98.84% okay**, in 863 seconds.

Nothing in the core language or the compiler. The failures are the platform
showing its age:

| Group | Count | What |
|---|---|---|
| Sockets | 13 | `IO-Socket-IP`, `Socket/socketpair`, `io/socket`: no IPv6, no `SOCK_CLOEXEC` |
| Regex debug output | 3 | `ext/re/*`, which compare exact debug dumps |
| Timers | 2 | `Time-HiRes` `alarm`/`ualarm`, sub-second resolution |
| MakeMaker metadata | 2 | `min_perl_version`, `several_authors` |
| Float formatting | 1 | `op/sprintf2`, long-double precision |
| Locale | 1 | `run/locale` |
| Other | 7 | `each`, `anyof`, `File-Glob`, `POSIX/math`, TAP formatter, IO |

`ext/POSIX/t/math.t` fails by design after the patch above:
`POSIX::isless not implemented on this architecture`. That is the `not_here()`
fallback working correctly.

## Licence

The build script and patch here are MIT, see [LICENSE](LICENSE). Perl itself is
under its own licence (Artistic or GPL), see the `Copying` and `Artistic` files
in the upstream tarball.
