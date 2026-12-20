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
AETHER_RELEASE := 0.1002.0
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
LIB := build/librexxae.$(LIBEXT)

.PHONY: repl reference-audit containment all aether-lib binary-test test spec parity inventory check-inventory tracking check-tracking memcheck clean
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

containment: build/test_containment build/test_containment_shared build/test_trusted_service
	./build/test_containment
	./build/test_containment_shared
	./build/test_trusted_service
	python3 tools/check_containment.py --ae $(AE)

spec: build/test_library build/test_require build/test_session build/test_call build/test_cron build/test_port_for build/test_logging build/test_parse build/test_select build/test_routines build/test_functions build/test_execution build/test_function_fixtures build/test_typed build/test_binary_import build/test_binary_shared
	./build/test_library
	./build/test_require
	./build/test_session
	./build/test_call
	./build/test_cron
	./build/test_port_for
	./build/test_logging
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

# The drawing example (examples/draw): an aether-ui window that Rexx scripts,
# in-app and from other processes over the remote wire. It needs an
# aether-ui checkout (UI_DIR, a sibling by default); nothing else in this
# Makefile does. It builds from examples/draw so that its aether.toml supplies
# the platform's link flags. AETHER_UI_WITH_DRIVER=1 links aether-ui's test
# driver (an HTTP control server on AETHER_UI_TEST_PORT) instead of none.
.PHONY: draw
UI_DIR ?= $(abspath ../aether-ui)
DRAW_CONTROL := $(if $(AETHER_UI_WITH_DRIVER),aether_ui_test_server.c,aether_ui_no_control.c)
ifeq ($(UNAME_S),Darwin)
DRAW_BACKEND := aether_ui_macos.m $(DRAW_CONTROL) aether_ui_system_extras.c
export AETHER_DRAW_CFLAGS := -fobjc-arc
export AETHER_DRAW_LINK_FLAGS := -framework AppKit -framework Foundation -framework QuartzCore -framework CoreText -framework ImageIO -framework OpenGL
else
DRAW_BACKEND := aether_ui_gtk4.c $(DRAW_CONTROL) aether_ui_system_extras.c aether_ui_sni.c
export AETHER_DRAW_CFLAGS := $(shell pkg-config --cflags gtk4 epoxy 2>/dev/null)
export AETHER_DRAW_LINK_FLAGS := $(shell pkg-config --libs gtk4 epoxy 2>/dev/null)
endif
DRAW_SRC := $(wildcard examples/draw/*.ae) $(wildcard examples/remote/*.ae)
draw: build/draw/draw

build/draw:
	mkdir -p $@

build/draw/draw: $(DRAW_SRC) $(LIB) | build/draw
	@test -f $(UI_DIR)/ui/module.ae || { echo "no aether-ui checkout at $(UI_DIR); set UI_DIR"; exit 2; }
	cd examples/draw && $(AE) build draw.ae --lib $(abspath .) --lib $(abspath build) --lib $(UI_DIR) \
		$(foreach f,$(DRAW_BACKEND),--extra $(UI_DIR)/backend/$(f)) -o $(abspath $@)


# The remote example: Draw (examples/draw), an aether-ui application
# embedding the compiled library, and controllers in other processes that
# find it by its name through its courier file, or at a port with a key
# reference, and send it Rexx over a sealed wire. `drive` is a controller
# that embeds RexxAE itself; its scripts name the applications they reach
# (ADDRESS "Draw" AS CANVAS). Not part of `make test`; `make remote-test`
# runs the specs, which need no aether-ui, and then the processes
# (tools/test_remote.sh), with Draw headless.
.PHONY: remote remote-test remote-sheet-test
REMOTE_SRC := $(wildcard examples/remote/*.ae) examples/draw/doc.ae
remote: build/draw/draw build/remote/send build/remote/drive build/remote/test_remote build/remote/test_draw_doc

build/remote:
	mkdir -p $@

build/remote/send: examples/remote/send.ae $(REMOTE_SRC) | build/remote
	$(AE) build $< -o $@

build/remote/drive: examples/remote/drive.ae $(REMOTE_SRC) $(LIB) | build/remote
	$(AE) build $< --lib $(abspath build) -o $@

build/remote/test_remote: tests/test_remote.ae $(REMOTE_SRC) $(LIB) | build/remote
	$(AE) build $< --lib $(abspath build) -o $@

build/remote/test_draw_doc: tests/test_draw_doc.ae examples/draw/doc.ae | build/remote
	$(AE) build $< -o $@

remote-test: remote
	./build/remote/test_draw_doc
	./build/remote/test_remote
	sh tools/test_remote.sh build/remote build/draw/draw

# drive reaching Spraedsheet, a sae application, by its name, and Draw
# beside it. Needs a built sae and a spraedsheet checkout (SAE_DIR,
# SPRAEDSHEET_DIR; default beside this one). Exits 3, not 0, when they are
# missing.
remote-sheet-test: remote
	sh tools/test_remote_sheet.sh build/remote build/draw/draw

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
