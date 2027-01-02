# Validated release; README documents requirements and verification status.
# 0.935.0 is a floor move: the worker serves EXPORTed labels through
# std.guest.child's serve_exports and the host's INVOKE, the host-calls-guest
# verb first released in 0.935.0 (aether PR #3802), which stays the floor.
# 0.936.0 is a tracking move, no new primitive needed and no source change.
# 0.939.0 is a tracking move again: nothing here uses the std.http.client
# process-wide pool that 0.939.0 removed (the calculator example, since
# removed, kept a plain request per call), and no source changed.
# 0.941.0 (2026-11-24) is a tracking move again: no new primitive needed and no
# source change; the 0.940.0 client retry and error-wording changes touched
# the calculator example only through its loopback requests.
# 0.944.0 (2026-11-25) is a tracking move again: no new primitive needed and no
# source change; 0.942.0 to 0.944.0 are performance only (actor batching,
# inline std.math scalars, inline slice-view release), none of which changes
# what the engine, its worker or its tests rely on.
# 0.945.0 (2026-11-25) is a tracking move again: no new primitive needed and no
# source change; its macOS cross-build and merge/typechecker fixes (glob import
# binds only exports, a local named like an imported function is E0301) hit
# nothing here.
# 0.946.0 (2026-11-25) is a tracking move again: no new primitive needed and no
# source change. Verified with make test on cachyos (Linux x86_64): EXIT 0. On ghostbsd
# (FreeBSD 15.1) make test stops at the --shared-runtime library build, because the FreeBSD
# release install ships no shared runtime (the same on 0.945.0).
# 0.949.0 (2026-11-28) is a tracking move again: no new primitive needed. The
# string_try_double and string_get_double names became string_try_float and
# string_get_float (0.948.0 made to_float parse at 64 bits, as the doubles did).
# 0.951.0 (2026-11-28) is a tracking move again: no new primitive needed, no source change.
# 0.958.0 (2026-12-01) is a tracking move again: no new primitive needed, no source change; the
# module-level slice var typed-declaration fix touches nothing here.
# 0.984.0 (2026-12-12) is a tracking move again: no new primitive needed.
# 0.985.0 (2026-12-13) is a tracking move again: no new primitive needed.
# 0.1002.0 (2026-12-19) moves the floor: PORT_FOR lowers with std.unicode.lower
# (utf8proc 2.12.0, Unicode 18), first shipped in this release.
# 0.1007.0 (2026-12-20) moves the floor for Vaector alone: aether-ui fa1223f9's
# `import ui` declares its backend per `when target.platform`, first in this
# release, and aether-ui now refuses anything older. The engine needs nothing new.
# 0.1020.0 (2026-12-23) is a tracking move again: no new primitive needed, no source change.
# 0.1023.0 (2026-12-24) is a tracking move again: no new primitive needed, no source change.
# 0.1034.0 (2026-12-26) is a tracking move again: no new primitive needed, no source change.
# 0.1035.0 (2026-12-27) is a tracking move again: no new primitive needed, no source change.
# Vaector's overlays on Windows want its manifest (docs/aether-issues.md).
# 0.1038.0 (2026-12-27) moves the floor: values are copied with json.clone, and
# a whole power of ten is math.pow's, exact since 0.1037.0 (which was never
# published; 0.1038.0 is the same, with no FreeBSD archive).
# 0.1039.0 (2026-12-27) is a tracking move: no source change. It fixes operands
# run or released twice; the C it makes for the engine is what 0.1038.0 made.
# 0.1053.0 (2026-12-31) is a tracking move again: no new primitive needed, no source change.
# 0.1054.0 (2026-12-31) has os.executable_path, which Vaector finds its scripts by.
# 0.1055.0 (2026-12-31) is a tracking move too: no new primitive needed, no source change.
# 0.1059.0 (2027-01-01) is a tracking move too: no new primitive needed, no source change.
# 0.1061.0 (2027-01-02) is a tracking move too: no new primitive needed, no source change.
# 0.1062.0 (2027-01-02) is a tracking move too: no new primitive needed, no source change.
AETHER_RELEASE := 0.1062.0
AETHER_LOCAL := $(abspath build/toolchains/aether-$(AETHER_RELEASE))
AE ?= $(if $(wildcard $(AETHER_LOCAL)/bin/ae),$(AETHER_LOCAL)/bin/ae,ae)
# A local extracted release must resolve its own compiler and stdlib.
ifeq ($(abspath $(AE)),$(AETHER_LOCAL)/bin/ae)
ifeq ($(strip $(AETHER_HOME)),)
export AETHER_HOME := $(AETHER_LOCAL)
endif
endif
# Otherwise the toolchain AE comes from (<prefix>/bin/ae, or a source tree's
# build/ae). The worker tests' sandboxed spawn finds libaether_sandbox.so
# under AETHER_HOME, which `ae run` sets but a program run from here would not.
# The link is followed first: an ae reached through ~/.local/bin/ae would
# otherwise name ~/.local, whose share/aether can be an older install's stdlib
# (ae-x64 had one from 2026-11-08, and every build failed on it).
ifeq ($(strip $(AETHER_HOME)),)
export AETHER_HOME := $(abspath $(dir $(realpath $(shell command -v $(AE))))/..)
endif
# AETHER_HOME is not enough where ae is reached through a symlink or the
# install keeps its libraries elsewhere (~/.aether/current/lib): spawn_socket
# then finds no preload and every worker test is refused. It honours
# AETHER_SANDBOX_PRELOAD first, so name the library beside the libaether
# that `ae cflags --libs` points at, when there is one.
ifeq ($(strip $(AETHER_SANDBOX_PRELOAD)),)
AE_LIBDIR := $(patsubst -L%,%,$(firstword $(filter -L%,$(shell $(AE) cflags --libs 2>/dev/null))))
ifneq ($(wildcard $(AE_LIBDIR)/libaether_sandbox.so),)
export AETHER_SANDBOX_PRELOAD := $(AE_LIBDIR)/libaether_sandbox.so
endif
endif
CC ?= cc
REXXJS ?= ../RexxJS
# The RexxJS commit `make parity` was last green against (RexxJS's main is the
# reference: track its current head). To move it: `git -C ../RexxJS pull
# --ff-only`, `make parity`, then record the commit parity prints here and in
# README.md "Verification and references".
REXXJS_GREEN := 30fce5c60b9d6000e4a1b0892bc9bb1d25517f69
export REXXJS_GREEN
AETHER_CACHE_DIR ?= $(abspath build/cache)
export AETHER_CACHE_DIR
UNAME_S := $(shell uname -s)
LIBEXT := so
RPATH := $$ORIGIN
ifeq ($(UNAME_S),Darwin)
LIBEXT := dylib
RPATH := @loader_path
endif
# Windows (MSYS2, Git Bash): ae writes a .dll whatever -o says, and finds a
# binary import only as lib<mod>.dll or <mod>.dll.
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(UNAME_S)),)
LIBEXT := dll
endif
# The fixtures and sources are UTF-8; Python on Windows would read them as
# the ANSI code page (cp1252) without this.
export PYTHONUTF8 := 1
LIB := build/librexxae.$(LIBEXT)

