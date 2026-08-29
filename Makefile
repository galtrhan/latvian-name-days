.PHONY: all build install clean run

TPC_HOME  ?= $(HOME)/.local/share/typephp/tpc
PHP_HOME  ?= $(HOME)/.local/share/typephp/php
PHPX_HOME ?= $(TPC_HOME)/vendor/swoole/phpx
OUT_DIR   := dist
BINARY    := $(OUT_DIR)/lnd
TPC_FLAGS ?= -O2 --lto --php-version 8.5 --no-progress
export LD_LIBRARY_PATH := $(PHP_HOME)/lib:$(PHPX_HOME)/lib:$(LD_LIBRARY_PATH)

all: build

build: $(BINARY)

$(BINARY): lnd.php data.php project.yml
	@mkdir -p $(OUT_DIR)
	cd "$(TPC_HOME)" && \
		PHP_HOME="$(PHP_HOME)" PHPX_HOME="$(PHPX_HOME)" \
		./tpc "$(CURDIR)/project.yml" $(TPC_FLAGS) -o "$(CURDIR)/$(BINARY)"
	strip -s "$(BINARY)"

install: build
	install -Dm755 $(BINARY) $(HOME)/.local/bin/lnd

run: build
	$(BINARY) $(ARGS)

clean:
	rm -rf $(OUT_DIR) build
