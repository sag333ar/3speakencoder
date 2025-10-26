#!/bin/bash

# Multi-Encoder Status Viewer
# Shows status of all running encoders

echo "🎬 3Speak Multi-Encoder Status Dashboard"
echo "========================================"
echo ""

# Get the number of running encoders
running_encoders=$(docker-compose -f docker-compose.selective.yml ps --services | grep -c "encoder-" || echo "0")

if [ "$running_encoders" -eq 0 ]; then
    echo "❌ No encoder instances are currently running"
    exit 1
fi

echo "📊 Found $running_encoders encoder instance(s) running"
echo ""

# Function to get encoder status
get_encoder_status() {
    local encoder_id=$1
    
    # Try to get status via load balancer (this will show random encoder)
    local status_response=$(curl -s -w "%{http_code}" http://localhost:3001/api/status 2>/dev/null)
    local http_code="${status_response: -3}"
    local response_body="${status_response%???}"
    
    if [ "$http_code" = "200" ]; then
        local node_name=$(echo "$response_body" | jq -r '.nodeName' 2>/dev/null || echo "Unknown")
        local active_jobs=$(echo "$response_body" | jq -r '.activeJobs' 2>/dev/null || echo "0")
        local total_jobs=$(echo "$response_body" | jq -r '.totalJobs' 2>/dev/null || echo "0")
        local registered=$(echo "$response_body" | jq -r '.registered' 2>/dev/null || echo "false")
        local gateway_connected=$(echo "$response_body" | jq -r '.gatewayStatus.connected' 2>/dev/null || echo "false")
        
        echo "✅ Encoder $encoder_id Status:"
        echo "   📝 Node Name: $node_name"
        echo "   🎯 Active Jobs: $active_jobs"
        echo "   📊 Total Jobs: $total_jobs"
        echo "   🔗 Registered: $registered"
        echo "   🌐 Gateway: $gateway_connected"
    else
        echo "❌ Encoder $encoder_id: Offline (HTTP $http_code)"
    fi
    echo ""
}

# Show status for each encoder
for i in $(seq 1 $running_encoders); do
    get_encoder_status $i
done

# Show cluster summary
echo "📈 Cluster Summary:"
echo "   🎬 Total Encoders: $running_encoders"
echo "   🌐 Dashboard: http://localhost:3001/"
echo "   🔧 Management: ./manage-encoders.sh status"
echo ""

# Show system recommendations
case $running_encoders in
    1|2)
        echo "💡 Low-end system configuration detected"
        ;;
    3|4)
        echo "💡 Mid-range system configuration detected"
        ;;
    5|6|7|8)
        echo "💡 High-end system configuration detected"
        ;;
esac
