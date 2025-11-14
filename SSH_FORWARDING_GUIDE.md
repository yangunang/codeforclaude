# SSH Forwarding: Comprehensive Guide

## Table of Contents
1. [Overview](#overview)
2. [Types of SSH Forwarding](#types-of-ssh-forwarding)
3. [Local Port Forwarding](#local-port-forwarding)
4. [Remote Port Forwarding](#remote-port-forwarding)
5. [Dynamic Port Forwarding](#dynamic-port-forwarding)
6. [Use Cases](#use-cases)
7. [Security Considerations](#security-considerations)
8. [Implementation Examples](#implementation-examples)
9. [Troubleshooting](#troubleshooting)

---

## Overview

SSH forwarding (also known as SSH tunneling) is a technique that allows you to forward network traffic through an SSH connection. It creates an encrypted tunnel between your local machine and a remote server, enabling secure access to services and bypassing network restrictions.

### Key Benefits
- **Encryption**: All forwarded traffic is encrypted
- **Security**: Protects sensitive data from interception
- **Firewall Bypass**: Access services behind firewalls
- **Privacy**: Masks your connection source
- **Multi-hop Access**: Reach services through intermediate servers

---

## Types of SSH Forwarding

### 1. Local Port Forwarding (-L)
Forwards a local port to a remote destination through an SSH server.

### 2. Remote Port Forwarding (-R)
Forwards a port on the remote server back to your local machine.

### 3. Dynamic Port Forwarding (-D)
Creates a SOCKS proxy for dynamic application-level forwarding.

---

## Local Port Forwarding

### Concept
```
[Local Machine] --SSH--> [SSH Server] ---> [Target Service]
   Port A                                    Port B
```

Traffic sent to your local port A is forwarded through the SSH server to port B on the target service.

### Syntax
```bash
ssh -L [local_port]:[target_host]:[target_port] user@ssh_server
```

### Examples

#### Example 1: Access Remote Database
```bash
# Forward local port 3307 to MySQL on remote server
ssh -L 3307:localhost:3306 user@database-server.com

# Now connect to MySQL locally
mysql -h 127.0.0.1 -P 3307 -u dbuser -p
```

#### Example 2: Access Internal Web Service
```bash
# Access an internal web service through a jump server
ssh -L 8080:internal-web:80 user@jumpserver.com

# Open browser to http://localhost:8080
```

#### Example 3: Multi-hop Forwarding
```bash
# Access service on Network B through SSH server in Network A
ssh -L 5432:database.networkB.local:5432 user@gateway.networkA.com

# Connect to PostgreSQL
psql -h localhost -p 5432 -U postgres
```

### Advanced Options
```bash
# Bind to specific interface
ssh -L 192.168.1.10:8080:remote:80 user@server

# Background process with no shell
ssh -fN -L 8080:remote:80 user@server

# Multiple forwards in one connection
ssh -L 8080:web:80 -L 3307:db:3306 user@server
```

---

## Remote Port Forwarding

### Concept
```
[Local Machine] <--SSH-- [SSH Server] <--- [External Clients]
   Service                  Port A
```

Allows external clients to access services running on your local machine by connecting to the SSH server.

### Syntax
```bash
ssh -R [remote_port]:[local_host]:[local_port] user@ssh_server
```

### Examples

#### Example 1: Expose Local Web Server
```bash
# Make your local web server (port 3000) accessible through remote server
ssh -R 8080:localhost:3000 user@public-server.com

# Others can access: http://public-server.com:8080
```

#### Example 2: Remote Development Access
```bash
# Allow remote team to access your local dev environment
ssh -R 5000:localhost:5000 user@collab-server.com
```

#### Example 3: Bypass NAT/Firewall
```bash
# Make local SSH accessible from outside NAT
ssh -R 2222:localhost:22 user@vps-server.com

# Remote user can connect: ssh -p 2222 user@vps-server.com
```

### Configuration Requirements
Remote forwarding often requires server-side configuration:

```bash
# /etc/ssh/sshd_config on SSH server
GatewayPorts yes        # Allow remote hosts to connect
AllowTcpForwarding yes  # Enable TCP forwarding
```

---

## Dynamic Port Forwarding

### Concept
Creates a SOCKS proxy server that dynamically forwards traffic to any destination through the SSH server.

### Syntax
```bash
ssh -D [local_port] user@ssh_server
```

### Examples

#### Example 1: SOCKS Proxy for Browser
```bash
# Create SOCKS proxy on port 1080
ssh -D 1080 user@ssh-server.com

# Configure browser to use SOCKS5 proxy: localhost:1080
```

#### Example 2: Route All Traffic Through VPN-like Tunnel
```bash
# Create SOCKS proxy and background it
ssh -fN -D 9050 user@server.com

# Configure applications to use proxy at localhost:9050
```

#### Example 3: Access Multiple Services
```bash
# Single SOCKS proxy for entire internal network access
ssh -D 8888 user@corporate-gateway.com

# Use proxychains or configure apps to use localhost:8888
```

### Using with Applications

#### Browser Configuration
Firefox:
1. Preferences → Network Settings → Manual proxy configuration
2. SOCKS Host: localhost, Port: 1080
3. SOCKS v5, Proxy DNS

#### Command Line Tools
```bash
# Using curl with SOCKS proxy
curl --socks5 localhost:1080 http://internal-service.local

# Using proxychains
proxychains4 -f proxy.conf curl http://internal-service.local
```

---

## Use Cases

### 1. Database Access
**Scenario**: Access production database through bastion host
```bash
ssh -L 5432:prod-db.internal:5432 user@bastion.company.com
```

### 2. Development Environment
**Scenario**: Test webhooks on local development server
```bash
ssh -R 3000:localhost:3000 user@public-server.com
```

### 3. Secure Browsing
**Scenario**: Browse securely on untrusted network (coffee shop)
```bash
ssh -D 1080 user@trusted-server.com
# Configure browser to use SOCKS proxy
```

### 4. Bypassing Geographic Restrictions
**Scenario**: Access services through server in different region
```bash
ssh -D 9050 user@server-in-target-region.com
```

### 5. Accessing Internal Services
**Scenario**: Access company intranet from home
```bash
ssh -L 8080:intranet.company.local:80 user@vpn-gateway.company.com
```

### 6. Monitoring and Administration
**Scenario**: Access multiple internal monitoring tools
```bash
ssh -L 9090:prometheus:9090 -L 3000:grafana:3000 user@monitoring-host
```

### 7. File Transfer Through Restricted Network
**Scenario**: Transfer files through intermediate server
```bash
ssh -L 2222:restricted-server:22 user@gateway-server
scp -P 2222 file.txt user@localhost:/destination/
```

---

## Security Considerations

### Best Practices

#### 1. Use Key-Based Authentication
```bash
# Generate SSH key
ssh-keygen -t ed25519 -C "your_email@example.com"

# Copy to server
ssh-copy-id user@server.com
```

#### 2. Restrict Forwarding Permissions
Server configuration (`/etc/ssh/sshd_config`):
```bash
# Only allow specific users to forward
Match User tunneluser
    AllowTcpForwarding yes
    GatewayPorts no

Match User *
    AllowTcpForwarding no
```

#### 3. Limit Bind Addresses
```bash
# Bind only to localhost (more secure)
ssh -L 127.0.0.1:8080:remote:80 user@server

# Avoid binding to 0.0.0.0 unless necessary
```

#### 4. Use Connection Timeouts
```bash
# Add keepalive to prevent stale connections
ssh -o ServerAliveInterval=60 -L 8080:remote:80 user@server
```

#### 5. Monitor and Log
Server configuration:
```bash
LogLevel VERBOSE
```

### Common Vulnerabilities

#### 1. Open Proxies
**Risk**: Dynamic forwarding without restrictions can be abused
**Mitigation**: Restrict user access, monitor traffic

#### 2. Unauthorized Access
**Risk**: Remote forwarding exposes internal services
**Mitigation**: Use `GatewayPorts no`, implement firewall rules

#### 3. Man-in-the-Middle
**Risk**: Connection to untrusted SSH servers
**Mitigation**: Verify host keys, use known_hosts

#### 4. Weak Authentication
**Risk**: Password-based authentication
**Mitigation**: Enforce key-based auth, disable password auth

### Server Hardening

```bash
# /etc/ssh/sshd_config
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
AllowTcpForwarding yes
GatewayPorts no
X11Forwarding no
MaxSessions 10
ClientAliveInterval 300
ClientAliveCountMax 2
```

---

## Implementation Examples

### Python: SSH Tunnel Management

```python
#!/usr/bin/env python3
import paramiko
import subprocess
import time

class SSHTunnel:
    def __init__(self, ssh_host, ssh_user, ssh_key_path=None):
        self.ssh_host = ssh_host
        self.ssh_user = ssh_user
        self.ssh_key_path = ssh_key_path
        self.process = None

    def local_forward(self, local_port, remote_host, remote_port):
        """Create local port forward"""
        cmd = [
            'ssh', '-N', '-L',
            f'{local_port}:{remote_host}:{remote_port}',
            f'{self.ssh_user}@{self.ssh_host}'
        ]

        if self.ssh_key_path:
            cmd.extend(['-i', self.ssh_key_path])

        self.process = subprocess.Popen(cmd)
        time.sleep(2)  # Wait for tunnel to establish
        return self.process.pid

    def remote_forward(self, remote_port, local_host, local_port):
        """Create remote port forward"""
        cmd = [
            'ssh', '-N', '-R',
            f'{remote_port}:{local_host}:{local_port}',
            f'{self.ssh_user}@{self.ssh_host}'
        ]

        if self.ssh_key_path:
            cmd.extend(['-i', self.ssh_key_path])

        self.process = subprocess.Popen(cmd)
        time.sleep(2)
        return self.process.pid

    def dynamic_forward(self, local_port):
        """Create SOCKS proxy"""
        cmd = [
            'ssh', '-N', '-D',
            str(local_port),
            f'{self.ssh_user}@{self.ssh_host}'
        ]

        if self.ssh_key_path:
            cmd.extend(['-i', self.ssh_key_path])

        self.process = subprocess.Popen(cmd)
        time.sleep(2)
        return self.process.pid

    def close(self):
        """Close the tunnel"""
        if self.process:
            self.process.terminate()
            self.process.wait()

# Usage example
if __name__ == '__main__':
    tunnel = SSHTunnel('jumphost.example.com', 'user', '/home/user/.ssh/id_rsa')

    # Forward local port 3307 to remote MySQL
    pid = tunnel.local_forward(3307, 'db.internal', 3306)
    print(f"Tunnel established (PID: {pid})")
    print("Connect to: mysql -h 127.0.0.1 -P 3307")

    try:
        input("Press Enter to close tunnel...")
    finally:
        tunnel.close()
```

### Python: Using Paramiko for Programmatic Tunneling

```python
#!/usr/bin/env python3
import paramiko
import socketserver
import select
import threading

class ForwardServer(socketserver.ThreadingTCPServer):
    daemon_threads = True
    allow_reuse_address = True

class Handler(socketserver.BaseRequestHandler):
    def handle(self):
        try:
            chan = self.ssh_transport.open_channel(
                'direct-tcpip',
                (self.chain_host, self.chain_port),
                self.request.getpeername()
            )
        except Exception as e:
            print(f'Incoming request failed: {e}')
            return

        if chan is None:
            print('Channel open failed')
            return

        while True:
            r, w, x = select.select([self.request, chan], [], [])
            if self.request in r:
                data = self.request.recv(1024)
                if len(data) == 0:
                    break
                chan.send(data)
            if chan in r:
                data = chan.recv(1024)
                if len(data) == 0:
                    break
                self.request.send(data)

        chan.close()
        self.request.close()

def forward_tunnel(local_port, remote_host, remote_port, transport):
    """Create SSH tunnel using Paramiko"""

    class SubHandler(Handler):
        chain_host = remote_host
        chain_port = remote_port
        ssh_transport = transport

    server = ForwardServer(('127.0.0.1', local_port), SubHandler)
    thread = threading.Thread(target=server.serve_forever)
    thread.daemon = True
    thread.start()

    return server

# Example usage
def create_tunnel_example():
    # Connect to SSH server
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    client.connect(
        'jumphost.example.com',
        username='user',
        key_filename='/home/user/.ssh/id_rsa'
    )

    # Create tunnel
    server = forward_tunnel(
        local_port=3307,
        remote_host='database.internal',
        remote_port=3306,
        transport=client.get_transport()
    )

    print("Tunnel active on localhost:3307")

    try:
        input("Press Enter to stop...")
    finally:
        server.shutdown()
        client.close()

if __name__ == '__main__':
    create_tunnel_example()
```

### Go: SSH Tunnel Implementation

```go
package main

import (
    "fmt"
    "io"
    "log"
    "net"
    "os"

    "golang.org/x/crypto/ssh"
)

type Endpoint struct {
    Host string
    Port int
}

type SSHTunnel struct {
    Local  *Endpoint
    Server *Endpoint
    Remote *Endpoint
    Config *ssh.ClientConfig
}

func (tunnel *SSHTunnel) Start() error {
    listener, err := net.Listen("tcp", tunnel.Local.String())
    if err != nil {
        return err
    }
    defer listener.Close()

    for {
        conn, err := listener.Accept()
        if err != nil {
            return err
        }
        go tunnel.forward(conn)
    }
}

func (tunnel *SSHTunnel) forward(localConn net.Conn) {
    // Connect to SSH server
    serverConn, err := ssh.Dial("tcp", tunnel.Server.String(), tunnel.Config)
    if err != nil {
        log.Printf("Server dial error: %s", err)
        return
    }

    // Connect to remote endpoint
    remoteConn, err := serverConn.Dial("tcp", tunnel.Remote.String())
    if err != nil {
        log.Printf("Remote dial error: %s", err)
        return
    }

    // Copy data bidirectionally
    copyConn := func(writer, reader net.Conn) {
        defer writer.Close()
        defer reader.Close()
        _, err := io.Copy(writer, reader)
        if err != nil {
            log.Printf("io.Copy error: %s", err)
        }
    }

    go copyConn(localConn, remoteConn)
    go copyConn(remoteConn, localConn)
}

func (endpoint *Endpoint) String() string {
    return fmt.Sprintf("%s:%d", endpoint.Host, endpoint.Port)
}

func PublicKeyFile(file string) ssh.AuthMethod {
    buffer, err := os.ReadFile(file)
    if err != nil {
        log.Fatalln(fmt.Sprintf("Cannot read SSH key file %s", file))
        return nil
    }

    key, err := ssh.ParsePrivateKey(buffer)
    if err != nil {
        log.Fatalln(fmt.Sprintf("Cannot parse SSH key file %s", file))
        return nil
    }
    return ssh.PublicKeys(key)
}

func main() {
    localEndpoint := &Endpoint{
        Host: "localhost",
        Port: 3307,
    }

    serverEndpoint := &Endpoint{
        Host: "jumphost.example.com",
        Port: 22,
    }

    remoteEndpoint := &Endpoint{
        Host: "database.internal",
        Port: 3306,
    }

    sshConfig := &ssh.ClientConfig{
        User: "user",
        Auth: []ssh.AuthMethod{
            PublicKeyFile("/home/user/.ssh/id_rsa"),
        },
        HostKeyCallback: ssh.InsecureIgnoreHostKey(),
    }

    tunnel := &SSHTunnel{
        Config: sshConfig,
        Local:  localEndpoint,
        Server: serverEndpoint,
        Remote: remoteEndpoint,
    }

    log.Printf("Starting SSH tunnel: %s -> %s -> %s",
        localEndpoint.String(),
        serverEndpoint.String(),
        remoteEndpoint.String())

    if err := tunnel.Start(); err != nil {
        log.Fatal(err)
    }
}
```

### Bash: SSH Tunnel Manager Script

```bash
#!/bin/bash

# SSH Tunnel Manager
# Manages multiple SSH tunnels with automatic reconnection

TUNNEL_CONFIG_DIR="${HOME}/.ssh/tunnels"
PID_DIR="/tmp/ssh-tunnels"

mkdir -p "$PID_DIR"

# Start a local port forward tunnel
start_local_tunnel() {
    local name="$1"
    local local_port="$2"
    local remote_host="$3"
    local remote_port="$4"
    local ssh_server="$5"
    local ssh_user="$6"

    local pid_file="${PID_DIR}/${name}.pid"

    if [ -f "$pid_file" ] && kill -0 $(cat "$pid_file") 2>/dev/null; then
        echo "Tunnel '$name' is already running"
        return 1
    fi

    echo "Starting tunnel: $name"
    ssh -f -N -M -S "${PID_DIR}/${name}.sock" \
        -L "${local_port}:${remote_host}:${remote_port}" \
        "${ssh_user}@${ssh_server}" \
        -o ServerAliveInterval=60 \
        -o ServerAliveCountMax=3 \
        -o ExitOnForwardFailure=yes

    ssh -S "${PID_DIR}/${name}.sock" -O check "${ssh_user}@${ssh_server}" 2>&1 | \
        grep -o 'pid=[0-9]*' | cut -d'=' -f2 > "$pid_file"

    echo "Tunnel '$name' started (PID: $(cat $pid_file))"
}

# Start a dynamic forward (SOCKS proxy)
start_dynamic_tunnel() {
    local name="$1"
    local local_port="$2"
    local ssh_server="$3"
    local ssh_user="$4"

    local pid_file="${PID_DIR}/${name}.pid"

    if [ -f "$pid_file" ] && kill -0 $(cat "$pid_file") 2>/dev/null; then
        echo "Tunnel '$name' is already running"
        return 1
    fi

    echo "Starting SOCKS proxy: $name"
    ssh -f -N -M -S "${PID_DIR}/${name}.sock" \
        -D "${local_port}" \
        "${ssh_user}@${ssh_server}" \
        -o ServerAliveInterval=60 \
        -o ServerAliveCountMax=3

    ssh -S "${PID_DIR}/${name}.sock" -O check "${ssh_user}@${ssh_server}" 2>&1 | \
        grep -o 'pid=[0-9]*' | cut -d'=' -f2 > "$pid_file"

    echo "SOCKS proxy '$name' started on port $local_port (PID: $(cat $pid_file))"
}

# Stop a tunnel
stop_tunnel() {
    local name="$1"
    local pid_file="${PID_DIR}/${name}.pid"
    local sock_file="${PID_DIR}/${name}.sock"

    if [ ! -f "$pid_file" ]; then
        echo "Tunnel '$name' is not running"
        return 1
    fi

    local pid=$(cat "$pid_file")

    if kill -0 "$pid" 2>/dev/null; then
        echo "Stopping tunnel: $name (PID: $pid)"
        ssh -S "$sock_file" -O exit "*" 2>/dev/null
        kill "$pid" 2>/dev/null
        rm -f "$pid_file" "$sock_file"
        echo "Tunnel '$name' stopped"
    else
        echo "Tunnel '$name' is not running (stale PID file)"
        rm -f "$pid_file" "$sock_file"
    fi
}

# List all tunnels
list_tunnels() {
    echo "Active SSH Tunnels:"
    echo "===================="

    for pid_file in "${PID_DIR}"/*.pid; do
        if [ -f "$pid_file" ]; then
            local name=$(basename "$pid_file" .pid)
            local pid=$(cat "$pid_file")

            if kill -0 "$pid" 2>/dev/null; then
                echo "✓ $name (PID: $pid)"
            else
                echo "✗ $name (dead, PID: $pid)"
            fi
        fi
    done
}

# Check tunnel status
check_tunnel() {
    local name="$1"
    local pid_file="${PID_DIR}/${name}.pid"

    if [ ! -f "$pid_file" ]; then
        echo "Tunnel '$name' is not running"
        return 1
    fi

    local pid=$(cat "$pid_file")

    if kill -0 "$pid" 2>/dev/null; then
        echo "Tunnel '$name' is running (PID: $pid)"
        return 0
    else
        echo "Tunnel '$name' is not running (stale PID file)"
        return 1
    fi
}

# Main command dispatcher
case "${1}" in
    start-local)
        start_local_tunnel "$2" "$3" "$4" "$5" "$6" "$7"
        ;;
    start-dynamic)
        start_dynamic_tunnel "$2" "$3" "$4" "$5"
        ;;
    stop)
        stop_tunnel "$2"
        ;;
    list)
        list_tunnels
        ;;
    check)
        check_tunnel "$2"
        ;;
    *)
        echo "Usage: $0 {start-local|start-dynamic|stop|list|check}"
        echo ""
        echo "start-local <name> <local_port> <remote_host> <remote_port> <ssh_server> <ssh_user>"
        echo "start-dynamic <name> <local_port> <ssh_server> <ssh_user>"
        echo "stop <name>"
        echo "list"
        echo "check <name>"
        exit 1
        ;;
esac
```

---

## Troubleshooting

### Common Issues and Solutions

#### 1. Connection Refused
**Symptom**: `channel 2: open failed: connect failed: Connection refused`

**Causes**:
- Target service not running
- Wrong hostname/port
- Firewall blocking connection

**Solutions**:
```bash
# Check if target service is accessible from SSH server
ssh user@ssh-server "telnet target-host target-port"

# Check SSH server can resolve hostname
ssh user@ssh-server "nslookup target-host"
```

#### 2. Permission Denied
**Symptom**: `Permission denied (publickey,password)`

**Solutions**:
```bash
# Use verbose mode to debug
ssh -v -L 8080:remote:80 user@server

# Check key permissions
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub
chmod 700 ~/.ssh

# Verify key is added
ssh-add -l
```

#### 3. Address Already in Use
**Symptom**: `bind: Address already in use`

**Solutions**:
```bash
# Find process using the port
lsof -i :8080
netstat -tulpn | grep 8080

# Kill existing tunnel
pkill -f "ssh.*8080"
```

#### 4. Tunnel Drops/Disconnects
**Symptom**: Tunnel dies after idle period

**Solutions**:
```bash
# Add keepalive options
ssh -o ServerAliveInterval=60 -o ServerAliveCountMax=3 \
    -L 8080:remote:80 user@server

# Use autossh for automatic reconnection
autossh -M 20000 -N -L 8080:remote:80 user@server
```

#### 5. GatewayPorts Not Working
**Symptom**: Remote forwarding only binds to localhost

**Solutions**:
```bash
# Server configuration (/etc/ssh/sshd_config)
GatewayPorts yes

# Restart SSH daemon
sudo systemctl restart sshd

# Explicitly bind to interface
ssh -R 0.0.0.0:8080:localhost:3000 user@server
```

#### 6. Slow Performance
**Symptom**: Forwarded connections are slow

**Solutions**:
```bash
# Disable compression if on fast network
ssh -o Compression=no -L 8080:remote:80 user@server

# Use faster cipher
ssh -c aes128-gcm@openssh.com -L 8080:remote:80 user@server

# Check network latency
ping ssh-server
```

### Debugging Commands

```bash
# Verbose SSH output
ssh -v -L 8080:remote:80 user@server      # Basic verbosity
ssh -vv -L 8080:remote:80 user@server     # More verbose
ssh -vvv -L 8080:remote:80 user@server    # Maximum verbosity

# Check active tunnels
ps aux | grep "ssh.*[L|R|D]"

# Check listening ports
netstat -tulpn | grep ssh
ss -tulpn | grep ssh

# Test port connectivity
nc -zv localhost 8080
telnet localhost 8080

# Monitor tunnel traffic
sudo tcpdump -i lo port 8080

# Check SSH server logs
sudo tail -f /var/log/auth.log
sudo journalctl -u sshd -f
```

### AutoSSH for Reliability

AutoSSH automatically restarts SSH tunnels if they die:

```bash
# Install autossh
sudo apt-get install autossh  # Debian/Ubuntu
sudo yum install autossh       # CentOS/RHEL

# Use autossh for reliable tunneling
autossh -M 20000 -N -L 8080:remote:80 user@server

# Run in background
autossh -f -M 20000 -N -L 8080:remote:80 user@server

# With environment variables
export AUTOSSH_GATETIME=0  # Don't wait on startup
export AUTOSSH_PORT=20000
autossh -N -L 8080:remote:80 user@server
```

### Systemd Service for Persistent Tunnels

```ini
# /etc/systemd/system/ssh-tunnel@.service
[Unit]
Description=SSH Tunnel to %I
After=network.target

[Service]
User=tunneluser
ExecStart=/usr/bin/ssh -NT -o ServerAliveInterval=60 -o ExitOnForwardFailure=yes -L 8080:internal:80 user@%i
RestartSec=5
Restart=always

[Install]
WantedBy=multi-user.target
```

Usage:
```bash
sudo systemctl start ssh-tunnel@server.example.com
sudo systemctl enable ssh-tunnel@server.example.com
sudo systemctl status ssh-tunnel@server.example.com
```

---

## Advanced Topics

### SSH ProxyJump (Multi-hop)

Modern SSH supports native multi-hop connections:

```bash
# Jump through multiple servers
ssh -J jump1.example.com,jump2.example.com target.example.com

# With port forwarding
ssh -J jumphost -L 8080:internal:80 user@target

# SSH config (~/.ssh/config)
Host target
    HostName target.internal
    User admin
    ProxyJump jumphost.example.com
    LocalForward 8080 internal:80
```

### VPN-like Routing with SSH

```bash
# Create TUN device tunnel (requires root and PermitTunnel yes)
ssh -w 0:0 root@server

# Configure routing
sudo ip addr add 10.0.0.1/30 dev tun0
sudo ip link set tun0 up
sudo ip route add 192.168.100.0/24 via 10.0.0.2
```

### Port Knocking with SSH

```bash
# Send port knock sequence then connect with forwarding
knock server.com 7000 8000 9000 && \
ssh -L 8080:internal:80 user@server.com
```

### SSH Forwarding with Certificates

```bash
# Use SSH certificates instead of keys
ssh-keygen -s ca_key -I user_cert -n user -V +52w id_rsa.pub

ssh -L 8080:remote:80 -o CertificateFile=id_rsa-cert.pub user@server
```

---

## Additional Resources

### Configuration Files

**Client Config** (`~/.ssh/config`):
```
Host mydb
    HostName jumphost.example.com
    User dbadmin
    LocalForward 3307 database.internal:3306
    ServerAliveInterval 60
    ServerAliveCountMax 3

Host socks-proxy
    HostName proxy.example.com
    User proxyuser
    DynamicForward 1080

Host *
    ServerAliveInterval 60
    Compression yes
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 600
```

**Server Config** (`/etc/ssh/sshd_config`):
```
AllowTcpForwarding yes
GatewayPorts no
PermitTunnel no
MaxSessions 10
ClientAliveInterval 300
ClientAliveCountMax 2
```

### Command Quick Reference

```bash
# Local forwarding
ssh -L [local:]local_port:remote_host:remote_port [user@]ssh_server

# Remote forwarding
ssh -R [remote:]remote_port:local_host:local_port [user@]ssh_server

# Dynamic forwarding
ssh -D [local:]local_port [user@]ssh_server

# Common options
-f    # Background
-N    # No command execution
-v    # Verbose
-C    # Compression
-M    # Master mode
-S    # Socket file
-o    # Options
-i    # Identity file
-J    # Jump host
```

### Performance Tuning

```bash
# Fast cipher for local network
ssh -c aes128-gcm@openssh.com

# Disable compression on fast network
ssh -o Compression=no

# Multiplexing for multiple tunnels
ssh -M -S ~/.ssh/control-%r@%h:%p
ssh -S ~/.ssh/control-user@host:22 -O check

# Keep connections alive
ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=3
```

---

## Conclusion

SSH forwarding is a powerful technique for secure network access. Key takeaways:

1. **Local forwarding (-L)**: Access remote services securely
2. **Remote forwarding (-R)**: Expose local services remotely
3. **Dynamic forwarding (-D)**: Flexible SOCKS proxy
4. **Security first**: Use keys, limit access, monitor usage
5. **Automation**: Use scripts, autossh, systemd for reliability

Always consider security implications and follow best practices when implementing SSH tunneling in production environments.
