#!/bin/bash

# ReconX - All-in-One Bug Bounty & Red Team Reconnaissance Tool
# Author: Security Researcher  
# Version: 2.0

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Global variables
THREADS=20
TIMEOUT=5
USER_AGENT="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36"
OUTPUT_DIR="reconx_$(date +%Y%m%d_%H%M%S)"
WORDLIST=""
PROXY_PORT=8080
PROXY_LOG=""

# Create output directory
mkdir -p "$OUTPUT_DIR"

print_banner() {
    echo -e "${CYAN}"
    cat << "BANNER"
  ____  ______  __  __  _   _   ___  
 |  _ \|  ____|  \/  || \ | | |__ \ 
 | |_) | |__  | \  / ||  \| |    ) |
 |  _ <|  __| | |\/| || . \` |   / / 
 | |_) | |____| |  | || |\  |  / /_ 
 |____/|______|_|  |_||_| \_| |____|
BANNER
    echo -e "${NC}"
    echo -e "    ${YELLOW}All-in-One Reconnaissance Toolkit${NC}"
    echo -e "    ${GREEN}=================================${NC}"
    echo ""
}

show_usage() {
    echo -e "${YELLOW}Usage:${NC} $0 [MODULE] [OPTIONS]"
    echo ""
    echo -e "${CYAN}MODULES:${NC}"
    echo "  subdomains    <domain>              - Discover subdomains (crt.sh, DNS, Wayback)"
    echo "  fuzz          <url>                 - Directory/file fuzzing"
    echo "  portscan      <target>              - TCP port scanning + banner grab"
    echo "  proxy         [port]                - HTTP proxy traffic recorder"
    echo "  leaks         <file/url>            - Find OAuth tokens and secrets"
    echo "  screenshot    <file/url>            - Capture website screenshots"
    echo "  recon         <domain>              - Full automated pipeline"
    echo "  install                              - Install dependencies"
    echo ""
    echo -e "${CYAN}OPTIONS:${NC}"
    echo "  -w, --wordlist    <file>            - Custom wordlist path"
    echo "  -t, --threads     <number>          - Thread count (default: 20)"
    echo "  -p, --ports       <ports>           - Ports to scan (default: top1000)"
    echo "  -o, --output      <dir>             - Output directory"
    echo "  -v, --verbose                       - Verbose output"
    echo "  -h, --help                          - Show this help"
    echo ""
    echo -e "${CYAN}EXAMPLES:${NC}"
    echo "  $0 subdomains example.com -t 50"
    echo "  $0 fuzz https://example.com -w wordlist.txt"
    echo "  $0 portscan 192.168.1.1 -p 1-1000"
    echo "  $0 proxy 8080"
    echo "  $0 recon target.com -o my_scan"
    echo "  $0 leaks urls.txt"
    echo "  $0 install"
}

check_dependencies() {
    local deps=("curl" "jq" "nmap")
    local missing=()
    
    echo -e "${BLUE}[*] Checking dependencies...${NC}"
    
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done
    
    if [ ${#missing[@]} -ne 0 ]; then
        echo -e "${RED}[-] Missing dependencies: ${missing[*]}${NC}"
        echo -e "${YELLOW}[!] Run '$0 install' to install dependencies${NC}"
        return 1
    fi
    
    echo -e "${GREEN}[+] All core dependencies found${NC}"
    return 0
}

install_dependencies() {
    echo -e "${GREEN}[+] Installing ReconX dependencies...${NC}"
    
    if command -v apt-get &> /dev/null; then
        sudo apt-get update
        sudo apt-get install -y curl jq nmap netcat-openbsd sqlite3 \
            wkhtmltopdf cutycapt python3 python3-pip git
    elif command -v yum &> /dev/null; then
        sudo yum install -y curl jq nmap nc sqlite3 wkhtmltopdf \
            cutycapt python3 python3-pip git
    elif command -v brew &> /dev/null; then
        brew install curl jq nmap netcat sqlite3 wkhtmltopdf \
            cutycapt python3 git
    else
        echo -e "${RED}[-] Unknown package manager${NC}"
        return 1
    fi
    
    # Install Python packages
    pip3 install requests beautifulsoup4 urllib3
    
    echo -e "${GREEN}[+] Installation completed!${NC}"
    return 0
}

subdomain_enum() {
    local domain="$1"
    local wordlist="${2:-/usr/share/wordlists/dirb/common.txt}"
    local output_file="$OUTPUT_DIR/subdomains_${domain}.txt"
    
    echo -e "${GREEN}[+] Starting subdomain enumeration for: ${domain}${NC}"
    echo -e "${BLUE}[*] Output: $output_file${NC}"
    
    # Remove existing file
    > "$output_file"
    
    # 1. crt.sh Certificate Transparency
    echo -e "${CYAN}[1] Querying crt.sh...${NC}"
    curl -s "https://crt.sh/?q=%25.${domain}&output=json" | \
    jq -r '.[].name_value' 2>/dev/null | \
    sed 's/\*\.//g' | sort -u | grep -v null >> "$output_file"
    
    # 2. Wayback Machine
    echo -e "${CYAN}[2] Checking Wayback Machine...${NC}"
    curl -s "http://web.archive.org/cdx/search/cdx?url=*.${domain}/*&output=text&fl=original&collapse=urlkey" 2>/dev/null | \
    sed -e 's_https*://__' -e "s/\/.*//" -e "s/:.*//" | sort -u >> "$output_file"
    
    # 3. DNS brute force with wordlist
    if [[ -f "$wordlist" ]]; then
        echo -e "${CYAN}[3] DNS brute force with: $(basename "$wordlist")${NC}"
        
        # Thread control using FIFO
        temp_fifo=$(mktemp -u)
        mkfifo "$temp_fifo"
        exec 5<>"$temp_fifo"
        rm -f "$temp_fifo"
        
        for ((i=0; i<THREADS; i++)); do
            echo >&5
        done
        
        while IFS= read -r sub; do
            read -u 5
            {
                if host "${sub}.${domain}" &>/dev/null; then
                    echo "${sub}.${domain}" >> "$output_file"
                    echo -e "${GREEN}[+] Found: ${sub}.${domain}${NC}"
                fi
                echo >&5
            } &
        done < "$wordlist"
        
        wait
        exec 5>&-
    else
        echo -e "${YELLOW}[!] Wordlist not found: $wordlist${NC}"
    fi
    
    # 4. Additional sources
    echo -e "${CYAN}[4] Checking additional sources...${NC}"
    
    # SecurityTrails API (free tier)
    curl -s "https://api.securitytrails.com/v1/domain/${domain}/subdomains?apikey=YOUR_API_KEY" 2>/dev/null | \
    jq -r '.subdomains[]? | . + "." + "'"$domain"'"' 2>/dev/null >> "$output_file" || true
    
    # Remove duplicates and sort
    sort -u "$output_file" -o "$output_file"
    local count=$(wc -l < "$output_file" 2>/dev/null || echo 0)
    
    echo -e "${GREEN}[+] Found $count unique subdomains${NC}"
    echo -e "${GREEN}[+] Results saved to: $output_file${NC}"
    
    # Generate alive subdomains
    echo -e "${CYAN}[*] Checking alive subdomains...${NC}"
    local alive_file="$OUTPUT_DIR/alive_${domain}.txt"
    > "$alive_file"
    
    while IFS= read -r sub; do
        {
            if ping -c 1 -W 1 "$sub" &>/dev/null || \
               curl -s -I "http://$sub" --max-time 3 &>/dev/null || \
               curl -s -I "https://$sub" --max-time 3 &>/dev/null; then
                echo "$sub" >> "$alive_file"
                echo -e "${GREEN}[ALIVE] $sub${NC}"
            fi
        } &
        # Basic thread control
        sleep 0.05
        while [ "$(jobs -r | wc -l)" -ge "$THREADS" ]; do
            sleep 0.1
        done
    done < "$output_file"
    wait
    
    echo -e "${GREEN}[+] Alive subdomains: $(wc -l < "$alive_file" 2>/dev/null || echo 0)${NC}"
}

http_fuzzer() {
    local base_url="$1"
    local wordlist="${2:-/usr/share/wordlists/dirb/common.txt}"
    local output_file="$OUTPUT_DIR/fuzz_$(echo "$base_url" | sed 's|https*://||; s|/|_|g').txt"
    
    echo -e "${GREEN}[+] Starting HTTP fuzzing: $base_url${NC}"
    echo -e "${BLUE}[*] Threads: $THREADS, Wordlist: $(basename "$wordlist")${NC}"
    
    if [[ ! -f "$wordlist" ]]; then
        echo -e "${RED}[-] Wordlist not found: $wordlist${NC}"
        return 1
    fi
    
    # Create FIFO for thread control
    local fifo=$(mktemp -u)
    mkfifo "$fifo"
    exec 6<>"$fifo"
    rm -f "$fifo"
    
    for ((i=0; i<THREADS; i++)); do
        echo >&6
    done
    
    local total_lines=$(wc -l < "$wordlist")
    local current=0
    
    while IFS= read -r path; do
        current=$((current + 1))
        read -u 6
        {
            local url="${base_url%/}/${path}"
            local response
            
            response=$(curl -s -I -L -H "User-Agent: $USER_AGENT" \
                --connect-timeout 3 --max-time 5 \
                -w "%{http_code} %{size_download} %{time_total}" \
                -o /dev/null "$url" 2>/dev/null)
            
            local code=$(echo "$response" | awk '{print $1}')
            local size=$(echo "$response" | awk '{print $2}')
            local time=$(echo "$response" | awk '{print $3}')
            
            if [[ "$code" =~ ^[2-3][0-9][0-9]$ ]]; then
                echo -e "${GREEN}[$code] $url (${size} bytes, ${time}s)${NC}"
                echo "[$code] $url | Size: $size | Time: $time" >> "$output_file"
            elif [[ "$code" =~ ^[4][0-3][0-9]$ ]]; then
                echo -e "[$code] $url"
            elif [[ "$code" =~ ^[5][0-9][0-9]$ ]]; then
                echo -e "${RED}[$code] $url${NC}"
            fi
            
            # Progress indicator
            if [[ $((current % 100)) -eq 0 ]]; then
                echo -e "${BLUE}[*] Progress: $current/$total_lines${NC}"
            fi
            
            echo >&6
        } &
    done < "$wordlist"
    
    wait
    exec 6>&-
    
    echo -e "${GREEN}[+] Fuzzing completed. Results: $output_file${NC}"
}

port_scanner() {
    local target="$1"
    local ports="${2:-80,443,8080,8443,22,21,25,53,110,143,993,995,3389,3306,5432,27017,6379,11211,9200}"
    local output_file="$OUTPUT_DIR/ports_${target}.txt"
    local banners_file="$OUTPUT_DIR/banners_${target}.txt"
    
    echo -e "${GREEN}[+] Port scanning: $target${NC}"
    echo -e "${BLUE}[*] Ports: $ports${NC}"
    
    # Use nmap for comprehensive scanning
    echo -e "${CYAN}[1] TCP SYN scan...${NC}"
    nmap -sS -p "$ports" --open -T4 --min-parallelism "$THREADS" "$target" -oG - | \
    grep "/open" | awk '{print $2 ":" $4}' | sed 's/\/.*//' > "$output_file"
    
    # Service detection
    echo -e "${CYAN}[2] Service detection...${NC}"
    nmap -sV -p "$(cat "$output_file" 2>/dev/null | cut -d: -f2 | tr '\n' ',' | sed 's/,$//')" \
        --version-intensity 5 "$target" 2>/dev/null | grep "/tcp" >> "$output_file"
    
    # Banner grabbing
    echo -e "${CYAN}[3] Banner grabbing...${NC}"
    > "$banners_file"
    
    while IFS= read -r line; do
        local host_port=$(echo "$line" | awk '{print $1}')
        local host=$(echo "$host_port" | cut -d: -f1)
        local port=$(echo "$host_port" | cut -d: -f2)
        local service=$(echo "$line" | awk '{for(i=4;i<=NF;i++) printf $i" "; print ""}')
        
        echo -e "${YELLOW}[$port] $service${NC}"
        echo "[$port] $service" >> "$banners_file"
        
        # Try to grab actual banner
        {
            local banner=$(timeout 3 bash -c "echo '' | nc -w 1 '$host' '$port' 2>/dev/null | head -5")
            if [[ -n "$banner" ]]; then
                echo "Banner: $banner" >> "$banners_file"
                echo -e "${GREEN}[BANNER] $port: ${banner:0:50}...${NC}"
            fi
        } &
        
        sleep 0.1
        while [ "$(jobs -r | wc -l)" -ge "$THREADS" ]; do
            sleep 0.1
        done
    done < <(grep "/open" "$output_file" 2>/dev/null || true)
    wait
    
    local open_ports=$(grep -c "/open" "$output_file" 2>/dev/null || echo 0)
    echo -e "${GREEN}[+] Found $open_ports open ports${NC}"
    echo -e "${GREEN}[+] Results: $output_file${NC}"
    echo -e "${GREEN}[+] Banners: $banners_file${NC}"
}

proxy_recorder() {
    local port="${1:-8080}"
    PROXY_PORT="$port"
    PROXY_LOG="$OUTPUT_DIR/proxy_requests_$(date +%s).json"
    
    echo -e "${GREEN}[+] Starting HTTP proxy on port $PROXY_PORT${NC}"
    echo -e "${YELLOW}[!] Configure your tools to use: http://127.0.0.1:$PROXY_PORT${NC}"
    echo -e "${BLUE}[*] Logging to: $PROXY_LOG${NC}"
    
    # Initialize JSON log
    echo "[" > "$PROXY_LOG"
    local first_entry=true
    
    # Simple netcat proxy implementation
    while true; do
        {
            local request
            request=$(nc -l -p "$PROXY_PORT" -q 1 2>/dev/null | head -20)
            
            if [[ -n "$request" ]]; then
                local timestamp=$(date -Iseconds)
                local method=$(echo "$request" | head -1 | awk '{print $1}')
                local path=$(echo "$request" | head -1 | awk '{print $2}')
                local host=$(echo "$request" | grep -i "Host:" | head -1 | awk '{print $2}')
                local user_agent=$(echo "$request" | grep -i "User-Agent:" | head -1 | cut -d: -f2-)
                
                if [[ -n "$host" && -n "$method" ]]; then
                    local full_url="http://${host}${path}"
                    local entry=$(jq -n \
                        --arg ts "$timestamp" \
                        --arg m "$method" \
                        --arg u "$full_url" \
                        --arg h "$host" \
                        --arg p "$path" \
                        --arg ua "$user_agent" \
                        '{timestamp: $ts, method: $m, url: $u, host: $h, path: $p, user_agent: $ua}' 2>/dev/null || echo "{}")
                    
                    if [[ "$first_entry" == "true" ]]; then
                        echo "$entry" >> "$PROXY_LOG"
                        first_entry=false
                    else
                        echo ",$entry" >> "$PROXY_LOG"
                    fi
                    
                    echo -e "${CYAN}[PROXY] $method $full_url${NC}"
                fi
            fi
        } 2>/dev/null
    done
}

leak_finder() {
    local target="$1"
    local output_file="$OUTPUT_DIR/leaks_$(basename "$target" | sed 's/[^a-zA-Z0-9]/_/g').txt"
    
    echo -e "${GREEN}[+] Searching for secrets in: $target${NC}"
    
    # Secret patterns
    declare -A patterns=(
        ["JWT"]="eyJ[a-zA-Z0-9_-]*\.[a-zA-Z0-9_-]*\.[a-zA-Z0-9_-]*"
        ["Google OAuth"]="ya29\.[a-zA-Z0-9_-]+"
        ["Google API"]="AIza[0-9A-Za-z_-]{35}"
        ["Facebook OAuth"]="EAACEdEose0cBA[0-9A-Za-z]+"
        ["GitHub Token"]="ghp_[0-9a-zA-Z]{36}"
        ["GitHub Old"]="gho_[0-9a-zA-Z]{36}"
        ["AWS API Key"]="AKIA[0-9A-Z]{16}"
        ["AWS Secret"]="[0-9a-zA-Z+/]{40}"
        ["Slack Token"]="xox[baprs]-[0-9]{12}-[0-9]{12}-[0-9a-zA-Z]{24}"
        ["SSH Private"]="-----BEGIN RSA PRIVATE KEY-----"
        ["SSH DSA Private"]="-----BEGIN DSA PRIVATE KEY-----"
        ["SSH EC Private"]="-----BEGIN EC PRIVATE KEY-----"
        ["PGP Private"]="-----BEGIN PGP PRIVATE KEY BLOCK-----"
        ["Email"]="[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}"
        ["Password"]="password[[:space:]]*[=:][[:space:]]*['\"]?[^'\"]+"
    )
    
    local content=""
    
    if [[ "$target" =~ ^https?:// ]]; then
        # URL target
        echo -e "${CYAN}[*] Fetching URL content...${NC}"
        content=$(curl -s -H "User-Agent: $USER_AGENT" "$target")
    elif [[ -f "$target" ]]; then
        # File target
        echo -e "${CYAN}[*] Reading file content...${NC}"
        content=$(cat "$target")
    else
        echo -e "${RED}[-] Invalid target: $target${NC}"
        return 1
    fi
    
    local found_count=0
    
    for pattern_name in "${!patterns[@]}"; do
        local pattern="${patterns[$pattern_name]}"
        local matches
        
        matches=$(echo "$content" | grep -Eo "$pattern" | head -10)
        
        if [[ -n "$matches" ]]; then
            echo -e "${RED}[!] $pattern_name found:${NC}"
            echo "$matches" | while read -r match; do
                echo -e "  ${YELLOW}$match${NC}"
                echo "[$pattern_name] $match" >> "$output_file"
                found_count=$((found_count + 1))
            done
        fi
    done
    
    if [[ $found_count -eq 0 ]]; then
        echo -e "${GREEN}[+] No secrets found${NC}"
    else
        echo -e "${RED}[!] Found $found_count potential secrets${NC}"
        echo -e "${GREEN}[+] Results saved to: $output_file${NC}"
    fi
}

screenshot_tool() {
    local target="$1"
    local output_dir="$OUTPUT_DIR/screenshots"
    
    mkdir -p "$output_dir"
    
    # Check for screenshot tools
    local screenshot_tool=""
    if command -v wkhtmltoimage &> /dev/null; then
        screenshot_tool="wkhtmltoimage"
    elif command -v cutycapt &> /dev/null; then
        screenshot_tool="cutycapt"
    else
        echo -e "${RED}[-] No screenshot tool available${NC}"
        echo -e "${YELLOW}[!] Install: sudo apt-get install wkhtmltopdf OR cutycapt${NC}"
        return 1
    fi
    
    if [[ -f "$target" ]]; then
        # File with URLs
        echo -e "${GREEN}[+] Taking screenshots from file: $target${NC}"
        local count=0
        
        while IFS= read -r url; do
            [[ -z "$url" ]] && continue
            count=$((count + 1))
            
            local filename=$(echo "$url" | sed 's|https*://||; s|/[^/]*$||; s|/|_|g; s|_$||')
            filename="${filename:-website}"
            local output_path="$output_dir/${count}_${filename}.png"
            
            echo -e "${CYAN}[*] Capturing: $url${NC}"
            
            case "$screenshot_tool" in
                "wkhtmltoimage")
                    wkhtmltoimage --quiet --quality 50 --disable-smart-width \
                        --javascript-delay 3000 "$url" "$output_path" 2>/dev/null
                    ;;
                "cutycapt")
                    cutycapt --url="$url" --out="$output_path" --delay=3000 2>/dev/null
                    ;;
            esac
            
            if [[ -f "$output_path" && -s "$output_path" ]]; then
                echo -e "${GREEN}[+] Saved: $output_path${NC}"
            else
                echo -e "${RED}[-] Failed: $url${NC}"
                rm -f "$output_path"
            fi
        done < "$target"
        
    else
        # Single URL
        echo -e "${GREEN}[+] Taking screenshot of: $target${NC}"
        local filename=$(echo "$target" | sed 's|https*://||; s|/[^/]*$||; s|/|_|g; s|_$||')
        filename="${filename:-website}"
        local output_path="$output_dir/${filename}.png"
        
        case "$screenshot_tool" in
            "wkhtmltoimage")
                wkhtmltoimage --quiet --quality 50 --disable-smart-width \
                    --javascript-delay 3000 "$target" "$output_path" 2>/dev/null
                ;;
            "cutycapt")
                cutycapt --url="$target" --out="$output_path" --delay=3000 2>/dev/null
                ;;
        esac
        
        if [[ -f "$output_path" && -s "$output_path" ]]; then
            echo -e "${GREEN}[+] Screenshot saved: $output_path${NC}"
        else
            echo -e "${RED}[-] Failed to capture screenshot${NC}"
        fi
    fi
}

automated_recon() {
    local domain="$1"
    local wordlist="${2:-/usr/share/wordlists/dirb/common.txt}"
    
    echo -e "${GREEN}[+] Starting automated reconnaissance for: $domain${NC}"
    echo -e "${BLUE}[*] Output directory: $OUTPUT_DIR${NC}"
    
    # Phase 1: Subdomain Discovery
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║           PHASE 1: SUBDOMAINS        ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    subdomain_enum "$domain" "$wordlist"
    
    local subdomain_file="$OUTPUT_DIR/subdomains_${domain}.txt"
    local alive_file="$OUTPUT_DIR/alive_${domain}.txt"
    
    # Phase 2: Port Scanning
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║           PHASE 2: PORT SCAN         ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    
    # Scan main domain
    port_scanner "$domain"
    
    # Scan alive subdomains if found
    if [[ -f "$alive_file" ]]; then
        echo -e "${CYAN}[*] Scanning alive subdomains...${NC}"
        while IFS= read -r sub; do
            [[ -z "$sub" ]] && continue
            echo -e "${BLUE}[>] Scanning: $sub${NC}"
            port_scanner "$sub" "80,443,8080,8443"
        done < "$alive_file"
    fi
    
    # Phase 3: Web Discovery
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║          PHASE 3: WEB FUZZING        ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    
    # Fuzz main domain
    for protocol in http https; do
        local url="$protocol://$domain"
        echo -e "${BLUE}[>] Fuzzing: $url${NC}"
        http_fuzzer "$url" "$wordlist" &
    done
    wait
    
    # Phase 4: Screenshots
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║         PHASE 4: SCREENSHOTS         ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    
    if [[ -f "$alive_file" ]]; then
        screenshot_tool "$alive_file"
    else
        for protocol in http https; do
            screenshot_tool "$protocol://$domain"
        done
    fi
    
    # Phase 5: Leak Detection
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║         PHASE 5: LEAK FINDER         ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    
    # Check main domain
    leak_finder "https://$domain"
    
    # Generate final report
    generate_report "$domain"
    
    echo -e "${GREEN}"
    echo "╔══════════════════════════════════════╗"
    echo "║         RECONNAISSANCE COMPLETE      ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "${GREEN}[+] All results saved to: $OUTPUT_DIR/${NC}"
}

generate_report() {
    local domain="$1"
    local report_file="$OUTPUT_DIR/recon_report_${domain}.txt"
    
    echo -e "${GREEN}[+] Generating final report...${NC}"
    
    {
        echo "ReconX Automated Reconnaissance Report"
        echo "======================================"
        echo "Domain: $domain"
        echo "Generated: $(date)"
        echo "Output Directory: $OUTPUT_DIR"
        echo ""
        echo "SUMMARY"
        echo "-------"
        
        # Subdomain count
        local subdomain_count=0
        local alive_count=0
        if [[ -f "$OUTPUT_DIR/subdomains_${domain}.txt" ]]; then
            subdomain_count=$(wc -l < "$OUTPUT_DIR/subdomains_${domain}.txt" 2>/dev/null || echo 0)
        fi
        if [[ -f "$OUTPUT_DIR/alive_${domain}.txt" ]]; then
            alive_count=$(wc -l < "$OUTPUT_DIR/alive_${domain}.txt" 2>/dev/null || echo 0)
        fi
        
        echo "Subdomains Found: $subdomain_count"
        echo "Alive Subdomains: $alive_count"
        
        # Port scan results
        echo "Open Ports: $(find "$OUTPUT_DIR" -name "ports_*.txt" -exec cat {} \; 2>/dev/null | grep -c "/open" || echo 0)"
        echo ""
        
        echo "DETAILED FINDINGS"
        echo "================="
        echo ""
        
        echo "SUBDOAMAINS"
        echo "-----------"
        cat "$OUTPUT_DIR/subdomains_${domain}.txt" 2>/dev/null || echo "No subdomains found"
        echo ""
        
        echo "ALIVE HOSTS"
        echo "-----------"
        cat "$OUTPUT_DIR/alive_${domain}.txt" 2>/dev/null || echo "No alive hosts found"
        echo ""
        
        echo "OPEN PORTS"
        echo "----------"
        find "$OUTPUT_DIR" -name "ports_*.txt" -exec cat {} \; 2>/dev/null | grep "/open" || echo "No open ports found"
        echo ""
        
        echo "POTENTIAL LEAKS"
        echo "---------------"
        find "$OUTPUT_DIR" -name "leaks_*.txt" -exec cat {} \; 2>/dev/null || echo "No leaks found"
        
    } > "$report_file"
    
    echo -e "${GREEN}[+] Report generated: $report_file${NC}"
}

main() {
    local module=""
    local target=""
    
    print_banner
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            subdomains|fuzz|portscan|proxy|leaks|screenshot|recon|install)
                module="$1"
                if [[ "$1" != "proxy" && "$1" != "install" ]]; then
                    target="$2"
                    shift
                fi
                ;;
            -w|--wordlist)
                WORDLIST="$2"
                shift 2
                ;;
            -t|--threads)
                THREADS="$2"
                shift 2
                ;;
            -p|--ports)
                PORTS="$2"
                shift 2
                ;;
            -o|--output)
                OUTPUT_DIR="$2"
                mkdir -p "$OUTPUT_DIR"
                shift 2
                ;;
            -v|--verbose)
                set -x
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            *)
                shift
                ;;
        esac
        shift
    done
    
    # Input validation
    if [[ -z "$module" ]]; then
        show_usage
        exit 1
    fi
    
    if [[ "$module" != "install" && "$module" != "proxy" ]]; then
        if [[ -z "$target" ]]; then
            echo -e "${RED}[-] Target not specified for module: $module${NC}"
            show_usage
            exit 1
        fi
    fi
    
    # Check dependencies
    if [[ "$module" != "install" ]]; then
        if ! check_dependencies; then
            exit 1
        fi
    fi
    
    # Execute module
    case "$module" in
        subdomains)
            subdomain_enum "$target" "$WORDLIST"
            ;;
        fuzz)
            http_fuzzer "$target" "$WORDLIST"
            ;;
        portscan)
            port_scanner "$target" "$PORTS"
            ;;
        proxy)
            proxy_recorder "$target"
            ;;
        leaks)
            leak_finder "$target"
            ;;
        screenshot)
            screenshot_tool "$target"
            ;;
        recon)
            automated_recon "$target" "$WORDLIST"
            ;;
        install)
            install_dependencies
            ;;
        *)
            echo -e "${RED}[-] Unknown module: $module${NC}"
            show_usage
            exit 1
            ;;
    esac
}

# Cleanup function
cleanup() {
    echo -e "${YELLOW}[!] Cleaning up...${NC}"
    jobs -p | xargs -r kill
    # Close file descriptors
    exec 5>&-
    exec 6>&-
    exit 0
}

trap cleanup INT TERM

# Start main function
main "$@"
