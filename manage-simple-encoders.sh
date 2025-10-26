#!/bin/bash

# Simple Multi-Encoder Manager with Different Ports
# Each encoder gets its own port - much simpler!

# Port mapping:
# Encoder 1: Dashboard 3001, API 3002
# Encoder 2: Dashboard 3003, API 3004
# Encoder 3: Dashboard 3005, API 3006
# Encoder 4: Dashboard 3007, API 3008
# Encoder 5: Dashboard 3009, API 3010
# Encoder 6: Dashboard 3011, API 3012
# Encoder 7: Dashboard 3013, API 3014
# Encoder 8: Dashboard 3015, API 3016

COMPOSE_FILE="docker-compose.simple-ports.yml"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_header() {
    echo -e "${BLUE}=== $1 ===${NC}"
}

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

show_help() {
    echo "🎬 Simple Multi-Encoder Manager"
    echo "=============================="
    echo ""
    echo "Usage: $0 [command] [options]"
    echo ""
    echo "Commands:"
    echo "  start [count]         Start specified number of encoders (1-8)"
    echo "  stop                  Stop all encoders"
    echo "  status                Show status of all encoders"
    echo "  logs [encoder|all]    Show logs for specific encoder (1-8) or all services"
    echo "  dashboard [encoder]   Open dashboard for specific encoder"
    echo "  help                  Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 start 4            Start 4 encoders (ports 3001-3008)"
    echo "  $0 status             Show status of all running encoders"
    echo "  $0 dashboard 1        Open dashboard for encoder 1 (port 3001)"
    echo "  $0 logs 2             Show logs for encoder 2"
    echo "  $0 logs all           Show logs for all services (IPFS + encoders)"
    echo ""
    echo "Port Mapping:"
    echo "  Encoder 1: Dashboard 3001, API 3002"
    echo "  Encoder 2: Dashboard 3003, API 3004"
    echo "  Encoder 3: Dashboard 3005, API 3006"
    echo "  Encoder 4: Dashboard 3007, API 3008"
    echo "  Encoder 5: Dashboard 3009, API 3010"
    echo "  Encoder 6: Dashboard 3011, API 3012"
    echo "  Encoder 7: Dashboard 3013, API 3014"
    echo "  Encoder 8: Dashboard 3015, API 3016"
}

start_encoders() {
    local count="$1"
    
    if [ -z "$count" ]; then
        print_error "Please specify the number of encoders (1-8)"
        return 1
    fi
    
    if ! [[ "$count" =~ ^[1-8]$ ]]; then
        print_error "Count must be between 1 and 8"
        return 1
    fi
    
    print_header "Starting $count Encoder(s)"
    
    # Stop all first
    docker-compose -f "$COMPOSE_FILE" down
    
    # Start specified encoders
    for i in $(seq 1 $count); do
        print_status "Starting encoder-$i..."
        docker-compose -f "$COMPOSE_FILE" up -d "encoder-$i"
    done
    
    print_status "Started $count encoder(s) successfully!"
    print_status "Dashboard URLs:"
    for i in $(seq 1 $count); do
        local dashboard_port=$((3000 + i * 2 - 1))
        local api_port=$((3000 + i * 2))
        print_status "  Encoder $i: http://localhost:$dashboard_port/ (API: $api_port)"
    done
    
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

stop_encoders() {
    print_header "Stopping All Encoders"
    docker-compose -f "$COMPOSE_FILE" down
    print_status "All encoders stopped!"
}

show_status() {
    print_header "Encoder Status"
    docker-compose -f "$COMPOSE_FILE" ps
    
    echo ""
    print_header "Individual Encoder Status"
    
    # Get running encoders
    local running_encoders=$(docker-compose -f "$COMPOSE_FILE" ps --services | grep -c "encoder-" || echo "0")
    
    if [ "$running_encoders" -eq 0 ]; then
        print_warning "No encoders are currently running"
        return
    fi
    
    # Check each encoder's status
    for i in $(seq 1 $running_encoders); do
        local dashboard_port=$((3000 + i * 2 - 1))
        local api_port=$((3000 + i * 2))
        
        echo "=== Encoder $i (Port $dashboard_port) ==="
        
        # Check if encoder is responding
        local status_response=$(curl -s -w "%{http_code}" http://localhost:$dashboard_port/api/status 2>/dev/null)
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
            print_status "🌐 Dashboard: http://localhost:$dashboard_port/"
        else
            print_error "❌ Offline (HTTP $http_code)"
        fi
        echo ""
    done
}

show_logs() {
    local encoder="$1"
    
    if [ -z "$encoder" ]; then
        print_error "Please specify encoder number (1-8) or 'all' for all services"
        return 1
    fi
    
    if [ "$encoder" = "all" ]; then
        print_header "Logs for All Services (IPFS + All Encoders)"
        docker-compose -f "$COMPOSE_FILE" logs -f
        return 0
    fi
    
    if ! [[ "$encoder" =~ ^[1-8]$ ]]; then
        print_error "Encoder number must be between 1 and 8, or use 'all'"
        return 1
    fi
    
    print_header "Logs for Encoder $encoder"
    docker-compose -f "$COMPOSE_FILE" logs -f "encoder-$encoder"
}

open_dashboard() {
    local encoder="$1"
    
    if [ -z "$encoder" ]; then
        print_error "Please specify encoder number (1-8)"
        return 1
    fi
    
    if ! [[ "$encoder" =~ ^[1-8]$ ]]; then
        print_error "Encoder number must be between 1 and 8"
        return 1
    fi
    
    local dashboard_port=$((3000 + encoder * 2 - 1))
    
    print_header "Opening Dashboard"
    print_status "Encoder $encoder Dashboard: http://localhost:$dashboard_port"
    
    # Try to open in browser
    if command -v open >/dev/null 2>&1; then
        open "http://localhost:$dashboard_port"
    elif command -v xdg-open >/dev/null 2>&1; then
        xdg-open "http://localhost:$dashboard_port"
    else
        print_status "Please open http://localhost:$dashboard_port in your browser"
    fi
}

# Main script logic
case "$1" in
    "start")
        start_encoders "$2"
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
    "dashboard")
        open_dashboard "$2"
        ;;
    "help"|*)
        show_help
        ;;
esac
