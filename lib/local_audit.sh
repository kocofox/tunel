#!/usr/bin/env bash

#===============================================================================
# LOCAL AUDIT MODULE
# Doctor & System Scan
#===============================================================================

local_full_stack_audit() {
    print_header "🩺 LOCAL FULL STACK AUDIT"
    local os_type=$(get_local_os)
    
    echo -e "${CYAN}OS Local:${NC} $os_type | ${CYAN}Kernel:${NC} $(uname -r)"
    print_separator
    
    echo -e "${BOLD}${CYAN}═══ ⚡ RUNTIMES ═══${NC}"
    echo -n "Node.js: "; node -v 2>/dev/null || echo -e "${RED}No${NC}"
    echo -n "PHP:     "; php -v 2>/dev/null | head -n1 | awk '{print $1 " " $2}' || echo -e "${RED}No${NC}"
    echo -n "Python:  "; python3 --version 2>/dev/null || echo -e "${RED}No${NC}"
    
    echo -e "\n${BOLD}${CYAN}═══ 🐳 DOCKER ═══${NC}"
    if command -v docker >/dev/null; then
        if docker info >/dev/null 2>&1; then
            echo -e "Status:  ${GREEN}Running${NC}"
            echo -e "Version: $(docker -v | awk '{print $3}' | tr -d ',')"
            echo -e "Containers: $(docker ps -q | wc -l) active"
        else
            echo -e "Status:  ${RED}Services Stopped (Daemon down)${NC}"
        fi
    else
        echo -e "Status:  ${RED}Not Installed${NC}"
    fi

    # Mac Specific: Valet / Services
    if [[ "$os_type" == "mac" ]]; then
       echo -e "\n${BOLD}${CYAN}═══ 🍏 MAC SERVICES ═══${NC}"
       if command -v valet >/dev/null; then
           echo -n "Valet:   "; valet status | grep "Valet status" || echo "Installed"
       fi
       if command -v brew >/dev/null; then
           echo "Brew Services (Running):"
           brew services list | grep "started" | awk '{print " - " $1}' || echo " None"
       fi
    fi
}

local_doctor() {
    local_full_stack_audit
}
