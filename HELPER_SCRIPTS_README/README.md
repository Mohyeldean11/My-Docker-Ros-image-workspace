# ROS2 Docker Container Script Guide

## Table of Contents
1. [Overview](#overview)
2. [What This Script Does](#what-this-script-does)
3. [Deep Dive: Script Concepts](#deep-dive-script-concepts)
4. [Shell Scripting Fundamentals](#shell-scripting-fundamentals)
5. [Line-by-Line Script Breakdown](#line-by-line-script-breakdown)
6. [Docker Concepts](#docker-concepts)
7. [X11 Forwarding & GUI Support](#x11-forwarding--gui-support)
8. [Security & Safety Considerations](#security--safety-considerations)
9. [How to Create Your Own Scripts](#how-to-create-your-own-scripts)
10. [Template: Best Practices Script](#template-best-practices-script)
11. [Practical Examples & Variations](#practical-examples--variations)
12. [Testing & Debugging](#testing--debugging)
13. [Troubleshooting](#troubleshooting)
14. [Practice Roadmap](#practice-roadmap)

---

## Overview

This guide explains the `ros2_ws_container_script.sh` script in detail and teaches you how to create similar scripts for automating Docker image building and container management. You'll understand:

- **Bash scripting** concepts (variables, conditionals, command substitution, here-documents)
- **Docker workflows** (building images, managing containers, X11 forwarding)
- **Best practices** (error handling, temporary file cleanup, idempotency)
- **Security implications** (network, mounts, user permissions)

By the end, you'll be able to write your own container automation scripts from scratch.

---

## What This Script Does

### High-Level Purpose
Automate the creation and setup of a Docker container that:
1. Pulls a base ROS2 Humble image (if not present)
2. Builds a custom image (if not present) with additional tools and ROS packages
3. Starts or creates a container with:
   - Mounted workspace for file sharing
   - X11 forwarding to display GUI applications (like `turtlesim`)
   - Network access for ROS communication
   - Non-root user with sudo privileges

### Workflow
```
Check base image exists?
  ├─ No  → Pull it from Docker Hub
  └─ Yes → Continue

Check custom image exists?
  ├─ No  → Write Dockerfile → Build image
  └─ Yes → Continue

Check container exists?
  ├─ No  → Allow X11 access → Run new container → Attach
  └─ Yes → Start existing container → Attach
```

---

## Deep Dive: Script Concepts

### 1. The Shebang
```bash
#!/bin/bash
```
- **What:** First line of the script, tells OS which interpreter to use.
- **Why:** Ensures `bash` is used even if system default is `sh` (POSIX shell with fewer features).
- **Better practice:** Use `#!/usr/bin/env bash` for portability across different systems where `bash` location varies.

### 2. Configuration Variables
```bash
BASE_IMAGE="osrf/ros:humble-desktop"
CUSTOM_IMAGE="ros2_humble_custom:latest"
CONTAINER_NAME="ros2_workspace"
```
- **Why separate from code:** Changes to configuration don't require editing logic.
- **Reusability:** Same script works for different images/containers by changing variables.
- **Maintainability:** Single source of truth for names.

### 3. Color Output
```bash
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color
```
- **ANSI escape codes:** Control terminal text color.
- **Format:** `\033[COLOR_CODEm` where codes are:
  - `0;31m` = red
  - `0;32m` = green
  - `1;33m` = bold yellow
  - `0m` = reset
- **Usage:** `echo -e "${YELLOW}text${NC}"` prints colored text (note `-e` flag to enable escape sequences).

### 4. Exit Codes & Error Checking
```bash
if ! docker image inspect "$BASE_IMAGE" > /dev/null 2>&1; then
    docker pull "$BASE_IMAGE"
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Base image pulled successfully!${NC}"
    else
        echo -e "${RED}Failed to pull base image. Exiting.${NC}"
        exit 1
    fi
fi
```
- **`$?`:** Special variable containing exit code of last command (0 = success, non-zero = failure).
- **`! command`:** Negation; `! docker inspect ...` returns true if inspect fails.
- **`exit 1`:** Stops script with error code 1.
- **Better pattern:** Use `if docker pull ...; then` to test success directly.

### 5. Here-Documents (Heredocs)
```bash
cat > "$TEMP_DIR/Dockerfile" << 'EOF'
FROM osrf/ros:humble-desktop
# ... content ...
EOF
```
- **What:** Inline file creation. Writes multi-line content to a file.
- **Syntax:** `cat > file << 'DELIMITER'` ... `DELIMITER`
- **Single quotes `'EOF'`:** Prevents variable expansion inside document (safe for Dockerfiles).
- **Without quotes `<< EOF`:** Would expand variables (used when you *want* expansion).

### 6. Temporary Files
```bash
TEMP_DIR=$(mktemp -d)
```
- **`mktemp -d`:** Creates unique temporary directory (e.g., `/tmp/tmp.abc123xyz`).
- **Why:** Safer than hardcoding `/tmp/mydir` (avoids collisions, cleanup via trap).
- **Cleanup:** Script should remove temp dir after use (can use `trap` for guaranteed cleanup).

### 7. Command Substitution
```bash
TEMP_DIR=$(mktemp -d)
```
- **`$(command)`:** Captures output of command into variable.
- **Alternative:** Backticks `` `command` `` (older, less readable).
- **Why `$()`:** Nestable, modern, readable.

### 8. Conditional Testing
```bash
if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
```
- **`[ string ]`:** Test if string is non-empty (true if non-empty, false if empty).
- **`docker ps -aq -f name=NAME`:** List container IDs matching name.
  - `-a` = all containers (running + stopped)
  - `-q` = quiet (only IDs)
  - `-f name=NAME` = filter by name
- **Logic:** If result is non-empty, container exists.

---

## Shell Scripting Fundamentals

### Variables
```bash
NAME="value"
echo "$NAME"           # Use double quotes to allow expansions
echo '$NAME'           # Single quotes: literal (no expansion)
echo "${NAME}_suffix"  # Braces clarify variable boundaries
```

### Quoting Rules (Critical!)
- **Double quotes `"`:** Allows variable expansion, command substitution, escapes. Use for variables.
  ```bash
  GREETING="Hello $USER"  # USER expanded
  ```
- **Single quotes `'`:** Literal string, no expansion. Use for fixed strings.
  ```bash
  PATH_LITERAL='/home/user/$HOME'  # Literal $ and everything
  ```
- **No quotes:** Word splitting and globbing occur (dangerous with spaces).
  ```bash
  RESULT=$(echo hello world)  # RESULT="hello world" (quoted)
  echo $RESULT                # Prints: hello world (unquoted: word splitting!)
  ```

### Redirection & Pipes
```bash
docker pull image > /dev/null          # Redirect stdout to /dev/null (silent)
docker pull image 2>&1                 # Redirect stderr (2) to stdout (1)
docker pull image > /dev/null 2>&1     # Silent (both stdout and stderr)
command1 | command2                    # Pipe output of command1 to command2
```

### Conditional Statements
```bash
if [ condition ]; then
    # code if true
elif [ other_condition ]; then
    # code if other true
else
    # code if false
fi
```

**Conditions:**
```bash
[ -f /path/to/file ]        # File exists
[ -d /path/to/dir ]         # Directory exists
[ -z "$VAR" ]               # String is empty
[ -n "$VAR" ]               # String is non-empty
[ "$VAR" = "value" ]        # String equality
[ $NUM -eq 5 ]              # Numeric equality
[ $NUM -lt 10 ]             # Numeric less-than
command_is_success          # Test if command succeeds (exit code 0)
```

### Loops
```bash
for item in list; do
    echo "$item"
done

while [ condition ]; do
    echo "loop"
done
```

### Functions
```bash
my_function() {
    echo "Hello $1"  # $1 = first argument
    return 0        # Return code
}

my_function "World"  # Call with argument
```

### Error Handling
```bash
set -e              # Exit on any error
set -u              # Exit if undefined variable used
set -o pipefail     # Exit if any command in pipe fails
set -euo pipefail   # All three (recommended at script top)

trap cleanup EXIT   # Call cleanup() function on exit
```

---

## Line-by-Line Script Breakdown

### Configuration Section
```bash
#!/bin/bash

# Configuration
BASE_IMAGE="osrf/ros:humble-desktop"
CUSTOM_IMAGE="ros2_humble_custom:latest"
CONTAINER_NAME="ros2_workspace"
```
**Purpose:** Define reusable configuration. Easy to change without modifying logic.

### Color Definitions
```bash
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color
```
**Purpose:** ANSI color codes for colored terminal output. Makes progress visible and errors clear.

---

### Step 1: Ensure Base Image Exists

```bash
echo -e "${YELLOW}Step 1: Checking base image...${NC}"
if ! docker image inspect "$BASE_IMAGE" > /dev/null 2>&1; then
```
- `docker image inspect IMAGE`: Returns 0 if image exists, 1 if not.
- `! command`: Negates exit code (true if inspect failed).
- `> /dev/null 2>&1`: Hides output (we only care about success/failure).

```bash
    echo -e "${YELLOW}Base image not found. Pulling $BASE_IMAGE...${NC}"
    docker pull "$BASE_IMAGE"
    if [ $? -eq 0 ]; then
```
- `docker pull`: Downloads image from Docker Hub.
- `$?`: Captures exit code of previous command.
- `[ $? -eq 0 ]`: Checks if pull succeeded.

```bash
        echo -e "${GREEN}Base image pulled successfully!${NC}"
    else
        echo -e "${RED}Failed to pull base image. Exiting.${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}Base image already exists.${NC}"
fi
```
- Success/failure messaging.
- `exit 1`: Stops script with error code if pull failed.

**Key Learning:** Idempotent check—running script multiple times is safe (only pulls if missing).

---

### Step 2: Build Custom Image If Needed

```bash
echo -e "${YELLOW}Step 2: Checking custom image...${NC}"
if ! docker image inspect "$CUSTOM_IMAGE" > /dev/null 2>&1; then
```
Same pattern as Step 1: check if custom image exists.

```bash
    echo -e "${YELLOW}Custom image not found. Building $CUSTOM_IMAGE...${NC}"
    
    # Create a temporary Dockerfile
    TEMP_DIR=$(mktemp -d)
    cat > "$TEMP_DIR/Dockerfile" << 'EOF'
```
- `mktemp -d`: Creates unique temp directory (e.g., `/tmp/tmp.abc123xyz`).
- `cat > FILE << 'EOF'`: Here-document writes multi-line Dockerfile to file.
- Quoted `'EOF'`: Prevents variable expansion inside doc (good for Dockerfiles).

#### The Dockerfile (Inside Here-Doc)

```dockerfile
FROM osrf/ros:humble-desktop
```
- Base image: Ubuntu + ROS2 Humble.
- All subsequent commands build on top of this.

```dockerfile
RUN apt-get update && apt-get install -y \
    x11-apps \
    x11-utils \
    ...
    && rm -rf /var/lib/apt/lists/*
```
- `RUN`: Execute command in container during build.
- `apt-get update`: Refresh package list (required before install).
- `apt-get install -y`: Install packages (flag `-y` auto-confirms).
- `&&`: Chain commands (next runs only if previous succeeds).
- `rm -rf /var/lib/apt/lists/*`: Delete apt cache to reduce image size (Docker best practice).

**Why chain commands with `&&` and clean cache?**
- Docker creates a new "layer" for each RUN command. Chaining reduces layers.
- Smaller image = faster transfers, less disk space.

```dockerfile
# Setup X11 forwarding
ENV QT_X11_NO_MITSHM=1
ENV DISPLAY=:0
```
- `ENV`: Set environment variable in container.
- `QT_X11_NO_MITSHM=1`: Qt compatibility flag for X11.
- `DISPLAY=:0`: Default display for GUI apps.

```dockerfile
RUN useradd -m -s /bin/bash ros_user && \
    usermod -aG sudo ros_user && \
    echo "ros_user ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers
```
- `useradd -m`: Create user with home directory.
- `-s /bin/bash`: Set login shell to bash.
- `usermod -aG sudo`: Add user to sudo group.
- `echo ... >> /etc/sudoers`: Allow passwordless sudo (security trade-off for convenience).

```dockerfile
RUN echo "source /opt/ros/humble/setup.bash" >> /home/ros_user/.bashrc
```
- Appends ROS setup to user's `.bashrc`.
- Every interactive bash shell will auto-source ROS environment.

```dockerfile
WORKDIR /ros2_ws
```
- Set default working directory for container.

#### Building the Image

```bash
    docker build -t "$CUSTOM_IMAGE" "$TEMP_DIR"
```
- `docker build`: Build image from Dockerfile.
- `-t IMAGE_NAME`: Tag the image with a name.
- `TEMP_DIR`: Directory containing the Dockerfile.

```bash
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
```
- Check build success, clean up temp directory, and either continue or exit on failure.

**Key Learning:** The Dockerfile is generated on-the-fly. You could also have it as a separate file and reference it; using here-doc keeps everything self-contained.

---

### Step 3: Container Management

```bash
echo -e "${YELLOW}Step 3: Checking container...${NC}"
if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
    echo -e "${YELLOW}Starting existing container...${NC}"
    docker start "$CONTAINER_NAME"
    docker attach "$CONTAINER_NAME"
```
- `docker ps -aq -f name=NAME`: Lists container IDs that match name (running or stopped).
- `[ "$(docker ps ...)" ]`: If output is non-empty, container exists.
- If exists: start it and attach (make it interactive in your terminal).

```bash
else
    echo -e "${YELLOW}Creating new ROS2 container...${NC}"
    
    # Allow local docker access to X11
    xhost +local:docker 2>/dev/null || true
```
- `xhost +local:docker`: Allow Docker containers to connect to host X11 server.
- `2>/dev/null`: Suppress errors (xhost may not be available).
- `|| true`: Continue even if command fails (the `true` command always succeeds).

#### Docker Run Command (The Key Part)

```bash
    docker run -it \
        --name "$CONTAINER_NAME" \
        --network=host \
        -e DISPLAY=$DISPLAY \
        -e XAUTHORITY=/tmp/.Xauthority \
        -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
        -v ~/.Xauthority:/tmp/.Xauthority:rw \
        -v ~/ros2_projects:/ros2_ws \
        "$CUSTOM_IMAGE"
```

**Flags breakdown:**
- `-it`: Interactive TTY (keeps container running, lets you interact).
- `--name NAME`: Give container a memorable name.
- `--network=host`: Use host network (required for ROS discovery on same machine).
- `-e DISPLAY=$DISPLAY`: Pass host DISPLAY to container (tells GUI apps where to render).
- `-e XAUTHORITY=/tmp/.Xauthority`: Set X auth file path in container.
- `-v HOST_PATH:CONTAINER_PATH:PERMISSIONS`: Mount volumes.
  - `/tmp/.X11-unix:/tmp/.X11-unix:rw` — X11 socket (required for GUI).
  - `~/.Xauthority:/tmp/.Xauthority:rw` — X11 auth (required for GUI).
  - `~/ros2_projects:/ros2_ws` — Workspace (edit files on host, run in container).
- Last argument: Image to run.

**Why these specific mounts?**
- X11 socket is how GUI apps communicate with X server.
- Xauthority contains authentication tokens for X server.
- Workspace mount allows code editing on host and execution in container.

```bash
fi

echo -e "${GREEN}Script completed!${NC}"
```
End of script.

---

## Docker Concepts

### Images vs. Containers
- **Image:** Blueprint (read-only). Contains base OS, installed packages, configuration.
- **Container:** Running instance of image. Can be started, stopped, attached.
- **Analogy:** Image = class, Container = instance.

### Layers
- Each `RUN` command in Dockerfile creates a "layer."
- Layers are cached; rebuilding reuses unchanged layers (fast).
- **Best practice:** Combine multiple RUN commands with `&&` to reduce layers and minimize image size.

### Tags
- Image name format: `registry/name:tag`
- `osrf/ros:humble-desktop`:
  - Registry: Docker Hub (default, often omitted)
  - Name: `osrf/ros`
  - Tag: `humble-desktop`
- Tag `latest` is convention for "most recent stable."

### Dockerfile Directives
- `FROM`: Base image.
- `RUN`: Execute command during build.
- `ENV`: Set environment variable.
- `WORKDIR`: Set working directory.
- `COPY` / `ADD`: Copy files into image.
- `EXPOSE`: Document which ports are used (informational, doesn't expose).
- `CMD` / `ENTRYPOINT`: Default command when container starts.
- `USER`: Set default user (who runs subsequent commands).

### Docker Run Common Flags
- `-it`: Interactive TTY.
- `-d`: Detached (background).
- `--rm`: Auto-remove container when it exits.
- `-p HOST_PORT:CONTAINER_PORT`: Port mapping.
- `-v HOST_PATH:CONTAINER_PATH`: Volume mount.
- `-e VAR=VALUE`: Set environment variable.
- `--name NAME`: Container name.
- `--network=NETWORK`: Network mode.

---

## X11 Forwarding & GUI Support

### What is X11?
- **X11:** Network protocol for graphics on Unix/Linux.
- **X Server:** Runs on your computer, controls display.
- **X Client:** GUI application (runs in container), requests rendering.
- **How:** Client connects to server via socket or TCP, sends drawing commands.

### Why It's Needed for Container GUIs
- Container is isolated environment.
- To display GUI app from container on host display, need to:
  1. Share X11 socket (`/tmp/.X11-unix`).
  2. Share X11 auth tokens (`~/.Xauthority`).
  3. Set `DISPLAY` env var (tell app which display to use).

### The Three Key Pieces
```bash
xhost +local:docker              # Allow Docker on this machine to connect
-e DISPLAY=$DISPLAY              # Tell app which display
-v /tmp/.X11-unix:/tmp/.X11-unix # Share X11 socket
-v ~/.Xauthority:/tmp/.Xauthority # Share auth
```

### Security Note
- `xhost +local:docker` opens X11 access to any Docker container on your machine.
- Better practice for production: use access control lists, restrict to specific containers.
- For local development: this is convenient.

---

## Security & Safety Considerations

### ⚠️ Security Trade-offs in This Script

**1. Passwordless Sudo**
```dockerfile
echo "ros_user ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers
```
- **Convenience:** User can run `sudo` without typing password.
- **Risk:** Any process run as `ros_user` can become root without confirmation.
- **Better:** Require password or drop sudo entirely (not needed for most ROS tasks).

**2. Network Access**
```bash
--network=host
```
- **Purpose:** Container shares host network (needed for ROS discovery).
- **Risk:** Container has full access to host network interfaces.
- **Alternative:** Use bridge network with explicit port mappings (more complex for ROS).

**3. X11 Forwarding**
```bash
xhost +local:docker
```
- **Purpose:** Allow container to display GUIs.
- **Risk:** Any container on this machine can access your X11 server (could capture input, etc.).
- **Better:** Restrict with MAC or allow only specific containers.

**4. Volume Mounts**
```bash
-v ~/.Xauthority:/tmp/.Xauthority:rw
```
- **Purpose:** Share auth tokens.
- **Risk:** Read-write access means container can modify auth file.
- **Better:** Mount read-only: `-v ~/.Xauthority:/tmp/.Xauthority:ro`.

### Recommendations
- Use this setup for **local development** on trusted machines.
- For **production** or **untrusted environments:**
  - Remove `NOPASSWD` from sudoers.
  - Use bridge network if possible.
  - Mount volumes read-only where safe.
  - Run container as non-root user (already done here).
  - Use SELinux or AppArmor for additional isolation.

---

## How to Create Your Own Scripts

### Mental Model
When creating container/Docker automation scripts:
1. **Identify the goal:** What do you want to automate? (e.g., "set up a dev environment")
2. **Break into steps:** What manual steps would you do? (check image, build, run)
3. **Make each step idempotent:** Can run script multiple times safely.
4. **Add error handling:** Fail fast and clearly if something goes wrong.
5. **Add flexibility:** Use variables and flags for customization.

### Workflow for Creating a New Script

**Step 1: Write pseudocode**
```bash
#!/bin/bash
# Check prerequisites (docker installed)
# Pull base image if needed
# Build custom image if needed
# Run container with appropriate flags
```

**Step 2: Implement basic structure**
```bash
#!/bin/bash
set -euo pipefail

BASE_IMAGE="some/image:tag"
CUSTOM_IMAGE="my-custom:latest"

# Helper functions
info(){ echo "[INFO] $*"; }
err(){ echo "[ERROR] $*" >&2; }

# Cleanup on exit
trap 'rm -rf $TEMP_DIR' EXIT

# Main script
info "Starting setup..."
```

**Step 3: Add one feature at a time**
- First: image checking
- Then: image building
- Then: container management
- Then: X11 setup
- Finally: flexibility (flags, variables)

**Step 4: Test thoroughly**
- Run multiple times to check idempotency.
- Test error cases (missing docker, bad image name).
- Use `bash -x` for debugging.
- Use `shellcheck` for linting.

### Common Patterns to Reuse

**Pattern 1: Check and Pull**
```bash
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "Pulling $IMAGE..."
    docker pull "$IMAGE"
else
    echo "$IMAGE already present."
fi
```

**Pattern 2: Create From Heredoc**
```bash
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

cat > "$TEMP_DIR/Dockerfile" << 'EOF'
FROM base:image
RUN apt-get update && apt-get install -y package && rm -rf /var/lib/apt/lists/*
EOF

docker build -t mytag "$TEMP_DIR"
```

**Pattern 3: Idempotent Container**
```bash
if docker ps -a --format "{{.Names}}" | grep -q "^container_name$"; then
    echo "Container exists, starting..."
    docker start container_name
else
    echo "Creating new container..."
    docker run -d --name container_name myimage
fi
```

**Pattern 4: Error Handling**
```bash
set -euo pipefail  # Exit on error, undefined var, pipe failure

if ! command_that_must_work; then
    echo "Failed!"
    exit 1
fi
```

**Pattern 5: Colored Output**
```bash
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

success(){ echo -e "${GREEN}✓${NC} $*"; }
error(){ echo -e "${RED}✗${NC} $*"; }
```

---

## Template: Best Practices Script

Below is a complete, production-ready template incorporating all best practices. Use this as a starting point for your own scripts.

```bash
#!/usr/bin/env bash
#
# Container Setup Script Template
# Purpose: Automate Docker image building and container management
# Usage: ./script.sh [-b BASE_IMAGE] [-c CUSTOM_IMAGE] [-n CONTAINER_NAME] [-h]

set -euo pipefail
IFS=$'\n\t'

# ============================================================================
# Configuration & Defaults
# ============================================================================

BASE_IMAGE="${BASE_IMAGE:-osrf/ros:humble-desktop}"
CUSTOM_IMAGE="${CUSTOM_IMAGE:-ros2_humble_custom:latest}"
CONTAINER_NAME="${CONTAINER_NAME:-ros2_workspace}"
HOST_WORKSPACE="${HOST_WORKSPACE:-${HOME}/ros2_projects}"

# ============================================================================
# Logging Helpers
# ============================================================================

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'

info()    { printf "${BLUE}[INFO]${NC} %s\n" "$*" >&2; }
success() { printf "${GREEN}[✓]${NC} %s\n" "$*" >&2; }
warn()    { printf "${YELLOW}[!]${NC} %s\n" "$*" >&2; }
error()   { printf "${RED}[✗]${NC} %s\n" "$*" >&2; }

# ============================================================================
# Cleanup & Error Handling
# ============================================================================

TEMP_DIR=""

cleanup() {
    local exit_code=$?
    [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]] && rm -rf "$TEMP_DIR"
    return $exit_code
}

trap cleanup EXIT

die() {
    error "$*"
    exit 1
}

# ============================================================================
# Prerequisite Checks
# ============================================================================

check_prerequisites() {
    info "Checking prerequisites..."
    
    # Check docker
    if ! command -v docker >/dev/null 2>&1; then
        die "docker not found. Install Docker and try again."
    fi
    success "docker is available."
    
    # Check docker daemon
    if ! docker info >/dev/null 2>&1; then
        die "Docker daemon not running. Start Docker and try again."
    fi
    success "Docker daemon is running."
}

# ============================================================================
# Image Management
# ============================================================================

ensure_base_image() {
    info "Checking base image: $BASE_IMAGE"
    
    if docker image inspect "$BASE_IMAGE" >/dev/null 2>&1; then
        success "Base image already present."
        return 0
    fi
    
    info "Pulling base image $BASE_IMAGE..."
    if docker pull "$BASE_IMAGE"; then
        success "Base image pulled."
    else
        die "Failed to pull base image."
    fi
}

build_custom_image() {
    info "Checking custom image: $CUSTOM_IMAGE"
    
    if docker image inspect "$CUSTOM_IMAGE" >/dev/null 2>&1; then
        success "Custom image already built."
        return 0
    fi
    
    info "Building custom image $CUSTOM_IMAGE..."
    TEMP_DIR=$(mktemp -d)
    
    # Generate Dockerfile
    cat > "$TEMP_DIR/Dockerfile" << 'DOCKERFILE_EOF'
FROM osrf/ros:humble-desktop

# Update and install X11 support
RUN apt-get update && apt-get install -y \
    x11-apps \
    x11-utils \
    libx11-dev \
    libxext-dev \
    xauth \
    dbus \
    dbus-x11 \
    && rm -rf /var/lib/apt/lists/*

# Install ROS packages and tools
RUN apt-get update && apt-get install -y \
    ros-humble-turtlesim \
    ros-humble-demo-nodes-cpp \
    ros-humble-demo-nodes-py \
    build-essential \
    python3-pip \
    git \
    vim \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Environment setup
ENV QT_X11_NO_MITSHM=1
ENV DISPLAY=:0

# Create non-root user
RUN useradd -m -s /bin/bash ros_user && \
    usermod -aG sudo ros_user && \
    echo "ros_user ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/ros_user

# Setup ROS environment
RUN echo "source /opt/ros/humble/setup.bash" >> /home/ros_user/.bashrc

WORKDIR /ros2_ws
USER ros_user
DOCKERFILE_EOF
    
    # Build
    if docker build -t "$CUSTOM_IMAGE" "$TEMP_DIR"; then
        success "Custom image built."
    else
        die "Failed to build custom image."
    fi
}

# ============================================================================
# Container Management
# ============================================================================

run_container() {
    info "Checking container: $CONTAINER_NAME"
    
    if docker ps -a --format "{{.Names}}" | grep -q "^${CONTAINER_NAME}$"; then
        info "Container exists. Starting..."
        docker start "$CONTAINER_NAME"
        success "Container started."
        docker attach "$CONTAINER_NAME"
    else
        info "Creating new container..."
        
        # Setup X11 access
        if command -v xhost >/dev/null 2>&1; then
            xhost +local:docker 2>/dev/null || warn "Could not configure xhost."
        else
            warn "xhost not found; X11 forwarding may not work."
        fi
        
        # Create workspace directory if needed
        mkdir -p "$HOST_WORKSPACE"
        
        # Run container
        if docker run -it \
            --name "$CONTAINER_NAME" \
            --network=host \
            -e DISPLAY="${DISPLAY:-:0}" \
            -e XAUTHORITY=/tmp/.Xauthority \
            -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
            -v "${HOME}/.Xauthority:/tmp/.Xauthority:rw" \
            -v "$HOST_WORKSPACE:/ros2_ws" \
            "$CUSTOM_IMAGE"; then
            success "Container created and started."
        else
            die "Failed to create container."
        fi
    fi
}

# ============================================================================
# Main
# ============================================================================

main() {
    info "=== ROS2 Container Setup ==="
    
    check_prerequisites
    ensure_base_image
    build_custom_image
    run_container
    
    success "Setup complete!"
}

# ============================================================================
# Argument Parsing
# ============================================================================

usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -b BASE_IMAGE       Base Docker image (default: $BASE_IMAGE)
    -c CUSTOM_IMAGE     Custom image name (default: $CUSTOM_IMAGE)
    -n CONTAINER_NAME   Container name (default: $CONTAINER_NAME)
    -w WORKSPACE        Host workspace path (default: $HOST_WORKSPACE)
    -h                  Show this help message

EXAMPLES:
    $0                                          # Use defaults
    $0 -b osrf/ros:rolling-desktop              # Different ROS distro
    $0 -c my-ros:v2 -n my-container             # Custom names
    $0 -w ~/my-ros-projects                     # Custom workspace

EOF
}

while getopts ":b:c:n:w:h" opt; do
    case ${opt} in
        b) BASE_IMAGE="$OPTARG" ;;
        c) CUSTOM_IMAGE="$OPTARG" ;;
        n) CONTAINER_NAME="$OPTARG" ;;
        w) HOST_WORKSPACE="$OPTARG" ;;
        h) usage; exit 0 ;;
        *) error "Invalid option: -$OPTARG"; usage; exit 1 ;;
    esac
done

main
```

### How to Use This Template
1. Copy the template into a new file: `my_container_script.sh`
2. Make executable: `chmod +x my_container_script.sh`
3. Run with defaults: `./my_container_script.sh`
4. Run with custom options: `./my_container_script.sh -b osrf/ros:rolling-desktop -c my-image:latest`
5. Get help: `./my_container_script.sh -h`

### Key Improvements Over Original Script
- `set -euo pipefail`: Better error handling.
- Function-based organization: Easy to understand and modify.
- Helper functions for logging: Consistent output.
- `trap cleanup`: Guaranteed temp directory cleanup.
- Argument parsing: Flexibility via `-b`, `-c`, `-n`, `-w` flags.
- `check_prerequisites()`: Fail early if docker not available.
- Error messages: Clear feedback on what went wrong.
- Comments and documentation: Easy to learn from.

---

## Practical Examples & Variations

### Example 1: GPU Support (NVIDIA)
Add GPU support for machine learning or compute tasks.

```bash
#!/bin/bash
# To use: docker run --gpus all (requires nvidia-docker2 or Docker >= 19.03)

BASE_IMAGE="nvcr.io/nvidia/cuda:12.0-runtime-ubuntu22.04"
# ... rest of setup ...

# In Dockerfile:
# FROM nvcr.io/nvidia/cuda:12.0-runtime-ubuntu22.04
# RUN apt-get update && apt-get install -y ros-humble-desktop ...

# In docker run:
docker run --gpus all -it ... "$CUSTOM_IMAGE"
```

### Example 2: Different ROS Distros
Adapt script for other ROS versions.

```bash
#!/bin/bash

DISTRO="${1:-humble}"  # Default to humble, but accept as argument
BASE_IMAGE="osrf/ros:${DISTRO}-desktop"
CUSTOM_IMAGE="ros2_${DISTRO}_custom:latest"

# In Dockerfile, update:
# RUN echo "source /opt/ros/${DISTRO}/setup.bash" >> /home/ros_user/.bashrc

# Usage:
# ./script.sh humble
# ./script.sh rolling
# ./script.sh foxy
```

### Example 3: Bridged Network (Instead of Host)
For isolation while keeping ROS functional.

```bash
#!/bin/bash

# Create network (one-time)
docker network create ros-net 2>/dev/null || true

# In docker run:
docker run -it \
    --network ros-net \
    -e ROS_DOMAIN_ID=123 \
    -e ROS_IPV4_ADDRESS=$(hostname -I | awk '{print $1}') \
    ... "$CUSTOM_IMAGE"
```

### Example 4: Persistent Container (Detached + Shell)
Start container in background with persistent shell.

```bash
#!/bin/bash

# Start in background
docker run -d \
    --name "$CONTAINER_NAME" \
    -it \
    ... "$CUSTOM_IMAGE" \
    sleep infinity  # Keep running

# Later, attach:
docker exec -it "$CONTAINER_NAME" bash
```

### Example 5: Pre-installed Development Tools
Add VS Code Server, Jupyter, etc.

```dockerfile
FROM osrf/ros:humble-desktop

RUN apt-get update && apt-get install -y \
    # ... ROS packages ...
    jupyter \
    curl \
    code-server \
    && rm -rf /var/lib/apt/lists/*

# VS Code in browser on port 8443
EXPOSE 8443
CMD ["code-server", "--bind-addr", "0.0.0.0:8443", "/ros2_ws"]
```

Then run with: `docker run -p 8443:8443 ...`

---

## Testing & Debugging

### Make Script Executable
```bash
chmod +x ros2_ws_container_script.sh
```

### Run with Debugging
```bash
# Print every command before executing (verbose trace)
bash -x ros2_ws_container_script.sh

# Or add to script top:
set -x  # Enable tracing
```

### Use ShellCheck for Linting
```bash
# Install
sudo apt-get install -y shellcheck

# Check script
shellcheck ros2_ws_container_script.sh

# Output: warns about quoting, unset vars, deprecated syntax
```

### Test Each Step Manually
```bash
# Test base image
docker pull osrf/ros:humble-desktop
docker image inspect osrf/ros:humble-desktop

# Test Dockerfile (save to file, then build)
docker build -t test-image .

# Test docker run flags
docker run -it --rm osrf/ros:humble-desktop bash

# Test X11 from container
xhost +local:docker
docker run -it \
    -e DISPLAY=$DISPLAY \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    osrf/ros:humble-desktop \
    xeyes
```

### Debug X11 Issues
```bash
# Inside container, check DISPLAY is set
echo $DISPLAY
echo $XAUTHORITY

# Try a simple X11 app
xdpyinfo  # Show X11 info
xclock    # Simple clock widget
xeyes     # Simple eyes that follow mouse

# If fails, check host:
xhost +  # Temporary blanket allow (less secure)
```

### Common Docker Commands
```bash
# List images
docker image ls
docker images

# List containers
docker ps           # Running only
docker ps -a        # All (including stopped)

# Inspect
docker image inspect IMAGE_NAME
docker inspect CONTAINER_NAME

# Logs
docker logs CONTAINER_NAME
docker logs -f CONTAINER_NAME  # Follow (tail -f)

# Remove
docker rm CONTAINER_NAME        # Remove stopped container
docker rmi IMAGE_NAME           # Remove image
docker rmi -f IMAGE_NAME        # Force remove (even if in use)

# Stats
docker stats CONTAINER_NAME     # Resource usage

# Prune (cleanup)
docker system prune            # Remove unused containers, images, networks, volumes
docker image prune             # Unused images only
docker container prune         # Stopped containers only
```

---

## Troubleshooting

### Error: "Cannot connect to Docker daemon"
- **Cause:** Docker daemon not running or socket not accessible.
- **Fix:**
  ```bash
  # Start Docker
  sudo systemctl start docker
  
  # Add current user to docker group (no sudo needed)
  sudo usermod -aG docker $USER
  newgrp docker
  ```

### Error: "No such image"
- **Cause:** Image doesn't exist or wrong name.
- **Fix:**
  ```bash
  docker image ls              # List available images
  docker pull osrf/ros:humble-desktop  # Pull if missing
  ```

### Error: "Unable to find image...in docker.io"
- **Cause:** Image name wrong or internet issue.
- **Fix:**
  ```bash
  # Check image name on Docker Hub
  # Verify internet connection
  docker pull --quiet osrf/ros:humble-desktop
  ```

### Container Won't Start / Hangs on Attach
- **Cause:** Container's main process exited or is frozen.
- **Fix:**
  ```bash
  # Check logs
  docker logs CONTAINER_NAME
  
  # If stuck, detach: Press Ctrl+P followed by Ctrl+Q
  
  # Stop and remove
  docker stop CONTAINER_NAME
  docker rm CONTAINER_NAME
  ```

### X11: "Authorization required, but no authorization protocol specified" + "Cannot connect to display"

This is a **common issue** when running GUI apps like turtlesim in containers. Here's the comprehensive fix:

#### What's Happening
The container cannot authenticate with your X11 server. The error means:
1. **Authorization required** — X server requires auth token (in `~/.Xauthority`)
2. **No authorization protocol** — Container doesn't have the token
3. **Could not connect to display :0** — Socket mount may also be failing

#### Quick Diagnostic (Run on HOST)
```bash
# Check DISPLAY is set (should be :0, :1, or :10, etc.)
echo $DISPLAY
# Expected output: :0

# Check X11 socket exists
ls -la /tmp/.X11-unix/
# Should show X0, X1, etc. (files/sockets)

# Check .Xauthority exists
ls -la ~/.Xauthority
# Should exist and be readable

# Check xauth can read cookies
xauth list
# Should show entries like "hostname:0 MIT-MAGIC-COOKIE-1 ..."
```

#### The Fix (Step-by-Step)

**Step 1: Prepare Host**
```bash
# Make sure .Xauthority exists
touch ~/.Xauthority

# Allow docker containers to access X11
xhost +local:docker
# If xhost not found: sudo apt-get install -y x11-xserver-utils

# Verify permissions (should be 644 or 600)
ls -la ~/.Xauthority
chmod 644 ~/.Xauthority  # Make readable by docker
```

**Step 2: Remove Existing Container**
```bash
# Stop and remove container to start fresh
docker stop ros2_workspace
docker rm ros2_workspace
```

**Step 3: Re-run Script with Proper X11 Mounts**
The key flags in `docker run`:
```bash
docker run -it \
    -e DISPLAY=$DISPLAY \
    -e XAUTHORITY=/tmp/.Xauthority \
    -e QT_X11_NO_MITSHM=1 \
    -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
    -v ~/.Xauthority:/tmp/.Xauthority:rw \
    my_custom_image
```

**Step 4: Test Inside Container**
```bash
# After attaching to container:
root@container:/ros2_ws# echo $DISPLAY
:0

root@container:/ros2_ws# echo $XAUTHORITY
/tmp/.Xauthority

# Test X11 with simple app
root@container:/ros2_ws# xdpyinfo | head
# If this works, X11 is configured

# Try xclock (simple GUI)
root@container:/ros2_ws# xclock &

# Now try turtlesim
root@container:/ros2_ws# source /opt/ros/humble/setup.bash
root@container:/ros2_ws# ros2 run turtlesim turtlesim_node
```

#### If Still Failing: Advanced Diagnostics

**Check Xauthority credentials:**
```bash
# On HOST
xauth list
# Shows: "hostname:0  MIT-MAGIC-COOKIE-1  abc123def456..."

# In CONTAINER, check if credentials copied
xauth list
# Should show same entries as host
```

**If .Xauthority not visible in container:**
```bash
# Ensure .Xauthority is world-readable
chmod 644 ~/.Xauthority

# Verify mount worked
docker exec -it ros2_workspace ls -la /tmp/.Xauthority
# Should show the file exists

# If not, X11 socket mount may also have issues
docker exec -it ros2_workspace ls -la /tmp/.X11-unix/
# Should show X0, X1, etc.
```

**If socket not mounted correctly:**
```bash
# Check /tmp/.X11-unix ownership/permissions on HOST
ls -la /tmp/.X11-unix/
# All should be readable, typical pattern: srwxrwxrwx

# If permission denied, try:
sudo chmod 777 /tmp/.X11-unix/
# (Not ideal for production, but works for dev)
```

**Nuclear option (temporary, not recommended):**
```bash
# On HOST, allow all X11 access temporarily
xhost +
# This is very permissive; use only for testing

# Then run container
# Test turtlesim
# Then restrict again
xhost -
```

#### Using the Improved Script
I've created an improved version: `ros2_ws_container_script_IMPROVED.sh`
```bash
chmod +x ros2_ws_container_script_IMPROVED.sh
./ros2_ws_container_script_IMPROVED.sh
```
This version:
- Checks DISPLAY is set
- Verifies X11 socket exists
- Checks .Xauthority exists
- Uses proper mounts with read-write access
- Includes X11 env vars in Dockerfile

### Permission Denied on Mounted Volume
- **Cause:** User in container doesn't own host files.
- **Fix:**
  ```bash
  # Option 1: Run as root (not recommended)
  docker run --user root ...
  
  # Option 2: Make host files group-readable
  chmod g+rx ~/ros2_projects
  
  # Option 3: Use volume driver with permissions
  docker run -v ~/ros2_projects:/ros2_ws --user 1000:1000 ...
  ```

### Image/Container Bloats to Large Size
- **Cause:** Multiple layers, uncleaned package caches, build artifacts.
- **Fix:**
  ```dockerfile
  # In Dockerfile, chain commands and clean:
  RUN apt-get update && apt-get install -y pkg1 pkg2 && \
      rm -rf /var/lib/apt/lists/*
  
  # Use multi-stage builds to discard build dependencies
  FROM base AS builder
  RUN apt-get install -y build-essential && ...
  
  FROM base
  COPY --from=builder /app /app
  # Final image only has runtime, not build tools
  ```

---

## Practice Roadmap

Follow this step-by-step roadmap to master script creation and Docker automation.

### Level 1: Foundations (1-2 hours)
1. **Bash Basics**
   - Write script with variables and echo
   - Practice quoting (single/double/unquoted)
   - Use `for` loop over list
   - **Exercise:** Write script that prints each ROS distro name

2. **Control Flow**
   - Use `if`/`else` statements
   - Test files with `[ -f file ]` and `[ -d dir ]`
   - Test command success with `if command; then`
   - **Exercise:** Write script that creates directory only if missing

3. **Simple Docker Commands**
   - `docker image ls`, `docker ps`
   - `docker pull image_name`, `docker inspect image_name`
   - `docker run -it image bash`, `docker rm container_name`
   - **Exercise:** Manually pull image, run container, exit, remove

### Level 2: Image & Container Basics (2-3 hours)
1. **Dockerfile Essentials**
   - Write Dockerfile with FROM, RUN, ENV, WORKDIR
   - Build image with `docker build -t name .`
   - Understand layers and `apt-get` cleanup
   - **Exercise:** Create simple Dockerfile (base image + 3 packages), build it

2. **Script: Image Checking**
   - Write script that checks if image exists
   - If not, pull it
   - Make idempotent (safe to run twice)
   - **Exercise:** Create `check_image.sh` for osrf/ros:humble-desktop

3. **Script: Basic Container**
   - Write script that checks if container exists
   - If not, run it
   - If yes, start it
   - **Exercise:** Extend `check_image.sh` to `manage_container.sh`

### Level 3: Intermediate Features (3-4 hours)
1. **Here-Documents**
   - Create Dockerfile inline with heredoc
   - Understand quoted vs unquoted heredoc
   - **Exercise:** Generate Dockerfile in script, build image from it

2. **Error Handling**
   - Use `set -euo pipefail`
   - Use `trap` for cleanup
   - Test with `$?` or direct command test
   - **Exercise:** Add error checks to container script

3. **Temporary Files**
   - Use `mktemp` and `mktemp -d`
   - Clean up with `trap`
   - **Exercise:** Generate temp Dockerfile, build, clean up

4. **X11 Forwarding Basics**
   - Understand X11 socket, DISPLAY, Xauthority
   - Add X11 flags to docker run
   - Test with `xeyes` or `xclock`
   - **Exercise:** Run GUI app from container

### Level 4: Advanced Features (4-5 hours)
1. **Argument Parsing**
   - Implement `getopts` for `-b`, `-c`, `-n` flags
   - Provide usage/help message
   - **Exercise:** Enhance script to accept custom image/container names

2. **Functions & Organization**
   - Refactor script into functions (check_prereqs, build_image, run_container)
   - Add logging helpers (info, success, error)
   - **Exercise:** Reorganize container script with functions

3. **Robustness**
   - Check prerequisites (docker installed)
   - Validate inputs
   - Provide clear error messages
   - **Exercise:** Add docker/xhost checks to script

4. **Code Quality**
   - Use `shellcheck` to lint
   - Fix all warnings
   - **Exercise:** Run shellcheck on script, fix issues

### Level 5: Practical Projects (5-8 hours)
1. **Project 1: ROS Dev Container**
   - Build script for ROS + dev tools (VS Code, Jupyter)
   - Support different ROS distros
   - Support GPU (nvidia-docker)
   - **Exercise:** Extend current script with these features

2. **Project 2: Multi-Service Container**
   - Create script for container running multiple services (ROS, database, web server)
   - Use `docker-compose.yml` for cleaner management
   - **Exercise:** Write compose file + startup script

3. **Project 3: Reusable Template**
   - Generalize script to work for any Docker setup (not just ROS)
   - Create well-documented template
   - **Exercise:** Package as reusable tool, add examples

---

## Key Takeaways

1. **Scripts automate repetitive tasks:** Instead of manual `docker pull`, `docker build`, `docker run`, use a script.

2. **Make scripts idempotent:** Check conditions before acting (only pull if missing, only build if missing, etc.).

3. **Use variables for configuration:** Easy to reuse and modify without touching logic.

4. **Error handling matters:** `set -euo pipefail`, `trap` for cleanup, clear error messages.

5. **Docker fundamentals:** Images (blueprints) vs containers (instances), layers, Dockerfiles.

6. **X11 forwarding requires three pieces:** Socket mount, auth mount, DISPLAY env var.

7. **Security trade-offs exist:** Passwordless sudo, `--network=host`, `xhost` access. Suitable for dev, less so for production.

8. **Test incrementally:** Get one feature working before adding the next.

9. **Use `shellcheck` and `bash -x` for debugging:** Linting catches errors, tracing shows execution.

10. **Learn by doing:** Copy the template, modify for your needs, run it, debug issues, iterate.

---

## Next Steps

1. **Read through** this guide fully.
2. **Run the original script** and observe what happens.
3. **Copy the template** and modify for your use case.
4. **Follow the practice roadmap** to build your skills progressively.
5. **Experiment:** Change image names, add packages, test different distros.
6. **Ask questions:** If something doesn't make sense, re-read or search.

Good luck! You're now equipped to write robust container automation scripts. 🚀

---

## Appendix: Quick Reference

### Bash Quick Reference
```bash
# Variables
VAR="value"
${VAR}              # Safe expansion
echo "$VAR"         # Double quotes (allow expansion)
echo '$VAR'         # Single quotes (literal)

# Conditionals
if command; then ... fi
if [ condition ]; then ... fi
[ -f file ]         # File exists
[ -d dir ]          # Directory exists
[ -z "$VAR" ]       # Empty string
[ "$A" = "$B" ]     # String equality

# Loops
for item in list; do ... done
while [ condition ]; do ... done

# Functions
func() { ... }
func arg1 arg2      # Call with args
$1, $2, ...         # Access args

# Command substitution
VAR=$(command)
VAR=`command`       # Backticks (older style)

# Redirection
> /dev/null         # Discard stdout
2>&1                # Stderr to stdout
2>/dev/null         # Discard stderr
| grep pattern      # Pipe to grep

# Error handling
set -e              # Exit on error
set -u              # Exit on undefined var
set -o pipefail     # Exit on pipe error
trap cleanup EXIT   # Call cleanup on exit
$?                  # Last exit code
```

### Docker Quick Reference
```bash
# Images
docker pull IMAGE:TAG
docker image ls
docker image inspect IMAGE
docker build -t NAME:TAG .
docker tag IMAGE:TAG NEW:TAG
docker rmi IMAGE

# Containers
docker run [flags] IMAGE [CMD]
docker ps [-a]
docker inspect CONTAINER
docker logs CONTAINER
docker start/stop/restart CONTAINER
docker attach CONTAINER
docker exec -it CONTAINER bash
docker rm CONTAINER

# Common flags
-i, --interactive   # Keep stdin open
-t, --tty           # Allocate tty
-d, --detach        # Background
--name NAME         # Container name
-p HOST:CONTAINER   # Port mapping
-v HOST:CONTAINER   # Volume mount
-e VAR=VALUE        # Environment variable
--rm                # Auto-remove on exit
--network=NETWORK   # Network mode
```

### File & Directory Quick Reference
```bash
# Files
touch file          # Create empty file
cat file            # Print file
head -n 10 file     # First 10 lines
tail -f file        # Follow file (like tail -f logs)
rm file             # Delete file

# Directories
mkdir dir           # Create directory
mkdir -p dir/sub    # Create nested directories
ls -la dir          # List detailed
cd dir              # Change directory
pwd                 # Print working directory
find dir -name pat  # Search

# Temp
mktemp              # Create temp file
mktemp -d           # Create temp directory
```

---

**End of Guide**

Happy scripting! 🎉
