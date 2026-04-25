# =============================================================================
# Dynamic Netfilter Tracer Makefile
# =============================================================================
# This Makefile builds the netfilter_tracer kernel module using Buildroot toolchain
# =============================================================================

# Module Configuration
MODULE_NAME := netfilter_tracer
obj-m += $(MODULE_NAME).o

# Build Configuration (Customize these variables for your environment)
BUILDROOT_PATH ?= $(HOME)/workspace/buildroot
KERNEL_VERSION ?= linux-6.18.7
TARGET_ARCH ?= x86_64

# Derived Paths
KDIR := $(BUILDROOT_PATH)/output/build/$(KERNEL_VERSION)
CROSS_COMPILE := $(BUILDROOT_PATH)/output/host/bin/$(TARGET_ARCH)-buildroot-linux-gnu-
ARCH := $(TARGET_ARCH)

# Build Flags
EXTRA_CFLAGS += -Wall -Wextra
EXTRA_CFLAGS += -DDEBUG
MAKEFLAGS += --no-print-directory

# Kernel Make Parameters
KMAKE := $(MAKE) -C $(KDIR) M=$(PWD) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE)

# =============================================================================
# Build Targets
# =============================================================================

.PHONY: all clean install uninstall info help check-deps

# Default target
all: check-deps
	@echo "Building $(MODULE_NAME) kernel module..."
	$(KMAKE) modules
	@echo "Build completed successfully!"
	@ls -la $(MODULE_NAME).ko

# Clean build artifacts
clean:
	@echo "Cleaning build artifacts..."
	$(KMAKE) clean
	rm -f *.o *.ko *.mod.* .*.cmd *.symvers *.order
	rm -rf .tmp_versions
	@echo "Clean completed!"

# Install module (requires root)
install: all
	@echo "Installing $(MODULE_NAME) module..."
	@if [ $$(id -u) -ne 0 ]; then \
		echo "Error: Installation requires root privileges"; \
		echo "Usage: sudo make install"; \
		exit 1; \
	fi
	insmod $(MODULE_NAME).ko
	@echo "Module installed successfully!"
	@echo "Check status with: lsmod | grep $(MODULE_NAME)"

# Uninstall module (requires root)
uninstall:
	@echo "Uninstalling $(MODULE_NAME) module..."
	@if [ $$(id -u) -ne 0 ]; then \
		echo "Error: Uninstallation requires root privileges"; \
		echo "Usage: sudo make uninstall"; \
		exit 1; \
	fi
	rmmod $(MODULE_NAME) 2>/dev/null || true
	@echo "Module uninstalled successfully!"

# Show build information
info:
	@echo "=============================================================================="
	@echo "$(MODULE_NAME) Kernel Module Build Information"
	@echo "=============================================================================="
	@echo "Module Name:    $(MODULE_NAME)"
	@echo "Kernel Version: $(KERNEL_VERSION)"
	@echo "Target Arch:     $(ARCH)"
	@echo "Buildroot Path: $(BUILDROOT_PATH)"
	@echo "Kernel Source:   $(KDIR)"
	@echo "Cross Compiler:  $(CROSS_COMPILE)gcc"
	@echo "Build Flags:     $(EXTRA_CFLAGS)"
	@echo "=============================================================================="

# Show help
help:
	@echo "=============================================================================="
	@echo "$(MODULE_NAME) Kernel Module Build System"
	@echo "=============================================================================="
	@echo "Available targets:"
	@echo "  all      - Build the kernel module (default)"
	@echo "  clean    - Remove all build artifacts"
	@echo "  install  - Install the module (requires root)"
	@echo "  uninstall- Remove the module (requires root)"
	@echo "  info     - Show build configuration information"
	@echo "  help     - Show this help message"
	@echo "  check-deps- Verify build dependencies"
	@echo ""
	@echo "Environment variables (optional):"
	@echo "  BUILDROOT_PATH - Path to Buildroot installation"
	@echo "  KERNEL_VERSION  - Kernel version string"
	@echo "  TARGET_ARCH     - Target architecture"
	@echo ""
	@echo "Examples:"
	@echo "  make                                    # Build with defaults"
	@echo "  make BUILDROOT_PATH=/opt/buildroot     # Custom Buildroot path"
	@echo "  make KERNEL_VERSION=linux-5.15.0       # Custom kernel version"
	@echo "  sudo make install                       # Install module"
	@echo "=============================================================================="

# Check build dependencies
check-deps:
	@echo "Checking build dependencies..."
	@if [ ! -d "$(KDIR)" ]; then \
		echo "Error: Kernel source directory not found: $(KDIR)"; \
		echo "Please ensure Buildroot is properly configured and built."; \
		exit 1; \
	fi
	@if [ ! -f "$(KDIR)/Makefile" ]; then \
		echo "Error: Kernel Makefile not found: $(KDIR)/Makefile"; \
		echo "Please ensure kernel source is properly prepared."; \
		exit 1; \
	fi
	@if ! command -v "$(CROSS_COMPILE)gcc" >/dev/null 2>&1; then \
		echo "Error: Cross compiler not found: $(CROSS_COMPILE)gcc"; \
		echo "Please ensure Buildroot toolchain is built and available."; \
		exit 1; \
	fi
	@echo "Dependencies check passed!"

# Development targets
debug: EXTRA_CFLAGS += -DDEBUG -g
debug: all

release: EXTRA_CFLAGS += -O2 -DNDEBUG
release: clean all

# Quick rebuild (clean + build)
rebuild: clean all