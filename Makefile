.PHONY: all build install clean run

OUT_DIR := dist
BINARY  := $(OUT_DIR)/lnd
SRCS    := lnd.goose data.goose native.c lnd.build

all: build

build: $(BINARY)

$(BINARY): $(SRCS)
	@mkdir -p $(OUT_DIR)
	goose build lnd.goose -o $(BINARY)
	strip -s $(BINARY)

install: build
	install -Dm755 $(BINARY) $(HOME)/.local/bin/lnd

run: build
	$(BINARY) $(ARGS)

clean:
	rm -rf $(OUT_DIR)
