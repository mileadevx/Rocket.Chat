#!/bin/bash
##############################################################################
# Rocket.Chat Docker Management Script
# Simplifies common Docker operations for Rocket.Chat
##############################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo -e "\n${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if .env file exists
check_env() {
    if [ ! -f ".env" ]; then
        print_warning ".env file not found. Creating from .env.example..."
        if [ -f ".env.example" ]; then
            cp .env.example .env
            print_success "Created .env file. Please review and customize it."
        else
            print_error ".env.example not found!"
            exit 1
        fi
    fi
}

# Detect platform and suggest settings
detect_platform() {
    print_header "Platform Detection"
    
    ARCH=$(uname -m)
    OS=$(uname -s)
    
    echo "Operating System: $OS"
    echo "Architecture: $ARCH"
    
    if [[ "$ARCH" == "arm64" ]] || [[ "$ARCH" == "aarch64" ]]; then
        # Check if running on Raspberry Pi
        if [ -f /proc/device-tree/model ]; then
            MODEL=$(cat /proc/device-tree/model)
            echo "Device: $MODEL"
            print_info "Detected ARM64 device. Consider using Raspberry Pi optimized settings in .env"
        else
            echo "Device: ARM64 Mac or similar"
        fi
    fi
    
    # Check available memory
    if [[ "$OS" == "Darwin" ]]; then
        TOTAL_MEM=$(sysctl -n hw.memsize | awk '{print $1/1024/1024/1024}')
        echo "Total Memory: ${TOTAL_MEM}GB"
    elif [[ "$OS" == "Linux" ]]; then
        TOTAL_MEM=$(free -g | awk '/^Mem:/{print $2}')
        echo "Total Memory: ${TOTAL_MEM}GB"
    fi
    
    echo ""
}

# Start services
start() {
    print_header "Starting Rocket.Chat"
    check_env
    
    PROFILE=""
    if [ "$1" == "production" ]; then
        PROFILE="--profile production"
        print_info "Starting with production profile (includes Traefik)"
    elif [ "$1" == "monitoring" ]; then
        PROFILE="--profile monitoring"
        print_info "Starting with monitoring profile (includes Prometheus & Grafana)"
    elif [ "$1" == "full" ]; then
        PROFILE="--profile production --profile monitoring"
        print_info "Starting with all profiles"
    fi
    
    docker compose $PROFILE up -d
    
    echo ""
    print_success "Services started!"
    echo ""
    print_info "Rocket.Chat will be available at: http://localhost:${ROCKETCHAT_PORT:-3000}"
    print_info "Note: First startup may take a few minutes while MongoDB initializes."
    echo ""
    print_info "Monitor startup progress with: $0 logs"
}

# Stop services
stop() {
    print_header "Stopping Rocket.Chat"
    docker compose --profile production --profile monitoring --profile backup down
    print_success "Services stopped"
}

# Restart services
restart() {
    print_header "Restarting Rocket.Chat"
    stop
    start "$1"
}

# View logs
logs() {
    SERVICE=${1:-""}
    if [ -n "$SERVICE" ]; then
        docker compose logs -f "$SERVICE"
    else
        docker compose logs -f
    fi
}

# Show status
status() {
    print_header "Rocket.Chat Status"
    docker compose ps -a
    
    echo ""
    print_header "Container Health"
    
    # Check Rocket.Chat health
    RC_STATUS=$(docker inspect --format='{{.State.Health.Status}}' rocketchat 2>/dev/null || echo "not running")
    if [ "$RC_STATUS" == "healthy" ]; then
        print_success "Rocket.Chat: $RC_STATUS"
    elif [ "$RC_STATUS" == "starting" ]; then
        print_warning "Rocket.Chat: $RC_STATUS"
    else
        print_error "Rocket.Chat: $RC_STATUS"
    fi
    
    # Check MongoDB health
    MONGO_STATUS=$(docker inspect --format='{{.State.Health.Status}}' rocketchat_mongo 2>/dev/null || echo "not running")
    if [ "$MONGO_STATUS" == "healthy" ]; then
        print_success "MongoDB: $MONGO_STATUS"
    elif [ "$MONGO_STATUS" == "starting" ]; then
        print_warning "MongoDB: $MONGO_STATUS"
    else
        print_error "MongoDB: $MONGO_STATUS"
    fi
}

# Create backup
backup() {
    print_header "Creating Backup"
    
    # Ensure backup directory exists
    mkdir -p ./backups
    
    docker compose --profile backup run --rm backup
    
    print_success "Backup completed"
    echo ""
    print_info "Backups stored in: ./backups/"
    ls -la ./backups/
}

