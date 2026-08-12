GO ?= $(shell which go)
OS ?= $(shell $(GO) env GOOS)
ARCH ?= $(shell $(GO) env GOARCH)

GO_VERSION := "1.23"
IMAGE_NAME := "sintef/cert-manager-gandi"
IMAGE_TAG := "0.4.0"

OUT := $(shell pwd)/_out

KUBE_VERSION=1.31.0
ENVTEST_ARCHIVE=envtest-v$(KUBE_VERSION)-$(OS)-$(ARCH).tar.gz
ENVTEST_URL=https://github.com/kubernetes-sigs/controller-tools/releases/download/envtest-v$(KUBE_VERSION)/$(ENVTEST_ARCHIVE)
ENVTEST_SHA256_darwin_amd64=e8a3bc6245dd30597aab163239337cd125194037ac13328798aa17b86aff0cb4
ENVTEST_SHA256_darwin_arm64=9f2d49e16368aa278adaf3802c7f3a3ca73560345e2634f9af13844a3936dc5b
ENVTEST_SHA256_linux_amd64=b72c0c764c797e6b2cfd6d417abdad7b25d4fbc9f8475edeb44c8dd598999b76
ENVTEST_SHA256_linux_arm64=087123cfb6ac48a1002db19df7ee96949b54d34860805a41397bcb4cd0b5d5e4
ENVTEST_SHA256_linux_ppc64le=b881f8b991f4eabfcd61154bdb011966e4e6226d05e06a59a74ac4f34375714d
ENVTEST_SHA256_linux_s390x=84a4e4033deaaa22433560d4e6639511e32df99927dcbd607d0ba3f3b3c44c5c
ENVTEST_SHA256_windows_amd64=192ad978d8f87f1fa0b51c35c8fd8a5c83d179001cb4009056189a2bd3e83091
ENVTEST_SHA256=$(ENVTEST_SHA256_$(OS)_$(ARCH))

ifeq ($(OS),windows)
EXE=.exe
endif

ifeq ($(OS),darwin)
ENVTEST_SHA256_CMD=shasum -a 256
endif
ifeq ($(OS),linux)
ENVTEST_SHA256_CMD=sha256sum
endif

$(shell mkdir -p "$(OUT)")
export TEST_ASSET_ETCD=_test/kubebuilder/etcd$(EXE)
export TEST_ASSET_KUBE_APISERVER=_test/kubebuilder/kube-apiserver$(EXE)
export TEST_ASSET_KUBECTL=_test/kubebuilder/kubectl$(EXE)

test: _test/kubebuilder
	$(GO) test -v .

_test/kubebuilder:
	@set -eu; \
	test -n "$(ENVTEST_SHA256)" && test -n "$(ENVTEST_SHA256_CMD)" || { echo "unsupported envtest platform: $(OS)/$(ARCH)"; exit 1; }; \
	tmp=; \
	mkdir -p _test; \
	curl -fsSL $(ENVTEST_URL) -o $(ENVTEST_ARCHIVE); \
	trap 'rm -f $(ENVTEST_ARCHIVE); rm -rf "$$tmp"' EXIT; \
	printf '%s  %s\n' "$(ENVTEST_SHA256)" "$(ENVTEST_ARCHIVE)" | $(ENVTEST_SHA256_CMD) -c -; \
	tmp="$$(mktemp -d _test/envtest.XXXXXX)"; \
	tar -xzf $(ENVTEST_ARCHIVE) -C "$$tmp"; \
	test -x "$$tmp/controller-tools/envtest/etcd$(EXE)"; \
	test -x "$$tmp/controller-tools/envtest/kube-apiserver$(EXE)"; \
	test -x "$$tmp/controller-tools/envtest/kubectl$(EXE)"; \
	mv "$$tmp/controller-tools/envtest" _test/kubebuilder

clean: clean-kubebuilder

clean-kubebuilder:
	rm -Rf _test/kubebuilder

build:
	docker buildx build --target=image --platform=linux/amd64 --output=type=docker,name=${IMAGE_NAME}:${IMAGE_TAG} --tag=${IMAGE_NAME}:latest --build-arg=GO_VERSION=${GO_VERSION} .

package:
	helm package deploy/cert-manager-webhook-gandi -d charts/
	helm repo index charts/ --url https://bwolf.github.io/cert-manager-webhook-gandi

.PHONY: rendered-manifest.yaml
rendered-manifest.yaml:
	helm template \
        --set image.repository=${IMAGE_NAME} \
        --set image.tag=${IMAGE_TAG} \
        deploy/cert-manager-webhook-gandi > "${OUT}/rendered-manifest.yaml"
