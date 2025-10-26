# Automated Deployment Script

A robust, production-grade Bash script that automates the setup, deployment, and configuration of Dockerized applications on remote Linux servers.

## 🚀 Features

- 🔐 **Secure SSH-based remote deployment**
- 🐳 **Docker and Docker Compose support**
- 🔄 **Nginx reverse proxy configuration** 
- 📝 **Comprehensive logging with timestamps**
- 🛡️ **Robust error handling and validation**
- 🧹 **Idempotent operations and cleanup**
- 🔍 **Deployment validation and health checks**
- ⚡ **Automatic dependency installation**

## 📋 Prerequisites

### Local Machine
- Bash 4.0+
- Git
- SSH client
- SCP

### Remote Server
- Ubuntu/Debian-based Linux distribution
- SSH access with key-based authentication
- sudo privileges for the provided user
- Internet access for package installation

## 🛠️ Installation

1. **Clone or download the deployment script:**
```bash
curl -O https://raw.githubusercontent.com/username/repo/main/deploy.sh
chmod +x deploy.sh
```

2. **Ensure your SSH key has access to the remote server:**
```bash
ssh-add /path/to/your/ssh-key
```

## 📖 Usage

### Basic Deployment
```bash
./deploy.sh
```

### Cleanup Existing Deployment
```bash
./deploy.sh --cleanup
```

### Script Parameters
When running the script, you'll be prompted for:

| Parameter | Description | Example |
|-----------|-------------|---------|
| **Git Repository URL** | Your application's Git repository URL | `https://github.com/username/myapp.git` |
| **Personal Access Token** | GitHub PAT with repo access | `ghp_xxxxxxxxxxxx` |
| **Branch name** | Branch to deploy (optional) | `main` or `develop` |
| **Remote Server Username** | SSH username on target server | `ubuntu` or `deploy-user` |
| **Remote Server IP Address** | Target server IP | `192.168.1.100` |
| **SSH Key Path** | Path to private SSH key | `~/.ssh/id_rsa` |
| **Application Port** | Internal container port | `8080`, `3000`, `5000` |

## 🔧 What the Script Does

### 1. **Parameter Collection & Validation**
- Validates Git URL format
- Checks SSH key existence
- Verifies IP address format
- Validates port number range

### 2. **Repository Management**
- Clones repository using PAT authentication
- Switches to specified branch
- Pulls latest changes if repository exists
- Handles authentication errors gracefully

### 3. **Project Validation**
- Checks for Dockerfile or docker-compose.yml
- Validates project structure
- Provides clear error messages for missing files

### 4. **Remote Server Setup**
- Updates system packages
- Installs Docker and Docker Compose
- Installs and configures Nginx
- Adds user to Docker group
- Enables and starts services

### 5. **Application Deployment**
- Transfers project files via SCP
- Builds Docker images
- Runs containers in detached mode
- Handles both Dockerfile and docker-compose.yml projects

### 6. **Nginx Reverse Proxy**
- Creates dynamic Nginx configuration
- Sets up port 80 to forward to application port
- Tests configuration before reloading
- Removes default Nginx site

### 7. **Deployment Validation**
- Checks Docker service status
- Verifies container health
- Tests application endpoints
- Validates Nginx proxy functionality

## 📊 Logging

The script creates comprehensive log files in the format:
```
deploy_YYYYMMDD_HHMMSS.log
```

**Log includes:**
- Timestamped operations
- Success/failure status for each step
- Error messages with context
- Service status checks
- Deployment validation results

## 🛡️ Error Handling

- **Input Validation**: Comprehensive validation of all user inputs
- **SSH Connectivity**: Tests remote server connectivity before deployment
- **Service Checks**: Verifies all required services are running
- **Graceful Failure**: Provides meaningful error messages and exit codes
- **Automatic Cleanup**: Cleans up temporary files on script completion
- **Interrupt Handling**: Properly handles Ctrl+C interruptions

## 🔄 Idempotency

The script is designed to be safely re-runnable:

- **Container Management**: Stops and removes existing containers before redeployment
- **Configuration Updates**: Overwrites Nginx config with latest version
- **File Management**: Replaces application files with latest version
- **Service Management**: Ensures services are in correct state

## 🧹 Cleanup Operations

The `--cleanup` flag removes:

- ✅ Running application containers
- ✅ Nginx configuration files
- ✅ Temporary application files
- ✅ Docker images (if no longer needed)

## 🎯 Example Usage

### Complete Deployment Flow
```bash
$ ./deploy.sh
Enter Git Repository URL (https://*.git): https://github.com/username/myapp.git
Enter Personal Access Token: [hidden input]
Enter Branch name (default: main): develop
Enter Remote Server Username: ubuntu
Enter Remote Server IP Address: 192.168.1.100
Enter SSH Key Path: /home/user/.ssh/id_rsa
Enter Application Port: 3000
```

### Expected Output
```
2024-01-15 10:30:45 [INFO] Starting deployment process...
2024-01-15 10:30:45 [INFO] Collecting deployment parameters...
2024-01-15 10:30:50 [INFO] Cloning repository...
2024-01-15 10:31:15 [SUCCESS] Repository ready at: /tmp/deploy_123456789/myapp
2024-01-15 10:31:15 [INFO] Validating project structure...
2024-01-15 10:31:15 [SUCCESS] Dockerfile found
...
2024-01-15 10:35:20 [SUCCESS] Deployment completed successfully!
2024-01-15 10:35:20 [INFO] Application should be accessible at: http://192.168.1.100
2024-01-15 10:35:20 [INFO] Detailed logs available at: deploy_20240115_103045.log
```

## 🔍 Troubleshooting

### Common Issues

1. **SSH Connection Failed**
   - Verify SSH key path and permissions
   - Check remote server accessibility
   - Ensure username is correct

2. **Repository Clone Failed**
   - Verify PAT has repository access
   - Check Git URL format
   - Ensure branch exists

3. **Docker Installation Failed**
   - Check internet connectivity on remote server
   - Verify sudo privileges
   - Check system compatibility

4. **Application Not Accessible**
   - Verify application port is correct
   - Check container logs: `docker logs <container_name>`
   - Test internal connectivity first

### Checking Logs
```bash
tail -f deploy_20240115_103045.log
```

### Manual Verification
```bash
# Check running containers
ssh -i /path/to/key user@ip "docker ps"

# Check Nginx status
ssh -i /path/to/key user@ip "systemctl status nginx"

# Test application directly
ssh -i /path/to/key user@ip "curl http://localhost:APP_PORT"
```

## 📝 Notes

- The script assumes an Ubuntu/Debian-based remote server
- Docker containers are run with `sudo` privileges
- Nginx configuration replaces any existing site with the same name
- Temporary files are automatically cleaned up on script completion
- The script is designed for development and staging environments

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📄 License

This project is licensed under the MIT License.
