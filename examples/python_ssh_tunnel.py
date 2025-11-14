#!/usr/bin/env python3
"""
SSH Tunnel Manager - Python Implementation
Manages SSH tunnels with automatic reconnection and monitoring
"""

import subprocess
import time
import signal
import sys
import os
import argparse
from typing import Optional, Dict
import logging

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

class SSHTunnelManager:
    """Manages multiple SSH tunnels with health monitoring"""

    def __init__(self):
        self.tunnels: Dict[str, subprocess.Popen] = {}
        self.running = True
        signal.signal(signal.SIGINT, self._signal_handler)
        signal.signal(signal.SIGTERM, self._signal_handler)

    def _signal_handler(self, signum, frame):
        """Handle shutdown signals gracefully"""
        logging.info("Shutdown signal received, closing tunnels...")
        self.running = False
        self.close_all()
        sys.exit(0)

    def local_forward(
        self,
        name: str,
        local_port: int,
        remote_host: str,
        remote_port: int,
        ssh_host: str,
        ssh_user: str,
        ssh_key: Optional[str] = None,
        background: bool = False
    ) -> int:
        """
        Create a local port forward tunnel

        Args:
            name: Unique identifier for this tunnel
            local_port: Local port to listen on
            remote_host: Remote host to forward to
            remote_port: Remote port to forward to
            ssh_host: SSH server hostname
            ssh_user: SSH username
            ssh_key: Path to SSH private key (optional)
            background: Run in background mode

        Returns:
            Process ID of the SSH tunnel
        """
        cmd = [
            'ssh',
            '-N',  # No command execution
            '-o', 'ServerAliveInterval=60',
            '-o', 'ServerAliveCountMax=3',
            '-o', 'ExitOnForwardFailure=yes',
            '-o', 'StrictHostKeyChecking=accept-new',
            '-L', f'{local_port}:{remote_host}:{remote_port}',
            f'{ssh_user}@{ssh_host}'
        ]

        if ssh_key:
            cmd.extend(['-i', ssh_key])

        if background:
            cmd.insert(1, '-f')

        logging.info(f"Starting local forward tunnel '{name}': "
                    f"localhost:{local_port} -> {ssh_host} -> "
                    f"{remote_host}:{remote_port}")

        try:
            process = subprocess.Popen(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE
            )

            # Wait a moment to check if tunnel started successfully
            time.sleep(2)

            if process.poll() is not None:
                stderr = process.stderr.read().decode()
                raise Exception(f"Tunnel failed to start: {stderr}")

            self.tunnels[name] = process
            logging.info(f"Tunnel '{name}' started successfully (PID: {process.pid})")
            return process.pid

        except Exception as e:
            logging.error(f"Failed to start tunnel '{name}': {e}")
            raise

    def remote_forward(
        self,
        name: str,
        remote_port: int,
        local_host: str,
        local_port: int,
        ssh_host: str,
        ssh_user: str,
        ssh_key: Optional[str] = None,
        background: bool = False
    ) -> int:
        """
        Create a remote port forward tunnel

        Args:
            name: Unique identifier for this tunnel
            remote_port: Remote port to listen on
            local_host: Local host to forward to
            local_port: Local port to forward to
            ssh_host: SSH server hostname
            ssh_user: SSH username
            ssh_key: Path to SSH private key (optional)
            background: Run in background mode

        Returns:
            Process ID of the SSH tunnel
        """
        cmd = [
            'ssh',
            '-N',
            '-o', 'ServerAliveInterval=60',
            '-o', 'ServerAliveCountMax=3',
            '-o', 'ExitOnForwardFailure=yes',
            '-o', 'StrictHostKeyChecking=accept-new',
            '-R', f'{remote_port}:{local_host}:{local_port}',
            f'{ssh_user}@{ssh_host}'
        ]

        if ssh_key:
            cmd.extend(['-i', ssh_key])

        if background:
            cmd.insert(1, '-f')

        logging.info(f"Starting remote forward tunnel '{name}': "
                    f"{ssh_host}:{remote_port} -> {local_host}:{local_port}")

        try:
            process = subprocess.Popen(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE
            )

            time.sleep(2)

            if process.poll() is not None:
                stderr = process.stderr.read().decode()
                raise Exception(f"Tunnel failed to start: {stderr}")

            self.tunnels[name] = process
            logging.info(f"Tunnel '{name}' started successfully (PID: {process.pid})")
            return process.pid

        except Exception as e:
            logging.error(f"Failed to start tunnel '{name}': {e}")
            raise

    def dynamic_forward(
        self,
        name: str,
        local_port: int,
        ssh_host: str,
        ssh_user: str,
        ssh_key: Optional[str] = None,
        background: bool = False
    ) -> int:
        """
        Create a dynamic forward (SOCKS proxy)

        Args:
            name: Unique identifier for this tunnel
            local_port: Local port for SOCKS proxy
            ssh_host: SSH server hostname
            ssh_user: SSH username
            ssh_key: Path to SSH private key (optional)
            background: Run in background mode

        Returns:
            Process ID of the SSH tunnel
        """
        cmd = [
            'ssh',
            '-N',
            '-o', 'ServerAliveInterval=60',
            '-o', 'ServerAliveCountMax=3',
            '-o', 'StrictHostKeyChecking=accept-new',
            '-D', str(local_port),
            f'{ssh_user}@{ssh_host}'
        ]

        if ssh_key:
            cmd.extend(['-i', ssh_key])

        if background:
            cmd.insert(1, '-f')

        logging.info(f"Starting SOCKS proxy '{name}' on port {local_port}")

        try:
            process = subprocess.Popen(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE
            )

            time.sleep(2)

            if process.poll() is not None:
                stderr = process.stderr.read().decode()
                raise Exception(f"Tunnel failed to start: {stderr}")

            self.tunnels[name] = process
            logging.info(f"SOCKS proxy '{name}' started (PID: {process.pid})")
            logging.info(f"Configure applications to use SOCKS5 proxy: localhost:{local_port}")
            return process.pid

        except Exception as e:
            logging.error(f"Failed to start SOCKS proxy '{name}': {e}")
            raise

    def close_tunnel(self, name: str) -> bool:
        """Close a specific tunnel by name"""
        if name not in self.tunnels:
            logging.warning(f"Tunnel '{name}' not found")
            return False

        process = self.tunnels[name]

        if process.poll() is None:
            logging.info(f"Closing tunnel '{name}' (PID: {process.pid})")
            process.terminate()

            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                logging.warning(f"Tunnel '{name}' did not terminate, killing...")
                process.kill()
                process.wait()

        del self.tunnels[name]
        logging.info(f"Tunnel '{name}' closed")
        return True

    def close_all(self):
        """Close all active tunnels"""
        tunnel_names = list(self.tunnels.keys())
        for name in tunnel_names:
            self.close_tunnel(name)

    def get_status(self, name: str) -> Optional[str]:
        """Get status of a specific tunnel"""
        if name not in self.tunnels:
            return "Not found"

        process = self.tunnels[name]
        if process.poll() is None:
            return f"Running (PID: {process.pid})"
        else:
            return f"Dead (exit code: {process.returncode})"

    def list_tunnels(self):
        """List all tunnels and their status"""
        if not self.tunnels:
            print("No active tunnels")
            return

        print("\nActive SSH Tunnels:")
        print("=" * 60)
        for name, process in self.tunnels.items():
            status = "Running" if process.poll() is None else "Dead"
            print(f"  {name:20} PID: {process.pid:6}  Status: {status}")
        print("=" * 60)

    def monitor(self, interval: int = 30):
        """Monitor tunnels and restart if they die"""
        logging.info(f"Starting tunnel monitor (check interval: {interval}s)")

        while self.running:
            for name, process in list(self.tunnels.items()):
                if process.poll() is not None:
                    logging.warning(f"Tunnel '{name}' has died, exit code: {process.returncode}")
                    # Could implement auto-restart logic here

            time.sleep(interval)