.PHONY: repl reference-audit containment all aether-lib binary-test test spec parity inventory check-inventory tracking check-tracking memcheck asan clean
all: $(LIB) build/counter build/logging

repl: $(LIB)
	python3 examples/repl.py $(LIB)

aether-lib: build/aether/librexxae.$(LIBEXT)

binary-test: build/test_binary_import build/test_binary_shared
	./build/test_binary_import
	./build/test_binary_shared

build:
	mkdir -p $@

$(LIB): $(wildcard src/*.ae) | build
	$(AE) build --emit=lib src/engine.ae -o $@

# The shared library already carries its Aether runtime dependencies.
build/counter: examples/counter.c include/rexxae.h $(LIB)
	$(CC) -std=c11 -Wall -Wextra -Werror -Iinclude $< -Lbuild -lrexxae -Wl,-rpath,'$(RPATH)' -o $@

# Static logging and a host-supplied clock for CRON_NEXT, from C.
build/logging: examples/logging.c include/rexxae.h $(LIB)
	$(CC) -std=c11 -Wall -Wextra -Werror -Iinclude $< -Lbuild -lrexxae -Wl,-rpath,'$(RPATH)' -o $@

build/test_%: tests/test_%.ae $(wildcard src/*.ae) | build
	$(AE) build $< -o $@

build/test_function_fixtures: tests/function_cases.json

build/test_routines: tests/routine_cases.json tests/reference_migration.json

build/test_select: tests/select_cases.json

build/test_parse: tests/parse_cases.json

build/test_trusted_service: examples/services/config.ae

build/aether:
	mkdir -p $@

# Aether binary consumers can use the same self-contained artifact as C,
# or this variant to share one runtime with other Aether libraries.
build/aether/librexxae.$(LIBEXT): $(wildcard src/*.ae) | build/aether
	$(AE) build --emit=lib --shared-runtime src/engine.ae -o $@

build/test_binary_import: tests/test_binary_import.ae $(LIB)
	$(AE) build $< --lib $(abspath build) -o $@

build/test_binary_shared: tests/test_binary_import.ae build/aether/librexxae.$(LIBEXT)
	$(AE) build $< --lib $(abspath build/aether) -o $@

build/test_containment: tests/test_containment.ae examples/services/config.ae $(LIB)
	$(AE) build $< --lib $(abspath build) -o $@

build/test_containment_shared: tests/test_containment.ae examples/services/config.ae build/aether/librexxae.$(LIBEXT)
	$(AE) build $< --lib $(abspath build/aether) -o $@

# The last is a check of the toolchain, not of RexxAE: std.http refused by
# a sandbox with no tcp grant (Aether 0.1034.0; docs/aether-issues.md).
build/http_sandbox_gate: tests/repros/http_sandbox_gate.ae | build
	$(AE) build $< -o $@

containment: build/test_containment build/test_containment_shared build/test_trusted_service build/http_sandbox_gate
	./build/test_containment
	./build/test_containment_shared
	./build/test_trusted_service
	./build/http_sandbox_gate
	python3 tools/check_containment.py --ae $(AE)

spec: build/test_library build/test_require build/test_session build/test_call build/test_cron build/test_port_for build/test_logging build/test_trace build/test_parse build/test_select build/test_routines build/test_functions build/test_execution build/test_function_fixtures build/test_typed build/test_binary_import build/test_binary_shared
	./build/test_library
	./build/test_require
	./build/test_session
	./build/test_call
	./build/test_cron
	./build/test_port_for
	./build/test_logging
	./build/test_trace
	./build/test_functions
	./build/test_execution
	./build/test_function_fixtures
	./build/test_typed
	./build/test_routines
	./build/test_select
	./build/test_parse
	./build/test_binary_import
	./build/test_binary_shared

test: all spec containment
	python3 tests/test_engine.py $(LIB)
	python3 tests/test_resource_cleanup.py $(LIB)
	python3 tests/test_repl.py $(LIB)
	./build/counter
	./build/logging
	python3 examples/host.py $(LIB)

parity: all build/test_require
	python3 tests/test_require_reference.py $(LIB) $(REXXJS)
	python3 tests/test_engine.py $(LIB) --oracle $(REXXJS)
	python3 tools/tracking.py $(LIB) $(REXXJS) --check

# docs/rexxjs-tracking.md: RexxJS and RexxAE against each other, every
# feature probe run on both engines (tools/tracking.py says how it is read).
tracking: all
	python3 tools/tracking.py $(LIB) $(REXXJS)

check-tracking: all
	python3 tools/tracking.py $(LIB) $(REXXJS) --check

# Characterizes migration gaps; parity above remains a strict equality check.
reference-audit: all
	python3 tools/audit_reference.py $(LIB) --oracle $(REXXJS) --spreadsheet ../spraedsheet --probes tests/reference_update_20261019.json

inventory:
	node tools/inventory.cjs $(REXXJS)

check-inventory:
	node tools/inventory.cjs $(REXXJS) --check

# AddressSanitizer and LeakSanitizer over the native specs, for a host where
# Valgrind cannot run (CachyOS: its stripped ld.so); an extra lane, and
# `make memcheck` stays the gate. Aether's documented route: the two
# variables add the flags to `ae build`'s compile and link. Only the
# generated C is instrumented, not the prebuilt runtime, so a leak inside
# libaether shows with frames that have no names. The specs that load the
# compiled library, the ctypes tests and the C examples are left out: they
# would need the library itself built this way and libasan loaded first.
ASAN_SPECS := library require session call cron port_for logging trace functions execution function_fixtures typed routines select parse
ASAN_FLAGS := -fsanitize=address -fno-omit-frame-pointer -g
# macOS has AddressSanitizer and no LeakSanitizer: asking for leaks there
# stops the program before it starts. MinGW's gcc has neither.
ASAN_LEAKS := $(if $(filter Darwin,$(shell uname -s)),0,1)
build/asan:
	mkdir -p $@
build/asan/test_%: tests/test_%.ae $(wildcard src/*.ae) | build/asan
	AETHER_CFLAGS_EXTRA="$(ASAN_FLAGS)" AETHER_LDFLAGS_EXTRA="-fsanitize=address" $(AE) build $< -o $@
asan: $(addprefix build/asan/test_,$(ASAN_SPECS))
	@for t in $(ASAN_SPECS); do \
		echo "asan: test_$$t"; \
		ASAN_OPTIONS=detect_leaks=$(ASAN_LEAKS):abort_on_error=0:exitcode=99 ./build/asan/test_$$t > build/asan/test_$$t.log 2>&1 \
			|| { tail -40 build/asan/test_$$t.log; echo "asan: test_$$t failed"; exit 1; }; \
	done; echo "asan: $(words $(ASAN_SPECS)) spec executables clean"

memcheck: all spec build/test_containment build/test_containment_shared build/test_trusted_service
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_library
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_require
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_session
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_call
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/counter
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/logging
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_cron
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_port_for
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_logging
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_trace
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_functions
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_execution
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_function_fixtures
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_typed
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_routines
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_select
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_parse
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_binary_import
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_binary_shared
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_containment
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_containment_shared
	valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./build/test_trusted_service

clean:
	rm -rf build

# The drawing example (examples/vaector): an aether-ui window that Rexx scripts,
# in-app and from other processes over the remote wire. It needs an
# aether-ui checkout (UI_DIR, a sibling by default); nothing else in this
# Makefile does. `import ui` brings aether-ui's native backend for this OS
# with it (aether-ui 0a8574c or later, Aether 0.1007.0), so the build names no backend
# files or flags. AETHER_UI_WITH_DRIVER=1 compiles in aether-ui's test driver
# (an HTTP control server on AETHER_UI_TEST_PORT) instead of none; ae build
# takes it as -DAETHER_UI_WITH_DRIVER, not from the environment.
.PHONY: vaector
UI_DIR ?= $(abspath ../aether-ui)
UI_ROOT = $(abspath $(UI_DIR))
# aether-ui's 2D core is a package of its own, ae2d, there as the submodule
# deps/ae2d (aether-ui 4859c0e): a build on aether-ui names both.
UI_LIBS = --lib $(UI_ROOT) --lib $(UI_ROOT)/deps/ae2d
UI_CHECK = test -f $(UI_ROOT)/ui/module.ae || { echo "no aether-ui checkout at $(UI_ROOT); set UI_DIR"; exit 2; }; \
	test -f $(UI_ROOT)/deps/ae2d/aether.toml || { echo "aether-ui's ae2d is not there: run 'git -C $(UI_ROOT) submodule update --init'"; exit 2; }; \
	test -f $(UI_ROOT)/deps/ae2d/vg/test/test_scene_svg.ae || { echo "aether-ui's ae2d is out of date: run 'git -C $(UI_ROOT) submodule update --init'"; exit 2; }
VAECTOR_DRIVER := $(if $(AETHER_UI_WITH_DRIVER),-DAETHER_UI_WITH_DRIVER)
VAECTOR_SRC := $(wildcard examples/vaector/*.ae) $(wildcard examples/remote/*.ae)
vaector: build/vaector/vaector

build/vaector:
	mkdir -p $@

build/vaector/vaector: $(VAECTOR_SRC) $(LIB) | build/vaector
	@$(UI_CHECK)
	$(AE) build examples/vaector/vaector.ae --lib $(abspath .) --lib $(abspath build) $(UI_LIBS) \
		$(VAECTOR_DRIVER) -o $(abspath $@)


# The remote example: Vaector (examples/vaector), an aether-ui application
# embedding the compiled library, listening at a port with a key, and
# build/rexx in other processes: `rexx send --port:vaector ...` sends it Rexx
# over a sealed wire, and `rexx SCRIPT` runs a script on RexxAE that names
# what it reaches (ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR). Not part of
# `make test`; `make remote-test`
# runs the specs, which need no aether-ui, and then the processes
# (tools/test_remote.sh), with Vaector headless.
.PHONY: remote remote-test remote-sheet-test vaector-window-test
# The drawing without its window: what the remote session and the specs
# use, none of which needs aether-ui.
VAECTOR_PURE := examples/vaector/doc.ae examples/vaector/detail.ae examples/vaector/iconset.ae examples/vaector/licences.ae examples/vaector/geom.ae examples/vaector/command.ae examples/vaector/edit.ae examples/vaector/guide.ae examples/vaector/layout.ae examples/vaector/jot.ae examples/vaector/wayround.ae examples/vaector/watch.ae examples/vaector/svgout.ae
REMOTE_SRC := $(wildcard examples/remote/*.ae) $(VAECTOR_PURE)
# The window's own modules, and the specs that need aether-ui's AeVG on the
# module path (never a display): the SVG reader and the painter.
VAECTOR_SPECS := build/remote/test_vaector_doc build/remote/test_vaector_detail build/remote/test_vaector_iconset build/remote/test_vaector_carry build/remote/test_vaector_ask build/remote/test_vaector_layout build/remote/test_vaector_jot build/remote/test_vaector_wayround build/remote/test_vaector_watch build/remote/test_vaector_pointer build/remote/test_vaector_panels build/remote/test_vaector_svg build/remote/test_vaector_paint build/remote/test_vaector_icons build/remote/test_vaector_names
remote: build/remote/test_mcp build/vaector/vaector build/rexx build/remote/test_remote $(VAECTOR_SPECS)

build/remote:
	mkdir -p $@

build/rexx: examples/remote/rexx.ae $(REMOTE_SRC) $(LIB)
	$(AE) build $< --lib $(abspath build) -o $@

build/remote/test_remote: tests/test_remote.ae $(REMOTE_SRC) $(LIB) | build/remote
	$(AE) build $< --lib $(abspath build) -o $@

build/remote/test_mcp: tests/test_mcp.ae examples/remote/mcp.ae | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_doc: tests/test_vaector_doc.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_ask: tests/test_vaector_ask.ae examples/vaector/ask.ae examples/vaector/geom.ae examples/vaector/menus.ae $(LIB) | build/remote
	$(AE) build $< --lib $(abspath build) -o $@

build/remote/test_vaector_carry: tests/test_vaector_carry.ae examples/vaector/carry.ae examples/vaector/snap.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_iconset: tests/test_vaector_iconset.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_detail: tests/test_vaector_detail.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_watch: tests/test_vaector_watch.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_wayround: tests/test_vaector_wayround.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_jot: tests/test_vaector_jot.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_layout: tests/test_vaector_layout.ae $(VAECTOR_PURE) | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_pointer: tests/test_vaector_pointer.ae $(VAECTOR_PURE) examples/vaector/pointer.ae examples/vaector/handles.ae examples/vaector/snap.ae | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_svg: tests/test_vaector_svg.ae $(VAECTOR_PURE) examples/vaector/svgin.ae | build/remote
	@$(UI_CHECK)
	$(AE) build $< --lib $(abspath .) $(UI_LIBS) -o $@

# AeVG with no toolkit linked wants its text-metrics stub.
build/remote/test_vaector_paint: tests/test_vaector_paint.ae $(VAECTOR_PURE) examples/vaector/svgin.ae examples/vaector/paint.ae examples/vaector/markers.ae examples/vaector/letters.ae examples/vaector/photo.ae examples/vaector/picture.ae examples/vaector/handles.ae examples/vaector/snap.ae | build/remote
	@$(UI_CHECK)
	$(AE) build $< --lib $(abspath .) $(UI_LIBS) --extra $(UI_ROOT)/vg/test/text_metrics_stub.c -o $@

build/remote/test_vaector_panels: tests/test_vaector_panels.ae $(VAECTOR_PURE) examples/vaector/settings.ae examples/vaector/props.ae examples/vaector/outline.ae examples/vaector/viewport.ae examples/vaector/picture.ae | build/remote
	$(AE) build $< -o $@

build/remote/test_vaector_icons: tests/test_vaector_icons.ae $(VAECTOR_PURE) examples/vaector/menus.ae examples/vaector/icons.ae examples/vaector/outline.ae examples/vaector/treeview.ae | build/remote
	@$(UI_CHECK)
	$(AE) build $< --lib $(abspath .) $(UI_LIBS) --extra $(UI_ROOT)/vg/test/text_metrics_stub.c -o $@

build/remote/test_vaector_names: tests/test_vaector_names.ae $(VAECTOR_PURE) examples/vaector/names.ae examples/vaector/menus.ae examples/vaector/outline.ae examples/vaector/treeview.ae examples/vaector/iconview.ae | build/remote
	@$(UI_CHECK)
	$(AE) build $< --lib $(abspath .) $(UI_LIBS) --extra $(UI_ROOT)/vg/test/text_metrics_stub.c -o $@

remote-test: remote
	./build/remote/test_vaector_doc
	./build/remote/test_vaector_detail
	./build/remote/test_vaector_iconset
	./build/remote/test_vaector_carry
	./build/remote/test_vaector_ask
	./build/remote/test_vaector_layout
	./build/remote/test_vaector_jot
	./build/remote/test_vaector_wayround
	./build/remote/test_vaector_watch
	./build/remote/test_vaector_pointer
	./build/remote/test_vaector_panels
	./build/remote/test_vaector_svg
	./build/remote/test_vaector_paint
	./build/remote/test_vaector_icons
	./build/remote/test_vaector_names
	./build/remote/test_mcp
	./build/remote/test_remote
	sh tools/test_remote.sh build/rexx build/vaector/vaector

# The specs of all but the painting under Valgrind: nothing lost, and nothing
# read or written that should not be. (Those that paint keep their pictures.)
REMOTE_MEMCHECK := $(filter-out %_paint %_icons,$(VAECTOR_SPECS)) build/remote/test_mcp build/remote/test_remote
.PHONY: remote-memcheck
remote-memcheck: $(REMOTE_MEMCHECK)
	@for t in $(REMOTE_MEMCHECK); do \
		valgrind --leak-check=full --errors-for-leak-kinds=definite --error-exitcode=99 ./$$t > $$t.log 2>&1 \
			|| { tail -40 $$t.log; echo "remote-memcheck: $$t failed"; exit 1; }; \
		echo "remote-memcheck: $$t clean"; \
	done

# The window itself, through aether-ui's test driver: buttons pressed, shapes
# dragged, the saved SVG read back. Rebuilds Vaector with the driver compiled
# in. On Linux it needs xvfb-run; on macOS and Windows the window shows on
# the desktop while it runs. Needs python3; exits 3 without.
vaector-window-test: build/rexx
	$(MAKE) -B build/vaector/vaector AETHER_UI_WITH_DRIVER=1
	sh tools/test_vaector_window.sh build/vaector/vaector

# rexx reaching Spraedsheet, a sae application, at its port with the key
# from its courier file, and Vaector beside it at its port. Needs a built sae and a spraedsheet checkout (SAE_DIR,
# SPRAEDSHEET_DIR; default beside this one). Exits 3, not 0, when they are
# missing.
remote-sheet-test: remote
	sh tools/test_remote_sheet.sh build/rexx build/vaector/vaector

build/test_require: examples/require/modules.ae

# The worker process (worker/, README "Worker process"): a separate
# component with its own build directory. It is built on Aether's std.guest
# (the host's side) and std.guest.child (the worker's); serving exported
# labels (READY and INVOKE) needs the AETHER_RELEASE here, 0.935.0.
# It is not part of `make test`; run it with `make worker-test`.
.PHONY: worker worker-test
worker: build/worker/rexxae-worker

build/worker:
	mkdir -p $@

build/worker/rexxae-worker: worker/worker.ae $(wildcard src/*.ae) | build/worker
	$(AE) build $< -o $@

build/worker/silent: tests/worker_silent.ae | build/worker
	$(AE) build $< -o $@

build/worker/test_worker: tests/test_worker.ae | build/worker
	$(AE) build $< -o $@

worker-test: build/worker/rexxae-worker build/worker/silent build/worker/test_worker
	./build/worker/test_worker
