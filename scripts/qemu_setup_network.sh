#!/bin/sh

# Stop script if any error occurs
set -e

echo "--- Starting Hub-and-Spoke model setup on QEMU ---"

# 1. Initialize Namespaces
ip netns add ns-pca
ip netns add ns-ra
ip netns add ns-rb
ip netns add ns-rc
ip netns add ns-server

# 2. Create and connect veth pairs (virtual cables)
ip link add v-pca type veth peer name v-ra1
ip link set v-pca netns ns-pca
ip link set v-ra1 netns ns-ra

ip link add v-ra0 type veth peer name v-rb0
ip link set v-ra0 netns ns-ra
ip link set v-rb0 netns ns-rb

ip link add v-rb1 type veth peer name v-rc0
ip link set v-rb1 netns ns-rb
ip link set v-rc0 netns ns-rc

ip link add v-rc1 type veth peer name v-server
ip link set v-rc1 netns ns-rc
ip link set v-server netns ns-server

echo "[OK] Network nodes connected."

# 3. Configure IP and enable Interface
# PC-A
ip netns exec ns-pca ip addr add 192.168.1.2/24 dev v-pca
ip netns exec ns-pca ip link set v-pca up
ip netns exec ns-pca ip link set lo up

# Router-A
ip netns exec ns-ra ip addr add 192.168.1.1/24 dev v-ra1
ip netns exec ns-ra ip addr add 10.0.1.10/24 dev v-ra0
ip netns exec ns-ra ip link set v-ra1 up
ip netns exec ns-ra ip link set v-ra0 up
ip netns exec ns-ra ip link set lo up

# Router-B (Hub)
ip netns exec ns-rb ip addr add 10.0.1.1/24 dev v-rb0
ip netns exec ns-rb ip addr add 10.0.2.1/24 dev v-rb1
ip netns exec ns-rb ip link set v-rb0 up
ip netns exec ns-rb ip link set v-rb1 up
ip netns exec ns-rb ip link set lo up

# Router-C
ip netns exec ns-rc ip addr add 10.0.2.10/24 dev v-rc0
ip netns exec ns-rc ip addr add 192.168.4.1/24 dev v-rc1
ip netns exec ns-rc ip link set v-rc0 up
ip netns exec ns-rc ip link set v-rc1 up
ip netns exec ns-rc ip link set lo up

# FTP-Server
ip netns exec ns-server ip addr add 192.168.4.2/24 dev v-server
ip netns exec ns-server ip link set v-server up
ip netns exec ns-server ip link set lo up

echo "[OK] IP addresses assigned."

# 4. Configure Routing (Error fixing section)
# Default Gateway for end devices
ip netns exec ns-pca ip route add default via 192.168.1.1
ip netns exec ns-server ip route add default via 192.168.4.1

# Enable IP Forwarding
ip netns exec ns-ra sysctl -w net.ipv4.ip_forward=1 > /dev/null
ip netns exec ns-rb sysctl -w net.ipv4.ip_forward=1 > /dev/null
ip netns exec ns-rc sysctl -w net.ipv4.ip_forward=1 > /dev/null

# --- IMPORTANT UPDATE SECTION ---

# A. Default Routes for Spoke Routers (To find path to Hub)
ip netns exec ns-ra ip route add default via 10.0.1.1
ip netns exec ns-rc ip route add default via 10.0.2.1

# B. Static Routes for Hub Router (To find path down to LANs)
ip netns exec ns-rb ip route add 192.168.1.0/24 via 10.0.1.10
ip netns exec ns-rb ip route add 192.168.4.0/24 via 10.0.2.10

# -------------------------------

# 5. Configure NAT (Masquerade)
ip netns exec ns-ra iptables -t nat -A POSTROUTING -o v-ra0 -j MASQUERADE
ip netns exec ns-rc iptables -t nat -A POSTROUTING -o v-rc0 -j MASQUERADE

echo "--- Complete! Full system network connectivity established ---"
