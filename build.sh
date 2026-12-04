#!/bin/sh
# Build Perl 5.38.2 natively on SCO OpenServer 5.0.7.
#
# Run on the SCO machine, in a writable directory (use /u1, not /).
# Installs to /usr/local/perl-5.38.2 by default, leaving the system Perl
# 5.8.8 in /usr/bin alone. Do not overwrite the system Perl: SCO's own
# tooling depends on it.
#
# Needs a C99 compiler. SCO's stock /usr/gnu/bin/gcc is 2.95.3 and will not
# do; set CC to gcc 3.4.6 or newer:
#
#   CC=/usr/local/bin/gcc-3.4.6 ./build.sh

set -e

SCRIPT_DIR=`cd \`dirname "$0"\` && pwd`
VERSION=5.38.2
TARBALL=perl-${VERSION}.tar.gz
SRCDIR=perl-${VERSION}
PREFIX=${PREFIX:-/usr/local/perl-${VERSION}}
URL=https://www.cpan.org/src/5.0/${TARBALL}

CC="${CC:-/usr/local/bin/gcc-3.4.6}"
export CC
PATH=/usr/local/bin:/usr/gnu/bin:/usr/ccs/bin:/usr/bin:/bin
export PATH

if [ ! -f "$TARBALL" ]; then
    if which curl >/dev/null 2>&1; then
        curl -kLO "$URL" || true
    elif which wget >/dev/null 2>&1; then
        wget --no-check-certificate "$URL" || true
    fi
fi

if [ ! -s "$TARBALL" ]; then
    rm -f "$TARBALL"
    echo "ERROR: could not download $TARBALL."
    echo "The stock OpenServer curl and wget cannot negotiate TLS with modern"
    echo "hosts. Copy it across by other means:"
    echo "  $URL"
    exit 1
fi

rm -rf "$SRCDIR"
gtar xzf "$TARBALL" 2>/dev/null || tar xzf "$TARBALL"
find "$SRCDIR" -name 'PaxHeaders*' -exec rm -rf {} + 2>/dev/null || true

cd "$SRCDIR"

echo "Applying SCO patch..."
patch -p1 < "$SCRIPT_DIR/patches/perl-${VERSION}-sco.patch"

echo "Configuring..."
# -Dlibswanted without pthread: Configure otherwise finds GNU Pth's
#   libpthread in /usr/local/lib and links it, but /usr/local/lib is not on
#   the runtime library search path, so the resulting binary will not load:
#   "dynamic linker: could not open libpthread.so14". We build unthreaded and
#   do not need it.
# Configure is a very large shell script and /bin/sh here is the original
#   Bourne shell. Run it under bash if available; it is markedly faster.
SH=/bin/sh
[ -x /usr/local/bin/bash ] && SH=/usr/local/bin/bash

$SH Configure -des \
    -Dcc="$CC" \
    -Dprefix="$PREFIX" \
    -Dusethreads=n \
    -Dlibswanted="socket ndbm gdbm dbm db malloc ld m crypt sec intl c"

echo "Compiling..."
gmake

echo
echo "Built. Optionally run the test suite (about 15 minutes):"
echo "  gmake test"
echo
echo "Expect around 29 failures out of 2491 (98.8%), none in the core"
echo "language: sockets (no IPv6, no SOCK_CLOEXEC), locale, sub-second"
echo "timers, long-double formatting. See README.md."
echo
echo "To install to $PREFIX:"
echo "  gmake install"
echo
echo "Do NOT install over the system Perl in /usr/bin."
