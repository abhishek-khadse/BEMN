# BEMN - Bug Bounty Enumeration and Mapping Notation

BEMN is a powerful, all-in-one reconnaissance and enumeration tool designed for bug bounty hunters and penetration testers. It automates various security testing tasks including subdomain enumeration, directory fuzzing, port scanning, and more.

![BEMN Banner](https://via.placeholder.com/800x200/2d2d2d/ffffff?text=BEMN+Toolkit)

## Features

- **Subdomain Enumeration**: Discover subdomains using multiple techniques (crt.sh, DNS, Wayback Machine)
- **Directory/File Fuzzing**: Find hidden directories and files with customizable wordlists
- **Port Scanning**: Fast TCP port scanning with service detection and banner grabbing
- **HTTP Proxy**: Built-in proxy for traffic inspection and manipulation
- **Secrets Detection**: Find exposed API keys, tokens, and sensitive data
- **Screenshot Utility**: Capture website screenshots for documentation
- **Automated Recon**: Complete reconnaissance pipeline with a single command

## Prerequisites

- Linux/macOS (Windows support via WSL)
- Bash 4.0 or higher
- Common Unix utilities (curl, jq, nmap, etc.)
- Python 3.6+

## Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/yourusername/bemn.git
   cd bemn
   ```

2. Make the script executable:
   ```bash
   chmod +x BEMN.sh
   ```

3. Install dependencies:
   ```bash
   ./BEMN.sh install
   ```

## Usage

```
./BEMN.sh [MODULE] [OPTIONS]
```

### Available Modules

| Command       | Description                             | Example Usage                     |
|---------------|-----------------------------------------|-----------------------------------|
| subdomains    | Discover subdomains                     | `./BEMN.sh subdomains example.com` |
| fuzz          | Directory/file fuzzing                  | `./BEMN.sh fuzz https://example.com` |
| portscan      | TCP port scanning                       | `./BEMN.sh portscan 192.168.1.1`   |
| proxy         | HTTP proxy traffic recorder             | `./BEMN.sh proxy 8080`             |
| leaks         | Find OAuth tokens and secrets           | `./BEMN.sh leaks urls.txt`         |
| screenshot    | Capture website screenshots             | `./BEMN.sh screenshot example.com` |
| recon         | Full automated pipeline                 | `./BEMN.sh recon target.com`       |
| install       | Install dependencies                    | `./BEMN.sh install`                |

### Common Options

- `-w, --wordlist <file>`: Custom wordlist path
- `-t, --threads <number>`: Thread count (default: 20)
- `-p, --ports <ports>`: Ports to scan (e.g., 80,443 or 1-1000)
- `-o, --output <dir>`: Output directory
- `-v, --verbose`: Enable verbose output
- `-h, --help`: Show help message

## Examples

1. **Basic Subdomain Enumeration**
   ```bash
   ./BEMN.sh subdomains example.com -t 50
   ```

2. **Directory Fuzzing with Custom Wordlist**
   ```bash
   ./BEMN.sh fuzz https://example.com -w /path/to/wordlist.txt
   ```

3. **Port Scanning Specific Range**
   ```bash
   ./BEMN.sh portscan 192.168.1.1 -p 1-1000
   ```

4. **Full Reconnaissance**
   ```bash
   ./BEMN.sh recon target.com -o my_scan_results
   ```

## Output

All scan results are saved in the `reconx_<timestamp>` directory with the following structure:

```
reconx_YYYYMMDD_HHMMSS/
├── subdomains/
│   ├── all_subdomains.txt
│   └── live_subdomains.txt
├── fuzzing/
│   └── fuzz_results.txt
├── portscan/
│   └── scan_results.txt
├── screenshots/
│   └── example.com.png
└── logs/
    └── scan.log
```

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Author

- **Security Researcher**

## Acknowledgments

- Inspired by various open-source security tools
- Thanks to all contributors who have helped improve this tool

## Disclaimer

This tool is intended for security testing and educational purposes only. Use this tool only on systems you own or have permission to test. The author is not responsible for any misuse or damage caused by this program.