# Restore from backup
restore() {
    BACKUP_FILE=$1
    
    if [ -z "$BACKUP_FILE" ]; then
        print_error "Usage: $0 restore <backup-file>"
        echo ""
        print_info "Available backups:"
        ls -la ./backups/*.archive 2>/dev/null || echo "No backups found"
        exit 1
    fi
    
    if [ ! -f "$BACKUP_FILE" ]; then
        print_error "Backup file not found: $BACKUP_FILE"
        exit 1
    fi
    
    print_header "Restoring from Backup"
    print_warning "This will OVERWRITE the current database!"
    read -p "Are you sure? (y/N) " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        docker compose exec -T mongo mongorestore --host mongo:27017 --db rocketchat --archive --gzip --drop < "$BACKUP_FILE"
        print_success "Restore completed"
    else
        print_info "Restore cancelled"
    fi
}

# Update Rocket.Chat
update() {
    print_header "Updating Rocket.Chat"
    
    print_info "Pulling latest images..."
    docker compose pull
    
    print_info "Recreating containers..."
    docker compose up -d
    
    print_success "Update completed"
}

# Clean up unused resources
cleanup() {
    print_header "Cleanup"
    
    print_info "Removing stopped containers..."
    docker compose rm -f
    
    print_info "Pruning unused Docker resources..."
    docker system prune -f
    
    print_success "Cleanup completed"
}

# Build ARM64 image
build_arm64() {
    print_header "Building Native ARM64 Image"
    
    check_env
    
    ARCH=$(uname -m)
    if [[ "$ARCH" != "arm64" ]] && [[ "$ARCH" != "aarch64" ]]; then
        print_warning "Current architecture is $ARCH, not ARM64"
        print_warning "Cross-compilation will be slow. Consider building on the target device."
        read -p "Continue anyway? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_info "Build cancelled"
            return
        fi
    fi
    
    print_info "This will take 20-40 minutes on Raspberry Pi 5..."
    print_info "Building from source at: $(cd .. && pwd)"
    echo ""
    
    # Build with progress output
    docker compose --profile arm64 build --progress=plain rocketchat-arm64
    
    if [ $? -eq 0 ]; then
        print_success "ARM64 image built successfully!"
        echo ""
        print_info "Start with: $0 start arm64"
    else
        print_error "Build failed. Check the output above for errors."
    fi
}

# Reset everything (dangerous!)
reset() {
    print_header "Factory Reset"
    print_error "WARNING: This will DELETE ALL DATA including:"
    echo "  - All messages and conversations"
    echo "  - All user accounts"
    echo "  - All uploaded files"
    echo "  - All settings"
    echo ""
    
    read -p "Type 'RESET' to confirm: " -r
    
    if [[ $REPLY == "RESET" ]]; then
        print_info "Stopping services..."
        docker compose --profile production --profile monitoring --profile backup down -v
        
        print_info "Removing volumes..."
        docker volume rm rocketchat_rocketchat_uploads rocketchat_rocketchat_mongodb_data rocketchat_rocketchat_mongodb_config 2>/dev/null || true
        
        print_success "Reset completed. Run '$0 start' to begin fresh."
    else
        print_info "Reset cancelled"
    fi
}

# Show help
show_help() {
    echo "Rocket.Chat Docker Management Script"
    echo ""
    echo "Usage: $0 <command> [options]"
    echo ""
    echo "Commands:"
    echo "  start [profile]   Start services"
    echo "                    Profiles: production, monitoring, arm64, full"
    echo "  stop              Stop all services"
    echo "  restart [profile] Restart services"
    echo "  status            Show service status and health"
    echo "  logs [service]    View logs (optionally for specific service)"
    echo "  backup            Create a database backup"
    echo "  restore <file>    Restore from a backup file"
    echo "  update            Pull latest images and restart"
    echo "  build-arm64       Build native ARM64 image for Raspberry Pi"
    echo "  cleanup           Remove stopped containers and prune Docker"
    echo "  reset             Factory reset (DELETES ALL DATA!)"
    echo "  platform          Detect platform and show recommendations"
    echo "  help              Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 start                    # Start with AMD64 emulation (macOS)"
    echo "  $0 start arm64              # Start with native ARM64 (Raspberry Pi)"
    echo "  $0 start production         # Start with Traefik reverse proxy"
    echo "  $0 start monitoring         # Start with Prometheus & Grafana"
    echo "  $0 build-arm64              # Build native ARM64 image"
    echo "  $0 logs rocketchat          # View Rocket.Chat logs only"
    echo ""
}

# Main command handler
case "${1:-help}" in
    start)
        start "$2"
        ;;
    stop)
        stop
        ;;
    restart)
        restart "$2"
        ;;
    status)
        status
        ;;
    logs)
        logs "$2"
        ;;
    backup)
        backup
        ;;
    restore)
        restore "$2"
        ;;
    update)
        update
        ;;
    build-arm64)
        build_arm64
        ;;
    cleanup)
        cleanup
        ;;
    reset)
        reset
        ;;
    platform)
        detect_platform
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        print_error "Unknown command: $1"
        echo ""
        show_help
        exit 1
        ;;
esac
