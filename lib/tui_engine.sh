#!/usr/bin/env bash
#===============================================================================
#          FILE: lib/tui_engine.sh
#   DESCRIPTION: Engine TUI interactivo puro en Bash (Flechas, Enter, Modales)
#===============================================================================

# Color definitions & TPUT setup
BOLD=$(tput bold 2>/dev/null || echo "\033[1m")
CYAN=$(tput setaf 6 2>/dev/null || echo "\033[36m")
GREEN=$(tput setaf 2 2>/dev/null || echo "\033[32m")
YELLOW=$(tput setaf 3 2>/dev/null || echo "\033[33m")
RED=$(tput setaf 1 2>/dev/null || echo "\033[31m")
WHITE=$(tput setaf 7 2>/dev/null || echo "\033[37m")
MAGENTA=$(tput setaf 5 2>/dev/null || echo "\033[35m")
DIM=$(tput dim 2>/dev/null || echo "\033[2m")
REVERSE=$(tput rev 2>/dev/null || echo "\033[7m")
NC=$(tput sgr0 2>/dev/null || echo "\033[0m")

tui_hide_cursor() { printf "\033[?25l"; }
tui_show_cursor() { printf "\033[?25h"; }

trap 'tui_show_cursor;' EXIT INT TERM

#===============================================================================
# tui_select_menu: Menú interactivo con navegación por Flechas (↑/↓)
#===============================================================================
tui_select_menu() {
    local title="$1"
    shift
    local options=("$@")
    local selected=0
    local total=${#options[@]}
    local key=""
    
    tui_hide_cursor

    while true; do
        clear
        echo -e "${YELLOW}    |\\__/|       ${BOLD}${WHITE}TUNEL COMMANDER v3.0 (Modo Guiado)${NC}"
        echo -e "${YELLOW}   /     \\       ${CYAN}──────────────────────────────────────────────────${NC}"
        echo -e "${YELLOW}  /_.~ ~,_\\      ${MAGENTA}Usa las Flechas [↑/↓] y presiona [Enter] para elegir${NC}"
        echo -e "${YELLOW}     \\@/         ${WHITE}Presiona [q] para Salir${NC}\n"
        
        echo -e "${BOLD}${CYAN}=== ${title} ===${NC}\n"
        
        for i in "${!options[@]}"; do
            IFS='|' read -r label desc action <<< "${options[$i]}"
            if [[ $i -eq $selected ]]; then
                printf "  ${REVERSE}${BOLD} ▶ %-38s ${NC}\n" "${label}"
                printf "    ${YELLOW}↳ %s${NC}\n\n" "${desc}"
            else
                printf "    %-38s\n" "${label}"
                printf "    ${DIM}  %s${NC}\n\n" "${desc}"
            fi
        done
        
        # Read Key (Handles Arrow Keys)
        read -rsn1 key
        if [[ $key == $'\x1b' ]]; then
            read -rsn2 -t 0.05 key
            case "$key" in
                "[A") # Up
                    ((selected--))
                    [[ $selected -lt 0 ]] && selected=$((total - 1))
                    ;;
                "[B") # Down
                    ((selected++))
                    [[ $selected -ge $total ]] && selected=0
                    ;;
            esac
        elif [[ $key == "" ]]; then # ENTER
            tui_show_cursor
            IFS='|' read -r label desc action <<< "${options[$selected]}"
            echo "$action"
            return 0
        elif [[ $key == "q" || $key == "Q" ]]; then
            tui_show_cursor
            echo "q"
            return 0
        fi
    done
}

#===============================================================================
# tui_confirm: Modal de Confirmación para Novatos
#===============================================================================
tui_confirm() {
    local title="$1"
    local prompt="$2"
    local selected=0
    local key=""
    
    tui_hide_cursor
    
    while true; do
        echo -e "\n${BOLD}${YELLOW}┌──────────────────────────────────────────────────────────┐${NC}"
        printf "${BOLD}${YELLOW}│ %-56s │${NC}\n" "${title}"
        echo -e "${BOLD}${YELLOW}├──────────────────────────────────────────────────────────┤${NC}"
        printf "${WHITE}│ %-56s │${NC}\n" "${prompt}"
        echo -e "${BOLD}${YELLOW}├──────────────────────────────────────────────────────────┤${NC}"
        
        if [[ $selected -eq 0 ]]; then
            echo -e "${BOLD}${YELLOW}│${NC}   ${REVERSE}  [ SÍ, CONTINUAR ]  ${NC}      [ CANCELAR ]               ${BOLD}${YELLOW}│${NC}"
        else
            echo -e "${BOLD}${YELLOW}│${NC}     [ SÍ, CONTINUAR ]      ${REVERSE}  [ CANCELAR ]  ${NC}             ${BOLD}${YELLOW}│${NC}"
        fi
        echo -e "${BOLD}${YELLOW}└──────────────────────────────────────────────────────────┘${NC}"
        
        read -rsn1 key
        if [[ $key == $'\x1b' ]]; then
            read -rsn2 -t 0.05 key
            case "$key" in
                "[D"|"[C") # Left / Right
                    selected=$((1 - selected))
                    ;;
            esac
        elif [[ $key == "" ]]; then
            tui_show_cursor
            return $selected
        fi
        printf "\033[7A"
    done
}
