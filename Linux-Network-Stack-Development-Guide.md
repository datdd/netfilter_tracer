# **Building a Linux Network Stack Development Environment**

## **Using Buildroot and QEMU for Kernel Exploration and Debugging**

This document provides a professional workflow for setting up a lightweight, isolated Linux environment tailored for studying, debugging, and developing the Linux Network Stack using Buildroot and QEMU.

## **1. Prerequisites (Host Setup)**

Perform these steps on a Linux-based host (Ubuntu/Debian recommended).

```bash
sudo apt update  
sudo apt install build-essential libncurses-dev git qemu-system-x86 wget cpio unzip rsync bc
```

## **2. Environment Initialization with Buildroot**

Buildroot automates the generation of a cross-compilation toolchain, a Linux kernel image, and a minimal root filesystem.

### **2.1 Fetching Source Code**

```bash
git clone https://github.com/buildroot/buildroot.git
cd buildroot
```

### **2.2 Basic Configuration**

Load the default configuration for a 64-bit QEMU target:

```bash
make qemu_x86_64_defconfig
```

### **2.3 Customizing Root Filesystem (Target Packages)**

Open the Buildroot configuration menu:

```bash
make menuconfig
```

Navigate and enable the following:

* **Target packages -> Networking applications:** Enable `iproute2`, `tcpdump`, `iptables`.
* **Target packages -> Debugging, profiling and benchmark:** Enable `gdb`.
* **System configuration:** Ensure **Bootloaders -> U-Boot** is **disabled**.

## **3. Kernel Configuration for Networking**

### **3.1 Accessing the Kernel Menu**

```bash
make linux-menuconfig
```

### **3.2 Key Networking & Integration Options**

Enable these options to support the network stack and Shared Folders (9P):

* **Networking support -> Networking options:** Enable TCP/IP networking, Netfilter.
* **Networking support -> Plan 9 Resource Protocol support (9P):** Enable 9P Virtio transport.
* **File systems -> Network File Systems:**
  * Enable 9P2000 support.
  * Enable 9P2000.L (Linux) protocol support.
* **Kernel hacking:** Enable Compile the kernel with debug info.
* **Device Drivers -> Network device support:** Enable Virtio network driver.

## **4. Compilation Lifecycle**

Build the entire system:

```bash
make -j$(nproc)
```

## **5. Execution and Debugging**

### **5.1 Running the Virtual Machine**

Include the `-virtfs` flag if you want to use Shared Folders (see Section 8 for details).

```bash
qemu-system-x86_64 \
    -M pc \
    -kernel output/images/bzImage \
    -drive file=output/images/rootfs.ext2,if=virtio,format=raw \
    -append "root=/dev/vda console=ttyS0" \
    -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
    -virtfs local,path=/path/to/your/host/code,mount_tag=shared_mount,security_model=passthrough,id=shared_mount \
    -nographic
```

### **5.2 Access Credentials**

* **Username:** root  
* **Password:** (None)

## **6. Developing Out-of-tree Kernel Modules**

### **6.1 Specialized Makefile**

```make
obj-m += icmp_tracer.o

BR_PATH = $(HOME)/buildroot  
KDIR    := $(BR_PATH)/output/build/linux-custom  
CROSS   := $(BR_PATH)/output/host/bin/x86_64-buildroot-linux-gnu-  
ARCH    := x86_64

all:  
	$(MAKE) -C $(KDIR) M=$(PWD) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS) modules

clean:  
	$(MAKE) -C $(KDIR) M=$(PWD) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS) clean
```

## **7. Operational Troubleshooting**

* **Exit QEMU:** Press `Ctrl + A`, then `X`.
* **U-Boot Error:** Disable U-Boot in `make menuconfig` under Bootloaders.

## **8. Setting Up Shared Folders (VirtFS/9p)**

Shared Folders allow you to see your host code directly inside the QEMU guest without rebuilding the rootfs.

### **8.1 Prerequisites**

Ensure the Kernel options mentioned in **Section 3.2** are enabled (`CONFIG_NET_9P`, `CONFIG_NET_9P_VIRTIO`, `CONFIG_9P_FS`).

### **8.2 QEMU Configuration**

Add the following parameter to your QEMU startup script:

```bash
--virtfs local,path=<HOST_DIR>,mount_tag=<TAG_NAME>,security_model=passthrough,id=<ID>
```

Example:

```bash
-virtfs local,path=~/workspace/netfilter_tracer,mount_tag=shared_dir,security_model=passthrough,id=shared_dir
```

### **8.3 Mounting in the Guest**

Once the VM is running, mount the tag to a directory:

```bash
mkdir -p /mnt/shared  
mount -t 9p -o trans=virtio shared_dir /mnt/shared
```

### **8.4 Faster Development Loop**

1. **Host:** Modify code and run `make` (cross-compile).  
2. **Guest:** `cd /mnt/shared && insmod your_module.ko`.  
3. **Guest:** Debug with `dmesg` or `gdb`.  
4. **Guest:** `rmmod your_module` before updating.