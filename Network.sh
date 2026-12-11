#!/bin/bash

set -e

# Must run as root
if [[ $EUID -ne 0 ]]; then
   echo "Please run as root (sudo ./configure_network.sh)"
   exit 1
fi

echo "Detecting physical ethernet adapters..."

# Get physical ethernet interfaces (exclude loopback & virtual)
mapfile -t adapters < <(ls /sys/class/net | while read iface; do
    if [[ "$iface" != "lo" ]] && \
       [[ -d "/sys/class/net/$iface/device" ]] && \
       [[ "$(cat /sys/class/net/$iface/type)" -eq 1 ]]; then
        echo "$iface"
    fi
done)

if [[ ${#adapters[@]} -lt 2 ]]; then
    echo "Error: Less than 2 physical ethernet adapters found."
    exit 1
fi

ETH1="${adapters[0]}"
ETH2="${adapters[1]}"

echo "First adapter (DHCP):  $ETH1"
echo "Second adapter (Static, no gateway/DNS): $ETH2"

# Prompt for NIC 2 IP address
while true; do
    read -rp "Enter the static IP address for $ETH2 (e.g. 192.168.137.20): " STATIC_IP

    if [[ "$STATIC_IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] && \
       awk -F. '{
           for (i=1; i<=4; i++)
               if ($i < 0 || $i > 255) exit 1
       }' <<< "$STATIC_IP"; then
        break
    else
        echo "Invalid IP address. Please enter a valid IPv4 address."
    fi
done

NETPLAN_FILE="/etc/netplan/99-custom-config.yaml"

echo "Writing Netplan configuration to $NETPLAN_FILE..."

cat > "$NETPLAN_FILE" <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    $ETH1:
      dhcp4: true
    $ETH2:
      dhcp4: false
      addresses:
        - ${STATIC_IP}/24
      link-local: []
EOF

echo "Applying Netplan configuration..."
netplan apply

echo "Done."
echo "$ETH2 is configured with static IP: $STATIC_IP/24"
