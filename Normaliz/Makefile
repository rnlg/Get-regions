# Makefile for the ConvexHullNormaliz LibraryLink extension.
#
# Two libraries are built:
#   GmpBootstrap.so       - preloads the system libgmp/libgmpxx into the
#                           global symbol scope (workaround for the GMP
#                           build bundled with the Wolfram kernel, which
#                           is incompatible with libflint/libnormaliz).
#                           Must be loaded *before* ConvexHullNormaliz.
#   ConvexHullNormaliz.so - the actual wrapper over libnormaliz.
#
# Build:   make            -> both .so files in this directory
# Install: make install    -> copies them to
#                             $UserBaseDirectory/SystemAdditions/Libraries/<SystemID>/
# Clean:   make clean
#
# Everything can be overridden, e.g.:
#   make CC=gcc CXX=clang++ WOLFRAM_INCLUDE=/path/to/IncludeFiles/C

CC       ?= gcc
CXX      ?= g++
CFLAGS   ?= -O2 -fPIC -shared
CXXFLAGS ?= -std=c++14 -O2 -fPIC -shared

# libnormaliz is commonly installed in /usr/local; harmless if not used.
LDFLAGS  ?= -L/usr/local/lib
LDLIBS   ?= -lnormaliz -lgmpxx -lgmp

# Location of WolframLibrary.h. Overridable; auto-detected for common
# Linux/macOS installations otherwise.
WOLFRAM_INCLUDE ?= $(firstword \
    $(wildcard /usr/local/Wolfram/Wolfram/*/SystemFiles/IncludeFiles/C) \
    $(wildcard /usr/local/Mathematica/SystemFiles/IncludeFiles/C) \
    $(wildcard /opt/Mathematica/SystemFiles/IncludeFiles/C) \
    $(wildcard /Applications/Mathematica.app/Contents/MacOS))

BOOTSTRAP = GmpBootstrap.so
TARGET    = ConvexHullNormaliz.so

# SKIP_BOOTSTRAP=1  ->  build only ConvexHullNormaliz.so.  Use this when the
# libgmp shipped with Wolfram is already compatible with libflint/libnormaliz
# (i.e. it exports the classic GMP symbol __gmpn_add_nc), so that the GMP
# preload helper is not needed.  makeNormaliz.wls sets this automatically.
ifneq ($(SKIP_BOOTSTRAP),1)
LIBS = $(BOOTSTRAP) $(TARGET)
else
LIBS = $(TARGET)
endif

# Installation directory used by FindLibrary (same layout as
# CCompilerDriver`CreateLibrary, i.e. $UserBaseDirectory/SystemFiles/
# LibraryResources/<SystemID>/).  Overridable, e.g.
#   make install INSTALL_DIR=/path/to/dir
USER_BASE  ?= ${HOME}/.Wolfram
SYSTEMID   ?= $(shell uname -s)-$(shell uname -m | sed -e 's/x86_64/x86-64/' -e 's/aarch64/arm64/')
INSTALL_DIR ?= $(USER_BASE)/SystemFiles/LibraryResources/$(SYSTEMID)

all: $(LIBS)

# Sanity check: fail early if WolframLibrary.h cannot be located.
check-include:
	@test -n "$(WOLFRAM_INCLUDE)" || { echo "error: WolframLibrary.h not found; set WOLFRAM_INCLUDE=/path/to/IncludeFiles/C"; exit 1; }
	@test -f "$(WOLFRAM_INCLUDE)/WolframLibrary.h" || { echo "error: $(WOLFRAM_INCLUDE)/WolframLibrary.h does not exist"; exit 1; }

$(BOOTSTRAP): GmpBootstrap.c check-include
	$(CC) $(CFLAGS) -I$(WOLFRAM_INCLUDE) -o $@ GmpBootstrap.c -ldl

$(TARGET): ConvexHullNormaliz.cpp check-include
	$(CXX) $(CXXFLAGS) -I$(WOLFRAM_INCLUDE) -o $@ ConvexHullNormaliz.cpp $(LDFLAGS) $(LDLIBS)

install: all
	mkdir -p $(INSTALL_DIR)
	cp $(LIBS) $(INSTALL_DIR)/

clean:
	rm -f $(BOOTSTRAP) $(TARGET)

.PHONY: all install clean check-include
