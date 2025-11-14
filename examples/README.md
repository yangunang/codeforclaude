# SSH Forwarding Examples

This directory contains practical examples and implementations of SSH forwarding techniques.

## Contents

### Documentation
- **ssh_config_examples.md** - Comprehensive SSH configuration examples for various scenarios

### Scripts and Tools
- **python_ssh_tunnel.py** - Python-based SSH tunnel manager with health monitoring
- **ssh_tunnel_manager.sh** - Bash script for managing persistent SSH tunnels

## Quick Start

### Using the Python Tunnel Manager

```bash
# Make executable
chmod +x python_ssh_tunnel.py

# Example 1: Local forward to MySQL database
./python_ssh_tunnel.py local \
    --name mysql-tunnel \
    --ssh-host jumphost.example.com \
    --ssh-user admin \
    --local-port 3307 \
    --remote-host database.internal \
    --remote-port 3306 \
    --monitor

# Example 2: SOCKS proxy
./python_ssh_tunnel.py dynamic \
    --name socks-proxy \
    --ssh-host proxy.example.com \
    --ssh-user admin \
    --local-port 1080
```

### Using the Bash Tunnel Manager

```bash
# Make executable
chmod +x ssh_tunnel_manager.sh

# Create local port forward
./ssh_tunnel_manager.sh start-local \
    mysql 3307 database.internal 3306 jumphost.example.com admin

# Create SOCKS proxy
./ssh_tunnel_manager.sh start-dynamic \
    proxy 1080 proxy-server.com admin

# List all tunnels
./ssh_tunnel_manager.sh list

# Monitor and auto-restart tunnels
./ssh_tunnel_manager.sh monitor
```

## Common Use Cases

### 1. Database Access Through Bastion Host

**Scenario**: Access production database through secure jump host

```bash
# Using Python
./python_ssh_tunnel.py local \
    --name prod-db \
    --ssh-host bastion.company.com \
    --ssh-user dbadmin \
    --ssh-key ~/.ssh/id_rsa_prod \
    --local-port 5432 \
    --remote-host postgres.internal \
    --remote-port 5432

# Connect to database
psql -h localhost -p 5432 -U app_user -d production
```

### 2. Development Environment Access

**Scenario**: Access multiple internal services for local development

SSH Config (`~/.ssh/config`):
```
Host dev-env
    HostName dev-gateway.company.com
    User developer
    LocalForward 3000 app-server:3000
    LocalForward 5432 postgres:5432
    LocalForward 6379 redis:6379
    DynamicForward 1080
```

```bash
# Connect (all tunnels automatically created)
ssh -N dev-env
```

### 3. Webhook Testing with Remote Forward

**Scenario**: Test webhooks on local development server

```bash
# Using Bash script
./ssh_tunnel_manager.sh start-remote \
    webhook 8080 localhost 3000 public-server.com devuser

# Your local server on port 3000 is now accessible at:
# http://public-server.com:8080
```

### 4. Secure Browsing on Untrusted Network

**Scenario**: Route all browser traffic through secure server

```bash
# Create SOCKS proxy
./ssh_tunnel_manager.sh start-dynamic \
    secure-proxy 1080 trusted-server.com myuser ~/.ssh/id_rsa

# Configure browser:
# SOCKS5 proxy: localhost:1080
# Proxy DNS: Yes
```

### 5. Multi-Service Development Setup

**Python Script Example**:
```python
from python_ssh_tunnel import SSHTunnelManager

manager = SSHTunnelManager()

# Database
manager.local_forward(
    name='postgres',
    local_port=5432,
    remote_host='db.internal',
    remote_port=5432,
    ssh_host='dev-gateway.com',
    ssh_user='developer'
)

# Redis cache
manager.local_forward(
    name='redis',
    local_port=6379,
    remote_host='redis.internal',
    remote_port=6379,
    ssh_host='dev-gateway.com',
    ssh_user='developer'
)

# SOCKS proxy for other services
manager.dynamic_forward(
    name='socks',
    local_port=1080,
    ssh_host='dev-gateway.com',
    ssh_user='developer'
)

# Monitor all tunnels
manager.monitor()
```

## Features Comparison

| Feature | Python Script | Bash Script |
|---------|--------------|-------------|
| Local Forward | ✓ | ✓ |
| Remote Forward | ✓ | ✓ |
| Dynamic Forward | ✓ | ✓ |
| Auto-restart | ✓ | ✓ |
| Health Monitoring | ✓ | ✓ |
| Logging | ✓ | ✓ |
| Configuration Persistence | Partial | ✓ |
| Cross-platform | ✓ | Linux/Mac only |
| Dependencies | Python 3 | Bash, SSH |
| Programmatic API | ✓ | ✗ |

## Installation Requirements

### Python Script
- Python 3.7+
- SSH client installed
- SSH keys configured

```bash
# Install dependencies (if using paramiko)
pip install paramiko

# Or use system SSH (no extra dependencies)
```

### Bash Script
- Bash 4.0+
- SSH client
- Standard Unix utilities (grep, awk, ps, etc.)

