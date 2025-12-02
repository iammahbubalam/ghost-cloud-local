#!/bin/bash

# Ghost Cloud - Real-time Monitoring Dashboard
# A beautiful TUI for monitoring Libvirt VMs using pure Bash

# Configuration
REFRESH_RATE=2
# Colors
ESC="\033["
RESET="${ESC}0m"
BOLD="${ESC}1m"
RED="${ESC}31m"
GREEN="${ESC}32m"
YELLOW="${ESC}33m"
BLUE="${ESC}34m"
CYAN="${ESC}36m"
WHITE="${ESC}37m"
GRAY="${ESC}90m"

# Hide cursor and clear screen on exit
trap 'echo -e "${ESC}?25h"; clear; exit 0' INT TERM EXIT

# Function to draw a progress bar
draw_bar() {
    local percent=$1
    local width=10
    local filled=$(awk "BEGIN {print int($percent / 100 * $width)}")
    local empty=$((width - filled))
    
    local color=$GREEN
    if (( $(echo "$percent > 80" | bc -l) )); then color=$RED; 
    elif (( $(echo "$percent > 50" | bc -l) )); then color=$YELLOW; fi
    
    printf "${color}"
    for ((i=0; i<filled; i++)); do printf "█"; done
    printf "${GRAY}"
    for ((i=0; i<empty; i++)); do printf "░"; done
    printf "${RESET}"
}

