#!/bin/bash
#
# Auto-fix X11 and prepare host for ROS2 container
# Run this once before using ros2_ws_container_script_IMPROVED.sh
# Usage: ./fix_host_x11.sh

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

echo -e "${BLUE}======================================${NC}"
echo -e "${BLUE}  Host X11 Setup & Container Cleanup${NC}"
echo -e "${BLUE}======================================${NC}"
echo

# Step 1: Create .Xauthority if missing
info "Step 1: Ensure .Xauthority exists..."
if [ ! -f ~/.Xauthority ]; then
    warn ".Xauthority not found, creating..."
    touch ~/.Xauthority
fi
success ".Xauthority exists"

# Step 2: Fix .Xauthority permissions
info "Step 2: Fix .Xauthority permissions..."
CURRENT_PERMS=$(stat -c "%a" ~/.Xauthority)
if [ "$CURRENT_PERMS" != "644" ]; then
    warn "Current permissions: $CURRENT_PERMS (should be 644)"
    info "Changing to 644..."
    chmod 644 ~/.Xauthority
fi
success ".Xauthority permissions set to 644"

# Step 3: Allow Docker X11 access
info "Step 3: Allow Docker to access X11..."
if ! xhost +local:docker 2>/dev/null; then
    error "Failed to run xhost. Install with: sudo apt-get install -y x11-xserver-utils"
    exit 1
fi
success "Docker granted X11 access"

# Step 4: Verify DISPLAY is set
info "Step 4: Check DISPLAY variable..."
if [ -z "${DISPLAY:-}" ]; then
    error "DISPLAY not set!"
    error "Set it with: export DISPLAY=:0"
    exit 1
fi
success "DISPLAY=$DISPLAY"

# Step 5: Clean up old container
info "Step 5: Clean up old container..."
if docker ps -a --format "{{.Names}}" | grep -q "^ros2_workspace$"; then
    warn "Found existing container 'ros2_workspace'"
    info "Stopping..."
    docker stop ros2_workspace 2>/dev/null || true
    info "Removing..."
    docker rm ros2_workspace
    success "Old container removed"
else
    info "No existing container found (OK)"
fi

echo
echo -e "${BLUE}======================================${NC}"
echo -e "${GREEN}✓ Host is ready!${NC}"
echo -e "${BLUE}======================================${NC}"
echo
echo "Next step: Run the improved script"
echo
echo "  cd /home/mohie/Desktop/My_ROS_IMAGEE"
echo "  ./ros2_ws_container_script_IMPROVED.sh"
echo
echo "Then inside the container, test X11:"
echo
echo "  xclock"
echo "  ros2 run turtlesim turtlesim_node"
echo
