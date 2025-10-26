#!/bin/bash

# Deployment Script for Dockerized Applications
# Author: DevOps Intern Candidate
# Description: Automated deployment script with remote server configuration

set -euo pipefail

# Global variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="deploy_$(date +%Y%m%d_%H%M%S).log"
TEMP_DIR="/tmp/deploy_$(date +%s)"
REPO_DIR=""
CLEANUP_FLAG=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log() {
    local level=$1
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

info() { log "INFO" "$@"; }
warn() { log "WARN" "$@"; }
error() { log "ERROR" "$@"; }
success() { log "SUCCESS" "$@"; }

# Error handling
cleanup() {
    if [[ -d "$TEMP_DIR" ]]; then
        rm -rf "$TEMP_DIR"
    fi
}

trap cleanup EXIT
trap 'error "Script interrupted"; exit 1' INT TERM

# Validation functions
validate_url() {
    local url=$1
    if [[ ! "$url" =~ ^https://.+\.git$ ]]; then
        error "Invalid Git repository URL: $url"
        return 1
    fi
    return 0
}

validate_ip() {
    local ip=$1
    if [[ ! "$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        error "Invalid IP address: $ip"
        return 1
    fi
    return 0
}

validate_port() {
    local port=$1
    if [[ ! "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        error "Invalid port number: $port"
        return 1
    fi
    return 0
}

validate_ssh_key() {
    local key_path=$1
    if [[ ! -f "$key_path" ]]; then
        error "SSH key file not found: $key_path"
        return 1
    fi
    return 0
}

# SSH command function
run_remote() {
    local ssh_cmd="ssh -o StrictHostKeyChecking=no -i $SSH_KEY_PATH $REMOTE_USER@$REMOTE_IP"
    $ssh_cmd "$@"
}

# File transfer function
transfer_files() {
    info "Transferring files to remote server..."
    scp -o StrictHostKeyChecking=no -i "$SSH_KEY_PATH" -r "$REPO_DIR" "$REMOTE_USER@$REMOTE_IP:/tmp/" || {
        error "File transfer failed"
        return 1
    }
    success "Files transferred successfully"
}

# User input collection
collect_parameters() {
    info "Collecting deployment parameters..."
    
    echo -e "${BLUE}Enter Git Repository URL (https://*.git):${NC}"
    read -r GIT_REPO_URL
    validate_url "$GIT_REPO_URL" || exit 1
    
    echo -e "${BLUE}Enter Personal Access Token:${NC}"
    read -r -s PAT
    
    echo -e "${BLUE}Enter Branch name (default: main):${NC}"
    read -r BRANCH
    BRANCH=${BRANCH:-main}
    
    echo -e "${BLUE}Enter Remote Server Username:${NC}"
    read -r REMOTE_USER
    
    echo -e "${BLUE}Enter Remote Server IP Address:${NC}"
    read -r REMOTE_IP
    validate_ip "$REMOTE_IP" || exit 1
    
    echo -e "${BLUE}Enter SSH Key Path:${NC}"
    read -r SSH_KEY_PATH
    validate_ssh_key "$SSH_KEY_PATH" || exit 1
    
    echo -e "${BLUE}Enter Application Port:${NC}"
    read -r APP_PORT
    validate_port "$APP_PORT" || exit 1
    
    # Extract repository name for directory
    REPO_NAME=$(basename "$GIT_REPO_URL" .git)
    REPO_DIR="$TEMP_DIR/$REPO_NAME"
}

# Repository management
clone_repository() {
    info "Cloning repository..."
    
    mkdir -p "$TEMP_DIR"
    
    # Modify URL to include PAT for authentication
    local auth_url="${GIT_REPO_URL/https:\/\//https://$PAT@}"
    
    if [[ -d "$REPO_DIR" && -d "$REPO_DIR/.git" ]]; then
        info "Repository exists, pulling latest changes..."
        cd "$REPO_DIR"
        git pull origin "$BRANCH" || {
            error "Failed to pull latest changes"
            return 1
        }
    else
        info "Cloning fresh repository..."
        git clone -b "$BRANCH" "$auth_url" "$REPO_DIR" || {
            error "Failed to clone repository"
            return 1
        }
    fi
    
    cd "$REPO_DIR"
    success "Repository ready at: $REPO_DIR"
}

# Project validation
validate_project() {
    info "Validating project structure..."
    
    cd "$REPO_DIR"
    
    if [[ ! -f "Dockerfile" && ! -f "docker-compose.yml" ]]; then
        error "No Dockerfile or docker-compose.yml found in project root"
        return 1
    fi
    
    if [[ -f "Dockerfile" ]]; then
        success "Dockerfile found"
    fi
    
    if [[ -f "docker-compose.yml" ]]; then
        success "docker-compose.yml found"
    fi
    
    return 0
}

# Remote server setup
setup_remote_server() {
    info "Setting up remote server environment..."
    
    run_remote << 'EOF'
#!/bin/bash
set -e

# Update system packages
sudo apt-get update

# Install Docker if not present
if ! command -v docker &> /dev/null; then
    sudo apt-get install -y docker.io
    sudo systemctl enable docker
    sudo systemctl start docker
    sudo usermod -aG docker $USER
fi

# Install Docker Compose if not present
if ! command -v docker-compose &> /dev/null; then
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
fi

# Install Nginx if not present
if ! command -v nginx &> /dev/null; then
    sudo apt-get install -y nginx
    sudo systemctl enable nginx
    sudo systemctl start nginx
fi

# Verify installations
docker --version
docker-compose --version
nginx -v

EOF
    
    success "Remote server setup completed"
}

# Application deployment
deploy_application() {
    info "Deploying application..."
    
    transfer_files
    
    run_remote << EOF
#!/bin/bash
set -e

APP_PORT=$APP_PORT
REPO_NAME="$REPO_NAME"

cd "/tmp/\$REPO_NAME"

# Stop existing containers if they exist
if [ -f "docker-compose.yml" ]; then
    sudo docker-compose down || true
elif [ -f "Dockerfile" ]; then
    sudo docker stop "\$REPO_NAME" 2>/dev/null || true
    sudo docker rm "\$REPO_NAME" 2>/dev/null || true
fi

# Build and run application
if [ -f "docker-compose.yml" ]; then
    sudo docker-compose up -d --build
elif [ -f "Dockerfile" ]; then
    sudo docker build -t "\$REPO_NAME" .
    sudo docker run -d --name "\$REPO_NAME" -p "\$APP_PORT:\$APP_PORT" "\$REPO_NAME"
fi

# Wait for container to start
sleep 10

# Check container status
if [ -f "docker-compose.yml" ]; then
    sudo docker-compose ps
else
    sudo docker ps --filter "name=\$REPO_NAME"
fi

EOF
    
    success "Application deployed successfully"
}

# Nginx configuration
configure_nginx() {
    info "Configuring Nginx as reverse proxy..."
    
    run_remote << EOF
#!/bin/bash
set -e

APP_PORT=$APP_PORT
REPO_NAME="$REPO_NAME"

# Create Nginx configuration
sudo tee /etc/nginx/sites-available/"\$REPO_NAME" > /dev/null << NGINX_CONFIG
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://localhost:\$APP_PORT;
        proxy_set_header Host \\$host;
        proxy_set_header X-Real-IP \\$remote_addr;
        proxy_set_header X-Forwarded-For \\$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \\$scheme;
    }
}
NGINX_CONFIG

# Enable site
sudo ln -sf /etc/nginx/sites-available/"\$REPO_NAME" /etc/nginx/sites-enabled/

# Remove default site if exists
sudo rm -f /etc/nginx/sites-enabled/default

# Test and reload Nginx
sudo nginx -t
sudo systemctl reload nginx

EOF
    
    success "Nginx configured successfully"
}

# Deployment validation
validate_deployment() {
    info "Validating deployment..."
    
    # Check if Docker is running
    if ! run_remote "sudo systemctl is-active docker" | grep -q "active"; then
        error "Docker service is not running"
        return 1
    fi
    success "Docker service is active"
    
    # Check container status
    if run_remote "sudo docker ps --filter name=$REPO_NAME" | grep -q "$REPO_NAME"; then
        success "Application container is running"
    else
        warn "Application container not found by name, checking all containers"
        run_remote "sudo docker ps"
    fi
    
    # Check Nginx status
    if run_remote "sudo systemctl is-active nginx" | grep -q "active"; then
        success "Nginx service is active"
    else
        error "Nginx service is not running"
        return 1
    fi
    
    # Test application endpoint
    info "Testing application endpoint..."
    if run_remote "curl -f http://localhost:$APP_PORT" &>/dev/null; then
        success "Application is responding on port $APP_PORT"
    else
        warn "Application not responding on port $APP_PORT internally"
    fi
    
    # Test through Nginx
    info "Testing through Nginx proxy..."
    if run_remote "curl -f http://localhost" &>/dev/null; then
        success "Nginx proxy is working correctly"
    else
        error "Nginx proxy test failed"
        return 1
    fi
    
    success "Deployment validation completed"
}

# Cleanup function
cleanup_deployment() {
    info "Cleaning up deployment..."
    
    run_remote << EOF
#!/bin/bash
set -e

REPO_NAME="$REPO_NAME"

# Stop and remove containers
if [ -f "/tmp/\$REPO_NAME/docker-compose.yml" ]; then
    cd "/tmp/\$REPO_NAME"
    sudo docker-compose down
else
    sudo docker stop "\$REPO_NAME" 2>/dev/null || true
    sudo docker rm "\$REPO_NAME" 2>/dev/null || true
fi

# Remove Nginx configuration
sudo rm -f /etc/nginx/sites-available/"\$REPO_NAME"
sudo rm -f /etc/nginx/sites-enabled/"\$REPO_NAME"

# Remove application files
sudo rm -rf "/tmp/\$REPO_NAME"

# Reload Nginx
sudo systemctl reload nginx

EOF
    
    success "Cleanup completed"
}

# Main execution flow
main() {
    info "Starting deployment process..."
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --cleanup)
                CLEANUP_FLAG=true
                shift
                ;;
            *)
                error "Unknown option: $1"
                exit 1
                ;;
        esac
    done
    
    if [[ "$CLEANUP_FLAG" == true ]]; then
        collect_parameters
        cleanup_deployment
        exit 0
    fi
    
    # Deployment workflow
    collect_parameters
    clone_repository
    validate_project
    setup_remote_server
    deploy_application
    configure_nginx
    validate_deployment
    
    success "Deployment completed successfully!"
    info "Application should be accessible at: http://$REMOTE_IP"
    info "Detailed logs available at: $LOG_FILE"
}

# Execute main function
main "$@"