```bash
# Install SSH client (if needed)
sudo apt-get install openssh-client  # Debian/Ubuntu
sudo yum install openssh-clients      # CentOS/RHEL
```

## Configuration

### SSH Key Setup

```bash
# Generate SSH key
ssh-keygen -t ed25519 -C "your_email@example.com"

# Copy to server
ssh-copy-id user@server.com

# Test connection
ssh user@server.com
```

### SSH Config Organization

Create `~/.ssh/config`:
```
Host *
    ServerAliveInterval 60
    ServerAliveCountMax 3
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 600

Include config.d/*.conf
```

Create organized configs in `~/.ssh/config.d/`:
- `production.conf` - Production server configs
- `development.conf` - Development environment configs
- `tunnels.conf` - Tunnel-specific configurations

## Systemd Integration

For persistent tunnels that survive reboots:

Create `~/.config/systemd/user/ssh-tunnel@.service`:
```ini
[Unit]
Description=SSH Tunnel to %I
After=network.target

[Service]
ExecStart=/usr/bin/ssh -NT -o ServerAliveInterval=60 -o ExitOnForwardFailure=yes %i
RestartSec=5
Restart=always

[Install]
WantedBy=default.target
```

Usage:
```bash
# Enable and start
systemctl --user enable ssh-tunnel@prod-db
systemctl --user start ssh-tunnel@prod-db

# Check status
systemctl --user status ssh-tunnel@prod-db

# View logs
journalctl --user -u ssh-tunnel@prod-db -f
```

## Troubleshooting

### Connection Refused
```bash
# Test connectivity from SSH server
ssh user@ssh-server "telnet target-host target-port"

# Check if service is listening
ssh user@ssh-server "netstat -tuln | grep <port>"
```

### Tunnel Dies Quickly
```bash
# Check SSH server logs
ssh user@server "sudo tail -f /var/log/auth.log"

# Use verbose mode
ssh -vvv -L 8080:remote:80 user@server

# Check for firewall issues
ssh user@server "sudo iptables -L -n -v"
```

### Port Already in Use
```bash
# Find process using port
lsof -i :8080
netstat -tulpn | grep 8080

# Kill existing tunnel
pkill -f "ssh.*8080"

# Or use the tunnel manager
./ssh_tunnel_manager.sh stop <tunnel-name>
```

### Performance Issues
```bash
# Try faster cipher
ssh -c aes128-gcm@openssh.com -L 8080:remote:80 user@server

# Disable compression on fast networks
ssh -o Compression=no -L 8080:remote:80 user@server

# Check network latency
ping server.com
mtr server.com
```

## Security Best Practices

1. **Use Key-Based Authentication**
   - Never use passwords for production tunnels
   - Use separate keys for different environments
   - Protect private keys with passphrases

2. **Limit Binding Addresses**
   ```bash
   # Bind only to localhost
   ssh -L 127.0.0.1:8080:remote:80 user@server

   # Avoid binding to all interfaces unless necessary
   # DON'T: ssh -L 0.0.0.0:8080:remote:80 user@server
   ```

3. **Server-Side Restrictions**
   - Configure `AllowTcpForwarding` per-user
   - Use `GatewayPorts no` unless required
   - Monitor and log forwarding activity

4. **Audit and Monitor**
   ```bash
   # Check active tunnels
   ps aux | grep "ssh.*-[LRD]"

   # Monitor traffic
   sudo tcpdump -i lo port 8080

   # Check server logs
   sudo tail -f /var/log/auth.log
   ```

5. **Use Connection Limits**
   ```
   # SSH config
   Host *
       ServerAliveInterval 60
       ServerAliveCountMax 3
       ConnectTimeout 10
   ```

## Advanced Usage

### AutoSSH for Reliability

```bash
# Install autossh
sudo apt-get install autossh

# Use for reliable tunneling
autossh -M 20000 -f -N -L 8080:remote:80 user@server

# With environment variables
export AUTOSSH_GATETIME=0
export AUTOSSH_PORT=20000
autossh -N -L 8080:remote:80 user@server
```

### Multi-Hop Tunneling

```bash
# Modern SSH (ProxyJump)
ssh -J jump1,jump2 -L 8080:target:80 user@target

# Legacy (ProxyCommand)
ssh -o ProxyCommand="ssh -W %h:%p jump1" \
    -L 8080:target:80 user@target
```

### Tunnel Through SOCKS Proxy

```bash
# Create SOCKS proxy
ssh -D 1080 user@proxy-server

# Use with curl
curl --socks5 localhost:1080 http://internal-service

# Use with git
git config --global http.proxy socks5://localhost:1080

# Use with proxychains
proxychains4 command
```

## Resources

- [SSH Forwarding Guide](../SSH_FORWARDING_GUIDE.md) - Complete technical guide
- [OpenSSH Documentation](https://www.openssh.com/manual.html)
- [SSH Config Examples](./ssh_config_examples.md) - Detailed configuration examples

## Contributing

Feel free to submit improvements or additional examples!

## License

These examples are provided as-is for educational purposes.
