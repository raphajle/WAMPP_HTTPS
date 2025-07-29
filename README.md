# WAMPP_HTTPS

A PowerShell-based tool for easily enabling and disabling HTTPS on WampServer installations.

## Overview

WAMPP_HTTPS provides two simple scripts that automate the process of configuring SSL/HTTPS for your local WampServer development environment. This enables you to develop and test your web applications with HTTPS, which is increasingly important for modern web development.

## Features

- **Easy HTTPS Configuration:** One-click setup for enabling HTTPS on WampServer
- **Self-signed Certificate Generation:** Automatically creates a self-signed SSL certificate for local development
- **Virtual Host Support:** Configures SSL for all your virtual hosts
- **Reversible:** Can cleanly disable HTTPS and restore original configuration when needed
- **Secure Testing:** Test secure cookies, HTTPS redirects, and security features locally
- **Detailed Guidance:** Step-by-step instructions and comprehensive troubleshooting

## Requirements

- Windows Operating System
- WampServer installed (any recent version)
- PowerShell 5.1 or higher
- Administrator privileges

## Installation

1. Clone or download this repository to your local machine
2. No additional installation steps required - just run the scripts as needed

## Usage

### Enabling HTTPS

1. Right-click on `Enable.ps1` and select "Run with PowerShell as administrator"
2. Follow the prompts to configure HTTPS for your WampServer installation
3. Restart WampServer when prompted
4. Access your sites via `https://localhost/` or your configured virtual hosts

### Disabling HTTPS

1. Right-click on `Disable.ps1` and select "Run with PowerShell as administrator"
2. Follow the prompts to restore your original configuration
3. Restart WampServer when prompted
4. Your sites will now only be accessible via HTTP

## What the Scripts Do

### Enable.ps1

- Locates your WampServer installation
- Generates a self-signed SSL certificate for localhost
- Modifies Apache configuration to enable SSL module
- Configures httpd-ssl.conf with appropriate settings
- Creates HTTPS versions of all your virtual hosts
- Provides detailed instructions for testing and certificate trust

### Disable.ps1

- Restores original Apache configuration files from backups
- Disables SSL module in Apache configuration
- Removes HTTPS virtual host configurations
- Optionally removes SSL certificate files
- Provides instructions for verifying HTTPS is disabled

## Troubleshooting

### Common Issues

- **WampServer Icon Turns Orange/Red:** This indicates an Apache configuration issue. Check the Apache error logs in the WampServer menu.
- **Certificate Warnings:** This is normal for self-signed certificates. Follow the instructions in the script to trust the certificate if needed.
- **Port 443 Already in Use:** Another application might be using the HTTPS port. Check for services like Skype, IIS, or other web servers.

### Apache Logs

If you encounter issues, check the Apache error log:
1. Click on the WampServer icon
2. Go to Apache > Apache error log

## Contributing

Contributions, bug reports, and feature requests are welcome! Feel free to submit a pull request or open an issue.

## License

This project is open source and available under the [MIT License](LICENSE).

## Acknowledgements

- WampServer team for their excellent local development stack
- OpenSSL for providing the certificate generation tools
