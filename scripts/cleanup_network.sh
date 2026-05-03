#!/bin/bash

echo "--- Cleaning up Network Namespaces ---"

# Delete namespaces (When deleting a namespace, veth pairs attached to it will be automatically deleted)
sudo ip netns del ns-pca 2>/dev/null || true
sudo ip netns del ns-ra 2>/dev/null || true
sudo ip netns exec ns-rb busybox pkill udhcpd 2>/dev/null || true
sudo ip netns del ns-rb 2>/dev/null || true
sudo ip netns del ns-rc 2>/dev/null || true
sudo ip netns del ns-server 2>/dev/null || true

echo "[OK] Network model completely cleaned up."
