SHELL := /usr/bin/env bash
.DEFAULT_GOAL := quick

.PHONY: quick deps clean

quick:
	bash experiments/run.sh --quick

deps:
	bash experiments/run.sh --deps-only

clean:
	rm -rf build experiments/tmp
