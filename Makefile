CC ?= cc
CROSS_CC ?= clang
BUILD_CFLAGS ?= -O2 -g -Wall -Wextra -Werror

FREEBSD_RELEASE ?= 15.1-RELEASE
FREEBSD_TARGET ?= x86_64-unknown-freebsd15.1
FREEBSD_BASE_URL ?= https://download.freebsd.org/releases/amd64/amd64/$(FREEBSD_RELEASE)/base.txz
FREEBSD_BASE_SHA256 ?= 3768988b151c20f965679062b065c63a977d6bbb9f47fd83695ec2c40790c18f

CACHE_DIR ?= $(HOME)/.cache/sg-2026-0048/$(FREEBSD_RELEASE)-amd64
BASE_TXZ = $(CACHE_DIR)/base.txz
SYSROOT = $(CACHE_DIR)/sysroot
SYSROOT_STAMP = $(SYSROOT)/.ready

.PHONY: all clean
.NOTPARALLEL:

all: exploit poc

exploit: exploit.c Makefile
	@set -eu; \
	case "$$(uname -s)" in \
	FreeBSD) \
		$(CC) $(CPPFLAGS) $(BUILD_CFLAGS) -pthread $(LDFLAGS) \
		    -o "$@" "$<" \
		;; \
	Linux) \
		command -v "$(CROSS_CC)" >/dev/null 2>&1 || \
		    { echo "missing cross compiler: $(CROSS_CC)" >&2; exit 1; }; \
		command -v ld.lld >/dev/null 2>&1 || \
		    { echo "missing linker: ld.lld" >&2; exit 1; }; \
		$(MAKE) "$(SYSROOT_STAMP)"; \
		$(CROSS_CC) --target=$(FREEBSD_TARGET) --sysroot="$(SYSROOT)" \
		    -fuse-ld=lld $(CPPFLAGS) $(BUILD_CFLAGS) -pthread $(LDFLAGS) \
		    -o "$@" "$<" \
		;; \
	*) \
		echo "build on FreeBSD or Linux" >&2; exit 1 \
		;; \
	esac

poc: poc.c Makefile
	@set -eu; \
	case "$$(uname -s)" in \
	FreeBSD) \
		$(CC) $(CPPFLAGS) $(BUILD_CFLAGS) $(LDFLAGS) \
		    -o "$@" "$<" \
		;; \
	Linux) \
		command -v "$(CROSS_CC)" >/dev/null 2>&1 || \
		    { echo "missing cross compiler: $(CROSS_CC)" >&2; exit 1; }; \
		command -v ld.lld >/dev/null 2>&1 || \
		    { echo "missing linker: ld.lld" >&2; exit 1; }; \
		$(MAKE) "$(SYSROOT_STAMP)"; \
		$(CROSS_CC) --target=$(FREEBSD_TARGET) --sysroot="$(SYSROOT)" \
		    -fuse-ld=lld $(CPPFLAGS) $(BUILD_CFLAGS) $(LDFLAGS) \
		    -o "$@" "$<" \
		;; \
	*) \
		echo "build on FreeBSD or Linux" >&2; exit 1 \
		;; \
	esac

$(SYSROOT_STAMP):
	@set -eu; \
	command -v sha256sum >/dev/null 2>&1 || \
	    { echo "missing tool: sha256sum" >&2; exit 1; }; \
	command -v tar >/dev/null 2>&1 || \
	    { echo "missing tool: tar" >&2; exit 1; }; \
	command -v xz >/dev/null 2>&1 || \
	    { echo "missing tool: xz" >&2; exit 1; }; \
	mkdir -p "$(CACHE_DIR)"; \
	if [ -f "$(BASE_TXZ)" ] && \
	    ! printf '%s  %s\n' "$(FREEBSD_BASE_SHA256)" "$(BASE_TXZ)" | \
	    sha256sum -c - >/dev/null 2>&1; then \
		rm -f "$(BASE_TXZ)"; \
	fi; \
	if [ ! -f "$(BASE_TXZ)" ]; then \
		tmp="$(BASE_TXZ).tmp.$$$$"; \
		if command -v curl >/dev/null 2>&1; then \
			curl -fL --retry 3 -o "$$tmp" "$(FREEBSD_BASE_URL)"; \
		elif command -v wget >/dev/null 2>&1; then \
			wget -O "$$tmp" "$(FREEBSD_BASE_URL)"; \
		else \
			echo "missing downloader: curl or wget" >&2; exit 1; \
		fi; \
		printf '%s  %s\n' "$(FREEBSD_BASE_SHA256)" "$$tmp" | \
		    sha256sum -c - >/dev/null; \
		mv -f "$$tmp" "$(BASE_TXZ)"; \
	fi; \
	mkdir -p "$(SYSROOT)"; \
	tar --warning=no-unknown-keyword -xJf "$(BASE_TXZ)" \
	    -C "$(SYSROOT)" ./usr/include ./usr/lib ./lib; \
	touch "$@"

clean:
	rm -f exploit poc
