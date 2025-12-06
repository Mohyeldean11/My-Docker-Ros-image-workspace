#!/bin/bash
#
# X11 Configuration Checker
# Run this on HOST to verify X11 setup before running container
# Usage: ./check_x11.sh

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
success() { printf "${GREEN}[✓]${NC} %s\n" "$*"; }
warn()    { printf "${YELLOW}[!]${NC} %s\n" "$*"; }
error()   { printf "${RED}[✗]${NC} %s\n" "$*"; }

echo -e "${BLUE}===============================================${NC}"
echo -e "${BLUE}     X11 Configuration Checker${NC}"
echo -e "${BLUE}===============================================${NC}"
echo

# Check 1: DISPLAY variable
echo -e "${BLUE}[CHECK 1]${NC} DISPLAY environment variable"
if [ -z "${DISPLAY:-}" ]; then
    error "DISPLAY is not set!"
    error "Set it with: export DISPLAY=:0"
    exit 1
else
    success "DISPLAY=$DISPLAY"
fi
echo

# Check 2: X11 socket
echo -e "${BLUE}[CHECK 2]${NC} X11 socket"
SOCKET_FOUND=false
for socket in /tmp/.X11-unix/X{0..9}; do
    if [ -S "$socket" ]; then
        success "Found X11 socket: $socket"
        SOCKET_FOUND=true
        break
    fi
done

if [ "$SOCKET_FOUND" = false ]; then
    error "No X11 sockets found in /tmp/.X11-unix/"
    error "Is X11 running? Try restarting X or your display manager."
    exit 1
fi
echo

# Check 3: .Xauthority file
echo -e "${BLUE}[CHECK 3]${NC} .Xauthority file"
if [ ! -f ~/.Xauthority ]; then
    warn ".Xauthority not found. Creating it..."
    touch ~/.Xauthority
    success "Created ~/.Xauthority"
else
    success "Found ~/.Xauthority"
fi

# Check permissions
PERMS=$(stat -c "%a" ~/.Xauthority)
if [ "$PERMS" = "644" ] || [ "$PERMS" = "600" ]; then
    success "Permissions OK ($PERMS)"
else
    warn "Permissions unusual ($PERMS). Recommend 644."
    info "Fixing permissions..."
    chmod 644 ~/.Xauthority
    success "Fixed permissions to 644"
fi
echo

# Check 4: xauth cookies
echo -e "${BLUE}[CHECK 4]${NC} Xauth cookies"
if xauth list | grep -q ":0"; then
    success "Xauth has cookies for :0"
    xauth list | head -3
else
    warn "No xauth cookies found for :0"
    info "Attempting to generate..."
    xauth generate :0 . trusted
    success "Generated xauth cookies"
fi
echo

# Check 5: xhost configuration
echo -e "${BLUE}[CHECK 5]${NC} xhost access control"
if xhost | grep -q "local:"; then
    success "Docker local access enabled"
else
    warn "Docker local access not enabled"
    info "Enabling with: xhost +local:docker"
    xhost +local:docker
    success "Enabled docker access"
fi
echo

# Check 6: Docker daemon
echo -e "${BLUE}[CHECK 6]${NC} Docker daemon"
if ! command -v docker >/dev/null 2>&1; then
    error "Docker command not found!"
    exit 1
fi
success "Docker command found"

if ! docker info >/dev/null 2>&1; then
    error "Docker daemon not running or not accessible!"
    info "Try: sudo systemctl start docker"
    exit 1
fi
success "Docker daemon running"
echo

# Summary
echo -e "${BLUE}===============================================${NC}"
echo -e "${GREEN}All X11 checks passed!${NC}"
echo -e "${BLUE}===============================================${NC}"
echo
echo "You can now run:"
echo "  ./ros2_ws_container_script_IMPROVED.sh"
echo
echo "And inside the container, test with:"
echo "  xclock"
echo "  ros2 run turtlesim turtlesim_node"
echo
