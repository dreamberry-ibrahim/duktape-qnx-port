# Duktape 2.7.0 port to QNX 8.0 — convenience Makefile.
#
# Prerequisites: QNX SDP 8.0 installed and environment loaded:
#   source <sdp>/qnxsdp-env.sh
#
# The real build logic lives in qnx/build-qnx.sh.

.PHONY: all fetch build build-aarch64 clean

all: build

fetch:
	sh scripts/fetch-upstream.sh

build:
	sh qnx/build-qnx.sh x86_64

build-aarch64:
	sh qnx/build-qnx.sh aarch64le

clean:
	rm -rf build
