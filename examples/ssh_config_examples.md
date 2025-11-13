# SSH Configuration Examples

This document provides practical SSH configuration examples for various forwarding scenarios.

## SSH Client Configuration (~/.ssh/config)

### Basic Database Access Through Bastion

```ssh-config
# MySQL Database Access
Host mysql-prod
    HostName bastion.company.com
    User dbadmin
    IdentityFile ~/.ssh/id_rsa_prod
    LocalForward 3307 mysql.internal.company.com:3306
    ServerAliveInterval 60
    ServerAliveCountMax 3

# PostgreSQL Database Access
Host postgres-prod
    HostName bastion.company.com
    User dbadmin
    IdentityFile ~/.ssh/id_rsa_prod
    LocalForward 5433 postgres.internal.company.com:5432
    ServerAliveInterval 60
    ServerAliveCountMax 3
```

Usage:
```bash
# Start tunnel
ssh -N mysql-prod

# Connect to database
mysql -h 127.0.0.1 -P 3307 -u app_user -p
```

### Multi-Hop Jump Hosts

```ssh-config
# Jump through multiple hosts
Host internal-server
    HostName 10.0.2.100
    User admin
    ProxyJump jump1.company.com,jump2.company.com
    LocalForward 8080 localhost:80

# Alternative syntax
Host internal-db
    HostName database.internal
    User dbuser
    ProxyCommand ssh -W %h:%p jump1.company.com
    LocalForward 5432 localhost:5432
```

### SOCKS Proxy for Network Access

```ssh-config
# Corporate network SOCKS proxy
Host corp-proxy
    HostName vpn.company.com
    User employee
    IdentityFile ~/.ssh/id_rsa_corp
    DynamicForward 1080
    ServerAliveInterval 60
    ServerAliveCountMax 3
    Compression yes

# Development environment proxy
Host dev-proxy
    HostName dev-gateway.company.com
    User developer
    DynamicForward 9050
    LocalForward 3000 dev-web.internal:3000
    LocalForward 5432 dev-db.internal:5432
```

### Connection Multiplexing (Single Connection, Multiple Tunnels)

```ssh-config
Host *
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 600
    ServerAliveInterval 60
    ServerAliveCountMax 3

Host jump-server
    HostName jumphost.example.com
    User admin
    IdentityFile ~/.ssh/id_rsa

# Use the multiplexed connection
Host service-a
    HostName localhost
    Port 2222
    ProxyCommand ssh -W %h:%p jump-server
    LocalForward 8080 service-a.internal:80

Host service-b
    HostName localhost
    Port 2222
    ProxyCommand ssh -W %h:%p jump-server
    LocalForward 8081 service-b.internal:80
```

### Remote Forward for Webhook Development

```ssh-config
# Expose local dev server for webhook testing
Host webhook-server
    HostName public-server.example.com
    User devuser
    IdentityFile ~/.ssh/id_rsa_dev
    RemoteForward 3000 localhost:3000
    RemoteForward 8080 localhost:8080
    ServerAliveInterval 30
```

### Port Forwarding with Specific Bind Addresses

```ssh-config
# Bind to specific interface (not just localhost)
Host shared-tunnel
    HostName gateway.example.com
    User tunneluser
    # Allow LAN access to forwarded port
    LocalForward 192.168.1.100:8080 internal-web:80
    # Localhost only (more secure)
    LocalForward 127.0.0.1:5432 internal-db:5432
```

### Auto-connecting Tunnels with Systemd

Create `~/.config/systemd/user/ssh-tunnel@.service`:

```ini
[Unit]
Description=SSH Tunnel to %I
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/ssh -NT -o ServerAliveInterval=60 -o ExitOnForwardFailure=yes %i
RestartSec=5
Restart=always

[Install]
WantedBy=default.target
```

SSH config for use with systemd:

```ssh-config
Host tunnel-mysql
    HostName bastion.example.com
    User admin
    IdentityFile ~/.ssh/id_rsa
    LocalForward 3307 mysql.internal:3306

Host tunnel-redis
    HostName bastion.example.com
    User admin
    IdentityFile ~/.ssh/id_rsa
    LocalForward 6380 redis.internal:6379
```

