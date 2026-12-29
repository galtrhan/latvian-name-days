.PHONY: all build install clean run test check

OUT_DIR := dist
BINARY  := $(OUT_DIR)/lnd
SRCS    := package.blood main.blood data.blood

all: build

check:
	blood check

test:
	blood test

build: $(BINARY)

$(BINARY): $(SRCS)
	@mkdir -p $(OUT_DIR)
	blood build lnd.main -o $(BINARY)
	strip -s $(BINARY)

install: build
	install -Dm755 $(BINARY) $(HOME)/.local/bin/lnd

run: build
	$(BINARY) $(ARGS)

clean:
	rm -rf $(OUT_DIR) out