#!/bin/bash

# 3Speak Encoder Cluster Status Checker
# This script checks the status of all 8 encoder instances

echo "🎬 3Speak Encoder Cluster Status"
echo "================================"
echo ""

# Function to check individual encoder
check_encoder() {
    local encoder_id=$1
    local port=$((3001 + encoder_id - 1))
    
    echo "=== Encoder $encoder_id (Port $port) ==="
    
    # Try to get status via nginx load balancer
    local status_response=$(curl -s -w "%{http_code}" http://localhost:3001/api/status 2>/dev/null)
    local http_code="${status_response: -3}"
    local response_body="${status_response%???}"
    
    if [ "$http_code" = "200" ]; then
        echo "✅ Status: Online"
        echo "📊 Data: $response_body" | jq -r '.nodeName, .activeJobs, .totalJobs, .registered' 2>/dev/null || echo "📊 Data: $response_body"
    else
        echo "❌ Status: Offline (HTTP $http_code)"
    fi
    
    echo ""
}

# Check all encoders
for i in {1..8}; do
    check_encoder $i
done

echo "🌐 Dashboard URLs:"
echo "  • Centralized Dashboard: http://localhost:3001/"
echo "  • Individual Encoders: http://localhost:3001/ (load balanced)"
echo "  • API Endpoint: http://localhost:3001/api/status"
echo ""

echo "🔧 Management Commands:"
echo "  • Check status: ./manage-encoders.sh status"
echo "  • Health check: ./manage-encoders.sh health"
echo "  • View logs: ./manage-encoders.sh logs"
echo ""