Enable tunnels:
```bash
systemctl --user enable ssh-tunnel@tunnel-mysql
systemctl --user start ssh-tunnel@tunnel-mysql
systemctl --user status ssh-tunnel@tunnel-mysql
```

## SSH Server Configuration (/etc/ssh/sshd_config)

### Secure Production Server

```ssh-config
# Disable root login
PermitRootLogin no

# Key-based authentication only
PubkeyAuthentication yes
PasswordAuthentication no
ChallengeResponseAuthentication no

# Allow TCP forwarding
AllowTcpForwarding yes

# Restrict remote forwarding (no GatewayPorts)
GatewayPorts no

# Disable X11 forwarding
X11Forwarding no

# Keep connections alive
ClientAliveInterval 300
ClientAliveCountMax 2

# Limit sessions
MaxSessions 10
MaxStartups 10:30:60

# Restrict users who can forward
Match User tunneluser
    AllowTcpForwarding yes
    PermitTunnel no
    X11Forwarding no
    AllowAgentForwarding no

Match User admin
    AllowTcpForwarding yes
    GatewayPorts no
```

### Development/Testing Server

```ssh-config
# More permissive for development
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication yes

# Allow all forwarding types
AllowTcpForwarding yes
GatewayPorts yes
PermitTunnel yes

# Keep alive
ClientAliveInterval 60
ClientAliveCountMax 3

# Logging
LogLevel VERBOSE
SyslogFacility AUTH
```

### Bastion/Jump Host Configuration

```ssh-config
# Bastion host - jump only, no interactive sessions
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no

# Allow forwarding
AllowTcpForwarding yes
AllowStreamLocalForwarding yes
GatewayPorts no

# Force command for specific users (restrict to port forwarding only)
Match User jumpuser
    ForceCommand /bin/false
    AllowTcpForwarding yes
    PermitTTY no
    X11Forwarding no
    PermitTunnel no

# Keep connections alive
ClientAliveInterval 120
ClientAliveCountMax 3

# Logging and auditing
LogLevel VERBOSE
```

### Public-Facing Server with Remote Forwarding

```ssh-config
# Allow remote port forwarding for webhooks/demos
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no

AllowTcpForwarding yes

# Allow remote hosts to connect to forwarded ports
GatewayPorts clientspecified

# Restrict to specific users
Match User webhook-dev
    GatewayPorts yes
    AllowTcpForwarding remote
    X11Forwarding no

# Limit ports that can be used for remote forwarding
Match User webhook-dev
    # Use firewall rules or iptables to limit which ports can be bound
    AllowTcpForwarding yes
```

## Advanced Patterns

### Dynamic Host Configuration

```ssh-config
# Pattern matching for multiple similar hosts
Host db-*
    User dbadmin
    IdentityFile ~/.ssh/id_rsa_db
    ServerAliveInterval 60
    LocalForward 5432 %h.internal:5432

Host web-*
    User webadmin
    IdentityFile ~/.ssh/id_rsa_web
    LocalForward 80 %h.internal:80
    LocalForward 443 %h.internal:443

# Use with: ssh db-prod, ssh db-staging, etc.
```

### Conditional Configuration

```ssh-config
# Different settings based on network
Match host *.company.com exec "ip route get 1 | grep -q 'via 192.168'"
    # On corporate network, no proxy needed
    ProxyCommand none

Match host *.company.com
    # Outside corporate network, use jump host
    ProxyJump vpn.company.com
```

### Tunnel Chains

```ssh-config
# Chain multiple tunnels together
Host level-1
    HostName gateway1.example.com
    User admin
    LocalForward 2222 gateway2.internal:22

Host level-2
    HostName localhost
    Port 2222
    User admin
    LocalForward 3333 gateway3.internal:22

Host level-3
    HostName localhost
    Port 3333
    User admin
    LocalForward 8080 final-target:80
```

## Environment-Specific Configurations

### ~/.ssh/config.d/ Organization

Main config (`~/.ssh/config`):
```ssh-config
Include config.d/*.conf

# Global defaults
Host *
    ServerAliveInterval 60
    ServerAliveCountMax 3
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 600
```

