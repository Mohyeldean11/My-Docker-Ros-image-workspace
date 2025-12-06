#!/bin/bash

# Configuration
BASE_IMAGE="osrf/ros:humble-desktop"
CUSTOM_IMAGE="ros2_humble_custom:latest"
CONTAINER_NAME="mohie_ros2_workspace"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}ROS2 Container Setup Script${NC}"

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

# Setup X11 forwarding
ENV QT_X11_NO_MITSHM=1
ENV DISPLAY=:0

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
        rm -rf "$TEMP_DIR"
    else
        echo -e "${RED}Failed to build custom image. Exiting.${NC}"
        rm -rf "$TEMP_DIR"
        exit 1
    fi
else
    echo -e "${GREEN}Custom image already exists.${NC}"
fi

# Step 3: Check if container exists
echo -e "${YELLOW}Step 3: Checking container...${NC}"
if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
    echo -e "${YELLOW}Starting existing container...${NC}"
    docker start "$CONTAINER_NAME"
    docker attach "$CONTAINER_NAME"
else
    echo -e "${YELLOW}Creating new ROS2 container...${NC}"
    
    # Allow local docker access to X11
    xhost +local:docker 2>/dev/null || true
    
    docker run -it \
        --name "$CONTAINER_NAME" \
        --network=host \
        -e DISPLAY=$DISPLAY \
        -e XAUTHORITY=/tmp/.Xauthority \
        -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
        -v ~/.Xauthority:/tmp/.Xauthority:rw \
        -v ~/ros2_projects:/ros2_ws \
        "$CUSTOM_IMAGE"
fi

echo -e "${GREEN}Script completed!${NC}"