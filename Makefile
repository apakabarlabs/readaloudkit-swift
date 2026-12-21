SERVED_WORK = https://apakabar.fm/api/v1/shadowing/works/shakespeare-sonnets
SERVED_BUILD = parakeet-tdt-0.6b-v3-sherpa-int8
RESOURCES = Tests/ReadAloudKitTests/Resources
FETCH = curl --fail --silent --show-error

.DEFAULT_GOAL := build

.PHONY: build test test-build docs comments lint lint-fix format install install-tools served sync-yaml

sync-yaml:
	mkdir -p ../readaloudkit-python/tests/cases
	cp $(addprefix $(RESOURCES)/,letter_tests.yaml quirks_tests.yaml served_hearing.json spoken_words_tests.yaml tokenizer_tests.yaml tracker_tests.yaml) ../readaloudkit-python/tests/cases/
	mkdir -p ../readaloudkit-kotlin/src/test/resources
	cp Tests/ReadAloudKitTests/Resources/*.yaml Tests/ReadAloudKitTests/Resources/*.json ../readaloudkit-kotlin/src/test/resources/

build: lint test-build test docs
	swift build

TEST_TOOLS_VERSION = v0.1.0
TEST_LIMITER = .build/$(TEST_TOOLS_VERSION)/time-limit

$(TEST_LIMITER):
	GOBIN="$(CURDIR)/$(@D)" go install github.com/botforge-pro/time-limit@$(TEST_TOOLS_VERSION)

test: $(TEST_LIMITER)
	'$(TEST_LIMITER)' 560 $(MAKE) test-run

.PHONY: test-run benchmark benchmark-run
test-run:
	swift test --skip alignmentTiming $(if $(TEST),--filter $(TEST))

benchmark: $(TEST_LIMITER)
	'$(TEST_LIMITER)' 560 $(MAKE) benchmark-run

benchmark-run:
	swift test --filter alignmentTiming

test-build:
	swift build --build-tests

docs:
	swift package --allow-writing-to-directory .build/docc generate-documentation \
		--target ReadAloudKit --output-path .build/docc \
		--warnings-as-errors \
		--transform-for-static-hosting \
		--hosting-base-path readaloudkit-swift

comments:
	commentcensor .

lint: comments
	swiftlint --strict
	swift-format lint --strict --recursive Sources Tests Package.swift

lint-fix:
	$(MAKE) format

format:
	swift-format format --in-place --recursive Sources Tests Package.swift

install-tools:
	brew install swiftlint swift-format
	python3 -m pip install --quiet --upgrade git+https://github.com/botforge-pro/commentcensor.git

install:
	$(MAKE) install-tools

served:
	$(FETCH) $(SERVED_WORK)/alignment/shakespeare/18/ -o $(RESOURCES)/served_alignment.json
	$(FETCH) $(SERVED_WORK)/hearing/$(SERVED_BUILD)/ -o $(RESOURCES)/served_hearing.json
