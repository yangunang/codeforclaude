# SSH Forwarding Exploration

A comprehensive exploration of SSH forwarding (tunneling) techniques, implementations, and best practices. This repository contains detailed documentation, practical examples, and ready-to-use scripts for managing SSH tunnels.

## Overview

SSH forwarding is a powerful technique that allows you to securely forward network traffic through an encrypted SSH connection. This repository explores:

- **Local Port Forwarding (-L)**: Access remote services through an SSH server
- **Remote Port Forwarding (-R)**: Expose local services through a remote SSH server
- **Dynamic Port Forwarding (-D)**: Create a SOCKS proxy for flexible routing

## Contents

### 📚 Documentation

- **[SSH_FORWARDING_GUIDE.md](SSH_FORWARDING_GUIDE.md)** - Complete technical guide covering:
  - All types of SSH forwarding
  - Security considerations and best practices
  - Troubleshooting common issues
  - Advanced topics and techniques
  - Performance tuning

### 💻 Practical Examples

Located in the [`examples/`](examples/) directory:

- **[python_ssh_tunnel.py](examples/python_ssh_tunnel.py)** - Python-based tunnel manager
  - Object-oriented API
  - Health monitoring
  - Automatic reconnection
  - Cross-platform support

- **[ssh_tunnel_manager.sh](examples/ssh_tunnel_manager.sh)** - Bash tunnel manager
  - Start, stop, restart tunnels
  - Configuration persistence
  - Status monitoring
  - Systemd integration ready

- **[ssh_config_examples.md](examples/ssh_config_examples.md)** - SSH configuration examples
  - Client configurations
  - Server hardening
  - Environment-specific setups
  - Real-world use cases

- **[README.md](examples/README.md)** - Examples documentation and quick start guide

## Quick Start

### 1. Basic SSH Tunneling (Command Line)

```bash
# Local forward: Access remote MySQL through SSH server
ssh -L 3307:database.internal:3306 user@jumphost.example.com

# Connect to database
mysql -h 127.0.0.1 -P 3307 -u dbuser -p

# Remote forward: Expose local web server on remote port
ssh -R 8080:localhost:3000 user@public-server.com

# Dynamic forward: Create SOCKS proxy
ssh -D 1080 user@proxy-server.com
# Configure browser to use SOCKS5 proxy: localhost:1080
```

### 2. Using the Python Tunnel Manager

```bash
cd examples
chmod +x python_ssh_tunnel.py

# Create a local forward tunnel
./python_ssh_tunnel.py local \
    --name db-tunnel \
    --ssh-host jumphost.example.com \
    --ssh-user admin \
    --local-port 5432 \
    --remote-host postgres.internal \
    --remote-port 5432
```

### 3. Using the Bash Tunnel Manager

```bash
cd examples
chmod +x ssh_tunnel_manager.sh

# Start a local forward
./ssh_tunnel_manager.sh start-local \
    mysql 3307 database.internal 3306 jumphost.example.com admin

# List all tunnels
./ssh_tunnel_manager.sh list

# Monitor and auto-restart
./ssh_tunnel_manager.sh monitor
```

### 4. Using SSH Config (~/.ssh/config)

```ssh-config
Host db-tunnel
    HostName jumphost.example.com
    User admin
    LocalForward 5432 postgres.internal:5432
    ServerAliveInterval 60
```

```bash
# Connect (tunnel automatically created)
ssh -N db-tunnel
```

## Common Use Cases

### Database Access
Access production databases through secure bastion hosts:
```bash
ssh -L 5432:prod-db.internal:5432 user@bastion.company.com
psql -h localhost -p 5432 -U app_user
```

### Development Environment
Access multiple internal services simultaneously:
```bash
ssh -L 3000:app:3000 -L 5432:db:5432 -L 6379:redis:6379 user@dev-gateway
```

### Webhook Testing
Test webhooks on local development server:
```bash
ssh -R 8080:localhost:3000 user@public-server.com
# Webhook URL: http://public-server.com:8080/webhook
```

### Secure Browsing
Route browser traffic through secure server:
```bash
ssh -D 1080 user@trusted-server.com
# Configure browser SOCKS5 proxy: localhost:1080
```

### Monitoring and Administration
Access internal monitoring dashboards:
```bash
ssh -L 9090:prometheus:9090 -L 3000:grafana:3000 user@monitoring-host
```

## Features

### Python Tunnel Manager
- ✓ Object-oriented API
- ✓ Health monitoring and auto-restart
- ✓ Multiple simultaneous tunnels
- ✓ Graceful shutdown handling
- ✓ Detailed logging
- ✓ Cross-platform support

