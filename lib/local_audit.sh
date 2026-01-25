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
    
    echo -e "${BOLD}${CYAN}═══ ⚡ RUNTIMES & TOOLS ═══${NC}"
    
    # NODE & ECOSYSTEM
    echo -e "${BOLD}Node.js:${NC}"
    echo -n "  • Current: "; node -v 2>/dev/null || echo -e "${RED}Not Installed${NC}"
    
    # Check NVM
    export NVM_DIR="$HOME/.nvm"
    if [ -s "$NVM_DIR/nvm.sh" ]; then
        echo -n "  • NVM:     "
        echo -e "${GREEN}Installed${NC} (Sourceable)"
    elif command -v nvm >/dev/null; then
         echo -n "  • NVM:     "
         echo -e "${GREEN}Detected${NC} (In Path)"
    else
         echo -e "  • NVM:     ${YELLOW}Not Found${NC}"
    fi
    
    # Check Package Managers
    echo -n "  • npm:     "; npm -v 2>/dev/null || echo "-"
    echo -n "  • yarn:    "; yarn -v 2>/dev/null || echo "-"
    echo -n "  • pnpm:    "; pnpm -v 2>/dev/null || echo "-"
    
    echo ""
    
    # PHP & ECOSYSTEM
    echo -e "${BOLD}PHP:${NC}"
    echo -n "  • Binary:  "; php -v 2>/dev/null | head -n1 | awk '{print $1 " " $2}' || echo -e "${RED}Not Installed${NC}"
    echo -n "  • Composer:"; composer --version 2>/dev/null | awk '{print $3}' || echo "No"
    
    echo ""
    
    # PYTHON
    echo -e "${BOLD}Python:${NC}"
    echo -n "  • Binary:  "; python3 --version 2>/dev/null || echo -e "${RED}Not Installed${NC}"
    echo -n "  • Pip3:    "; pip3 --version 2>/dev/null | awk '{print $2}' || echo "No"
    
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
