# Netfilter Tracer Kernel Module

A dynamic Linux kernel module for advanced network packet tracing using netfilter hooks with configurable filtering capabilities.

## Overview

The Netfilter Tracer is a high-performance kernel module that intercepts network packets at various netfilter hook points and provides detailed logging based on configurable filters. It supports multiple protocols, IP filtering, and operates at both Layer 2 (Bridge) and Layer 3 (IPv4) levels.

### Features

- **Dynamic Hook Selection**: Choose from 5 netfilter hook points
- **Multi-Protocol Support**: Filter by ICMP (1), TCP (6), UDP (17), or all protocols (0)
- **IP Filtering**: Filter packets by source and/or destination IP addresses
- **Layer Support**: Operate at Layer 3 (IPv4) or Layer 2 (Bridge)
- **High Performance**: Optimized packet processing path with early returns
- **Real-time Logging**: Detailed packet information logged to kernel log
- **Runtime Configuration**: Module parameters can be set at load time

## Requirements

- Linux kernel with netfilter support
- Buildroot toolchain (for cross-compilation)
- Kernel development headers
- Root privileges for module installation

## Installation

### Prerequisites

1. **Buildroot Setup**:
   ```bash
   # Ensure Buildroot is properly configured with kernel sources
   cd /path/to/buildroot
   make linux-headers
   ```

2. **Kernel Sources**:
   - Ensure kernel sources are available at: `$BUILDROOT_PATH/output/build/linux-6.18.7/`
   - Kernel must be configured with netfilter support

### Building the Module

1. **Clone or navigate to the module directory**:
   ```bash
   cd /path/to/netfilter_tracer
   ```

2. **Configure Buildroot Path** (if different from default):
   ```bash
   export BUILDROOT_PATH=/path/to/your/buildroot
   ```

3. **Build the module**:
   ```bash
   make
   ```

4. **Verify build**:
   ```bash
   ls -la netfilter_tracer.ko
   ```

### Alternative Build Options

```bash
# Custom Buildroot path
make BUILDROOT_PATH=/opt/buildroot

# Custom kernel version
make KERNEL_VERSION=linux-5.15.0

# Debug build with extra symbols
make debug

# Optimized release build
make release

# Clean and rebuild
make rebuild
```

## Usage

### Module Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `hook_num` | int | 2 | Netfilter hook point (0-4) |
| `layer` | int | 3 | Network layer (2=Bridge, 3=IPv4) |
| `proto` | int | 1 | Protocol filter (0=All, 1=ICMP, 6=TCP, 17=UDP) |
| `src_ip` | string | "" | Source IP filter (e.g., "192.168.1.2") |
| `dst_ip` | string | "" | Destination IP filter (e.g., "192.168.4.2") |

### Hook Points

| Number | Hook Point | Description |
|--------|------------|-------------|
| 0 | PREROUTING | Incoming packets before routing |
| 1 | INPUT | Packets destined for local system |
| 2 | FORWARD | Packets being forwarded (default) |
| 3 | OUTPUT | Packets originating from local system |
| 4 | POSTROUTING | Outgoing packets after routing |

### Loading the Module

#### Basic Usage
```bash
# Load with default settings (FORWARD hook, ICMP protocol)
sudo insmod netfilter_tracer.ko
```

#### Custom Hook Point
```bash
# Monitor all incoming packets at PREROUTING
sudo insmod netfilter_tracer.ko hook_num=0 proto=0
```

#### Protocol Filtering
```bash
# Monitor only TCP traffic
sudo insmod netfilter_tracer.ko proto=6

# Monitor only UDP traffic
sudo insmod netfilter_tracer.ko proto=17

# Monitor all protocols
sudo insmod netfilter_tracer.ko proto=0
```

#### IP Filtering
```bash
# Monitor traffic from specific source IP
sudo insmod netfilter_tracer.ko src_ip="192.168.1.100"

# Monitor traffic to specific destination IP
sudo insmod netfilter_tracer.ko dst_ip="8.8.8.8"

# Monitor traffic between two specific IPs
sudo insmod netfilter_tracer.ko src_ip="192.168.1.100" dst_ip="8.8.8.8"
```

#### Layer Selection
```bash
# Operate at Layer 2 (Bridge level)
sudo insmod netfilter_tracer.ko layer=2

# Operate at Layer 3 (IPv4 level - default)
sudo insmod netfilter_tracer.ko layer=3
```