# Function to format bytes
format_bytes() {
    local bytes=$1
    if [ -z "$bytes" ]; then echo "0B"; return; fi
    awk "BEGIN {
        if ($bytes >= 1073741824) { printf \"%.1fG\", $bytes/1073741824 }
        else if ($bytes >= 1048576) { printf \"%.1fM\", $bytes/1048576 }
        else if ($bytes >= 1024) { printf \"%.1fK\", $bytes/1024 }
        else { printf \"%dB\", $bytes }
    }"
}

# Main loop
echo -e "${ESC}?25l" # Hide cursor

declare -A prev_cpu_time
declare -A prev_timestamp
declare -A prev_disk_rd
declare -A prev_disk_wr

while true; do
    # Move cursor to top-left
    echo -e "${ESC}H"
    
    # Header
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${BLUE}║${BOLD}${WHITE}   👻 Ghost Cloud Monitor                                                     ${BLUE}║${RESET}"
    echo -e "${BLUE}╠══════════════════════════════════════════════════════════════════════════════╣${RESET}"
    printf "${BLUE}║${BOLD} %-12s %-10s %-16s %-16s %-16s ${BLUE}║${RESET}\n" "VM Name" "State" "CPU Usage" "Memory" "Disk I/O"
    echo -e "${BLUE}╟──────────────────────────────────────────────────────────────────────────────╢${RESET}"
    
    # Get current time
    current_time=$(date +%s%N)
    
    # Get stats
    # Get stats
    # Format: Domain: 'name' \n state.state=1 \n cpu.time=12345 \n ...
    stats=$(virsh domstats --state --cpu-total --balloon --block --interface 2>/dev/null)
    
    if [ -z "$stats" ]; then
        echo -e "${BLUE}║${YELLOW} No running VMs found.                                                        ${BLUE}║${RESET}"
    else
        # Parse stats using a loop over lines (simple state machine)
        current_vm=""
        current_state=""
        current_cpu=""
        current_mem_cur=""
        current_mem_max=""
        current_disk_rd=""
        current_disk_wr=""
        
        # We need to buffer output to print nicely
        while IFS= read -r line; do
            if [[ "$line" =~ ^Domain:\ \'(.*)\' ]]; then
                # Process previous VM if exists
                if [ -n "$current_vm" ]; then
                    # Calculate CPU %
                    prev_cpu=${prev_cpu_time[$current_vm]:-0}
                    prev_ts=${prev_timestamp[$current_vm]:-$((current_time - 2000000000))}
                    
                    # Time diff in nanoseconds
                    time_diff=$((current_time - prev_ts))
                    cpu_diff=$((current_cpu - prev_cpu))
                    
                    # Usage = (cpu_diff / time_diff) * 100 * num_cpus (simplified, assumes 1 vCPU for now or normalized)
                    # Actually virsh cpu.time is total nanoseconds. 
                    # Usage % = (delta_cpu_ns / delta_real_ns) * 100
                    
                    if [ "$prev_cpu" -eq 0 ]; then cpu_usage=0; else
                        cpu_usage=$(awk "BEGIN {printf \"%.1f\", ($cpu_diff / $time_diff) * 100}")
                    fi
                    
                    # Store for next loop
                    prev_cpu_time[$current_vm]=$current_cpu
                    prev_timestamp[$current_vm]=$current_time
                    
                    # Calculate Disk I/O
                    prev_rd=${prev_disk_rd[$current_vm]:-0}
                    prev_wr=${prev_disk_wr[$current_vm]:-0}
                    
                    rd_diff=$((current_disk_rd - prev_rd))
                    wr_diff=$((current_disk_wr - prev_wr))
                    
                    # Calculate rate (bytes per second)
                    # time_diff is in nanoseconds, so rate = diff / (time_diff / 1e9)
                    rd_rate=$(awk "BEGIN {printf \"%.0f\", $rd_diff / ($time_diff / 1000000000)}")
                    wr_rate=$(awk "BEGIN {printf \"%.0f\", $wr_diff / ($time_diff / 1000000000)}")
                    
                    prev_disk_rd[$current_vm]=$current_disk_rd
                    prev_disk_wr[$current_vm]=$current_disk_wr

                    # Calculate Mem %
                    if [ -z "$current_mem_max" ] || [ "$current_mem_max" -eq 0 ]; then mem_percent=0; else
                        mem_percent=$(awk "BEGIN {printf \"%.0f\", ($current_mem_cur / $current_mem_max) * 100}")
                    fi
                    
                    # Draw Row
                    state_color=$GREEN
                    if [ "$current_state" != "running" ]; then state_color=$RED; fi
                    
                    printf "${BLUE}║${RESET} %-12s ${state_color}%-10s${RESET} " "${current_vm:0:12}" "${current_state:0:10}"
                    
                    # CPU Bar
                    draw_bar "$cpu_usage"
                    printf " %5s%% " "$cpu_usage"
                    
                    # Mem Bar
                    draw_bar "$mem_percent"
                    printf " %5s%% " "$mem_percent"
                    
                    # Disk I/O
                    if [ "$rd_rate" -gt 0 ]; then
                        printf "%-16s " "$(format_bytes $rd_rate)/s R"
                    elif [ "$wr_rate" -gt 0 ]; then
                        printf "%-16s " "$(format_bytes $wr_rate)/s W"
                    else
                        printf "${GRAY}%-16s${RESET} " "Idle"
                    fi
                    
                    printf "${BLUE}║${RESET}\n"
                fi
                
                # Reset for new VM
                current_vm="${BASH_REMATCH[1]}"
                current_state="unknown"
                current_cpu=0
                current_mem_cur=0
                current_mem_max=0
                current_disk_rd=0
                current_disk_wr=0
            fi
            
            if [[ "$line" =~ state\.state=([0-9]+) ]]; then
                case "${BASH_REMATCH[1]}" in
                    1) current_state="running" ;;
                    5) current_state="stopped" ;;
                    *) current_state="other" ;;
                esac
            fi
            if [[ "$line" =~ cpu\.time=([0-9]+) ]]; then current_cpu="${BASH_REMATCH[1]}"; fi
            if [[ "$line" =~ balloon\.current=([0-9]+) ]]; then current_mem_cur="${BASH_REMATCH[1]}"; fi
            if [[ "$line" =~ balloon\.maximum=([0-9]+) ]]; then current_mem_max="${BASH_REMATCH[1]}"; fi
            if [[ "$line" =~ block\.0\.rd\.bytes=([0-9]+) ]]; then current_disk_rd="${BASH_REMATCH[1]}"; fi
            if [[ "$line" =~ block\.0\.wr\.bytes=([0-9]+) ]]; then current_disk_wr="${BASH_REMATCH[1]}"; fi
            
        done <<< "$stats"
        
        # Process last VM
        if [ -n "$current_vm" ]; then
             # Calculate CPU %
            prev_cpu=${prev_cpu_time[$current_vm]:-0}
            prev_ts=${prev_timestamp[$current_vm]:-$((current_time - 2000000000))}
            time_diff=$((current_time - prev_ts))
            cpu_diff=$((current_cpu - prev_cpu))
            if [ "$prev_cpu" -eq 0 ]; then cpu_usage=0; else
                cpu_usage=$(awk "BEGIN {printf \"%.1f\", ($cpu_diff / $time_diff) * 100}")
            fi
            prev_cpu_time[$current_vm]=$current_cpu
            prev_timestamp[$current_vm]=$current_time
            
            # Calculate Disk I/O
            prev_rd=${prev_disk_rd[$current_vm]:-0}
            prev_wr=${prev_disk_wr[$current_vm]:-0}
            rd_diff=$((current_disk_rd - prev_rd))
            wr_diff=$((current_disk_wr - prev_wr))
            rd_rate=$(awk "BEGIN {printf \"%.0f\", $rd_diff / ($time_diff / 1000000000)}")
            wr_rate=$(awk "BEGIN {printf \"%.0f\", $wr_diff / ($time_diff / 1000000000)}")
            prev_disk_rd[$current_vm]=$current_disk_rd
            prev_disk_wr[$current_vm]=$current_disk_wr
            
            if [ -z "$current_mem_max" ] || [ "$current_mem_max" -eq 0 ]; then mem_percent=0; else
                mem_percent=$(awk "BEGIN {printf \"%.0f\", ($current_mem_cur / $current_mem_max) * 100}")
            fi
            
            state_color=$GREEN
            if [ "$current_state" != "running" ]; then state_color=$RED; fi
            
            printf "${BLUE}║${RESET} %-12s ${state_color}%-10s${RESET} " "${current_vm:0:12}" "${current_state:0:10}"
            draw_bar "$cpu_usage"
            printf " %5s%% " "$cpu_usage"
            draw_bar "$mem_percent"
            printf " %5s%% " "$mem_percent"
            
            if [ "$rd_rate" -gt 0 ]; then
                printf "%-16s " "$(format_bytes $rd_rate)/s R"
            elif [ "$wr_rate" -gt 0 ]; then
                printf "%-16s " "$(format_bytes $wr_rate)/s W"
            else
                printf "${GRAY}%-16s${RESET} " "Idle"
            fi
            
            printf "${BLUE}║${RESET}\n"
        fi
    fi
    
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════════════════╝${RESET}"
    echo -e "${GRAY} Press Ctrl+C to exit${RESET}"
    
    sleep $REFRESH_RATE
done