Production (`~/.ssh/config.d/production.conf`):
```ssh-config
Host prod-*
    User prodadmin
    IdentityFile ~/.ssh/id_rsa_production
    StrictHostKeyChecking yes

Host prod-db
    HostName db.prod.company.com
    LocalForward 5432 localhost:5432
```

Development (`~/.ssh/config.d/development.conf`):
```ssh-config
Host dev-*
    User developer
    IdentityFile ~/.ssh/id_rsa_dev

Host dev-env
    HostName dev.company.com
    LocalForward 3000 localhost:3000
    LocalForward 5432 localhost:5432
    LocalForward 6379 localhost:6379
    DynamicForward 9050
```

## Security Best Practices

### Minimal Permissions Configuration

```ssh-config
Host sensitive-server
    HostName secure.example.com
    User admin
    IdentityFile ~/.ssh/id_rsa_secure

    # Security hardening
    StrictHostKeyChecking yes
    VerifyHostKeyDNS yes
    HashKnownHosts yes

    # Disable features not needed
    ForwardAgent no
    ForwardX11 no

    # Use strong ciphers
    Ciphers aes256-gcm@openssh.com,aes128-gcm@openssh.com
    MACs hmac-sha2-512,hmac-sha2-256
    KexAlgorithms curve25519-sha256,diffie-hellman-group-exchange-sha256

    # Connection monitoring
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

### Audit Logging

Server configuration for detailed logging:
```ssh-config
# /etc/ssh/sshd_config

# Detailed logging
LogLevel VERBOSE
SyslogFacility AUTH

# Log all forwarding attempts
LogLevel INFO

# Use PAM for additional logging
UsePAM yes

# Log successful/failed authentications
# Check /var/log/auth.log or /var/log/secure
```

## Troubleshooting Configurations

### Debug Configuration

```ssh-config
Host debug-tunnel
    HostName problematic-server.example.com
    User admin

    # Maximum verbosity
    LogLevel DEBUG3

    # Show what config is being used
    # Run: ssh -G debug-tunnel

    # Test connection without forwarding
    # Run: ssh -v debug-tunnel
```

### Test Configuration

```bash
# Validate syntax
ssh -G hostname

# Test connection with verbose output
ssh -vvv hostname

# Check which config file is being used
ssh -F ~/.ssh/config.test hostname

# Test specific forward
ssh -v -N -L 8080:remote:80 hostname
```

## Real-World Use Case Configurations

### Full Development Environment

```ssh-config
Host dev-all
    HostName dev-gateway.company.com
    User developer
    IdentityFile ~/.ssh/id_rsa_dev

    # Web application
    LocalForward 3000 app-server:3000

    # API backend
    LocalForward 8000 api-server:8000

    # Databases
    LocalForward 5432 postgres:5432
    LocalForward 3306 mysql:3306
    LocalForward 27017 mongodb:27017

    # Cache and queues
    LocalForward 6379 redis:6379
    LocalForward 5672 rabbitmq:5672

    # Monitoring
    LocalForward 9090 prometheus:9090
    LocalForward 3001 grafana:3000

    # SOCKS for everything else
    DynamicForward 1080

    # Keep alive
    ServerAliveInterval 30
    ServerAliveCountMax 5

    # Connection multiplexing
    ControlMaster auto
    ControlPath ~/.ssh/dev-socket
    ControlPersist 1h
```

### Secure Production Access

```ssh-config
# Two-factor jump host
Host prod-bastion
    HostName bastion.prod.company.com
    User prod-admin
    IdentityFile ~/.ssh/id_rsa_production
    StrictHostKeyChecking yes

# Production database (read-only)
Host prod-db-readonly
    HostName localhost
    Port 2222
    User readonly
    ProxyJump prod-bastion
    LocalForward 5433 prod-db-replica:5432

# Production monitoring
Host prod-metrics
    HostName localhost
    Port 2222
    ProxyJump prod-bastion
    LocalForward 9090 prometheus:9090
    LocalForward 3000 grafana:3000
```

This configuration provides secure, organized access to production systems with clear separation of concerns and minimal privileges.
