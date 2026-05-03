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

Enable these options to support the network stack, namespaces, NAT, and Shared Folders (9P):

* **Networking support -> Networking options:** 
  * Enable TCP/IP networking, Netfilter.
  * Enable Network Namespaces (`CONFIG_NET_NS`).
* **Networking support -> Networking options -> Network packet filtering framework (Netfilter):**
  * **Core Netfilter Configuration:**
    * Enable `Netfilter nf_tables NAT module` (`CONFIG_NFT_NAT`).
    * Enable `Netfilter nf_tables masquerade support` (`CONFIG_NFT_MASQ`).
    * Enable `MASQUERADE target support` under Xtables (`CONFIG_NETFILTER_XT_TARGET_MASQUERADE`).
  * **IP: Netfilter Configuration:**
    * Enable `IPv4 NAT` (`CONFIG_IP_NF_NAT`).
    * Enable `MASQUERADE target support` (`CONFIG_IP_NF_TARGET_MASQUERADE`).
* **Networking support -> Plan 9 Resource Protocol support (9P):** Enable 9P Virtio transport.
* **File systems -> Network File Systems:**
  * Enable 9P2000 support.
  * Enable 9P2000.L (Linux) protocol support.
* **Kernel hacking:** Enable Compile the kernel with debug info.
* **Device Drivers -> Network device support -> Network core driver support:** Enable Virtual ethernet pair device (`CONFIG_VETH`).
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
obj-m += netfilter_tracer.o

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

## **9. Establishing a Virtual Network Topology**

You can simulate complex networks (like a Hub-and-Spoke model) inside the QEMU VM using network namespaces and virtual ethernet (`veth`) pairs.

### **9.1 Running the Network Setup Script**

Once the VM is running and the shared folder is mounted (as described in Section 8), you can execute the setup script:

```bash
cd /mnt/shared/scripts
./qemu_setup_network.sh
```

This script will:
1. Create isolated network namespaces (`ns-pca`, `ns-ra`, `ns-rb`, `ns-rc`, `ns-server`).
2. Link them together using `veth` pairs to form a simulated physical topology.
3. Assign IP addresses and loopback interfaces.
4. Set up default routes, static routes, and NAT/Masquerading for full end-to-end connectivity.

### **9.2 Cleaning Up the Topology**

To reset the network state, you can run the cleanup script:

```bash
./qemu_cleanup_network.sh
```

This will delete all namespaces. Any `veth` interfaces attached to those namespaces will be automatically destroyed by the kernel, cleanly reverting the environment back to its default state.