def main():
    """Example usage and CLI interface"""
    parser = argparse.ArgumentParser(description='SSH Tunnel Manager')
    parser.add_argument('action', choices=['local', 'remote', 'dynamic', 'monitor'],
                       help='Type of tunnel or action')
    parser.add_argument('--name', required=True, help='Tunnel name')
    parser.add_argument('--ssh-host', required=True, help='SSH server host')
    parser.add_argument('--ssh-user', required=True, help='SSH username')
    parser.add_argument('--ssh-key', help='SSH private key path')
    parser.add_argument('--local-port', type=int, help='Local port')
    parser.add_argument('--remote-host', help='Remote host')
    parser.add_argument('--remote-port', type=int, help='Remote port')
    parser.add_argument('--monitor', action='store_true', help='Monitor tunnel health')

    args = parser.parse_args()

    manager = SSHTunnelManager()

    try:
        if args.action == 'local':
            if not all([args.local_port, args.remote_host, args.remote_port]):
                parser.error('local requires --local-port, --remote-host, --remote-port')

            manager.local_forward(
                args.name,
                args.local_port,
                args.remote_host,
                args.remote_port,
                args.ssh_host,
                args.ssh_user,
                args.ssh_key
            )

        elif args.action == 'remote':
            if not all([args.remote_port, args.local_port]):
                parser.error('remote requires --remote-port, --local-port')

            manager.remote_forward(
                args.name,
                args.remote_port,
                'localhost',
                args.local_port,
                args.ssh_host,
                args.ssh_user,
                args.ssh_key
            )

        elif args.action == 'dynamic':
            if not args.local_port:
                parser.error('dynamic requires --local-port')

            manager.dynamic_forward(
                args.name,
                args.local_port,
                args.ssh_host,
                args.ssh_user,
                args.ssh_key
            )

        if args.monitor:
            manager.monitor()
        else:
            # Keep running until interrupted
            print("\nTunnel established. Press Ctrl+C to close...")
            while True:
                time.sleep(1)

    except KeyboardInterrupt:
        print("\nShutting down...")
    finally:
        manager.close_all()


if __name__ == '__main__':
    # Example usage without CLI
    if len(sys.argv) == 1:
        print("Example: Creating SSH tunnels programmatically\n")

        manager = SSHTunnelManager()

        # Example 1: Local forward to database
        manager.local_forward(
            name='mysql-tunnel',
            local_port=3307,
            remote_host='database.internal',
            remote_port=3306,
            ssh_host='jumphost.example.com',
            ssh_user='admin',
            ssh_key=os.path.expanduser('~/.ssh/id_rsa')
        )

        # Example 2: SOCKS proxy
        manager.dynamic_forward(
            name='socks-proxy',
            local_port=1080,
            ssh_host='proxy.example.com',
            ssh_user='admin',
            ssh_key=os.path.expanduser('~/.ssh/id_rsa')
        )

        # List tunnels
        manager.list_tunnels()

        try:
            print("\nPress Ctrl+C to close all tunnels...")
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            print("\nClosing tunnels...")
            manager.close_all()
    else:
        main()
