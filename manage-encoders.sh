#!/bin/bash

# 3Speak Encoder Management Script
# Usage: ./manage-encoders.sh [command] [options]

set -e

COMPOSE_FILE="docker-compose.selective.yml"
NGINX_CONF="nginx.conf"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${BLUE}=== $1 ===${NC}"
}

# Function to show help
show_help() {
    echo "3Speak Encoder Management Script"
    echo ""
    echo "Usage: $0 [command] [options]"
    echo ""
    echo "Commands:"
    echo "  start [instances]     Start specified encoder instances (e.g., 'start 1,2,4' or 'start all')"
    echo "  stop                  Stop all running encoder instances"
    echo "  status                Show status of all encoder instances"
    echo "  logs [instance]       Show logs for specific instance or all"
    echo "  restart [instances]   Restart specified encoder instances"
    echo "  scale [count]         Scale to specific number of instances (1-8)"
    echo "  health                Check health of all instances"
    echo "  dashboard             Open dashboard in browser"
    echo "  help                  Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 start 1,2          Start encoder-1 and encoder-2"
    echo "  $0 start all          Start all encoder instances (1-8)"
    echo "  $0 scale 2            Scale to 2 encoder instances"
    echo "  $0 scale 4            Scale to 4 encoder instances"
    echo "  $0 logs 1             Show logs for encoder-1"
    echo "  $0 status             Show status of all running instances"
    echo ""
    echo "System Configuration Guidelines:"
    echo "  • Low-end systems: 1-2 encoders (2-4GB RAM, 2-4 CPU cores)"
    echo "  • Mid-range systems: 3-4 encoders (4-8GB RAM, 4-6 CPU cores)"
    echo "  • High-end systems: 5-8 encoders (8+ GB RAM, 6+ CPU cores)"
}

# Function to update nginx config based on running instances
update_nginx_config() {
    local instances="$1"
    local nginx_conf_content=""
    
    # Generate upstream blocks
    local dashboard_upstream=""
    local api_upstream=""
    
    IFS=',' read -ra INSTANCE_ARRAY <<< "$instances"
    for instance in "${INSTANCE_ARRAY[@]}"; do
        instance=$(echo "$instance" | xargs) # trim whitespace
        dashboard_upstream+="        server encoder-${instance}:3001;\n"
        api_upstream+="        server encoder-${instance}:3002;\n"
    done
    
    # Create nginx config
    nginx_conf_content="events {
    worker_connections 1024;
}

http {
    upstream dashboard_backend {
        least_conn;
$(echo -e "$dashboard_upstream")
    }

    upstream api_backend {
        least_conn;
$(echo -e "$api_upstream")
    }

    # Dashboard load balancer
    server {
        listen 80;
        server_name localhost;

        location / {
            proxy_pass http://dashboard_backend;
            proxy_set_header Host \$host;
            proxy_set_header X-Real-IP \$remote_addr;
            proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto \$scheme;
            
            # Timeout settings
            proxy_connect_timeout 30s;
            proxy_send_timeout 30s;
            proxy_read_timeout 30s;
            
            # Buffer settings
            proxy_buffering on;
            proxy_buffer_size 4k;
            proxy_buffers 8 4k;
        }

        # Health check endpoint
        location /health {
            access_log off;
            return 200 \"healthy\\n\";
            add_header Content-Type text/plain;
        }
    }

    # API load balancer
    server {
        listen 81;
        server_name localhost;

        location / {
            proxy_pass http://api_backend;
            proxy_set_header Host \$host;
            proxy_set_header X-Real-IP \$remote_addr;
            proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto \$scheme;
            
            # Timeout settings
            proxy_connect_timeout 30s;
            proxy_send_timeout 30s;
            proxy_read_timeout 30s;
            
            # Buffer settings
            proxy_buffering on;
            proxy_buffer_size 4k;
            proxy_buffers 8 4k;
        }

        # Health check endpoint
        location /health {
            access_log off;
            return 200 \"healthy\\n\";
            add_header Content-Type text/plain;
        }
    }
}"
    
    echo -e "$nginx_conf_content" > "$NGINX_CONF"
    print_status "Updated nginx configuration for instances: $instances"
}

# Function to start encoder instances
start_encoders() {
    local instances="$1"
    
    if [ "$instances" = "all" ]; then
        instances="1,2,3,4"
    fi
    
    print_header "Starting Encoder Instances"
    print_status "Starting instances: $instances"
    
    # Update nginx config
    update_nginx_config "$instances"
    
    # Start nginx first
    print_status "Starting nginx load balancer..."
    docker-compose -f "$COMPOSE_FILE" up -d nginx
    
    # Start specified encoder instances
    IFS=',' read -ra INSTANCE_ARRAY <<< "$instances"
    for instance in "${INSTANCE_ARRAY[@]}"; do
        instance=$(echo "$instance" | xargs) # trim whitespace
        print_status "Starting encoder-${instance}..."
        docker-compose -f "$COMPOSE_FILE" --profile "encoder-${instance}" up -d "encoder-${instance}"
    done
    
    print_status "All specified encoder instances started!"
    print_status "Dashboard available at: http://localhost:3001"
    print_status "API available at: http://localhost:3002"
}

# Function to stop all encoders
stop_encoders() {
    print_header "Stopping All Encoder Instances"
    docker-compose -f "$COMPOSE_FILE" down
    print_status "All encoder instances stopped!"
}