### Bash Tunnel Manager
- ✓ Configuration persistence
- ✓ Start, stop, restart, status commands
- ✓ Multiple tunnel management
- ✓ Auto-restart monitoring
- ✓ Systemd integration ready
- ✓ Colorized output

## Requirements

### For Command-Line SSH
- SSH client (OpenSSH)
- SSH access to remote servers
- SSH keys configured

### For Python Scripts
- Python 3.7+
- SSH client installed
- Optional: `paramiko` for pure Python implementation

### For Bash Scripts
- Bash 4.0+
- SSH client
- Standard Unix utilities

## Installation

```bash
# Clone repository
git clone <repository-url>
cd codeforclaude

# Make scripts executable
chmod +x examples/*.py examples/*.sh

# Optional: Install Python dependencies for paramiko-based implementation
pip install paramiko
```

## Security Considerations

### Best Practices

1. **Use Key-Based Authentication**
   ```bash
   ssh-keygen -t ed25519 -C "your_email@example.com"
   ssh-copy-id user@server.com
   ```

2. **Bind to Localhost Only**
   ```bash
   # Good: Only local access
   ssh -L 127.0.0.1:8080:remote:80 user@server

   # Avoid: Accessible from network
   ssh -L 0.0.0.0:8080:remote:80 user@server
   ```

3. **Server-Side Hardening**
   ```
   # /etc/ssh/sshd_config
   AllowTcpForwarding yes
   GatewayPorts no
   PermitRootLogin no
   PasswordAuthentication no
   ```

4. **Monitor and Audit**
   ```bash
   # Check active tunnels
   ps aux | grep "ssh.*-[LRD]"

   # View server logs
   sudo tail -f /var/log/auth.log
   ```

5. **Use Connection Timeouts**
   ```bash
   ssh -o ServerAliveInterval=60 -o ServerAliveCountMax=3 ...
   ```

## Advanced Features

### Connection Multiplexing
Share a single SSH connection for multiple tunnels:
```ssh-config
Host *
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 600
```

### Multi-Hop Jumping
Access services through multiple intermediate servers:
```bash
ssh -J jump1.com,jump2.com -L 8080:target:80 user@target
```

### AutoSSH Integration
Automatic reconnection for reliable tunnels:
```bash
autossh -M 20000 -N -L 8080:remote:80 user@server
```

### Systemd Services
Persistent tunnels that survive reboots:
```ini
# ~/.config/systemd/user/ssh-tunnel@.service
[Unit]
Description=SSH Tunnel to %I

[Service]
ExecStart=/usr/bin/ssh -NT %i
Restart=always

[Install]
WantedBy=default.target
```

## Documentation Structure

```
codeforclaude/
├── README.md                           # This file
├── SSH_FORWARDING_GUIDE.md            # Complete technical guide
└── examples/
    ├── README.md                       # Examples documentation
    ├── python_ssh_tunnel.py           # Python tunnel manager
    ├── ssh_tunnel_manager.sh          # Bash tunnel manager
    └── ssh_config_examples.md         # SSH config examples
```

## Troubleshooting

### Connection Refused
```bash
# Test from SSH server
ssh user@ssh-server "telnet target-host target-port"
```

### Port Already in Use
```bash
# Find and kill conflicting process
lsof -i :8080
pkill -f "ssh.*8080"
```

### Tunnel Dies Quickly
```bash
# Use verbose mode for debugging
ssh -vvv -L 8080:remote:80 user@server

# Check server logs
ssh user@server "sudo tail -f /var/log/auth.log"
```

### Slow Performance
```bash
# Try faster cipher
ssh -c aes128-gcm@openssh.com -L 8080:remote:80 user@server

# Disable compression on fast networks
ssh -o Compression=no -L 8080:remote:80 user@server
```

## Resources

- [OpenSSH Documentation](https://www.openssh.com/manual.html)
- [SSH Mastery Book](https://mwl.io/nonfiction/tools#ssh)
- [RFC 4254 - SSH Connection Protocol](https://tools.ietf.org/html/rfc4254)

## Contributing

Contributions are welcome! Areas for improvement:
- Additional language implementations (Go, Rust, etc.)
- More real-world use case examples
- Platform-specific configurations (Windows, macOS)
- Integration with container orchestration
- Additional security patterns

## License

This repository is provided for educational purposes. Use at your own risk.

## Author

Created as an exploration of SSH forwarding techniques and best practices.

---

**Note**: Always ensure you have proper authorization before establishing SSH tunnels to any systems. Review your organization's security policies regarding SSH forwarding.
