# Ftrace Tutorial: Tracing the Linux Network Stack

## 1. Manual Setup via tracefs

Ftrace uses a virtual file system to communicate with user space. You need to follow these steps in order to set it up manually:

### Step 1: Mount and Navigate to the Tracing Directory
```bash
# Mount tracefs if it is not already mounted
mount -t tracefs nodev /sys/kernel/tracing

# Change to the tracing directory so that echo/cat commands work correctly
cd /sys/kernel/tracing
```
*Note: If you are using an older kernel (before 4.1), the path is `/sys/kernel/debug/tracing`.*

### Step 2: Configure the Tracer
Check the available tracers by running `cat available_tracers`. Then, select the `function_graph` tracer to visualize the function call flow as a tree:
```bash
echo function_graph > current_tracer
```

### Step 3: Record and View Data
```bash
# Start tracing
echo 1 > tracing_on

# Perform the action you want to trace (e.g., ping from another machine through the router)
# ping -c 1 192.168.4.2

# Stop tracing
echo 0 > tracing_on

# View the results (first 50 lines)
cat trace | head -n 50
```

---

## 2. Filtering Techniques for the Network Stack

Without filtering, ftrace records every kernel activity (such as the scheduler, timers, interrupts, etc.), which will overflow the ring buffer almost immediately and make the trace unreadable.

### Filter by Function Name (Globbing)
Track only functions starting with `ip_` or `netif_`:
```bash
# Overwrite the filter with ip_*
echo 'ip_*' > set_ftrace_filter

# Append netif_* to the filter
echo 'netif_*' >> set_ftrace_filter
```

### Trace a Specific Execution Flow (Forwarding)
To understand how a packet traverses the router, focus on the `ip_forward` function. The following command tells the `function_graph` tracer to only draw the call graph for this specific function and its child functions:
```bash
echo ip_forward > set_graph_function
```

### Filter by Process ID (PID)
If you are running a specific application to send packets, you can filter by its PID to reduce noise:
```bash
echo $YOUR_PID > set_ftrace_pid
```

---

## 3. Using trace-cmd and KernelShark

This is a more professional and robust approach that allows you to collect trace data on the target machine (QEMU) and analyze it graphically on your host machine.

### On QEMU (Using trace-cmd)
The `trace-cmd` tool must be built into your QEMU Root Filesystem. To enable it in Buildroot:
1. Run `make menuconfig`
2. Navigate to **Target packages** -> **Debugging, profiling and benchmark**
3. Enable **`trace-cmd`**

Once enabled and your system is rebuilt, you can quickly record data without manually interacting with the tracefs files:
```bash
# Record the function graph for ip_forward and save it to trace.dat
trace-cmd record -p function_graph -g ip_forward
```

### On the Host Machine (Using KernelShark)
After recording, the command generates a `trace.dat` file. Copy this file to your personal computer and open it with **KernelShark**.
* **Graphical Interface:** Visualizes exactly which packets are processed on which CPU at what specific time.
* **Flow Analysis:** You can clearly see the execution sequence. For example: `netif_receive_skb` -> `ip_rcv` -> `ip_forward` -> `ip_output`.

---

## Pro Tip: Verifying Kernel Configuration

If you encounter errors when trying to mount or set up ftrace, check if your Kernel has the necessary features enabled by inspecting your kernel configuration (`.config`) in Buildroot via `make linux-menuconfig`:

* `CONFIG_FUNCTION_TRACER=y`
* `CONFIG_FUNCTION_GRAPH_TRACER=y`
* `CONFIG_DYNAMIC_FTRACE=y` (Highly recommended to reduce performance overhead when tracing is disabled)

> [!TIP]
> If you are unsure where to find a specific kernel configuration option in `make linux-menuconfig`, you can search for it by name at [kernelconfig.io](https://www.kernelconfig.io/).