#### Complex Examples
```bash
# Monitor TCP traffic from 192.168.1.100 at INPUT hook
sudo insmod netfilter_tracer.ko hook_num=1 proto=6 src_ip="192.168.1.100"

# Monitor all protocols at POSTROUTING for destination 8.8.8.8
sudo insmod netfilter_tracer.ko hook_num=4 proto=0 dst_ip="8.8.8.8"
```

### Monitoring Output

Once loaded, monitor the kernel log for packet traces:

```bash
# Real-time monitoring
sudo dmesg -w

# Or check recent messages
sudo dmesg | grep "Netfilter Tracer"
```

#### Sample Output
```
Netfilter Tracer v2.0 Loaded | Hook:FORWARD(2) Layer:IPv4 Proto:1 Src:ALL Dst:ALL
TRACE [Hook:2 PF:2]: Proto=1 | Src: 192.168.1.100 -> Dst: 8.8.8.8 | Len: 84
TRACE [Hook:2 PF:2]: Proto=6 | Src: 192.168.1.100 -> Dst: 74.125.224.72 | Len: 1500
```

### Unloading the Module

```bash
sudo rmmod netfilter_tracer
```

## Makefile Commands

| Command | Description |
|---------|-------------|
| `make` | Build the module (default) |
| `make clean` | Remove build artifacts |
| `make install` | Build and install module (requires root) |
| `make uninstall` | Remove module (requires root) |
| `make info` | Show build configuration |
| `make help` | Display help information |
| `make check-deps` | Verify build dependencies |
| `make debug` | Build with debug flags |
| `make release` | Build optimized release version |
| `make rebuild` | Clean and rebuild |

## Troubleshooting

### Common Issues

#### 1. Build Errors
```
Error: Kernel source directory not found
```
**Solution**: Ensure Buildroot is properly configured and kernel sources are available.

#### 2. Module Load Errors
```
insmod: ERROR: could not insert module: Operation not permitted
```
**Solution**: Use `sudo` or run as root.

#### 3. Hook Registration Failure
```
Tracer: Failed to register netfilter hook: -22
```
**Solution**: Check if another module is using the same hook point.

#### 4. Invalid Parameters
```
Tracer: Invalid hook_num 5 (must be 0-4)
```
**Solution**: Use valid parameter ranges (hook_num: 0-4, layer: 2-3, proto: 0-255).

### Debug Mode

For debugging, build with debug symbols:
```bash
make debug
sudo insmod netfilter_tracer.ko
sudo dmesg -w
```

### Performance Considerations

- The module is optimized for high-throughput environments
- Use specific filters to reduce unnecessary packet processing
- Monitor system load if tracing high-traffic interfaces

## Technical Details

### Architecture

The module operates by:
1. Registering a netfilter hook at the specified hook point
2. Intercepting packets in the kernel network stack
3. Applying configured filters (protocol, source IP, destination IP)
4. Logging matching packets with detailed information
5. Allowing packets to continue through the network stack

### Packet Processing Flow

```
Packet arrives → Hook registration → Filter checks → Logging → Continue processing
```

### Performance Optimizations

- **Early Returns**: Packets that don't match filters are rejected immediately
- **Binary IP Comparison**: Pre-compiled IP addresses for fast comparison
- **Minimal Overhead**: Optimized for minimal impact on network performance
- **Kernel-friendly**: Uses `unlikely()` macros for error conditions

### Memory Usage

- Static memory allocation (no dynamic memory allocation)
- Minimal memory footprint (~12KB module size)
- No per-packet memory allocations

## Security Considerations

- Module requires root privileges for installation
- Logs may contain sensitive network information
- Use appropriate filtering to avoid excessive logging
- Consider log rotation for long-term deployments

## Contributing

To contribute to this project:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the GPL v2 License - see the module source for details.

## Version History

- **v2.0**: Advanced filtering, hook conversion, improved documentation
- **v1.0**: Initial ICMP-only tracer implementation

## Support

For issues and questions:
1. Check the troubleshooting section
2. Review kernel logs with `dmesg`
3. Verify parameter values and ranges
4. Test with minimal configuration first

## Quick Reference

```bash
# Build
make

# Load with defaults
sudo insmod netfilter_tracer.ko

# Monitor
sudo dmesg -w

# Test with ping
ping 8.8.8.8

# Unload
sudo rmmod netfilter_tracer

# Clean
make clean
```

---

**Note**: This module modifies kernel network behavior. Use with caution in production environments.
