#!/bin/bash

# ROS2 Container Setup Script - IMPROVED VERSION WITH X11 FIX
# Fixes X11 display issues for turtlesim and other GUI apps

set -euo pipefail

# Configuration
BASE_IMAGE="osrf/ros:humble-desktop"
CUSTOM_IMAGE="ros2_humble_custom:latest"
CONTAINER_NAME="ros2_workspace"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging helpers
info()    { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
success() { printf "${GREEN}[✓]${NC} %s\n" "$*"; }
warn()    { printf "${YELLOW}[!]${NC} %s\n" "$*"; }
error()   { printf "${RED}[✗]${NC} %s\n" "$*"; }

# ============================================================================
# X11 SETUP HELPERS
# ============================================================================

setup_x11() {
    info "Setting up X11 forwarding..."
    
    # Check DISPLAY is set
    if [ -z "${DISPLAY:-}" ]; then
        error "DISPLAY not set. X11 forwarding will fail."
        warn "Set DISPLAY before running script: export DISPLAY=:0"
        return 1
    fi
    success "DISPLAY=$DISPLAY"
    
    # Check X11 socket exists
    if [ ! -S /tmp/.X11-unix/X0 ] && [ ! -S /tmp/.X11-unix/X1 ]; then
        error "X11 socket not found. Is X11 running?"
        return 1
    fi
    success "X11 socket found"
    
    # Check/create .Xauthority
    if [ ! -f ~/.Xauthority ]; then
        warn ".Xauthority not found, attempting to create..."
        touch ~/.Xauthority
    fi
    success ".Xauthority exists"
    
    # Allow docker to access X11
    if ! xhost +local:docker 2>/dev/null; then
        warn "Could not run xhost +local:docker"
        warn "If xhost not available, trying alternate method..."
        # On some systems, xhost may not be available
        # The socket mount should still work
    else
        success "Allowed local docker on X11"
    fi
}

# ============================================================================
# DOCKER SETUP
# ============================================================================

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}   ROS2 Container Setup (IMPROVED)${NC}"
echo -e "${YELLOW}========================================${NC}"

# Step 1: Check if base image exists, if not pull it
echo -e "${YELLOW}Step 1: Checking base image...${NC}"
if ! docker image inspect "$BASE_IMAGE" > /dev/null 2>&1; then
    echo -e "${YELLOW}Base image not found. Pulling $BASE_IMAGE...${NC}"
    docker pull "$BASE_IMAGE"
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Base image pulled successfully!${NC}"
    else
        echo -e "${RED}Failed to pull base image. Exiting.${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}Base image already exists.${NC}"
fi

# Step 2: Check if custom image exists, if not build it
echo -e "${YELLOW}Step 2: Checking custom image...${NC}"
if ! docker image inspect "$CUSTOM_IMAGE" > /dev/null 2>&1; then
    echo -e "${YELLOW}Custom image not found. Building $CUSTOM_IMAGE...${NC}"
    
    # Create a temporary Dockerfile
    TEMP_DIR=$(mktemp -d)
    trap "rm -rf $TEMP_DIR" EXIT
    
    cat > "$TEMP_DIR/Dockerfile" << 'EOF'
FROM osrf/ros:humble-desktop

# Update and install X11 and additional utilities
RUN apt-get update && apt-get install -y \
    x11-apps \
    x11-utils \
    libx11-dev \
    libxext-dev \
    libxrender-dev \
    mesa-utils \
    xauth \
    dbus \
    dbus-x11 \
    sudo \
    git \
    vim \
    nano \
    curl \
    wget \
    build-essential \
    python3-pip \
    && rm -rf /var/lib/apt/lists/*

# Install turtlesim and related packages
RUN apt-get update && apt-get install -y \
    ros-humble-turtlesim \
    ros-humble-demo-nodes-cpp \
    ros-humble-demo-nodes-py \
    ros-humble-examples-rclcpp-minimal-action-client \
    ros-humble-examples-rclcpp-minimal-action-server \
    ros-humble-examples-rclcpp-minimal-client \
    ros-humble-examples-rclcpp-minimal-publisher \
    ros-humble-examples-rclcpp-minimal-service \
    ros-humble-examples-rclcpp-minimal-subscriber \
    ros-humble-action-tutorials-cpp \
    ros-humble-action-tutorials-py \
    && rm -rf /var/lib/apt/lists/*

# Setup X11 forwarding - CRITICAL for GUI apps
ENV QT_X11_NO_MITSHM=1
ENV DISPLAY=:0
ENV XAUTHORITY=/tmp/.Xauthority

# Create a non-root user (optional, comment out if you prefer root)
RUN useradd -m -s /bin/bash ros_user && \
    usermod -aG sudo ros_user && \
    echo "ros_user ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Source ROS setup script on bash entry
RUN echo "source /opt/ros/humble/setup.bash" >> /home/ros_user/.bashrc

WORKDIR /ros2_ws
EOF

    docker build -t "$CUSTOM_IMAGE" "$TEMP_DIR"
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Custom image built successfully!${NC}"
    else
        echo -e "${RED}Failed to build custom image. Exiting.${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}Custom image already exists.${NC}"
fi

# Step 3: Setup X11 and check prerequisites
echo -e "${YELLOW}Step 3: Checking X11 setup...${NC}"
if ! setup_x11; then
    error "X11 setup failed. GUI apps may not work."
    warn "Continuing anyway, but X11 forwarding may fail..."
fi

# Step 4: Check if container exists
echo -e "${YELLOW}Step 4: Checking container...${NC}"
if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
    echo -e "${YELLOW}Container exists. Checking if running...${NC}"
    if docker ps -f name=$CONTAINER_NAME | grep -q $CONTAINER_NAME; then
        echo -e "${YELLOW}Container already running. Attaching...${NC}"
        docker attach "$CONTAINER_NAME"
    else
        echo -e "${YELLOW}Container stopped. Starting...${NC}"
        docker start "$CONTAINER_NAME"
        docker attach "$CONTAINER_NAME"
    fi
else
    echo -e "${YELLOW}Creating new ROS2 container...${NC}"
    
    # FIX: Improved X11 forwarding setup
    # Get the actual DISPLAY number
    DISPLAY_NUM=$(echo $DISPLAY | grep -oE '[0-9]+' | head -1)
    
    # Improved docker run with better X11 handling
    docker run -it \
        --name "$CONTAINER_NAME" \
        --network=host \
        -e DISPLAY=$DISPLAY \
        -e XAUTHORITY=/tmp/.Xauthority \
        -e QT_X11_NO_MITSHM=1 \
        -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
        -v ~/.Xauthority:/tmp/.Xauthority:rw \
        -v ~/ros2_projects:/ros2_ws \
        "$CUSTOM_IMAGE"
fi

echo -e "${GREEN}Script completed!${NC}"