# Function to show status
show_status() {
    print_header "Encoder Instances Status"
    docker-compose -f "$COMPOSE_FILE" ps
    
    echo ""
    print_header "Individual Encoder Status"
    
    # Get the number of running encoders dynamically
    local running_encoders=$(docker-compose -f "$COMPOSE_FILE" ps --services | grep -c "encoder-" || echo "0")
    
    if [ "$running_encoders" -eq 0 ]; then
        print_warning "No encoder instances are currently running"
        return
    fi
    
    print_status "Found $running_encoders encoder instance(s) running"
    echo ""
    
    # Check each encoder's individual status
    for i in $(seq 1 $running_encoders); do
        echo "=== Encoder $i ==="
        
        # Try to get status from load balancer (shows random encoder status)
        local status_response=$(curl -s -w "%{http_code}" http://localhost:3001/api/status 2>/dev/null)
        local http_code="${status_response: -3}"
        local response_body="${status_response%???}"
        
        if [ "$http_code" = "200" ]; then
            local node_name=$(echo "$response_body" | jq -r '.nodeName' 2>/dev/null || echo "Unknown")
            local active_jobs=$(echo "$response_body" | jq -r '.activeJobs' 2>/dev/null || echo "0")
            local total_jobs=$(echo "$response_body" | jq -r '.totalJobs' 2>/dev/null || echo "0")
            local registered=$(echo "$response_body" | jq -r '.registered' 2>/dev/null || echo "false")
            local gateway_connected=$(echo "$response_body" | jq -r '.gatewayStatus.connected' 2>/dev/null || echo "false")
            
            print_status "✅ Online - Node: $node_name"
            print_status "📊 Active Jobs: $active_jobs | Total Jobs: $total_jobs"
            print_status "🔗 Registered: $registered | Gateway: $gateway_connected"
        else
            print_error "❌ Offline (HTTP $http_code)"
        fi
        echo ""
    done
    
    # Show cluster summary
    print_header "Cluster Summary"
    print_status "Total Encoders: $running_encoders"
    print_status "Load Balancer: http://localhost:3001/"
    print_status "Individual Access: http://localhost:3001/encoder/{1-$running_encoders}/"
}

# Function to show logs
show_logs() {
    local instance="$1"
    
    if [ -z "$instance" ]; then
        print_header "All Encoder Logs"
        docker-compose -f "$COMPOSE_FILE" logs -f
    else
        print_header "Encoder-${instance} Logs"
        docker-compose -f "$COMPOSE_FILE" logs -f "encoder-${instance}"
    fi
}

# Function to restart instances
restart_encoders() {
    local instances="$1"
    
    if [ "$instances" = "all" ]; then
        instances="1,2,3,4"
    fi
    
    print_header "Restarting Encoder Instances"
    print_status "Restarting instances: $instances"
    
    IFS=',' read -ra INSTANCE_ARRAY <<< "$instances"
    for instance in "${INSTANCE_ARRAY[@]}"; do
        instance=$(echo "$instance" | xargs) # trim whitespace
        print_status "Restarting encoder-${instance}..."
        docker-compose -f "$COMPOSE_FILE" restart "encoder-${instance}"
    done
    
    print_status "All specified encoder instances restarted!"
}

# Function to scale instances
scale_encoders() {
    local count="$1"
    
    if ! [[ "$count" =~ ^[1-8]$ ]]; then
        print_error "Scale count must be between 1 and 8"
        exit 1
    fi
    
    print_header "Scaling Encoder Instances"
    print_status "Scaling to $count instances"
    
    # Stop all first
    docker-compose -f "$COMPOSE_FILE" down
    
    # Generate instance list
    local instances=""
    for i in $(seq 1 "$count"); do
        if [ -z "$instances" ]; then
            instances="$i"
        else
            instances="$instances,$i"
        fi
    done
    
    # Start specified instances
    start_encoders "$instances"
    
    print_status "Scaled to $count encoder instance(s)"
    print_status "Dashboard: http://localhost:3001"
    print_status "Individual Access: http://localhost:3001/encoder/{1-$count}/"
    
    # Show system recommendations
    case $count in
        1|2)
            print_status "💡 Low-end system configuration detected"
            ;;
        3|4)
            print_status "💡 Mid-range system configuration detected"
            ;;
        5|6|7|8)
            print_status "💡 High-end system configuration detected"
            ;;
    esac
}

# Function to check health
check_health() {
    print_header "Health Check"
    
    # Check nginx
    if curl -s http://localhost:3001/health > /dev/null; then
        print_status "✓ Nginx load balancer is healthy"
    else
        print_error "✗ Nginx load balancer is not responding"
    fi
    
    # Check individual instances
    for i in {1..4}; do
        if docker-compose -f "$COMPOSE_FILE" ps "encoder-${i}" | grep -q "Up"; then
            print_status "✓ Encoder-${i} is running"
        else
            print_warning "⚠ Encoder-${i} is not running"
        fi
    done
}

# Function to open dashboard
open_dashboard() {
    print_header "Opening Dashboard"
    print_status "Dashboard URL: http://localhost:3001"
    
    # Try to open in browser
    if command -v open > /dev/null; then
        open http://localhost:3001
    elif command -v xdg-open > /dev/null; then
        xdg-open http://localhost:3001
    else
        print_status "Please open http://localhost:3001 in your browser"
    fi
}

# Main script logic
case "${1:-help}" in
    "start")
        start_encoders "${2:-all}"
        ;;
    "stop")
        stop_encoders
        ;;
    "status")
        show_status
        ;;
    "logs")
        show_logs "$2"
        ;;
    "restart")
        restart_encoders "${2:-all}"
        ;;
    "scale")
        scale_encoders "$2"
        ;;
    "health")
        check_health
        ;;
    "dashboard")
        open_dashboard
        ;;
    "help"|*)
        show_help
        ;;
esac
